-- Growth reports (specs/019, M4, US2–US4): the dashboard, the funnel, the flows page and the messages table on the
-- server (research R11, R12, R14, R15), and the `counts` rows of the prepared months (R6).
--
--   _growth_leads(org, from_ts, to_ts, branch)   the leads of a period (R11): live people (not deleted, not merged,
--                                                not a test number) whose first ad_touches row (with or without an
--                                                ad) falls in the period and who had no visit, queue ticket or
--                                                payment / deposit before it, bucketed `ad` (R2: an ad id and
--                                                source_type ad or null), `post` (a boosted post) or `direct` (no ad
--                                                id); plus `unknown`: a lead with no touch at all, created in the
--                                                period, whose source is a message channel. A branch keeps the people
--                                                whose first branch it is. Server only.
--   _growth_spend(org, from, to)                 018's ad spend of the clinic days in the clinic's currency (per ad
--                                                and month with the month's rate or the latest earlier one); null
--                                                when a rate is missing. Server only.
--   _growth_period_figures(org, from, to, branch, money)
--                                                one period's tile figures (leads, bookings, arrivals, revenue, recall
--                                                not booked, the period's reply times, and with money spend / ROAS).
--   _growth_brought_back_people(org, from, to, branch)
--                                                FR-026: existing patients (a visit or an arrived ticket before the
--                                                entry) who arrived in the period within the flow window after
--                                                entering an eligible bring-back / next-treatment run.
--   _growth_funnel(org, from, to, branch, source, campaign, now)
--                                                R12: the cohort (the leads of the period, optionally one source or
--                                                one campaign) through lead → talked → Ready → booked → arrived →
--                                                paid, skipped counts, overall shares, the median first touch →
--                                                booking, and the loss table as of `now`.
--   _growth_flows(org, from, to, money) / _growth_messages(org, from, to)
--                                                R14, R15: per flow and report group, and per message step and
--                                                template with the clinic's warning thresholds.
--   _growth_report(org, from, to, branch, sections, money, now, source, campaign)
--                                                the sections; server only (pgTAP passes a fixed `now`).
--   growth_report(org, from, to, branch, sections, source, campaign)
--                                                the app's (online), the weekly job's and the console's entry:
--                                                reports.growth or reports.money_ads, platform admins and the service
--                                                role; money keys (spend, ROAS, message cost, the brought-back amount,
--                                                the campaign filter) only for reports.money_ads; else `not_allowed`.
--   growth_prepare_months(org)                   replaces M3's: the `earned` rows as before plus the `counts` rows
--                                                (brought_back_people, leads, bookings, arrivals, funnel) of every
--                                                closed month since the start date.
--
-- Definitions (R11):
--   bookings  appointments created in the period (any status; cancellations counted apart), people not test numbers;
--             new = no visit and no arrived ticket before the booking. A branch: the appointment's branch.
--   arrivals  distinct people with a queue ticket arrived in the period; new = nothing (visit, arrived ticket)
--             before their first arrival of the period. A branch: the ticket's branch.
--   revenue   the Income report's rule (specs/015): every money row but credit use, on its cash day's date, or on the
--             date of paid_at when it has no cash day; a branch: the row's branch.
--   spend, ROAS  018: the account's spend of the period (whole clinic) and ads_report's account ROAS; "ads not
--             connected" when no ad account is connected.
--   pending   now: the Debts report's total (unpaid invoice balances, voided invoices left out) and the journeys at
--             stage `plan` valued at their item's list price (the branch's price when a branch is chosen), with the
--             count of plans without an item.
--   recall not booked  people with an eligible run (group bring_back / next_treatment, reached, not a test run or
--             number) entered by the period's end, not ended before it began, not ended with its goal inside it,
--             and no appointment created between the entry and the period's end (or now).
--   unanswered  now: conversations waiting and those waiting past their connection's reply limit; the period: of
--             the conversations whose first inbound message of the period fell in it, the share answered after the
--             limit (or not at all once past it) and the median first reply in minutes.
--   WhatsApp  the clinic's WhatsApp connection (quality, daily limit, read time), whole clinic.
-- Funnel (R12): talked = talked_at; Ready = ready_at; booked = an appointment created at or after the first touch;
-- arrived = a ticket arrived at or after it; paid = net payments, deposits and refunds after it above zero. Skipped
-- at a step = people who reached a later step without it. Overall share in permille, rounded down. Loss, for people
-- of the cohort with no booking after the reason's moment, one reason each in this order: the latest lost journey
-- (its code, or `other_written` for the old free text), `stop` (asked to stop, or not interested), `cant_reach`
-- (unreachable, or no WhatsApp), `went_quiet` (no booking since the touch and nothing from them — touches, inbound
-- messages — for more than `went_quiet_days` clinic days). `ai_concern` counts, apart, the people who did not book
-- and whose conversation carries an AI concern.
-- The PC's lib/features/growth/data/dashboard_sql.dart, funnel_sql.dart and domain/rules/ apply the same rules.
--
-- Additive only: functions (create or replace) and one index. No drop, delete or truncate. Safe to run again.
-- Needs M1–M3 (20270105100000 … 20270105100210).

create index if not exists ad_touches_contact_touched_idx on public.ad_touches (org_id, contact_id, touched_at);

create or replace function public._growth_leads(p_org uuid, p_from_ts timestamptz, p_to_ts timestamptz,
                                                p_branch uuid default null)
