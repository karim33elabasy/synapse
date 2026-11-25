-- Growth reports (specs/019, M3, US1): "How much Synapse earned you" on the server (research R1–R4, R8–R10).
--
--   growth_attributed_payments(org, from, to)  one row per payment / deposit / refund paid in the clinic days
--                                               [from, to], with the part it counts in (ads, flows_new,
--                                               brought_back, or null), its source and the reasons "also" true.
--                                               Server only.
--   _growth_earned(org, from, to, branch, people)  the figures of a period (parts, people, still counting, ad spend,
--                                               message cost, after spend; the people list on request). Server only.
--   growth_earned(org, from, to, branch, people) the same for the app (online, older ranges), the console and pgTAP:
--                                               reports.money_ads, platform admins and the service role; else
--                                               `not_allowed`.
--   growth_prepare_months(org)                  the clinic's closed months since its start date as growth_months
--                                               `earned` rows (the three parts with each person's net, ad spend,
--                                               message cost); a row is written only when a value changed;
--                                               growth_settings.months_prepared_at. Server only (growth_daily, M7).
--                                               The `counts` rows (leads, bookings, arrivals, funnel, brought-back
--                                               people) follow the dashboard's definitions and are added by M4.
--
-- Rules, in order, per money row (R1). Credit use and opening balances never count. A refund takes the attribution of
-- the payment it reverses, worked out as of that payment, and counts in its own period (R4); a refund that reverses
-- nothing counts nowhere.
--   1. ads: the payer's first touch (contacts.first_touch_id) has an ad id and source_type `ad` or null (a boosted
--      post is not an ad; connected account or not, R2), the payer was not known before it (no visit, queue ticket,
--      payment or deposit before the touch: "returning via ad" never counts under ads), and the payment is within
--      `ad_window_days` (90) of the touch;
--   2. flow: of the payer's eligible runs (group at entry new_leads / bring_back / next_treatment, reached, not a test
--      run, entered at or before the booking the payment pays for and within `flow_window_days` (120) before the
--      payment) the latest entry wins (ties: the smaller run id); brought_back when a visit or an arrived queue
--      ticket precedes that entry, else flows_new;
--   3. else nothing. Every eligible run not used is listed in `also`.
--   The booking a payment pays for (R3): the invoice's appointment, else the invoice's visit's appointment, else the
--   invoice's visit, else the payer's latest appointment created at or before the payment, else the payment itself.
--   A test number (messaging_settings.test_numbers, by digits) never counts anywhere (R10).
-- People (R8): distinct payers whose net counted money in the part and period is above zero; the total's people are
-- the distinct people of the three parts. Still counting: the ads part while the period began under 90 days ago, the
-- flow parts under 120 days.
-- Spend (R9): 018's ad spend of the period, whole clinic, converted per ad and month with the month's rate or the
-- latest earlier one; message cost: flow_step_stats.cost_usd_micro of the period's days, per month with the clinic's
-- USD rate of that month or the latest earlier one, minor = usd_micro × rate_ppm ÷ 10^10 rounded half away from zero.
-- The PC's lib/features/growth/domain/rules/attribution.dart and data/earned_sql.dart apply the same rules offline.
--
-- Additive only: functions and three indexes. Safe to run again. Needs M1–M2 (20270105100000, 20270105100100).

create index if not exists payments_org_paid_idx on public.payments (org_id, paid_at);
create index if not exists appointments_contact_created_idx on public.appointments (org_id, contact_id, created_at);
create index if not exists queue_tickets_contact_arrived_idx on public.queue_tickets (org_id, contact_id, arrived_at);

create or replace function public.growth_attributed_payments(p_org uuid, p_from date, p_to date)
returns table (payment_id uuid, contact_id uuid, paid_at timestamptz, kind text, amount_minor bigint,
               branch_id uuid, part text, source_kind text, source_id uuid, source_ref text, source_label text,
               source_label_ar text, also jsonb)
