-- Spec 024 phase 3, US9 (T056, T057, T060 SQL part): a patient books online. Non-destructive.
--
-- Public functions (service role only; the Edge Function `sites-public` calls them after checking the Worker secret).
-- The clinic is always the one of the site named by the host (SEC-002); nothing in a payload names an org or a site.
--
-- * site_booking_options(p_host) → the doctors shown online whose effective online way (online_booking_settings:
--   resolver + fit) is not `off`, per branch {mode, pick, confirm}, with their services shown online (length, and the
--   price only where `online_show_prices`). No patient data.
-- * site_booking_slots(p_host, p_doctor, p_branch, p_item, p_from, p_to) → the days that can be picked, and per the
--   doctor's effective pick their periods (day_period / queue_number) or free start times (exact_time). Computed from
--   the doctor's schedule in force (a dated schedule covering the day wins over the regular week: visiting days), the
--   slot grid and the service's slots, the day status (closed, absent whole day or window, limited, late start / early
--   end), open absences, min notice and ahead days, the period's places (period_max, else the grid), the online share
--   and the online cap, existing bookings and holds as `hold_counts` says. Answers only "available": never a count.
-- * site_book(p_host, p_payload, p_ip_hash, p_ua) → re-checks everything under a per (doctor, branch, day) lock, applies
--   online_who, the no-show rule and online_hold_max, then writes an appointment (source website): `booked` in instant
--   mode, a `requested` hold in request mode (or no appointment when holds are off / over the maximum / walk-in), and
--   always the lead (found by phone or new), the touch (first touch when none), a submission (form cap and limits are
--   shared with the request form), the `form_filled` event and the `web_request` task with data.appointment_id.
--   An idempotency key (`idem`) makes a double submit book once. The answer is neutral: day, time or period, number and
--   estimated time; never a name or a phone.
-- * `online_confirm = wa_code`: sending a code needs an approved WhatsApp authentication template and the send path
--   (T059, not built): until then the booking falls back to reception confirmation and the answer says so
--   (`code_fallback`).
-- * `_site_section_types()` gains `booking`.
-- Old idempotency keys are removed by 20270322010100_site_booking_keys_cleanup.sql (applied by the main session).

-- 1. Idempotency keys -------------------------------------------------------------------------------------------
create table if not exists public.site_booking_keys (
  site_id    uuid not null references public.sites (id),
  key        text not null check (key ~ '^[A-Za-z0-9_-]{16,64}$'),
  org_id     uuid not null references public.organizations (id),
  result     jsonb not null,
  created_at timestamptz not null default now(),
  primary key (site_id, key)
);
create index if not exists site_booking_keys_org_idx on public.site_booking_keys (org_id);
create index if not exists site_booking_keys_created_idx on public.site_booking_keys (created_at);
alter table public.site_booking_keys enable row level security;
revoke all on public.site_booking_keys from anon, authenticated;

-- 2. Section type -------------------------------------------------------------------------------------------------
create or replace function public._site_section_types()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['hero', 'text', 'services', 'doctors', 'hours', 'offer', 'faq', 'form', 'whatsapp', 'contact',
               'footer', 'gallery', 'booking']
$$;

-- 3. Helpers ------------------------------------------------------------------------------------------------------
create or replace function public._site_min(p_hhmm text)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when p_hhmm ~ '^\d{1,2}:\d{2}$'
              then split_part(p_hhmm, ':', 1)::int * 60 + split_part(p_hhmm, ':', 2)::int end
$$;

create or replace function public._site_hhmm(p_min integer)
returns text
language sql
immutable
set search_path = ''
as $$
  select lpad(((p_min % 1440) / 60)::text, 2, '0') || ':' || lpad((p_min % 60)::text, 2, '0')
$$;