returns table (contact_id uuid, touched_at timestamptz, bucket text, ad_id text)
language sql
stable
security definer
set search_path = ''
as $$
  with
  k as materialized (
    select array(select regexp_replace(x, '[^0-9]', '', 'g')
                   from unnest(public._engine_test_numbers(p_org)) as x) as tests),
  live as materialized (
    select c.id, c.created_at, c.lifecycle, c.source
      from public.contacts c, k
     where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null
       and c.lifecycle is distinct from 'merged'
       and (p_branch is null or c.first_branch_id = p_branch)
       and (c.phone_e164 is null or not (regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (k.tests)))),
  ft as materialized (
    select distinct on (t.contact_id) t.contact_id, t.ad_id, t.source_type, t.touched_at
      from public.ad_touches t
     where t.org_id = p_org and t.touched_at < p_to_ts
     order by t.contact_id, t.touched_at, t.id)
  select l.id, ft.touched_at,
         case when ft.ad_id is null then 'direct'
              when ft.source_type = 'post' then 'post'
              else 'ad' end,
         ft.ad_id
    from live l
    join ft on ft.contact_id = l.id
   where ft.touched_at >= p_from_ts
     and not exists (select 1 from public.visits v where v.org_id = p_org and v.contact_id = l.id
                        and v.deleted_at is null and v.visited_at < ft.touched_at)
     and not exists (select 1 from public.queue_tickets q where q.org_id = p_org and q.contact_id = l.id
                        and q.deleted_at is null and q.created_at < ft.touched_at)
     and not exists (select 1 from public.payments x where x.org_id = p_org and x.contact_id = l.id
                        and x.kind in ('payment', 'deposit') and x.paid_at < ft.touched_at)
  union all
  select l.id, l.created_at, 'unknown', null
    from live l
   where l.lifecycle = 'lead' and l.source in ('whatsapp', 'messenger', 'instagram', 'facebook')
     and l.created_at >= p_from_ts and l.created_at < p_to_ts
     and not exists (select 1 from public.ad_touches t where t.org_id = p_org and t.contact_id = l.id)
$$;
comment on function public._growth_leads(uuid, timestamptz, timestamptz, uuid) is
  'specs/019 R11: the leads of a period with their first touch and bucket (ad, post, direct, unknown). Server only.';

create or replace function public._growth_spend(p_org uuid, p_from date, p_to date)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  with
  ccy as (select coalesce(o.currency, 'EGP') as c from public.organizations o where o.id = p_org),
  sm as (
    select d.ad_meta_id, date_trunc('month', d.day)::date as month, a.currency, sum(d.spend_minor)::bigint as spend
      from public.ad_spend_days d join public.ad_accounts a on a.id = d.account_id
     where d.org_id = p_org and d.day between p_from and p_to
     group by 1, 2, 3),
  smr as (
    select case when sm.currency = ccy.c then sm.spend
                when r.rate_ppm is not null then round(sm.spend::numeric * r.rate_ppm / 1000000)::bigint end as v
      from sm cross join ccy
      left join lateral (
        select x.rate_ppm from public.ad_fx_rates x
         where x.org_id = p_org and x.from_currency = sm.currency and x.to_currency = ccy.c and x.month <= sm.month
         order by x.month desc limit 1) r on sm.currency <> ccy.c)
  select case when bool_and(smr.v is not null) is not false then coalesce(sum(smr.v), 0) end::bigint from smr
$$;
comment on function public._growth_spend(uuid, date, date) is
  'specs/019 R9, R11: ad spend of the clinic days in the clinic''s currency (018''s conversion); null when a rate is missing. Server only.';

create or replace function public._growth_brought_back_people(p_org uuid, p_from date, p_to date,
                                                              p_branch uuid default null)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  with k as materialized (
    select z.tz, (p_from::timestamp at time zone z.tz) as from_ts, ((p_to + 1)::timestamp at time zone z.tz) as to_ts,
           make_interval(days => coalesce((public.growth_thresholds(p_org) ->> 'flow_window_days')::int, 120)) as win,
           array(select regexp_replace(x, '[^0-9]', '', 'g')
                   from unnest(public._engine_test_numbers(p_org)) as x) as tests
      from (select coalesce((select nullif(o.timezone, '') from public.organizations o where o.id = p_org),
                            'Africa/Cairo') as tz) z)
  select count(distinct q.contact_id)::int
    from k
    join public.queue_tickets q on q.org_id = p_org and q.deleted_at is null
     and q.arrived_at >= k.from_ts and q.arrived_at < k.to_ts
    join public.contacts c on c.id = q.contact_id
   where (p_branch is null or q.branch_id = p_branch)
     and (c.phone_e164 is null or not (regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (k.tests)))
     and exists (
       select 1 from public.flow_runs fr
        where fr.org_id = p_org and fr.contact_id = q.contact_id and not fr.is_test and fr.reached_at is not null
          and fr.report_group in ('bring_back', 'next_treatment')
          and q.arrived_at >= fr.entered_at and q.arrived_at < fr.entered_at + k.win
          and (exists (select 1 from public.visits v where v.org_id = p_org and v.contact_id = fr.contact_id
                          and v.deleted_at is null and v.visited_at < fr.entered_at)
               or exists (select 1 from public.queue_tickets x where x.org_id = p_org and x.contact_id = fr.contact_id
                             and x.deleted_at is null and x.arrived_at < fr.entered_at)))
$$;
comment on function public._growth_brought_back_people(uuid, date, date, uuid) is
  'specs/019 FR-026: existing patients who arrived in the period within the flow window after entering an eligible bring-back or next-treatment run. Server only.';

create or replace function public._growth_period_figures(p_org uuid, p_from date, p_to date, p_branch uuid,
                                                         p_money boolean, p_now timestamptz)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_tz text;
  v_from_ts timestamptz;
  v_to_ts timestamptz;
  v_tests text[];
  v_leads jsonb;
  v_book jsonb;
  v_arr jsonb;
  v_rev bigint;
  v_recall integer;
  v_reply jsonb;
  v_out jsonb;
  v_conn boolean;