language sql
stable
security definer
set search_path = ''
as $$
  with
  k as (
    select z.tz,
           (p_from::timestamp at time zone z.tz) as from_ts,
           ((p_to + 1)::timestamp at time zone z.tz) as to_ts,
           make_interval(days => coalesce((z.th ->> 'ad_window_days')::int, 90)) as ad_win,
           make_interval(days => coalesce((z.th ->> 'flow_window_days')::int, 120)) as flow_win,
           array(select regexp_replace(x, '[^0-9]', '', 'g')
                   from unnest(public._engine_test_numbers(p_org)) as x) as tests
      from (select coalesce((select nullif(o.timezone, '') from public.organizations o where o.id = p_org),
                            'Africa/Cairo') as tz,
                   public.growth_thresholds(p_org) as th) z),
  -- The period's money rows; a refund's base is the payment it reverses, any other row is its own base.
  r as (
    select m.id, m.contact_id, m.paid_at, m.kind, m.amount_minor, m.branch_id,
           b.id as base_id, b.contact_id as base_contact, b.paid_at as base_at, b.invoice_id as base_invoice
      from k
      cross join public.payments m
      left join public.payments b
             on b.org_id = p_org and b.kind in ('payment', 'deposit')
            and b.id = case when m.kind = 'refund' then m.reverses_payment_id else m.id end
     where m.org_id = p_org and m.kind in ('payment', 'deposit', 'refund')
       and m.paid_at >= k.from_ts and m.paid_at < k.to_ts),
  -- Each base once: the booking it pays for (R3) and whether the payer is a test number (R10).
  an as (
    select x.base_id, x.base_contact, x.base_at,
           coalesce(
             (select ap.created_at from public.invoices i join public.appointments ap on ap.id = i.appointment_id
               where i.id = x.base_invoice),
             (select ap.created_at from public.invoices i join public.visits v on v.id = i.visit_id
                join public.appointments ap on ap.id = v.appointment_id
               where i.id = x.base_invoice),
             (select v.visited_at from public.invoices i join public.visits v on v.id = i.visit_id
               where i.id = x.base_invoice),
             (select max(ap.created_at) from public.appointments ap
               where ap.org_id = p_org and ap.contact_id = x.base_contact and ap.deleted_at is null
                 and ap.created_at <= x.base_at),
             x.base_at) as anchor,
           exists (select 1 from public.contacts c, k
                    where c.id = x.base_contact and c.phone_e164 is not null
                      and regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (k.tests)) as test_person
      from (select distinct r.base_id, r.base_contact, r.base_at, r.base_invoice from r where r.base_id is not null) x),
  -- Ads (R1.1, R2): the first touch is from an ad, the payer was new then, the payment within the ad window.
  ad as (
    select an.base_id, t.id as touch_id, t.ad_id,
           coalesce((select o.name from public.ad_objects o
                      where o.org_id = p_org and o.level = 'ad' and o.meta_id = t.ad_id
                      order by o.updated_at desc nulls last limit 1),
                    nullif(btrim(t.headline), ''), t.ad_id) as label
      from an
      cross join k
      join public.contacts c on c.id = an.base_contact
      join public.ad_touches t on t.id = c.first_touch_id
     where not an.test_person and t.ad_id is not null and coalesce(t.source_type, 'ad') = 'ad'
       and an.base_at >= t.touched_at and an.base_at < t.touched_at + k.ad_win
       and not exists (select 1 from public.visits v where v.org_id = p_org and v.contact_id = an.base_contact
                          and v.deleted_at is null and v.visited_at < t.touched_at)
       and not exists (select 1 from public.queue_tickets q where q.org_id = p_org and q.contact_id = an.base_contact
                          and q.deleted_at is null and q.created_at < t.touched_at)
       and not exists (select 1 from public.payments x where x.org_id = p_org and x.contact_id = an.base_contact
                          and x.kind in ('payment', 'deposit') and x.paid_at < t.touched_at)),
  -- Eligible runs (R1.2), the latest entry first.
  er as (
    select an.base_id, fr.id as run_id, fr.flow_id, f.name_en, f.name_ar, fr.report_group, fr.entered_at,
           (exists (select 1 from public.visits v where v.org_id = p_org and v.contact_id = an.base_contact
                       and v.deleted_at is null and v.visited_at < fr.entered_at)
            or exists (select 1 from public.queue_tickets q where q.org_id = p_org and q.contact_id = an.base_contact
                          and q.deleted_at is null and q.arrived_at < fr.entered_at)) as back,
           row_number() over (partition by an.base_id order by fr.entered_at desc, fr.id) as n
      from an
      cross join k
      join public.flow_runs fr on fr.org_id = p_org and fr.contact_id = an.base_contact
      join public.flows f on f.id = fr.flow_id
     where not an.test_person and not fr.is_test and fr.reached_at is not null
       and fr.report_group in ('new_leads', 'bring_back', 'next_treatment')
       and fr.entered_at <= an.anchor and an.base_at < fr.entered_at + k.flow_win),
  att as (
    select an.base_id,
           case when ad.base_id is not null then 'ads'
                when w.run_id is not null then case when w.back then 'brought_back' else 'flows_new' end end as part,
           case when ad.base_id is not null then 'ad' when w.run_id is not null then 'run' end as source_kind,
           coalesce(ad.touch_id, w.run_id) as source_id,
           coalesce(ad.ad_id, w.flow_id::text) as source_ref,
           coalesce(ad.label, w.name_en) as source_label,
           coalesce(ad.label, w.name_ar) as source_label_ar,
           coalesce((select jsonb_agg(jsonb_build_object('kind', 'run', 'run_id', e.run_id, 'flow_id', e.flow_id,
                                        'name_en', e.name_en, 'name_ar', e.name_ar, 'report_group', e.report_group)
                                      order by e.n)
                       from er e
                      where e.base_id = an.base_id and (ad.base_id is not null or e.n > 1)), '[]'::jsonb) as also
      from an
      left join ad on ad.base_id = an.base_id
      left join er w on w.base_id = an.base_id and w.n = 1)
  select r.id, r.contact_id, r.paid_at, r.kind, r.amount_minor, r.branch_id, att.part, att.source_kind,
         att.source_id, att.source_ref, att.source_label, att.source_label_ar,
         case when att.part is null then '[]'::jsonb else att.also end
    from r
    left join att on att.base_id = r.base_id
