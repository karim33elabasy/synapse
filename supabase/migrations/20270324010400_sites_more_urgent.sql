-- Spec 024 US10 (T063, FR-040): "كشف مستعجل" — an urgent visit today, booked from the site where the owner turned it on.
-- Non-destructive: new helpers; live functions patched by exact anchors (each found the stated number of times; a pair
-- whose new text is already there is skipped, so the file can run again). Nothing is removed. The keys can be stored
-- only after 20270324010300_sites_more_urgent_keys.sql (not applied here: it replaces a CHECK); until then they
-- resolve to their defaults and urgent is never offered.
--
-- Keys (inherit clinic → branch → specialty → doctor like every online key):
--   online_urgent (false), online_urgent_item (null: the catalog service whose price is the fee; no item → not offered),
--   online_urgent_cap (3 per doctor per day), online_urgent_hours (null = the doctor's periods today, or {from, to}).
-- Offered when: on, the item is an active service of the clinic with a price, today (clinic time) the doctor works at
-- that branch with at least 15 minutes left in a period (not closed, not absent, not past `leaves_at`), the time is
-- inside online_urgent_hours if set, and fewer than online_urgent_cap website urgent visits are booked today.
--   site_booking_options  branches[].urgent = {fee, left, until} | null
--   site_booking_slots    urgent = {fee, left, until} | null
--   site_book             payload urgent = "1": today, that period, item = the urgent service (the fee comes from the
--                         catalog through the visit's normal charge), appointment kind `urgent` (the desk's existing
--                         urgent type: it skips the capacity guards and the queue puts urgent first), re-checked after
--                         the day lock (the cap cannot be passed by two visitors at once); answer adds urgent: true and
--                         fee; the web_request task says "كشف مستعجل من الموقع" with data.urgent = true.

-- 1. Keys: defaults and values ---------------------------------------------------------------------------------------
create or replace function pg_temp.urgent_patch(p_fn regprocedure, p_pairs text[][])
returns void
language plpgsql
as $f$
declare
  v_def text := pg_get_functiondef(p_fn);
  v_n int;
  i int;
begin
  for i in 1 .. array_length(p_pairs, 1) loop
    if position(p_pairs[i][2] in v_def) > 0 then
      continue;
    end if;
    v_n := (length(v_def) - length(replace(v_def, p_pairs[i][1], ''))) / length(p_pairs[i][1]);
    if v_n <> p_pairs[i][3]::int then
      raise exception '% anchor % found % times, expected % (urgent)', p_fn, i, v_n, p_pairs[i][3];
    end if;
    v_def := replace(v_def, p_pairs[i][1], p_pairs[i][2]);
  end loop;
  execute v_def;
end;
$f$;

select pg_temp.urgent_patch('public._booking_policy_defaults()'::regprocedure, array[
  array[$a$('online_no_show_limit', '2'::jsonb, 29)$a$,
        $a$('online_no_show_limit', '2'::jsonb, 29),
    ('online_urgent', 'false'::jsonb, 30), ('online_urgent_item', 'null'::jsonb, 31),
    ('online_urgent_cap', '3'::jsonb, 32), ('online_urgent_hours', 'null'::jsonb, 33)$a$, '1']]);

select pg_temp.urgent_patch('public._booking_policy_value_ok(text,jsonb)'::regprocedure, array[
  array[$a$    when 'online_no_show_limit' then t = 'number' and n = trunc(n) and n between 0 and 20$a$,
        $a$    when 'online_no_show_limit' then t = 'number' and n = trunc(n) and n between 0 and 20
    when 'online_urgent' then t = 'boolean'
    when 'online_urgent_item' then t = 'null'
      or (t = 'string' and s ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')
    when 'online_urgent_cap' then t = 'number' and n = trunc(n) and n between 1 and 50
    when 'online_urgent_hours' then t = 'null'
      or (t = 'object' and (select count(*) from jsonb_object_keys(v)) = 2
          and coalesce(v ->> 'from', '') ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
          and coalesce(v ->> 'to', '') ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' and (v ->> 'from') < (v ->> 'to'))$a$, '1']]);

-- 2. The rule, once ----------------------------------------------------------------------------------------------------
-- Full answer (internal): {item_id, period_id, s, e, fee, left, until} or null when urgent is not offered right now.
create or replace function public._site_urgent_today(p_org uuid, p_doctor uuid, p_branch uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r jsonb := public._resolve_booking_policy(p_org, p_branch, p_doctor);
  v_tz text;
  v_now timestamp;
  v_today date;
  v_min int;
  v_item uuid;
  v_cap int;
  v_from int;
  v_to int;
  v_used int;
  v_fee numeric;
  ds record;
  p record;
  v_lo int;
  v_hi int;
  v_pid uuid;
begin
  if p_org is null or p_doctor is null or p_branch is null
     or coalesce((r #>> '{online_urgent,v}')::boolean, false) is not true
     or coalesce(r #>> '{online_urgent_item,v}', '') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return null;
  end if;
  v_item := (r #>> '{online_urgent_item,v}')::uuid;
  select round(coalesce(
           (select ip.price_minor from public.item_prices ip
             where ip.org_id = p_org and ip.item_id = i.id and ip.deleted_at is null and ip.payer_id is null
               and (ip.doctor_id = p_doctor or ip.doctor_id is null) and (ip.branch_id = p_branch or ip.branch_id is null)
             order by (ip.doctor_id is not null) desc, (ip.branch_id is not null) desc
             limit 1),
           i.default_price_minor) / 100.0, 2)
    into v_fee
    from public.catalog_items i
   where i.id = v_item and i.org_id = p_org and i.is_active and i.deleted_at is null and i.kind = 'service';
  if v_fee is null or v_fee <= 0 then
    return null;
  end if;
  v_cap := greatest(coalesce((r #>> '{online_urgent_cap,v}')::int, 3), 1);
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  v_now := now() at time zone v_tz;
  v_today := v_now::date;
  v_min := extract(hour from v_now)::int * 60 + extract(minute from v_now)::int;
  if jsonb_typeof(r #> '{online_urgent_hours,v}') = 'object' then
    v_from := public._site_min(r #>> '{online_urgent_hours,v,from}');
    v_to := public._site_min(r #>> '{online_urgent_hours,v,to}');
    if v_from is null or v_to is null or v_min < v_from or v_min >= v_to then
      return null;
    end if;
  end if;

  select * into ds from public.doctor_day_status x
   where x.org_id = p_org and x.branch_id = p_branch and x.doctor_id = p_doctor and x.date = v_today and x.deleted_at is null
   limit 1;
  if ds.id is not null and (ds.status = 'closed' or (ds.status = 'absent' and ds.from_min is null)) then
    return null;
  end if;
  if exists (select 1 from public.doctor_absences a
              where a.org_id = p_org and a.doctor_id = p_doctor and a.deleted_at is null and a.state = 'open'
                and a.kind = 'absence' and v_today between a.from_date and a.to_date
                and a.from_min is null and a.period_id is null
                and (jsonb_typeof(a.branch_ids) is distinct from 'array' or jsonb_array_length(a.branch_ids) = 0
                     or a.branch_ids ? p_branch::text)) then
    return null;
  end if;
  for p in select * from public._site_periods(p_org, p_doctor, p_branch, v_today) loop
    v_lo := p.s;
    v_hi := p.e;
    if ds.id is not null then
      if ds.start_min is not null then v_lo := greatest(v_lo, ds.start_min::int); end if;
      if ds.ends_min is not null then v_hi := least(v_hi, ds.ends_min::int); end if;
      if ds.status = 'leaves_at' and public._site_min(ds.leaves_at) is not null then
        v_hi := least(v_hi, public._site_min(ds.leaves_at));
      end if;
    end if;
    if v_to is not null then v_hi := least(v_hi, v_to); end if;
    continue when v_hi < v_min + 15;
    continue when exists (select 1 from public.doctor_absences a
                           where a.org_id = p_org and a.doctor_id = p_doctor and a.deleted_at is null
                             and a.state = 'open' and a.kind = 'absence' and a.period_id = p.id
                             and v_today between a.from_date and a.to_date);
    v_pid := p.id;
    exit;
  end loop;
  if v_pid is null then
    return null;
  end if;
  select count(*) into v_used from public.appointments a
   where a.org_id = p_org and coalesce(a.covered_for_doctor_id, a.doctor_id) = p_doctor and a.branch_id = p_branch
     and a.date = v_today and a.kind = 'urgent' and a.source = 'website' and a.deleted_at is null
     and a.status <> 'cancelled';
  if v_used >= v_cap then
    return null;
  end if;
  return jsonb_build_object('item_id', v_item, 'period_id', v_pid, 's', v_lo, 'e', v_hi, 'fee', v_fee,
                            'left', v_cap - v_used, 'until', public._site_hhmm(v_hi));
end;
$$;

-- What a page may know: the fee, how many are left today, until when. No ids, no names.
create or replace function public._site_urgent_public(p_org uuid, p_doctor uuid, p_branch uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when u is null then null
              else jsonb_build_object('fee', u -> 'fee', 'left', u -> 'left', 'until', u -> 'until') end
    from (select public._site_urgent_today(p_org, p_doctor, p_branch) as u) x
$$;

revoke all on function public._site_urgent_today(uuid, uuid, uuid) from public, anon, authenticated;
revoke all on function public._site_urgent_public(uuid, uuid, uuid) from public, anon, authenticated;

-- 3. Offered in options and slots --------------------------------------------------------------------------------------
select pg_temp.urgent_patch('public.site_booking_options(text)'::regprocedure, array[
  array[$a$'ahead', (c ->> 'ahead')::int);$a$,
        $a$'ahead', (c ->> 'ahead')::int,
        'urgent', public._site_urgent_public(s.org_id, d.id, v_bid));$a$, '1']]);

select pg_temp.urgent_patch('public.site_booking_slots(text,uuid,uuid,uuid,date,date)'::regprocedure, array[
  array[$a$'pick', c ->> 'pick', 'days', v_days);$a$,
        $a$'pick', c ->> 'pick', 'days', v_days,
                            'urgent', public._site_urgent_public(s.org_id, p_doctor, v_branch));$a$, '1']]);

-- 4. Booked by site_book ---------------------------------------------------------------------------------------------
select pg_temp.urgent_patch('public.site_book(text,jsonb,text,text)'::regprocedure, array[
  array[$a$  v_uuid text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';$a$,
        $a$  v_urgent jsonb;
  v_is_urgent boolean := false;
  v_uuid text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';$a$, '1'],
  array[$a$  v_len := case when v_item is not null then public._site_item_minutes(s.org_id, v_item, (c ->> 'slot')::int) end;$a$,
        $a$  v_len := case when v_item is not null then public._site_item_minutes(s.org_id, v_item, (c ->> 'slot')::int) end;
  -- US10: an urgent visit is today, in the period that runs now or next, for the urgent service (its catalog price).
  if p_payload ->> 'urgent' = '1' then
    v_urgent := public._site_urgent_today(s.org_id, v_doctor, v_branch);
    if v_urgent is null then
      return public._site_refuse(s, v_page, 'taken');
    end if;
    v_is_urgent := true;
    v_item := (v_urgent ->> 'item_id')::uuid;
    v_len := null;
    v_day := v_today;
    v_period := (v_urgent ->> 'period_id')::uuid;
    v_time := null;
  end if;$a$, '1'],
  array[$a$  for o in select * from public._site_day_offer(s.org_id, v_doctor, v_branch, v_day, v_len, c, v_now) loop$a$,
        $a$  if v_is_urgent then
    -- After the day lock: the cap and the period again, so two visitors cannot both take the last urgent place.
    v_urgent := public._site_urgent_today(s.org_id, v_doctor, v_branch);
    if v_urgent is null then
      return public._site_refuse(s, v_page, 'taken');
    end if;
    select (v_urgent ->> 'period_id')::uuid as period_id, (v_urgent ->> 's')::int as starts_min,
           (v_urgent ->> 'e')::int as ends_min, 'period'::text as pol, null::integer[] as times
      into v_chosen;
    v_found := true;
  end if;
  for o in select * from public._site_day_offer(s.org_id, v_doctor, v_branch, v_day, v_len, c, v_now) loop
    exit when v_is_urgent;$a$, '1'],
  array[$a$      v_mode := case
        when v_time is not null then 'fixed_time'$a$,
        $a$      v_mode := case
        when v_is_urgent then 'period'
        when v_time is not null then 'fixed_time'$a$, '1'],
  array[$a$v_item, 'new', 'website', v_day,$a$,
        $a$v_item, case when v_is_urgent then 'urgent' else 'new' end, 'website', v_day,$a$, '1'],
  array[$a$case when v_status = 'booked' then 'Website booking' else 'Website request' end,$a$,
        $a$case when v_is_urgent then 'Website urgent visit' when v_status = 'booked' then 'Website booking' else 'Website request' end,$a$, '1'],
  array[$a$case when v_status = 'booked' then 'حجز من الموقع' else 'طلب من الموقع' end,$a$,
        $a$case when v_is_urgent then 'كشف مستعجل من الموقع' when v_status = 'booked' then 'حجز من الموقع' else 'طلب من الموقع' end,$a$, '1'],
  array[$a$'booking', coalesce(v_status, 'none'), 'reason', v_reason,$a$,
        $a$'booking', coalesce(v_status, 'none'), 'reason', v_reason,
                                               'urgent', case when v_is_urgent then true end,$a$, '1'],
  array[$a$    'kind', case when v_status = 'booked' then 'booked' else 'requested' end,$a$,
        $a$    'kind', case when v_status = 'booked' then 'booked' else 'requested' end,
    'urgent', case when v_is_urgent then true end,
    'fee', case when v_is_urgent then v_urgent -> 'fee' end,$a$, '1'],
  array[$a$'est', case when v_status = 'booked' and v_est is not null$a$,
        $a$'est', case when not v_is_urgent and v_status = 'booked' and v_est is not null$a$, '1']]);