begin
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  v_from_ts := p_from::timestamp at time zone v_tz;
  v_to_ts := (p_to + 1)::timestamp at time zone v_tz;
  v_tests := array(select regexp_replace(x, '[^0-9]', '', 'g') from unnest(public._engine_test_numbers(p_org)) as x);

  select jsonb_build_object('total', count(*), 'ad', count(*) filter (where l.bucket = 'ad'),
           'post', count(*) filter (where l.bucket = 'post'), 'direct', count(*) filter (where l.bucket = 'direct'),
           'unknown', count(*) filter (where l.bucket = 'unknown'))
    into v_leads
    from public._growth_leads(p_org, v_from_ts, v_to_ts, p_branch) l;

  with b as (
    select a.id, a.status,
           exists (select 1 from public.visits v where v.org_id = p_org and v.contact_id = a.contact_id
                      and v.deleted_at is null and v.visited_at < a.created_at)
           or exists (select 1 from public.queue_tickets q where q.org_id = p_org and q.contact_id = a.contact_id
                         and q.deleted_at is null and q.arrived_at < a.created_at) as existing
      from public.appointments a
      join public.contacts c on c.id = a.contact_id
     where a.org_id = p_org and a.deleted_at is null and a.created_at >= v_from_ts and a.created_at < v_to_ts
       and (p_branch is null or a.branch_id = p_branch)
       and (c.phone_e164 is null or not (regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (v_tests))))
  select jsonb_build_object('total', count(*), 'new', count(*) filter (where not b.existing),
           'existing', count(*) filter (where b.existing), 'cancelled', count(*) filter (where b.status = 'cancelled'))
    into v_book from b;

  with q1 as (
    select q.contact_id, min(q.arrived_at) as first_at
      from public.queue_tickets q
      join public.contacts c on c.id = q.contact_id
     where q.org_id = p_org and q.deleted_at is null and q.arrived_at >= v_from_ts and q.arrived_at < v_to_ts
       and (p_branch is null or q.branch_id = p_branch)
       and (c.phone_e164 is null or not (regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (v_tests)))
     group by q.contact_id),
  q2 as (
    select q1.contact_id,
           exists (select 1 from public.visits v where v.org_id = p_org and v.contact_id = q1.contact_id
                      and v.deleted_at is null and v.visited_at < q1.first_at)
           or exists (select 1 from public.queue_tickets x where x.org_id = p_org and x.contact_id = q1.contact_id
                         and x.deleted_at is null and x.arrived_at < q1.first_at) as existing
      from q1)
  select jsonb_build_object('total', count(*), 'new', count(*) filter (where not q2.existing),
           'existing', count(*) filter (where q2.existing))
    into v_arr from q2;

  -- The Income report's rule (specs/015 ReportsSql.payments).
  select coalesce(sum(p.amount_minor), 0)::bigint into v_rev
    from public.payments p
    left join public.cash_days d on d.id = p.cash_day_id
   where p.org_id = p_org and p.kind <> 'credit_use' and (p_branch is null or p.branch_id = p_branch)
     and case when d.id is not null then d.business_date between p_from and p_to
              else (p.paid_at at time zone 'UTC')::date between p_from and p_to end;

  select count(distinct fr.contact_id)::int into v_recall
    from public.flow_runs fr
    join public.contacts c on c.id = fr.contact_id
   where fr.org_id = p_org and not fr.is_test and fr.reached_at is not null
     and fr.report_group in ('bring_back', 'next_treatment') and fr.entered_at < v_to_ts
     and not (fr.ended_at is not null and fr.ended_at < v_from_ts)
     and not (fr.status = 'goal' and fr.ended_at is not null and fr.ended_at < v_to_ts)
     and fr.status <> 'merged'
     and c.deleted_at is null and c.merged_into_id is null
     and (p_branch is null or c.first_branch_id = p_branch)
     and (c.phone_e164 is null or not (regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (v_tests)))
     and not exists (select 1 from public.appointments a where a.org_id = p_org and a.contact_id = fr.contact_id
                        and a.deleted_at is null and a.created_at >= fr.entered_at
                        and a.created_at < least(v_to_ts, p_now));

  -- First replies of the period: per conversation, its first inbound message in the period and the first outbound
  -- after it; late when after the connection's reply limit, or unanswered once past it.
  with fi as (
    select cv.id, min(m.occurred_at) as asked_at, coalesce(max(cc.reply_limit_minutes), 30) as lim
      from public.conversations cv
      join public.messages m on m.conversation_id = cv.id and m.direction = 'in' and m.deleted_at is null
      left join public.channel_connections cc on cc.id = cv.connection_id
      left join public.contacts c on c.id = cv.contact_id
     where cv.org_id = p_org and m.occurred_at >= v_from_ts and m.occurred_at < v_to_ts
       and (p_branch is null or c.first_branch_id = p_branch)
     group by cv.id),
  fr as (
    select fi.*, (select min(o.occurred_at) from public.messages o
                   where o.conversation_id = fi.id and o.direction = 'out' and o.deleted_at is null
                     and o.occurred_at > fi.asked_at) as replied_at
      from fi),
  fm as (
    select fr.*, floor(extract(epoch from (fr.replied_at - fr.asked_at)) / 60)::int as mins,
           (coalesce(fr.replied_at, p_now) > fr.asked_at + make_interval(mins => fr.lim)) as late
      from fr)
  select jsonb_build_object(
           'conversations', count(*),
           'late', count(*) filter (where fm.late),
           'late_share_permille', case when count(*) > 0 then (count(*) filter (where fm.late) * 1000 / count(*))::int end,
           'median_first_reply_minutes', percentile_disc(0.5) within group (order by fm.mins)
                                           filter (where fm.mins is not null))
    into v_reply from fm;

  v_out := jsonb_build_object('leads', v_leads, 'bookings', v_book, 'arrivals', v_arr, 'revenue_minor', v_rev,
                              'recall_not_booked', v_recall, 'replies', v_reply);
  if p_money then
    v_conn := exists (select 1 from public.ad_accounts a where a.org_id = p_org and a.state = 'connected');
    if v_conn then
      v_out := v_out || jsonb_build_object(
        'spend_minor', public._growth_spend(p_org, p_from, p_to),
        'roas_x1000', (public.ads_report(p_org, p_from, p_to) #>> '{account,roas_x1000}')::bigint);
    else
      v_out := v_out || jsonb_build_object('spend_minor', null, 'roas_x1000', null, 'ads_not_connected', true);
    end if;
  end if;
  return v_out;
end;
$$;
comment on function public._growth_period_figures(uuid, date, date, uuid, boolean, timestamptz) is
  'specs/019 R11: the tile figures of one period (and with money spend and ROAS). Server only.';

-- A figure against the period before: this, before, the change and the percent ×10 (null without a base).
create or replace function public._growth_cmp(p_this bigint, p_before bigint)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select jsonb_build_object('this', p_this, 'before', p_before,
    'change', case when p_this is not null and p_before is not null then p_this - p_before end,
    'percent_x10', case when p_this is not null and coalesce(p_before, 0) <> 0
                        then round((p_this - p_before)::numeric * 1000 / abs(p_before))::bigint end)
$$;

create or replace function public._growth_funnel(p_org uuid, p_from date, p_to date, p_branch uuid,
                                                 p_source text, p_campaign text, p_now timestamptz)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_tz text;
  v_today date;
  v_quiet integer;
  v_out jsonb;
begin
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  v_today := (p_now at time zone v_tz)::date;
  v_quiet := coalesce((public.growth_thresholds(p_org) ->> 'went_quiet_days')::int, 30);

  with
  co as materialized (
    select l.contact_id, l.touched_at, l.bucket
      from public._growth_leads(p_org, p_from::timestamp at time zone v_tz, (p_to + 1)::timestamp at time zone v_tz,
                                p_branch) l
     where (p_source is null or p_source = 'all' or l.bucket = p_source)
       and (p_campaign is null or exists (
             select 1 from public.ad_objects a join public.ad_objects s
                      on s.org_id = p_org and s.level = 'adset' and s.meta_id = a.parent_meta_id
              where a.org_id = p_org and a.level = 'ad' and a.meta_id = l.ad_id and s.parent_meta_id = p_campaign))),
  st as materialized (
    select co.*, c.talked_at is not null as talked, c.ready_at is not null as ready, c.temperature, c.temperature_at,
           (select min(a.created_at) from public.appointments a where a.org_id = p_org and a.contact_id = co.contact_id
               and a.deleted_at is null and a.created_at >= co.touched_at) as booked_at,
           exists (select 1 from public.queue_tickets q where q.org_id = p_org and q.contact_id = co.contact_id
                      and q.deleted_at is null and q.arrived_at >= co.touched_at) as arrived,
           coalesce((select sum(p.amount_minor) from public.payments p where p.org_id = p_org
                        and p.contact_id = co.contact_id and p.kind in ('payment', 'deposit', 'refund')
                        and p.paid_at >= co.touched_at), 0) > 0 as paid
      from co join public.contacts c on c.id = co.contact_id),
  s as materialized (
    select st.*, st.booked_at is not null as booked,
           (st.booked_at is not null or st.arrived or st.paid) as after_ready,
           (st.ready or st.booked_at is not null or st.arrived or st.paid) as after_talked
      from st),
  -- One loss reason per person who did not book after its moment (R12).
  lj as (
    select distinct on (o.contact_id) o.contact_id, coalesce(o.lost_reason_code, 'other_written') as reason,
           o.stage_at as at
      from public.opportunities o join s on s.contact_id = o.contact_id
     where o.org_id = p_org and o.deleted_at is null and o.stage = 'lost'
     order by o.contact_id, o.stage_at desc, o.id),
  ls as (
    select s.contact_id,
           case
             when lj.contact_id is not null and not exists (
                    select 1 from public.appointments a where a.org_id = p_org and a.contact_id = s.contact_id
                       and a.deleted_at is null and a.created_at >= lj.at) then lj.reason
             when s.booked then null
             when s.temperature = 'not_interested' or exists (
                    select 1 from public.channel_identities ci where ci.org_id = p_org and ci.contact_id = s.contact_id
                       and ci.deleted_at is null and ci.permission_source in ('stop', 'not_interested')) then 'stop'
             when s.temperature = 'unreachable' or exists (
                    select 1 from public.channel_identities ci where ci.org_id = p_org and ci.contact_id = s.contact_id
                       and ci.deleted_at is null and ci.wa_state = 'none') then 'cant_reach'
             when (greatest(s.touched_at,
                            (select max(t.touched_at) from public.ad_touches t where t.org_id = p_org
                                and t.contact_id = s.contact_id),
                            (select max(ci.last_inbound_at) from public.channel_identities ci
                              where ci.org_id = p_org and ci.contact_id = s.contact_id))
                   at time zone v_tz)::date < v_today - v_quiet then 'went_quiet'
           end as reason
      from s left join lj on lj.contact_id = s.contact_id),
  ai as (
    select s.contact_id from s
     where not s.booked and exists (select 1 from public.conversations cv where cv.org_id = p_org
                                      and cv.contact_id = s.contact_id and cv.ai_concerns <> 0)),
  lt as (
    select ls.reason, count(*) as n, jsonb_agg(ls.contact_id order by ls.contact_id) as people
      from ls where ls.reason is not null group by ls.reason
    union all
    select 'ai_concern', count(*), jsonb_agg(ai.contact_id order by ai.contact_id) from ai having count(*) > 0),
  c as (
    select count(*) as lead, count(*) filter (where s.talked) as talked, count(*) filter (where s.ready) as ready,
           count(*) filter (where s.booked) as booked, count(*) filter (where s.arrived) as arrived,
           count(*) filter (where s.paid) as paid,
           count(*) filter (where s.after_talked and not s.talked) as sk_talked,
           count(*) filter (where s.after_ready and not s.ready) as sk_ready,
           count(*) filter (where (s.arrived or s.paid) and not s.booked) as sk_booked,
           count(*) filter (where s.paid and not s.arrived) as sk_arrived,
           percentile_disc(0.5) within group (
              order by floor(extract(epoch from (s.booked_at - s.touched_at)) / 60)::int)
             filter (where s.booked) as median
      from s)
  select jsonb_build_object(
    'source', coalesce(p_source, 'all'),
    'campaign', p_campaign,
    'counts', jsonb_build_object('lead', c.lead, 'talked', c.talked, 'ready', c.ready, 'booked', c.booked,
                                 'arrived', c.arrived, 'paid', c.paid),
    'skipped', jsonb_build_object('lead', 0, 'talked', c.sk_talked, 'ready', c.sk_ready, 'booked', c.sk_booked,
                                  'arrived', c.sk_arrived, 'paid', 0),
    'overall_permille', case when c.lead > 0 then jsonb_build_object(
                          'lead', 1000, 'talked', c.talked * 1000 / c.lead, 'ready', c.ready * 1000 / c.lead,
                          'booked', c.booked * 1000 / c.lead, 'arrived', c.arrived * 1000 / c.lead,
                          'paid', c.paid * 1000 / c.lead) end,
    'median_minutes_to_booking', c.median,
    'loss', coalesce((select jsonb_object_agg(lt.reason, lt.n) from lt), '{}'::jsonb),
    'loss_people', coalesce((select jsonb_object_agg(lt.reason, lt.people) from lt), '{}'::jsonb),
    'as_of', v_today)
    into v_out
    from c;
  return v_out;
end;
$$;
comment on function public._growth_funnel(uuid, date, date, uuid, text, text, timestamptz) is
  'specs/019 R12: the funnel of the period''s leads (one source or campaign on request) and the loss table as of now. Server only.';

create or replace function public._growth_flows(p_org uuid, p_from date, p_to date, p_money boolean)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with
  k as materialized (
    select z.tz, (p_from::timestamp at time zone z.tz) as from_ts, ((p_to + 1)::timestamp at time zone z.tz) as to_ts,
           make_interval(days => coalesce((public.growth_thresholds(p_org) ->> 'flow_window_days')::int, 120)) as win,
           array(select regexp_replace(x, '[^0-9]', '', 'g')
                   from unnest(public._engine_test_numbers(p_org)) as x) as tests
      from (select coalesce((select nullif(o.timezone, '') from public.organizations o where o.id = p_org),
                            'Africa/Cairo') as tz) z),
  ss as (
    select s.flow_id, sum(s.entered)::bigint as entered, sum(s.sent)::bigint as sent,
           sum(s.delivered)::bigint as delivered, sum(s.read)::bigint as read, sum(s.replied)::bigint as replied,
           sum(s.booked)::bigint as booked_stat, sum(s.stopped)::bigint as stopped,
           sum(s.paid_minor)::bigint as paid_after, sum(s.cost_usd_micro)::bigint as cost
      from public.flow_step_stats s where s.org_id = p_org and s.day between p_from and p_to group by s.flow_id),
  rr as (
    select fr.flow_id, count(*) as runs,
           count(*) filter (where exists (
             select 1 from public.appointments a where a.org_id = p_org and a.contact_id = fr.contact_id
                and a.deleted_at is null and a.created_at >= fr.entered_at and a.created_at < fr.entered_at + k.win))
             as booked_after,
           count(*) filter (where exists (
             select 1 from public.queue_tickets q where q.org_id = p_org and q.contact_id = fr.contact_id
                and q.deleted_at is null and q.arrived_at >= fr.entered_at and q.arrived_at < fr.entered_at + k.win))
             as arrived_after
      from k
      join public.flow_runs fr on fr.org_id = p_org and fr.entered_at >= k.from_ts and fr.entered_at < k.to_ts
      join public.contacts c on c.id = fr.contact_id
     where not fr.is_test
       and (c.phone_e164 is null or not (regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (k.tests)))
     group by fr.flow_id),
  f as (
    select fl.id, fl.key, fl.name_en, fl.name_ar, fl.report_group, fl.state,
           coalesce(rr.runs, 0) as runs, coalesce(ss.entered, 0) as entered, coalesce(ss.sent, 0) as sent,
           coalesce(ss.delivered, 0) as delivered, coalesce(ss.read, 0) as read, coalesce(ss.replied, 0) as replied,
           coalesce(ss.booked_stat, 0) as booked_stat, coalesce(ss.stopped, 0) as stopped,
           coalesce(rr.booked_after, 0) as booked_after, coalesce(rr.arrived_after, 0) as arrived_after,
           coalesce(ss.paid_after, 0) as paid_after, coalesce(ss.cost, 0) as cost
      from public.flows fl
      left join ss on ss.flow_id = fl.id
      left join rr on rr.flow_id = fl.id
     where fl.org_id = p_org and fl.deleted_at is null and (ss.flow_id is not null or rr.flow_id is not null))
  select jsonb_build_object(
    'per_flow', coalesce((select jsonb_agg(jsonb_build_object(
        'flow_id', f.id, 'key', f.key, 'name_en', f.name_en, 'name_ar', f.name_ar, 'group', f.report_group,
        'state', f.state, 'runs_entered', f.runs, 'entered', f.entered, 'sent', f.sent, 'delivered', f.delivered,
        'read', f.read, 'replied', f.replied, 'booked_stat', f.booked_stat, 'stopped', f.stopped,
        'booked_after', f.booked_after, 'arrived_after', f.arrived_after, 'paid_after_minor', f.paid_after)
        || case when p_money then jsonb_build_object('cost_usd_micro', f.cost) else '{}'::jsonb end
        order by f.report_group, f.name_en, f.id) from f), '[]'::jsonb),
    'per_group', coalesce((select jsonb_object_agg(g.report_group, g.v) from (
        select f.report_group, jsonb_build_object(
          'flows', count(*), 'runs_entered', sum(f.runs), 'sent', sum(f.sent), 'delivered', sum(f.delivered),
          'read', sum(f.read), 'replied', sum(f.replied), 'stopped', sum(f.stopped),
          'booked_after', sum(f.booked_after), 'arrived_after', sum(f.arrived_after),
          'paid_after_minor', sum(f.paid_after))
          || case when p_money then jsonb_build_object('cost_usd_micro', sum(f.cost)) else '{}'::jsonb end as v
          from f group by f.report_group) g), '{}'::jsonb))
$$;
comment on function public._growth_flows(uuid, date, date, boolean) is
  'specs/019 R14, FR-025: per flow and report group of the period (message cost only with money). Server only.';

create or replace function public._growth_messages(p_org uuid, p_from date, p_to date)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with
  th as (select public.growth_thresholds(p_org) as t),
  lim as (
    select coalesce((th.t ->> 'msg_min_sent')::int, 40) as min_sent, coalesce((th.t ->> 'msg_stop_pct')::int, 5) as stop_pct,
           coalesce((th.t ->> 'msg_read_pct')::int, 60) as read_pct, coalesce((th.t ->> 'msg_reply_pct')::int, 5) as reply_pct
      from th),
  st as (
    select s.flow_id, s.step_id, sum(s.sent)::bigint as sent, sum(s.delivered)::bigint as delivered,
           sum(s.read)::bigint as read, sum(s.replied)::bigint as replied, sum(s.booked)::bigint as booked,
           sum(s.stopped)::bigint as stopped
      from public.flow_step_stats s where s.org_id = p_org and s.day between p_from and p_to
     group by s.flow_id, s.step_id),
  w as (
    select st.*, fs.step_key, fs.template_id, fl.name_en, fl.name_ar, fl.key as flow_key,
           array_remove(array[
             case when st.sent >= lim.min_sent and st.stopped * 100 >= st.sent * lim.stop_pct then 'many_stop' end,
             case when st.sent >= lim.min_sent and st.read * 100 >= st.sent * lim.read_pct
                       and st.replied * 100 < st.sent * lim.reply_pct then 'read_not_answered' end], null) as warnings
      from st cross join lim
      left join public.flow_steps fs on fs.id = st.step_id
      left join public.flows fl on fl.id = st.flow_id)
  select jsonb_build_object(
    'thresholds', (select to_jsonb(lim) from lim),
    'per_step', coalesce((select jsonb_agg(jsonb_build_object(
        'flow_id', w.flow_id, 'flow_key', w.flow_key, 'name_en', w.name_en, 'name_ar', w.name_ar,
        'step_id', w.step_id, 'step_key', w.step_key, 'template_id', w.template_id, 'sent', w.sent,
        'delivered', w.delivered, 'read', w.read, 'replied', w.replied, 'booked', w.booked, 'stopped', w.stopped,
        'warnings', to_jsonb(w.warnings)) order by w.name_en, w.step_key, w.step_id) from w), '[]'::jsonb),
    'per_template', coalesce((select jsonb_agg(jsonb_build_object(
        'template_id', x.template_id, 'sent', x.sent, 'delivered', x.delivered, 'read', x.read, 'replied', x.replied,
        'booked', x.booked, 'stopped', x.stopped) order by x.template_id) from (
          select w.template_id, sum(w.sent) as sent, sum(w.delivered) as delivered, sum(w.read) as read,
                 sum(w.replied) as replied, sum(w.booked) as booked, sum(w.stopped) as stopped
            from w where w.template_id is not null group by w.template_id) x), '[]'::jsonb))
$$;
comment on function public._growth_messages(uuid, date, date) is
  'specs/019 R15, FR-027: per message step and template of the period with the warnings of the clinic''s thresholds. Server only.';

create or replace function public._growth_report(p_org uuid, p_from date, p_to date, p_branch uuid,
                                                 p_sections text[], p_money boolean, p_now timestamptz,
                                                 p_source text default null, p_campaign text default null)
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
  v_days integer;
  v_pfrom date;
  v_pto date;
  v_this jsonb;
  v_before jsonb;
  v_out jsonb;
  v_start date;
  v_e jsonb;
begin
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo'), coalesce(o.currency, 'EGP') into v_tz, v_ccy
    from public.organizations o where o.id = p_org;
  if v_tz is null or p_from is null or p_to is null or p_to < p_from then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if p_source is not null and p_source not in ('all', 'ad', 'post', 'direct', 'unknown') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  v_today := (p_now at time zone v_tz)::date;
  v_days := p_to - p_from + 1;
  v_pto := p_from - 1;
  v_pfrom := v_pto - v_days + 1;
  v_out := jsonb_build_object('period', jsonb_build_object('from', p_from, 'to', p_to),
                              'previous', jsonb_build_object('from', v_pfrom, 'to', v_pto),
                              'branch_id', p_branch, 'currency', v_ccy, 'money', p_money, 'as_of', p_now);

  if 'dashboard' = any (p_sections) then
    v_this := public._growth_period_figures(p_org, p_from, p_to, p_branch, p_money, p_now);
    v_before := public._growth_period_figures(p_org, v_pfrom, v_pto, p_branch, p_money, p_now);
    v_out := v_out || jsonb_build_object('dashboard', jsonb_build_object(
      'leads', public._growth_cmp((v_this #>> '{leads,total}')::bigint, (v_before #>> '{leads,total}')::bigint)
               || jsonb_build_object('from_ad', v_this #> '{leads,ad}', 'boosted_post', v_this #> '{leads,post}',
                                     'direct', v_this #> '{leads,direct}', 'unknown', v_this #> '{leads,unknown}'),
      'bookings', public._growth_cmp((v_this #>> '{bookings,total}')::bigint, (v_before #>> '{bookings,total}')::bigint)
               || jsonb_build_object('new', v_this #> '{bookings,new}', 'existing', v_this #> '{bookings,existing}',
                                     'cancelled', v_this #> '{bookings,cancelled}'),
      'arrivals', public._growth_cmp((v_this #>> '{arrivals,total}')::bigint, (v_before #>> '{arrivals,total}')::bigint)
               || jsonb_build_object('new', v_this #> '{arrivals,new}', 'existing', v_this #> '{arrivals,existing}'),
      'revenue_minor', public._growth_cmp((v_this ->> 'revenue_minor')::bigint, (v_before ->> 'revenue_minor')::bigint),
      'pending_money', (
        select jsonb_build_object(
          'debts_minor', (select coalesce(sum(x.owed), 0)::bigint from (
              select i.total_minor - coalesce((select sum(p.amount_minor) from public.payments p
                                                where p.org_id = p_org and p.invoice_id = i.id), 0) as owed
                from public.invoices i
               where i.org_id = p_org and (i.issued_at at time zone 'UTC')::date <= v_today
                 and (p_branch is null or i.branch_id = p_branch)
                 and not exists (select 1 from public.invoice_voids v where v.invoice_id = i.id)) x
             where x.owed > 0),
          'planned_minor', coalesce(sum(coalesce(
              (select ip.price_minor from public.item_prices ip where p_branch is not null and ip.org_id = p_org
                  and ip.item_id = o.subject_id and ip.branch_id = p_branch and ip.doctor_id is null
                  and ip.payer_id is null and ip.deleted_at is null order by ip.updated_at desc limit 1),
              ci.default_price_minor, 0)) filter (where o.subject_kind = 'item' and ci.id is not null), 0)::bigint,
          'planned_items', count(*) filter (where o.subject_kind = 'item' and ci.id is not null),
          'planned_without_item', count(*) filter (where o.subject_kind <> 'item' or ci.id is null))
          from public.opportunities o
          join public.contacts c on c.id = o.contact_id
          left join public.catalog_items ci on o.subject_kind = 'item' and ci.id = o.subject_id
         where o.org_id = p_org and o.deleted_at is null and o.stage = 'plan' and c.deleted_at is null
           and (p_branch is null or c.first_branch_id = p_branch)),
      'recall_not_booked', public._growth_cmp((v_this ->> 'recall_not_booked')::bigint,
                                              (v_before ->> 'recall_not_booked')::bigint),
      'unanswered', (
        select jsonb_build_object(
          'waiting_now', count(*),
          'late_now', count(*) filter (where cv.waiting_since < p_now
                                         - make_interval(mins => coalesce(cc.reply_limit_minutes, 30))),
          'late_share_permille', v_this #> '{replies,late_share_permille}',
          'median_first_reply_minutes', v_this #> '{replies,median_first_reply_minutes}',
          'late_share_before_permille', v_before #> '{replies,late_share_permille}',
          'conversations', v_this #> '{replies,conversations}')
          from public.conversations cv
          left join public.channel_connections cc on cc.id = cv.connection_id
          left join public.contacts c on c.id = cv.contact_id
         where cv.org_id = p_org and cv.deleted_at is null and cv.waiting_since is not null
           and (p_branch is null or c.first_branch_id = p_branch)),
      'whatsapp', (
        select jsonb_build_object('connection_id', cc.id, 'status', cc.status, 'quality', cc.quality,
                                  'messaging_limit', cc.messaging_limit, 'checked_at', cc.checked_at,
                                  'whole_clinic', p_branch is not null)
          from public.channel_connections cc
         where cc.org_id = p_org and cc.channel = 'whatsapp' and cc.deleted_at is null
         order by (cc.status = 'connected') desc, cc.created_at limit 1))
      || case when p_money then jsonb_build_object(
           'ads_connected', not coalesce((v_this ->> 'ads_not_connected')::boolean, false),
           'spend_minor', public._growth_cmp((v_this ->> 'spend_minor')::bigint, (v_before ->> 'spend_minor')::bigint)
                          || jsonb_build_object('whole_clinic', p_branch is not null),
           'roas_x1000', public._growth_cmp((v_this ->> 'roas_x1000')::bigint, (v_before ->> 'roas_x1000')::bigint)
                          || jsonb_build_object('whole_clinic', p_branch is not null))
         else '{}'::jsonb end);
  end if;

  if 'funnel' = any (p_sections) then
    v_out := v_out || jsonb_build_object('funnel',
      public._growth_funnel(p_org, p_from, p_to, p_branch, p_source, p_campaign, p_now));
  end if;

  if 'flows' = any (p_sections) then
    select g.start_date into v_start from public.growth_settings g where g.org_id = p_org;
    v_out := v_out || jsonb_build_object('flows', public._growth_flows(p_org, p_from, p_to, p_money)
      || jsonb_build_object('brought_back', jsonb_build_object(
           'people', public._growth_brought_back_people(p_org, p_from, p_to, p_branch),
           'people_since_start', case when v_start is not null and v_start <= p_to
                                      then public._growth_brought_back_people(p_org, v_start, p_to, p_branch) end)));
    if p_money then
      v_e := public._growth_earned(p_org, p_from, p_to, p_branch, false);
      v_out := jsonb_set(v_out, '{flows,brought_back,amount_minor}', coalesce(v_e #> '{parts,brought_back,amount_minor}', '0'));
      v_out := jsonb_set(v_out, '{flows,brought_back,still_counting}',
                         coalesce(v_e #> '{parts,brought_back,still_counting}', 'false'));
    end if;
  end if;

  if 'messages' = any (p_sections) then
    v_out := v_out || jsonb_build_object('messages', public._growth_messages(p_org, p_from, p_to));
  end if;
  return v_out;
end;
$$;
comment on function public._growth_report(uuid, date, date, uuid, text[], boolean, timestamptz, text, text) is
  'specs/019 R11-R15: the Growth report sections for a period as of a moment. Server only; growth_report is the checked entry.';

create or replace function public.growth_report(p_org uuid, p_from date, p_to date, p_branch uuid default null,
                                                p_sections text[] default array['dashboard'],
                                                p_source text default null, p_campaign text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_money boolean;
begin
  v_money := public.has_permission(p_org, 'reports.money_ads') or public.is_platform_admin()
             or coalesce((select auth.role()), '') = 'service_role';
  if not (v_money or public.has_permission(p_org, 'reports.growth')) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  -- The campaign filter is ad money's (FR-022: owner only).
  if p_campaign is not null and not v_money then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_org is null or p_from is null or p_to is null or p_to < p_from or p_to - p_from >= 400
     or p_sections is null or not (p_sections <@ array['dashboard', 'funnel', 'flows', 'messages']) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  return public._growth_report(p_org, p_from, p_to, p_branch, p_sections, v_money, now(), p_source, p_campaign);
end;
$$;
comment on function public.growth_report(uuid, date, date, uuid, text[], text, text) is
  'specs/019 FR-018 to FR-027: the dashboard, funnel, flows and messages sections (online, weekly job, console). reports.growth; money keys reports.money_ads.';

-- M3's preparation plus the `counts` rows: brought-back people, leads, bookings, arrivals and the funnel per closed
-- month (synced to reports.growth in the `growth` stream; no money in them).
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
  v_to date;
  v_e jsonb;
  v_f jsonb;
  v_r jsonb;
  v_part text;
  v_flow_days integer;
  v_n integer := 0;
begin
  select g.start_date into v_start from public.growth_settings g where g.org_id = p_org;
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  if v_start is null or v_tz is null then
    return 0;
  end if;
  v_flow_days := coalesce((public.growth_thresholds(p_org) ->> 'flow_window_days')::int, 120);
  v_this := date_trunc('month', (now() at time zone v_tz)::date)::date;
  v_month := date_trunc('month', v_start)::date;
  while v_month < v_this loop
    v_from := greatest(v_month, v_start);
    v_to := (v_month + interval '1 month')::date - 1;
    v_e := public._growth_earned(p_org, v_from, v_to, null, true);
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

    -- The counts (whole clinic). The funnel's loss table moves with time, so only its steps are kept.
    v_r := public._growth_period_figures(p_org, v_from, v_to, null, false, now());
    v_f := public._growth_funnel(p_org, v_from, v_to, null, null, null, now());
    v_n := v_n + public._growth_month_put(p_org, v_month, 'counts', 'brought_back_people', null,
      public._growth_brought_back_people(p_org, v_from, v_to, null), jsonb_build_object('from', v_from),
      (now() at time zone v_tz)::date < v_from + v_flow_days);
    v_n := v_n + public._growth_month_put(p_org, v_month, 'counts', 'leads', null, (v_r #>> '{leads,total}')::int,
      jsonb_build_object('from', v_from) || (v_r -> 'leads'), false);
    v_n := v_n + public._growth_month_put(p_org, v_month, 'counts', 'bookings', null,
      (v_r #>> '{bookings,total}')::int, jsonb_build_object('from', v_from) || (v_r -> 'bookings'), false);
    v_n := v_n + public._growth_month_put(p_org, v_month, 'counts', 'arrivals', null,
      (v_r #>> '{arrivals,total}')::int, jsonb_build_object('from', v_from) || (v_r -> 'arrivals'), false);
    v_n := v_n + public._growth_month_put(p_org, v_month, 'counts', 'funnel', null, (v_f #>> '{counts,lead}')::int,
      jsonb_build_object('from', v_from, 'counts', v_f -> 'counts', 'skipped', v_f -> 'skipped',
                         'median_minutes_to_booking', v_f -> 'median_minutes_to_booking'), false);
    v_month := (v_month + interval '1 month')::date;
  end loop;
  update public.growth_settings set months_prepared_at = now(), updated_at = now() where org_id = p_org;
  return v_n;
end;
$$;
comment on function public.growth_prepare_months(uuid) is
  'specs/019 R6: the closed months since the start date as growth_months earned rows (parts with each person''s net, spend, message cost) and counts rows (brought-back people, leads, bookings, arrivals, funnel steps), written only when changed. Server only (growth_daily).';

revoke all on function public._growth_leads(uuid, timestamptz, timestamptz, uuid) from public, anon, authenticated;
revoke all on function public._growth_spend(uuid, date, date) from public, anon, authenticated;
revoke all on function public._growth_brought_back_people(uuid, date, date, uuid) from public, anon, authenticated;
revoke all on function public._growth_period_figures(uuid, date, date, uuid, boolean, timestamptz)
  from public, anon, authenticated;
revoke all on function public._growth_cmp(bigint, bigint) from public, anon, authenticated;
revoke all on function public._growth_funnel(uuid, date, date, uuid, text, text, timestamptz)
  from public, anon, authenticated;
revoke all on function public._growth_flows(uuid, date, date, boolean) from public, anon, authenticated;
revoke all on function public._growth_messages(uuid, date, date) from public, anon, authenticated;
revoke all on function public._growth_report(uuid, date, date, uuid, text[], boolean, timestamptz, text, text)
  from public, anon, authenticated;
revoke all on function public.growth_prepare_months(uuid) from public, anon, authenticated;
revoke all on function public.growth_report(uuid, date, date, uuid, text[], text, text) from public, anon;
grant execute on function public._growth_report(uuid, date, date, uuid, text[], boolean, timestamptz, text, text)
  to service_role;
grant execute on function public.growth_prepare_months(uuid) to service_role;
grant execute on function public.growth_report(uuid, date, date, uuid, text[], text, text) to authenticated, service_role;