$$;
comment on function public.growth_attributed_payments(uuid, date, date) is
  'specs/019 R1-R4, R10: every payment, deposit and refund of the clinic days [from, to] with the part of "Synapse earned you" it counts in (ads, flows_new, brought_back or null), its source and "also". Server only.';

create or replace function public._growth_earned(p_org uuid, p_from date, p_to date, p_branch uuid default null,
                                                 p_people boolean default false)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_tz text;
  v_ccy text;
  v_today date;
  v_th jsonb;
  v_ad_days integer;
  v_flow_days integer;
  v_out jsonb;
begin
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo'), coalesce(o.currency, 'EGP') into v_tz, v_ccy
    from public.organizations o where o.id = p_org;
  if v_tz is null or p_from is null or p_to is null or p_to < p_from then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  v_today := (now() at time zone v_tz)::date;
  v_th := public.growth_thresholds(p_org);
  v_ad_days := coalesce((v_th ->> 'ad_window_days')::int, 90);
  v_flow_days := coalesce((v_th ->> 'flow_window_days')::int, 120);

  with
  ap as (
    select x.* from public.growth_attributed_payments(p_org, p_from, p_to) x
     where p_branch is null or x.branch_id = p_branch),
  pp as (
    select ap.part, ap.contact_id, sum(ap.amount_minor)::bigint as net
      from ap where ap.part is not null group by ap.part, ap.contact_id),
  pt as (
    select v.part, coalesce(sum(pp.net), 0)::bigint as amount, count(pp.contact_id) filter (where pp.net > 0) as people,
           case when v.part = 'ads' then v_today < p_from + v_ad_days else v_today < p_from + v_flow_days end as still
      from (values ('ads'), ('flows_new'), ('brought_back')) as v(part)
      left join pp on pp.part = v.part
     group by v.part),
  -- Ad spend per ad and month, converted as 018 (R9), whole clinic.
  sm as (
    select d.ad_meta_id, date_trunc('month', d.day)::date as month, a.currency, sum(d.spend_minor)::bigint as spend
      from public.ad_spend_days d join public.ad_accounts a on a.id = d.account_id
     where d.org_id = p_org and d.day between p_from and p_to
     group by 1, 2, 3),
  smr as (
    select sm.*, case when sm.currency = v_ccy then sm.spend
                      when r.rate_ppm is not null then round(sm.spend::numeric * r.rate_ppm / 1000000)::bigint end as ccy
      from sm
      left join lateral (
        select x.rate_ppm from public.ad_fx_rates x
         where x.org_id = p_org and x.from_currency = sm.currency and x.to_currency = v_ccy and x.month <= sm.month
         order by x.month desc limit 1) r on sm.currency <> v_ccy),
  -- Message cost per month of the period's days, with the clinic's USD rate of the month or the latest earlier one.
  mc as (
    select date_trunc('month', s.day)::date as month, coalesce(sum(s.cost_usd_micro), 0)::bigint as usd
      from public.flow_step_stats s
     where s.org_id = p_org and s.day between p_from and p_to
     group by 1),
  mcr as (
    select mc.month, mc.usd, r.rate_ppm, r.month as rate_month,
           case when mc.usd = 0 then 0::bigint
                when v_ccy = 'USD' then round(mc.usd::numeric / 10000)::bigint
                when r.rate_ppm is not null then round(mc.usd::numeric * r.rate_ppm / 10000000000)::bigint end as minor
      from mc
      left join lateral (
        select x.rate_ppm, x.month from public.ad_fx_rates x
         where x.org_id = p_org and x.from_currency = 'USD' and x.to_currency = v_ccy and x.month <= mc.month
         order by x.month desc limit 1) r on v_ccy <> 'USD'),
  tot as (
    select (select coalesce(sum(pt.amount), 0)::bigint from pt) as amount,
           (select count(distinct pp.contact_id) from pp where pp.net > 0) as people,
           (select case when bool_and(smr.ccy is not null) is not false then coalesce(sum(smr.ccy), 0) end::bigint
              from smr) as spend,
           (select coalesce(sum(mcr.usd), 0)::bigint from mcr) as usd,
           (select case when bool_and(mcr.minor is not null) is not false then coalesce(sum(mcr.minor), 0) end::bigint
              from mcr) as cost)
  select jsonb_build_object(
    'period', jsonb_build_object('from', p_from, 'to', p_to),
    'branch_id', p_branch,
    'currency', v_ccy,
    'parts', (select jsonb_object_agg(pt.part, jsonb_build_object('amount_minor', pt.amount, 'people', pt.people,
                'still_counting', pt.still)) from pt),
    'total', jsonb_build_object('amount_minor', tot.amount, 'people', tot.people),
    'still_counting', (select bool_or(pt.still) from pt),
    'spend_ads_minor', tot.spend,
    'spend_ads_missing_rate', tot.spend is null,
    'message_usd_micro', tot.usd,
    'message_cost_minor', tot.cost,
    'message_rates', (select coalesce(jsonb_agg(jsonb_build_object('month', mcr.month, 'rate_month', mcr.rate_month,
                        'rate_ppm', mcr.rate_ppm) order by mcr.month), '[]'::jsonb)
                        from mcr where mcr.usd > 0 and v_ccy <> 'USD'),
    'message_rate', case when tot.usd = 0 then 'none'
                         when tot.cost is null then 'missing'
                         when exists (select 1 from mcr where mcr.usd > 0 and mcr.rate_month < mcr.month) then 'last_month'
                         else 'month' end,
    'after_spend_minor', case when tot.spend is not null and tot.cost is not null
                              then tot.amount - tot.spend - tot.cost end,
    'start_date', (select g.start_date from public.growth_settings g where g.org_id = p_org))
  || case when not p_people then '{}'::jsonb else jsonb_build_object('people', (
       select coalesce(jsonb_agg(z.person order by z.total desc, z.code, z.id), '[]'::jsonb)
         from (select c.id, coalesce(c.code, '') as code,
                      (select sum(pp.net) from pp where pp.contact_id = c.id)::bigint as total,
                      jsonb_build_object(
                        'contact_id', c.id, 'code', c.code, 'name', c.full_name,
                        'total_minor', (select sum(pp.net) from pp where pp.contact_id = c.id)::bigint,
                        'parts', (select jsonb_object_agg(pp.part, pp.net) from pp where pp.contact_id = c.id),
                        'payments', (select jsonb_agg(jsonb_build_object(
                                       'payment_id', ap.payment_id, 'kind', ap.kind, 'paid_at', ap.paid_at,
                                       'amount_minor', ap.amount_minor, 'part', ap.part,
                                       'source_kind', ap.source_kind, 'source_ref', ap.source_ref,
                                       'source_label', ap.source_label, 'source_label_ar', ap.source_label_ar,
                                       'also', ap.also) order by ap.paid_at, ap.payment_id)
                                       from ap where ap.contact_id = c.id and ap.part is not null)) as person
                 from public.contacts c
                where c.id in (select pp.contact_id from pp)) z)) end
    into v_out
    from tot;
  return v_out;