-- The online settings the public flow needs (the same resolver and fit check as online_booking_settings, without its
-- member check: only the service role reaches the callers).
create or replace function public._site_booking_cfg(p_org uuid, p_doctor uuid, p_branch uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r jsonb := public._resolve_booking_policy(p_org, p_branch, p_doctor);
  fit jsonb;
  v_mode text;
begin
  fit := public._online_fit(r #>> '{policy,v}', r #>> '{online_mode,v}', r #>> '{online_pick,v}');
  v_mode := fit ->> 'mode';
  return jsonb_build_object(
    'mode', v_mode,
    'pick', fit ->> 'pick',
    'confirm', case when v_mode = 'request' then 'reception' when v_mode = 'off' then null
                    else r #>> '{online_confirm,v}' end,
    'policy', r #>> '{policy,v}',
    'slot', greatest(coalesce((r #>> '{slot_minutes,v}')::int, 30), 5),
    'period_max', r #> '{period_max,v}',
    'estimate', coalesce((r #>> '{estimate_times,v}')::boolean, false),
    'cap', r #> '{online_cap,v}',
    'share', coalesce((r #>> '{online_share_pct,v}')::int, 50),
    'ahead', coalesce((r #>> '{online_ahead_days,v}')::int, 14),
    'notice', coalesce((r #>> '{online_min_notice_min,v}')::int, 120),
    'who', coalesce(r #>> '{online_who,v}', 'all'),
    'prices', coalesce((r #>> '{online_show_prices,v}')::boolean, false),
    'hold', coalesce((r #>> '{online_request_hold,v}')::boolean, true),
    'hold_counts', coalesce(r #>> '{online_hold_counts,v}', 'capacity'),
    'hold_max', r #> '{online_hold_max,v}',
    'hold_expire', coalesce((r #>> '{online_hold_expire_min,v}')::int, 1440),
    'no_show', coalesce((r #>> '{online_no_show_limit,v}')::int, 2));
end;
$$;

-- The doctor's periods on a day at a branch: the schedule in force (a dated one covering the day, else the regular
-- week), as minutes from the day's midnight (an overnight period ends after 1440).
create or replace function public._site_periods(p_org uuid, p_doctor uuid, p_branch uuid, p_day date)
returns table (id uuid, s integer, e integer, policy text)
language sql
stable
security definer
set search_path = ''
as $$
  with sch as (
    select x.id from public.doctor_schedules x
     where x.org_id = p_org and x.doctor_id = p_doctor and x.deleted_at is null
       and (x.kind = 'regular' or (x.kind = 'dated' and p_day between x.valid_from and x.valid_to))
     order by (x.kind = 'dated') desc, x.valid_from desc nulls last, x.created_at, x.id
     limit 1
  )
  select p.id, public._site_min(p.starts),
         case when public._site_min(p.ends) <= public._site_min(p.starts) then public._site_min(p.ends) + 1440
              else public._site_min(p.ends) end,
         p.policy
    from public.doctor_periods p join sch on sch.id = p.schedule_id
   where p.org_id = p_org and p.doctor_id = p_doctor and p.branch_id = p_branch and p.deleted_at is null
     and p.weekday = extract(isodow from p_day)::int
     and public._site_min(p.starts) is not null and public._site_min(p.ends) is not null
   order by 2, 1
$$;

-- A service's length on the doctor's grid (1–4 slots), only for a service shown online that the doctor offers.
create or replace function public._site_item_ok(p_org uuid, p_doctor uuid, p_item uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.catalog_items c join public.doctors d on d.id = p_doctor and d.org_id = p_org
     where c.id = p_item and c.org_id = p_org and c.is_active and c.deleted_at is null and c.shown_online
       and c.kind = 'service'
       and (exists (select 1 from public.doctor_services ds where ds.org_id = p_org and ds.doctor_id = d.id
                     and ds.item_id = c.id and ds.rule = 'include' and ds.deleted_at is null)
            or (d.offers_all_of_specialty and c.department_id is not distinct from d.department_id
                and not exists (select 1 from public.doctor_services ds where ds.org_id = p_org and ds.doctor_id = d.id
                                 and ds.item_id = c.id and ds.rule = 'exclude' and ds.deleted_at is null))))
$$;

create or replace function public._site_item_minutes(p_org uuid, p_item uuid, p_slot integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select least(4, greatest(1, coalesce(c.slots::int,
                                         ceil(coalesce(c.duration_min, 0)::numeric / greatest(p_slot, 5))::int)))
      from public.catalog_items c where c.id = p_item and c.org_id = p_org), 1) * greatest(p_slot, 5)
$$;

-- What can be booked online on one day: one row per period with room for one more online booking, with the free
-- start times when the pick is exact_time and the period books by time. p_now is the clinic's local time.
create or replace function public._site_day_offer(
  p_org uuid, p_doctor uuid, p_branch uuid, p_day date, p_len integer, c jsonb, p_now timestamp)
returns table (period_id uuid, starts_min integer, ends_min integer, pol text, times integer[])
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  ds record;
  p record;
  v_slot integer := greatest(coalesce((c ->> 'slot')::int, 30), 5);
  v_len integer;
  v_earliest integer;
  v_lo integer;
  v_hi integer;
  v_pm integer := case when jsonb_typeof(c -> 'period_max') = 'number' then (c ->> 'period_max')::int end;
  v_ocap_key integer := case when jsonb_typeof(c -> 'cap') = 'number' then (c ->> 'cap')::int end;
  v_share integer := coalesce((c ->> 'share')::int, 50);
  v_cap integer;
  v_ocap integer;
  v_used integer;
  v_online integer;
  v_n integer;
  v_t integer;
  v_ts integer[];
  v_pol text;
  v_blocks int4range[] := '{}';
begin
  v_len := greatest(coalesce(p_len, v_slot), v_slot);
  v_earliest := floor(extract(epoch from (p_now + make_interval(mins => coalesce((c ->> 'notice')::int, 0))
                                         - p_day::timestamp)) / 60)::int;

  select * into ds from public.doctor_day_status x
   where x.org_id = p_org and x.branch_id = p_branch and x.doctor_id = p_doctor and x.date = p_day
     and x.deleted_at is null
   limit 1;
  if ds.id is not null and (ds.status = 'closed' or (ds.status = 'absent' and ds.from_min is null)) then
    return;
  end if;
  if exists (select 1 from public.doctor_absences a
              where a.org_id = p_org and a.doctor_id = p_doctor and a.deleted_at is null and a.state = 'open'
                and a.kind = 'absence' and p_day between a.from_date and a.to_date
                and a.from_min is null and a.period_id is null
                and (jsonb_typeof(a.branch_ids) is distinct from 'array' or jsonb_array_length(a.branch_ids) = 0
                     or a.branch_ids ? p_branch::text)) then
    return;
  end if;
  if ds.id is not null and ds.status = 'limited' then
    select count(*) into v_n from public.appointments a
     where a.org_id = p_org and a.branch_id = p_branch and a.doctor_id = p_doctor and a.date = p_day
       and a.deleted_at is null and a.status not in ('cancelled', 'no_show');
    if v_n >= ds.max_bookings then
      return;
    end if;
  end if;
  -- Windows when the doctor is away that day.
  if ds.id is not null and ds.status = 'absent' and ds.from_min is not null then
    v_blocks := v_blocks || int4range(ds.from_min, ds.to_min);
  end if;
  select v_blocks || coalesce(array_agg(int4range(a.from_min, a.to_min)), '{}') into v_blocks
    from public.doctor_absences a
   where a.org_id = p_org and a.doctor_id = p_doctor and a.deleted_at is null and a.state = 'open'
     and a.kind = 'absence' and p_day between a.from_date and a.to_date and a.from_min is not null
     and (jsonb_typeof(a.branch_ids) is distinct from 'array' or jsonb_array_length(a.branch_ids) = 0
          or a.branch_ids ? p_branch::text);

  for p in select * from public._site_periods(p_org, p_doctor, p_branch, p_day) loop
    v_pol := coalesce(p.policy, c ->> 'policy', 'fixed_time');
    v_lo := p.s;
    v_hi := p.e;
    if ds.id is not null then
      if ds.start_min is not null then v_lo := greatest(v_lo, ds.start_min::int); end if;
      if ds.ends_min is not null then v_hi := least(v_hi, ds.ends_min::int); end if;
      if ds.status = 'leaves_at' and public._site_min(ds.leaves_at) is not null then
        v_hi := least(v_hi, public._site_min(ds.leaves_at));
      end if;
    end if;
    continue when v_hi - v_lo < v_slot;
    continue when exists (select 1 from public.doctor_absences a
                           where a.org_id = p_org and a.doctor_id = p_doctor and a.deleted_at is null
                             and a.state = 'open' and a.kind = 'absence' and a.period_id = p.id
                             and p_day between a.from_date and a.to_date);

    if v_pol = 'walk_in' then
      -- First come at the door: no place is taken online (a request becomes a lead and a task).
      continue when v_lo < v_earliest;
      continue when exists (select 1 from unnest(v_blocks) b where b && int4range(v_lo, v_hi));
      return query select p.id, v_lo, v_hi, v_pol, null::integer[];
      continue;
    end if;

    -- Places: period_max, else the grid; the online share and the online cap of it.
    v_n := (v_hi - v_lo) / v_slot;
    v_cap := case when v_pm is null then v_n when v_pol in ('fixed_time', 'mixed') then least(v_n, v_pm) else v_pm end;
    select count(*) filter (where not (a.status = 'requested' and a.hold_counts in ('online_share', 'outside'))),
           count(*) filter (where a.source = 'website' and not (a.status = 'requested' and a.hold_counts = 'outside'))
      into v_used, v_online
      from public.appointments a
     where a.org_id = p_org and coalesce(a.covered_for_doctor_id, a.doctor_id) = p_doctor
       and a.branch_id = p_branch and a.date = p_day and a.deleted_at is null
       and a.status not in ('cancelled', 'no_show')
       and (a.period_id = p.id
            or (a.period_id is null and a.starts is not null
                and public._site_min(a.starts) >= p.s and public._site_min(a.starts) < p.e));
    v_ocap := floor(v_cap * v_share / 100.0)::int;
    if v_ocap_key is not null then v_ocap := least(v_ocap, v_ocap_key); end if;
    continue when v_used >= v_cap or v_online >= v_ocap;

    if c ->> 'pick' = 'exact_time' and v_pol in ('fixed_time', 'mixed') then
      v_ts := '{}';
      v_t := p.s;
      while v_t + v_len <= v_hi loop
        if v_t >= v_lo and v_t >= v_earliest and v_t + v_len < 1440
           and not exists (select 1 from unnest(v_blocks) b where b && int4range(v_t, v_t + v_len))
           and not exists (
             select 1 from public.appointments a
              where a.org_id = p_org and coalesce(a.covered_for_doctor_id, a.doctor_id) = p_doctor
                and a.branch_id = p_branch and a.date = p_day and a.deleted_at is null
                and a.status not in ('cancelled', 'no_show') and a.starts is not null and a.ends is not null
                and public._site_min(a.starts) < v_t + v_len
                and v_t < case when public._site_min(a.ends) <= public._site_min(a.starts)
                               then public._site_min(a.ends) + 1440 else public._site_min(a.ends) end) then
          v_ts := v_ts || v_t;
        end if;
        v_t := v_t + v_slot;
      end loop;
      continue when cardinality(v_ts) = 0;
      return query select p.id, v_lo, v_hi, v_pol, v_ts;
    else
      continue when v_lo < v_earliest;
      continue when exists (select 1 from unnest(v_blocks) b where b && int4range(v_lo, v_hi));
      return query select p.id, v_lo, v_hi, v_pol, null::integer[];
    end if;
  end loop;
end;
$$;

-- The live site of a host (or null).
create or replace function public._site_live(p_host text)
returns public.sites
language sql
stable
security definer
set search_path = ''
as $$
  select x.* from public.sites x
   where x.subdomain = public._site_host_label(p_host) and x.deleted_at is null
     and x.state = 'live' and x.live_version is not null
$$;

-- The active branches a doctor works in (all branches when the doctor lists none).
create or replace function public._site_doctor_branches(p_org uuid, p_doctor uuid)
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select b.id from public.branches b join public.doctors d on d.id = p_doctor and d.org_id = p_org
   where b.org_id = p_org and b.is_active
     and (jsonb_typeof(d.branch_ids) is distinct from 'array' or jsonb_array_length(d.branch_ids) = 0
          or d.branch_ids ? b.id::text)
   order by b.created_at, b.id
$$;

-- 4. Options ------------------------------------------------------------------------------------------------------
create or replace function public.site_booking_options(p_host text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites;
  v_def text;
  v_langs text[];
  d record;
  v_bid uuid;
  c jsonb;
  v_first jsonb;
  v_branches jsonb;
  v_doctors jsonb := '[]';
  v_services jsonb;
begin
  s := public._site_live(p_host);
  if s.id is null then
    return jsonb_build_object('ok', false, 'code', 'not_found');
  end if;
  if s.form_state <> 'open' then
    return jsonb_build_object('ok', true, 'open', false, 'doctors', '[]'::jsonb);
  end if;
  v_def := coalesce(s.default_lang, 'ar');
  v_langs := array[v_def] || coalesce(s.extra_langs, '{}'::text[]);

  for d in
    select x.*, dp.name as dept_name, dp.name_i18n as dept_i18n
      from public.doctors x
      left join public.departments dp on dp.id = x.department_id and dp.deleted_at is null
     where x.org_id = s.org_id and x.is_active and x.deleted_at is null and x.shown_online
     order by x.name, x.id
  loop
    v_branches := '[]';
    v_first := null;
    for v_bid in select public._site_doctor_branches(s.org_id, d.id) loop
      continue when not exists (select 1 from public.doctor_periods p
                                 where p.org_id = s.org_id and p.doctor_id = d.id and p.branch_id = v_bid
                                   and p.deleted_at is null);
      c := public._site_booking_cfg(s.org_id, d.id, v_bid);
      continue when c ->> 'mode' = 'off';
      v_first := coalesce(v_first, c);
      v_branches := v_branches || jsonb_build_object(
        'id', v_bid,
        'name', (select jsonb_build_object(v_def, b.name) from public.branches b where b.id = v_bid),
        'address', (select case when nullif(btrim(b.address), '') is not null
                                then jsonb_build_object(v_def, btrim(b.address)) end
                      from public.branches b where b.id = v_bid),
        'mode', c ->> 'mode', 'pick', c ->> 'pick', 'confirm', c ->> 'confirm',
        'ahead', (c ->> 'ahead')::int);
    end loop;
    continue when jsonb_array_length(v_branches) = 0;

    select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
             'id', i.id,
             'name', public._site_lang_map(v_def, v_langs, i.name, i.name_i18n),
             'minutes', public._site_item_minutes(s.org_id, i.id, (v_first ->> 'slot')::int),
             'price', case when (v_first ->> 'prices')::boolean then
                        round(coalesce(
                          (select ip.price_minor from public.item_prices ip
                            where ip.org_id = s.org_id and ip.item_id = i.id and ip.deleted_at is null
                              and ip.payer_id is null and (ip.doctor_id = d.id or ip.doctor_id is null)
                              and (ip.branch_id = (v_branches -> 0 ->> 'id')::uuid or ip.branch_id is null)
                            order by (ip.doctor_id is not null) desc, (ip.branch_id is not null) desc
                            limit 1),
                          i.default_price_minor) / 100.0, 2) end))
             order by i.name, i.id), '[]'::jsonb)
      into v_services
      from public.catalog_items i
     where i.org_id = s.org_id and public._site_item_ok(s.org_id, d.id, i.id);

    v_doctors := v_doctors || jsonb_strip_nulls(jsonb_build_object(
      'id', d.id,
      'name', public._site_lang_map(v_def, v_langs, d.name, d.name_i18n),
      'title', case when nullif(btrim(d.title), '') is not null then jsonb_build_object(v_def, btrim(d.title)) end,
      'specialty', case when d.dept_name is not null then public._site_lang_map(v_def, v_langs, d.dept_name, d.dept_i18n) end,
      'branches', v_branches,
      'services', v_services));
  end loop;

  return jsonb_build_object('ok', true, 'open', true, 'currency', (select o.currency from public.organizations o where o.id = s.org_id),
                            'doctors', v_doctors);
end;
$$;

-- 5. Slots --------------------------------------------------------------------------------------------------------
create or replace function public.site_booking_slots(
  p_host text, p_doctor uuid, p_branch uuid, p_item uuid, p_from date, p_to date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites;
  v_tz text;
  v_now timestamp;
  v_today date;
  v_branch uuid;
  c jsonb;
  v_len integer;
  v_from date;
  v_to date;
  v_day date;
  v_days jsonb := '[]';
  v_periods jsonb;
  v_times integer[];
  o record;
begin
  s := public._site_live(p_host);
  if s.id is null then
    return jsonb_build_object('ok', false, 'code', 'not_found');
  end if;
  if s.form_state <> 'open' then
    return jsonb_build_object('ok', false, 'code', 'closed');
  end if;
  if p_doctor is null or not exists (select 1 from public.doctors d where d.id = p_doctor and d.org_id = s.org_id
                                       and d.is_active and d.deleted_at is null and d.shown_online) then
    return jsonb_build_object('ok', false, 'code', 'invalid');
  end if;
  if p_branch is null then
    select b into v_branch from public._site_doctor_branches(s.org_id, p_doctor) b limit 1;
  elsif exists (select 1 from public._site_doctor_branches(s.org_id, p_doctor) b where b = p_branch) then
    v_branch := p_branch;
  end if;
  if v_branch is null then
    return jsonb_build_object('ok', false, 'code', 'invalid');
  end if;
  c := public._site_booking_cfg(s.org_id, p_doctor, v_branch);
  if c ->> 'mode' = 'off' then
    return jsonb_build_object('ok', false, 'code', 'off');
  end if;
  v_len := case when p_item is not null and public._site_item_ok(s.org_id, p_doctor, p_item)
                then public._site_item_minutes(s.org_id, p_item, (c ->> 'slot')::int) end;

  select coalesce(nullif(o2.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o2 where o2.id = s.org_id;
  v_now := now() at time zone v_tz;
  v_today := v_now::date;
  v_from := greatest(coalesce(p_from, v_today), v_today);
  v_to := least(coalesce(p_to, v_from + 13), v_today + (c ->> 'ahead')::int, v_from + 30);

  v_day := v_from;
  while v_day <= v_to loop
    v_periods := '[]';
    v_times := '{}';
    for o in select * from public._site_day_offer(s.org_id, p_doctor, v_branch, v_day, v_len, c, v_now) loop
      if o.times is not null then
        v_times := v_times || o.times;
      else
        v_periods := v_periods || jsonb_build_object('id', o.period_id, 'starts', public._site_hhmm(o.starts_min),
                                                     'ends', public._site_hhmm(o.ends_min));
      end if;
    end loop;
    if jsonb_array_length(v_periods) > 0 or cardinality(v_times) > 0 then
      v_days := v_days || jsonb_strip_nulls(jsonb_build_object(
        'date', v_day,
        'periods', case when c ->> 'pick' in ('day_period', 'queue_number', 'exact_time')
                             and jsonb_array_length(v_periods) > 0 then v_periods end,
        'times', case when cardinality(v_times) > 0 then
                   (select jsonb_agg(public._site_hhmm(t) order by t) from (select distinct unnest(v_times) t) x) end));
    end if;
    v_day := v_day + 1;
  end loop;

  return jsonb_build_object('ok', true, 'doctor_id', p_doctor, 'branch_id', v_branch, 'mode', c ->> 'mode',
                            'pick', c ->> 'pick', 'days', v_days);
end;
$$;

-- 6. Book ---------------------------------------------------------------------------------------------------------
create or replace function public.site_book(p_host text, p_payload jsonb, p_ip_hash text, p_ua text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public._site_settings();
  s public.sites;
  v public.site_versions;
  c jsonb;
  v_tz text;
  v_now timestamp;
  v_today date;
  v_idem text := p_payload ->> 'idem';
  v_prev jsonb;
  v_page text;
  v_name text;
  v_phone text;
  v_consent text;
  v_note text;
  v_doctor uuid;
  v_branch uuid;
  v_item uuid;
  v_period uuid;
  v_time integer;
  v_day date;
  v_len integer;
  v_source jsonb;
  v_ad text;
  v_click text;
  v_ref text;
  v_minute timestamptz := date_trunc('minute', now());
  v_n bigint;
  v_cap int;
  v_used bigint;
  o record;
  v_chosen record;
  v_found boolean := false;
  v_contact uuid;
  v_patient boolean := false;
  v_new boolean := false;
  v_request boolean;
  v_reason text;
  v_hold boolean;
  v_appt uuid;
  v_mode text;
  v_no integer;
  v_est integer;
  v_status text;
  v_touch uuid := gen_random_uuid();
  v_sub uuid := gen_random_uuid();
  v_url text;
  v_fallback boolean := false;
  v_result jsonb;
  v_uuid text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
begin
  -- Host → site → org. Any org_id / site_id in the payload is never read.
  s := public._site_live(p_host);
  if s.id is null then
    return jsonb_build_object('ok', false, 'code', 'not_found');
  end if;
  if jsonb_typeof(p_payload) is distinct from 'object' or octet_length(p_payload::text) > 4096
     or coalesce(p_ip_hash, '') !~ '^[0-9a-f]{16,64}$' or coalesce(v_idem, '') !~ '^[A-Za-z0-9_-]{16,64}$' then
    return public._site_refuse(s, null, 'invalid');
  end if;

  -- A double submit: the second one waits for the first and gets the same answer.
  perform pg_advisory_xact_lock(hashtextextended('site_book_key:' || s.id::text || ':' || v_idem, 0));
  select k.result into v_prev from public.site_booking_keys k where k.site_id = s.id and k.key = v_idem;
  if v_prev is not null then
    return v_prev;
  end if;

  v_page := p_payload ->> 'page';
  if v_page is not null and v_page !~ '^(|[a-z0-9-]{1,40})$' then
    v_page := null;
  end if;
  if s.form_state <> 'open' then
    return public._site_refuse(s, v_page, 'closed');
  end if;
  select coalesce(nullif(o2.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o2 where o2.id = s.org_id;
  v_now := now() at time zone v_tz;
  v_today := v_now::date;

  -- Validation (SEC-007).
  select * into v from public.site_versions x where x.site_id = s.id and x.number = s.live_version;
  if v_page is null or not exists (select 1 from jsonb_array_elements(v.pages) e where e ->> 'slug' = v_page) then
    return public._site_refuse(s, null, 'invalid');
  end if;
  if jsonb_typeof(p_payload -> 'name') is distinct from 'string' or jsonb_typeof(p_payload -> 'phone') is distinct from 'string'
     or jsonb_typeof(p_payload -> 'consent') is distinct from 'string'
     or jsonb_typeof(p_payload -> 'day') is distinct from 'string'
     or coalesce(p_payload ->> 'doctor_id', '') !~ v_uuid
     or (p_payload ? 'note' and jsonb_typeof(p_payload -> 'note') not in ('string', 'null'))
     or (nullif(p_payload ->> 'branch_id', '') is not null and p_payload ->> 'branch_id' !~ v_uuid)
     or (nullif(p_payload ->> 'item_id', '') is not null and p_payload ->> 'item_id' !~ v_uuid)
     or (nullif(p_payload ->> 'period_id', '') is not null and p_payload ->> 'period_id' !~ v_uuid)
     or (nullif(p_payload ->> 'time', '') is not null and p_payload ->> 'time' !~ '^([01][0-9]|2[0-3]):[0-5][05]$')
     or p_payload ->> 'day' !~ '^\d{4}-\d{2}-\d{2}$' then
    return public._site_refuse(s, v_page, 'invalid');
  end if;
  v_name := regexp_replace(btrim(p_payload ->> 'name'), '\s+', ' ', 'g');
  v_phone := case when char_length(p_payload ->> 'phone') <= 30 then public._grow_phone(p_payload ->> 'phone') end;
  v_consent := p_payload ->> 'consent';
  v_note := nullif(btrim(coalesce(p_payload ->> 'note', '')), '');
  if char_length(v_name) not between 2 and 80 or v_name ~ '[<>]' or v_phone is null
     or v_consent !~ '^[A-Za-z0-9._-]{1,40}$' or char_length(v_note) > 300 then
    return public._site_refuse(s, v_page, 'invalid');
  end if;
  begin
    v_day := (p_payload ->> 'day')::date;
  exception when others then
    return public._site_refuse(s, v_page, 'invalid');
  end;
  v_doctor := (p_payload ->> 'doctor_id')::uuid;
  v_branch := nullif(p_payload ->> 'branch_id', '')::uuid;
  v_item := nullif(p_payload ->> 'item_id', '')::uuid;
  v_period := nullif(p_payload ->> 'period_id', '')::uuid;
  v_time := public._site_min(nullif(p_payload ->> 'time', ''));
  v_ad := case when coalesce(p_payload ->> 'ad_id', '') ~ '^[0-9]{1,30}$' then p_payload ->> 'ad_id' end;
  v_click := left(nullif(coalesce(p_payload ->> 'fbclid', p_payload ->> 'gclid'), ''), 300);
  v_ref := case when lower(coalesce(p_payload ->> 'ref_host', '')) ~ '^[a-z0-9.-]{1,100}$' then lower(p_payload ->> 'ref_host') end;
  v_source := jsonb_strip_nulls(jsonb_build_object(
    'utm_source', left(nullif(p_payload ->> 'utm_source', ''), 100),
    'utm_medium', left(nullif(p_payload ->> 'utm_medium', ''), 100),
    'utm_campaign', left(nullif(p_payload ->> 'utm_campaign', ''), 100),
    'utm_content', left(nullif(p_payload ->> 'utm_content', ''), 100),
    'fbclid', left(nullif(p_payload ->> 'fbclid', ''), 300),
    'gclid', left(nullif(p_payload ->> 'gclid', ''), 300),
    'ad_id', v_ad, 'ref_host', v_ref));

  -- Limits (SEC-010), shared with the request form: per IP, per phone, per site.
  insert into public.site_ip_hits (site_id, org_id, ip_hash, minute, n)
  values (s.id, s.org_id, p_ip_hash, v_minute, 1)
  on conflict (site_id, ip_hash, minute) do update set n = public.site_ip_hits.n + 1;
  select coalesce(sum(h.n), 0) into v_n from public.site_ip_hits h where h.ip_hash = p_ip_hash and h.minute = v_minute;
  if v_n > coalesce((cfg ->> 'rate_ip_per_min')::int, 5) then
    return public._site_refuse(s, v_page, 'limited');
  end if;
  select coalesce(sum(h.n), 0) into v_n from public.site_ip_hits h
   where h.ip_hash = p_ip_hash and h.minute > now() - interval '1 day';
  if v_n > coalesce((cfg ->> 'rate_ip_per_day')::int, 30) then
    return public._site_refuse(s, v_page, 'limited');
  end if;
  select count(*) into v_n from public.site_submissions x
   where x.site_id = s.id and x.answers ->> 'phone' = v_phone and x.created_at > now() - interval '1 day';
  if v_n >= coalesce((cfg ->> 'rate_phone_per_day')::int, 3) then
    return public._site_refuse(s, v_page, 'limited');
  end if;
  select count(*) into v_n from public.site_submissions x
   where x.site_id = s.id and x.created_at > now() - interval '1 hour';
  if v_n >= coalesce((cfg ->> 'rate_site_per_hour')::int, 120) then
    return public._site_refuse(s, v_page, 'limited');
  end if;

  -- Doctor, branch, settings.
  if not exists (select 1 from public.doctors d where d.id = v_doctor and d.org_id = s.org_id and d.is_active
                   and d.deleted_at is null and d.shown_online) then
    return public._site_refuse(s, v_page, 'invalid');
  end if;
  if v_branch is null then
    select b into v_branch from public._site_doctor_branches(s.org_id, v_doctor) b limit 1;
  elsif not exists (select 1 from public._site_doctor_branches(s.org_id, v_doctor) b where b = v_branch) then
    v_branch := null;
  end if;
  if v_branch is null then
    return public._site_refuse(s, v_page, 'invalid');
  end if;
  c := public._site_booking_cfg(s.org_id, v_doctor, v_branch);
  if c ->> 'mode' = 'off' then
    return public._site_refuse(s, v_page, 'closed');
  end if;
  if v_item is not null and not public._site_item_ok(s.org_id, v_doctor, v_item) then
    v_item := null;
  end if;
  v_len := case when v_item is not null then public._site_item_minutes(s.org_id, v_item, (c ->> 'slot')::int) end;
  if v_day < v_today or v_day > v_today + (c ->> 'ahead')::int then
    return public._site_refuse(s, v_page, 'taken');
  end if;
  if c ->> 'pick' = 'exact_time' and v_time is null and v_period is null then
    return public._site_refuse(s, v_page, 'invalid');
  end if;
  if c ->> 'pick' in ('day_period', 'queue_number') and v_period is null then
    return public._site_refuse(s, v_page, 'invalid');
  end if;

  -- One writer per (doctor, branch, day): two visitors cannot take the same last place.
  perform pg_advisory_xact_lock(hashtextextended('site_book:' || s.org_id::text || ':' || v_doctor::text || ':'
                                                 || v_branch::text || ':' || v_day::text, 0));

  -- Re-check the choice against what is free now (never trust what the page showed).
  for o in select * from public._site_day_offer(s.org_id, v_doctor, v_branch, v_day, v_len, c, v_now) loop
    if c ->> 'pick' = 'day' then
      v_found := true;
    elsif c ->> 'pick' = 'exact_time' and o.times is not null then
      v_found := v_time is not null and v_time = any (o.times);
    else
      v_found := v_period is not null and o.period_id = v_period;
    end if;
    if v_found then
      v_chosen := o;
      exit;
    end if;
  end loop;
  if not v_found then
    return public._site_refuse(s, v_page, 'taken');
  end if;
  if v_chosen.times is null then
    v_time := null;
  end if;

  -- Monthly cap (SEC-011), shared with the form.
  select * into s from public.sites x where x.id = s.id for update;
  if s.form_state <> 'open' then
    return public._site_refuse(s, v_page, 'closed');
  end if;
  v_cap := coalesce(s.submission_cap, (cfg ->> 'submission_cap')::int);
  if v_cap is not null then
    select count(*) into v_used from public.site_submissions x
     where x.site_id = s.id
       and x.created_at >= (date_trunc('month', now() at time zone v_tz) at time zone v_tz);
    if v_used >= v_cap then
      update public.sites set form_state = 'closed_cap', updated_at = now() where id = s.id;
      insert into public.site_audit (org_id, site_id, action, detail)
      values (s.org_id, s.id, 'form_closed_cap', jsonb_build_object('cap', v_cap, 'used', v_used));
      return public._site_refuse(s, v_page, 'closed');
    end if;
  end if;

  -- The person (016 matching by phone). Who may book and the no-show rule turn a booking into a request, with the
  -- same answer as any request (the visitor is never told which group the phone is in).
  select x.id, x.lifecycle = 'active' into v_contact, v_patient from public.contacts x
   where x.org_id = s.org_id and x.phone_e164 = v_phone and x.deleted_at is null and x.merged_into_id is null
   order by (x.lifecycle = 'lead'), x.created_at
   limit 1;
  v_patient := coalesce(v_patient, false);
  v_request := c ->> 'mode' = 'request';
  if not v_request and c ->> 'who' = 'existing' and not v_patient then
    v_request := true; v_reason := 'who';
  elsif not v_request and c ->> 'who' = 'new' and v_patient then
    v_request := true; v_reason := 'who';
  end if;
  if not v_request and (c ->> 'no_show')::int > 0 then
    select count(*) into v_n from public.appointments a join public.contacts x on x.id = a.contact_id
     where a.org_id = s.org_id and x.org_id = s.org_id and x.phone_e164 = v_phone and a.status = 'no_show'
       and a.deleted_at is null and a.date >= v_today - 90;
    if v_n >= (c ->> 'no_show')::int then
      v_request := true; v_reason := 'no_show';
    end if;
  end if;
  if not v_request and c ->> 'confirm' = 'wa_code' then
    -- The code by WhatsApp is not sent yet (T059): reception confirms by phone instead.
    v_fallback := true;
  end if;

  begin
    if v_contact is null then
      v_contact := public._grow_new_lead(s.org_id, v_name, v_phone, 'form');
      v_new := true;
    end if;

    -- The appointment: booked (instant), a hold (request), or none (walk-in, holds off, over the hold maximum, or
    -- the person already has a booking with this doctor that day).
    v_hold := v_request and (c ->> 'hold')::boolean;
    if v_hold and jsonb_typeof(c -> 'hold_max') = 'number' then
      select count(*) into v_n from public.appointments a
       where a.org_id = s.org_id and coalesce(a.covered_for_doctor_id, a.doctor_id) = v_doctor
         and a.branch_id = v_branch and a.date = v_day and a.status = 'requested' and a.deleted_at is null
         and (v_chosen.pol not in ('period', 'booking_order') or a.period_id = v_chosen.period_id);
      if v_n >= (c ->> 'hold_max')::int then
        v_hold := false;
      end if;
    end if;
    if v_chosen.pol = 'walk_in'
       or exists (select 1 from public.appointments a
                   where a.org_id = s.org_id and a.contact_id = v_contact and a.date = v_day
                     and coalesce(a.covered_for_doctor_id, a.doctor_id) = v_doctor and a.deleted_at is null
                     and a.status not in ('cancelled', 'no_show')) then
      v_request := true;
      v_hold := false;
    end if;

    if not v_request or v_hold then
      v_appt := gen_random_uuid();
      v_status := case when v_request then 'requested' else 'booked' end;
      v_mode := case
        when v_time is not null then 'fixed_time'
        when c ->> 'pick' = 'queue_number' or v_chosen.pol = 'booking_order' then 'booking_order'
        else 'period' end;
      if v_mode = 'booking_order' then
        select coalesce(max(a.booking_no), 0) + 1 into v_no from public.appointments a
         where a.org_id = s.org_id and coalesce(a.covered_for_doctor_id, a.doctor_id) = v_doctor
           and a.branch_id = v_branch and a.date = v_day and a.period_id = v_chosen.period_id;
        if v_no > 999 then
          raise exception 'doctor_day_full' using errcode = 'P0001';
        end if;
      end if;
      if v_mode <> 'fixed_time' then
        select count(*) + 1 into v_n from public.appointments a
         where a.org_id = s.org_id and coalesce(a.covered_for_doctor_id, a.doctor_id) = v_doctor
           and a.branch_id = v_branch and a.date = v_day and a.period_id = v_chosen.period_id
           and a.deleted_at is null and a.status not in ('cancelled', 'no_show');
        v_est := v_chosen.starts_min + (v_n - 1) * (c ->> 'slot')::int;
      end if;
      insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, item_id, kind, source, date,
                                       starts, ends, status, booking_mode, period_id, booking_no, notes,
                                       hold_counts, hold_expires_at)
      values (v_appt, s.org_id, v_branch, v_doctor, v_contact, v_item, 'new', 'website', v_day,
              case when v_mode = 'fixed_time' then public._site_hhmm(v_time) end,
              case when v_mode = 'fixed_time' then public._site_hhmm(v_time + greatest(coalesce(v_len, 0), (c ->> 'slot')::int)) end,
              v_status, v_mode, v_chosen.period_id, case when v_mode = 'booking_order' then v_no end, v_note,
              case when v_request then c ->> 'hold_counts' end,
              case when v_request then now() + make_interval(mins => (c ->> 'hold_expire')::int) end);
    end if;
  exception when sqlstate 'P0001' then
    -- A desk rule refused it at write time (the doctor was marked away, the day closed or full …).
    return public._site_refuse(s, v_page, 'taken');
  end;

  -- The touch (FR-024, FR-025): first touch only when the person had none.
  v_url := 'https://' || s.subdomain || '.' || (cfg ->> 'root_domain') || '/' || case when v_page = '' then '' else v_page || '/' end;
  insert into public.ad_touches (id, org_id, contact_id, channel, ad_id, click_id, headline, source_url, source_type,
                                 touched_at)
  values (v_touch, s.org_id, v_contact, 'form', v_ad, v_click,
          left(coalesce(v_source ->> 'utm_campaign', 'page:' || case when v_page = '' then 'home' else v_page end), 300),
          v_url, case when v_ad is not null then 'ad' else 'page' end, now());
  update public.contacts set first_touch_id = v_touch where id = v_contact and first_touch_id is null;
  update public.opportunities set touch_id = v_touch
   where contact_id = v_contact and org_id = s.org_id and touch_id is null and stage in ('lead', 'booked');

  insert into public.site_submissions (id, org_id, site_id, page_slug, version, answers, consent_version, source,
                                       contact_id, touch_id, is_new_lead, ip_hash)
  values (v_sub, s.org_id, s.id, v_page, s.live_version,
          jsonb_strip_nulls(jsonb_build_object('kind', 'booking', 'name', v_name, 'phone', v_phone,
                                               'doctor_id', v_doctor, 'branch_id', v_branch, 'item_id', v_item,
                                               'day', v_day, 'time', public._site_hhmm(v_time),
                                               'period_id', v_chosen.period_id, 'appointment_id', v_appt,
                                               'note', v_note)),
          v_consent, v_source, v_contact, v_touch, v_new, p_ip_hash);

  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (gen_random_uuid(), s.org_id, v_contact, 'form_filled', now(),
          jsonb_strip_nulls(jsonb_build_object('site_id', s.id, 'page', v_page, 'submission_id', v_sub,
                                               'touch_id', v_touch, 'doctor_id', v_doctor, 'item_id', v_item,
                                               'day', v_day, 'ad_id', v_ad, 'kind', 'booking',
                                               'appointment_id', v_appt,
                                               'utm_campaign', v_source ->> 'utm_campaign')), 'system');

  insert into public.flow_tasks (id, org_id, contact_id, kind, title_en, title_ar, note, due_at, status, data)
  values (gen_random_uuid(), s.org_id, v_contact, 'web_request',
          case when v_status = 'booked' then 'Website booking' else 'Website request' end,
          case when v_status = 'booked' then 'حجز من الموقع' else 'طلب من الموقع' end,
          v_note, now(), 'open',
          jsonb_strip_nulls(jsonb_build_object('submission_id', v_sub, 'page', v_page, 'name', v_name,
                                               'phone', v_phone, 'doctor_id', v_doctor, 'branch_id', v_branch,
                                               'item_id', v_item, 'day', v_day, 'time', public._site_hhmm(v_time),
                                               'period_id', v_chosen.period_id, 'appointment_id', v_appt,
                                               'booking', coalesce(v_status, 'none'), 'reason', v_reason,
                                               'code_fallback', case when v_fallback then true end)));

  insert into public.site_daily_stats (site_id, page_slug, day, org_id, submissions)
  values (s.id, v_page, v_today, s.org_id, 1)
  on conflict (site_id, page_slug, day) do update set submissions = public.site_daily_stats.submissions + 1;
  if v_cap is not null and v_used + 1 >= v_cap then
    update public.sites set form_state = 'closed_cap', updated_at = now() where id = s.id;
    insert into public.site_audit (org_id, site_id, action, detail)
    values (s.org_id, s.id, 'form_closed_cap', jsonb_build_object('cap', v_cap, 'used', v_used + 1));
  end if;

  -- A neutral answer: what was booked, never who.
  v_result := jsonb_strip_nulls(jsonb_build_object(
    'ok', true,
    'kind', case when v_status = 'booked' then 'booked' else 'requested' end,
    'confirm', case when v_status = 'booked' and c ->> 'confirm' = 'instant' and not v_fallback then 'instant'
                    else 'reception' end,
    'code_fallback', case when v_fallback then true end,
    'doctor_id', v_doctor, 'branch_id', v_branch, 'day', v_day,
    'time', case when v_time is not null then public._site_hhmm(v_time) end,
    'period', case when v_time is null and v_chosen.pol <> 'walk_in'
                   then jsonb_build_object('starts', public._site_hhmm(v_chosen.starts_min),
                                           'ends', public._site_hhmm(v_chosen.ends_min)) end,
    'number', case when v_status = 'booked' and v_mode = 'booking_order' then v_no end,
    'est', case when v_status = 'booked' and v_est is not null
                     and (c ->> 'pick' = 'queue_number' or (c ->> 'estimate')::boolean)
                then public._site_hhmm(v_est) end));
  insert into public.site_booking_keys (site_id, key, org_id, result) values (s.id, v_idem, s.org_id, v_result);
  return v_result;
end;
$$;

-- 7. Grants -------------------------------------------------------------------------------------------------------
revoke all on function public._site_min(text) from public, anon, authenticated;
revoke all on function public._site_hhmm(integer) from public, anon, authenticated;
revoke all on function public._site_booking_cfg(uuid, uuid, uuid) from public, anon, authenticated;
revoke all on function public._site_periods(uuid, uuid, uuid, date) from public, anon, authenticated;
revoke all on function public._site_item_ok(uuid, uuid, uuid) from public, anon, authenticated;
revoke all on function public._site_item_minutes(uuid, uuid, integer) from public, anon, authenticated;
revoke all on function public._site_day_offer(uuid, uuid, uuid, date, integer, jsonb, timestamp) from public, anon, authenticated;
revoke all on function public._site_live(text) from public, anon, authenticated;
revoke all on function public._site_doctor_branches(uuid, uuid) from public, anon, authenticated;
revoke all on function public.site_booking_options(text) from public, anon, authenticated;
revoke all on function public.site_booking_slots(text, uuid, uuid, uuid, date, date) from public, anon, authenticated;
revoke all on function public.site_book(text, jsonb, text, text) from public, anon, authenticated;
grant execute on function public.site_booking_options(text) to service_role;
grant execute on function public.site_booking_slots(text, uuid, uuid, uuid, date, date) to service_role;
grant execute on function public.site_book(text, jsonb, text, text) to service_role;