end;
$$;
comment on function public._growth_earned(uuid, date, date, uuid, boolean) is
  'specs/019 R1-R9: "Synapse earned you" for clinic days [from, to] (parts, people, still counting, ad spend, message cost, after spend; people on request). Server only; growth_earned is the checked entry.';

create or replace function public.growth_earned(p_org uuid, p_from date, p_to date, p_branch uuid default null,
                                                p_people boolean default false)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (public.has_permission(p_org, 'reports.money_ads') or public.is_platform_admin()
          or coalesce((select auth.role()), '') = 'service_role') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  -- "Since the start" may span years; anything longer than ten is a mistake.
  if p_org is null or p_from is null or p_to is null or p_to < p_from or p_to - p_from > 3660 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  return public._growth_earned(p_org, p_from, p_to, p_branch, coalesce(p_people, false));
end;
$$;
comment on function public.growth_earned(uuid, date, date, uuid, boolean) is
  'specs/019 FR-008 to FR-017: "Synapse earned you" for a period (online, console, pgTAP). reports.money_ads, platform admins, service role.';

-- One prepared month row, written only when one of its values changed. Returns 1 when written.
create or replace function public._growth_month_put(p_org uuid, p_month date, p_kind text, p_part text,
                                                    p_amount bigint, p_people integer, p_details jsonb,
                                                    p_still boolean)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_n integer;
begin
  insert into public.growth_months as g (id, org_id, month, kind, part, amount_minor, people, details, still_counting,
                                         prepared_at)
  values (public._uuid_v5(p_org::text || p_month::text || p_kind || p_part), p_org, p_month, p_kind, p_part, p_amount,
          p_people, coalesce(p_details, '{}'::jsonb), coalesce(p_still, false), now())
  on conflict (org_id, month, kind, part) do update
     set amount_minor = excluded.amount_minor, people = excluded.people, details = excluded.details,
         still_counting = excluded.still_counting, prepared_at = excluded.prepared_at, updated_at = now()
   where (g.amount_minor, g.people, g.details, g.still_counting)
         is distinct from (excluded.amount_minor, excluded.people, excluded.details, excluded.still_counting);
  get diagnostics v_n = row_count;
  return v_n;
end;
$$;

create or replace function public.growth_prepare_months(p_org uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_start date;
  v_tz text;
  v_month date;
  v_this date;
  v_from date;
  v_e jsonb;
  v_part text;
  v_n integer := 0;
begin
  select g.start_date into v_start from public.growth_settings g where g.org_id = p_org;
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  if v_start is null or v_tz is null then
    return 0;
  end if;
  v_this := date_trunc('month', (now() at time zone v_tz)::date)::date;
  v_month := date_trunc('month', v_start)::date;
  while v_month < v_this loop
    v_from := greatest(v_month, v_start);
    v_e := public._growth_earned(p_org, v_from, (v_month + interval '1 month')::date - 1, null, true);
    foreach v_part in array array['ads', 'flows_new', 'brought_back'] loop
      v_n := v_n + public._growth_month_put(p_org, v_month, 'earned', v_part,
        (v_e #>> array['parts', v_part, 'amount_minor'])::bigint,
        (v_e #>> array['parts', v_part, 'people'])::integer,
        jsonb_build_object('from', v_from, 'by_person', coalesce((
          select jsonb_object_agg(pe ->> 'contact_id', (pe -> 'parts' ->> v_part)::bigint)
            from jsonb_array_elements(v_e -> 'people') pe where pe -> 'parts' ? v_part), '{}'::jsonb)),
        (v_e #>> array['parts', v_part, 'still_counting'])::boolean);
    end loop;
    v_n := v_n + public._growth_month_put(p_org, v_month, 'earned', 'spend_ads', (v_e ->> 'spend_ads_minor')::bigint,
      null, jsonb_build_object('from', v_from, 'missing_rate', (v_e ->> 'spend_ads_missing_rate')::boolean), false);
    v_n := v_n + public._growth_month_put(p_org, v_month, 'earned', 'spend_messages',
      (v_e ->> 'message_cost_minor')::bigint, null,
      jsonb_build_object('from', v_from, 'usd_micro', (v_e ->> 'message_usd_micro')::bigint,
                         'rate', v_e ->> 'message_rate', 'rates', v_e -> 'message_rates'), false);
    v_month := (v_month + interval '1 month')::date;
  end loop;
  update public.growth_settings set months_prepared_at = now(), updated_at = now() where org_id = p_org;
  return v_n;
end;
$$;
comment on function public.growth_prepare_months(uuid) is
  'specs/019 R6: the closed months since the start date as growth_months earned rows (parts with each person''s net, spend, message cost), written only when changed. Server only (growth_daily).';

revoke all on function public.growth_attributed_payments(uuid, date, date) from public, anon, authenticated;
revoke all on function public._growth_earned(uuid, date, date, uuid, boolean) from public, anon, authenticated;
revoke all on function public._growth_month_put(uuid, date, text, text, bigint, integer, jsonb, boolean)
  from public, anon, authenticated;
revoke all on function public.growth_prepare_months(uuid) from public, anon, authenticated;
revoke all on function public.growth_earned(uuid, date, date, uuid, boolean) from public, anon;
grant execute on function public.growth_attributed_payments(uuid, date, date) to service_role;
grant execute on function public._growth_earned(uuid, date, date, uuid, boolean) to service_role;
grant execute on function public.growth_prepare_months(uuid) to service_role;
grant execute on function public.growth_earned(uuid, date, date, uuid, boolean) to authenticated, service_role;
