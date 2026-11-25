-- Growth reports (specs/019, M8, US6): the ten suggestions (FR-034 to FR-039, research R20).
--
--   _growth_avg_paid(org, now)          the clinic's average net payment per arriving patient over the 90 days before
--                                       `now` (payments, deposits and refunds of the people with a ticket arrived in
--                                       those days, paid in those days, ÷ those people; rounded half away from
--                                       zero); null without an arrival. The "estimate" of FR-035.
--   _growth_suggestions(org, now, money, include_marked)
--                                       the rules of FR-036 that hold at `now`, with the clinic's thresholds
--                                       (growth_thresholds), each as {rule, rank, count, money_minor, estimate,
--                                       subject, label, button, numbers, people}; ordered by money at stake (highest
--                                       first, none last) then the rule order. A rule whose latest mark (Done / Not
--                                       now) is still within its `until` is left out unless include_marked (then
--                                       `marked` is true). `weak_ad` only with money. Server only.
--   growth_suggestions(org, as_of date, include_marked default false)
--                                       the checked entry (weekly job, console, pgTAP, the app online):
--                                       reports.growth or reports.money_ads, platform admins and the service role;
--                                       `weak_ad` and money only for reports.money_ads. as_of today (or later) means
--                                       now; an earlier day means the end of that clinic day.
--
-- The rules (defaults in brackets; "people" are live contacts, not merged, not a test number):
--   1 answer_faster       of the conversations whose first inbound message of the last 7 days fell in them, the
--                         median wait for the first reply (until now when unanswered) is over their reply limit
--                         (connection's reply_limit_minutes, else 30): count = the late ones. Button open_list
--                         (the Inbox's waiting list). Money: count × average, estimate.
--   2 turn_on_race        at least [sugg_race_min_leads 5] leads from an ad in the last [sugg_race_days 14] days
--                         (019's leads, R11) and no active new-leads flow entered by a `lead_created` rule: count =
--                         those leads. Button turn_on_flow on the paused such flow when one exists (subject the
--                         flow), else ask_team (the Synapse team applies the preset). Money: estimate.
--   3 turn_on_reminders   no active reminders-and-care flow entered by an `appointment_booked` rule, and a no-show
--                         rate of [sugg_reminder_noshow_pct 10] % or more over the [sugg_reminder_days 30] clinic
--                         days before today (no-shows ÷ appointments due, cancellations left out): count = the
--                         no-shows. Button as 2. Money: estimate.
--   4 call_ready          people Ready (contacts.ready_at) at least [sugg_ready_hours 48] hours ago, still hot, with
--                         no appointment made since, and no outbound message nor call done by the clinic in those
--                         hours, nor an open call task of this suggestion. Button make_call_tasks. Money: estimate.
--   5 recall_not_booked   at least [sugg_recall_min 5] people of "recall not booked" (FR-018) for more than
--                         [sugg_recall_days 14] days: a real reached bring-back / next-treatment run entered within
--                         the flow window (flow_window_days), reached before that, not ended with its goal or merged,
--                         and no appointment made since its entry; no open call task of this suggestion. Button
--                         make_call_tasks. Money: estimate.
--   6 plan_not_done       journeys at stage `plan` for more than [sugg_plan_days 30] days with no appointment made
--                         since; no open call task of this suggestion: count = people. Money: the planned items'
--                         list prices (not an estimate; none when no journey names a priced item). Button
--                         make_call_tasks.
--   7 service_no_next_step  a service or diagnosis recorded at least [sugg_service_min 10] times in the last
--                         [sugg_service_days 30] days with no active rule on it (017's Next steps): the one with the
--                         most patients with no next step (017's report: no booking after their latest visit with
--                         it, no live run); count = those patients (≥ 1). Button open_next_steps. Money: estimate.
--   8 weak_ad             (money only) over the last [sugg_weak_ad_days 14] clinic days, with ad accounts in the
--                         clinic's currency: an ad that spent at least the account's average cost per booking from
--                         ads (spend ÷ bookings made by people whose first touch is an ad) and whose own cost per
--                         booking is more than [sugg_weak_ad_multiple 2] × it (or that has no booking); the one with
--                         the most spend over its bookings' worth. Money: that excess spend. Button open_ad, with the
--                         period's best ad named. Silent when the window has no booking from ads.
--   9 change_message      message steps carrying a warning of FR-027 over the last 30 clinic days (_growth_messages):
--                         count = steps; subject = the step with most stops. Button open_message. No money.
--  10 old_balances        unpaid invoice balances (the Debts report's rule) of invoices issued more than
--                         [sugg_debt_days 30] days ago: count = people; money = the balances. Button open_debts.
-- No button sends, pays, edits an ad or applies a preset (FR-038).
-- The PC's lib/features/growth/domain/rules/suggestion_rules.dart and data/rules_sql.dart apply the same rules.
--
-- Additive only: functions (create or replace); nothing is removed. Safe to run again. Needs M1–M7.

create or replace function public._growth_avg_paid(p_org uuid, p_now timestamptz)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  with ar as (
    select distinct q.contact_id from public.queue_tickets q
     where q.org_id = p_org and q.deleted_at is null and q.contact_id is not null
       and q.arrived_at >= p_now - interval '90 days' and q.arrived_at < p_now)
  select case when (select count(*) from ar) = 0 then null
              else round(coalesce((select sum(p.amount_minor) from public.payments p
                                    where p.org_id = p_org and p.kind in ('payment', 'deposit', 'refund')
                                      and p.contact_id in (select ar.contact_id from ar)
                                      and p.paid_at >= p_now - interval '90 days' and p.paid_at < p_now), 0)::numeric
                         / (select count(*) from ar))::bigint end
$$;
comment on function public._growth_avg_paid(uuid, timestamptz) is
  'specs/019 FR-035: the clinic''s average net payment per arriving patient over the 90 days before now (the estimate of money at stake). Server only.';

create or replace function public._growth_suggestions(p_org uuid, p_now timestamptz, p_money boolean,
                                                      p_include_marked boolean default false)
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
  v_t jsonb;
  v_tests text[];
  v_avg bigint;
  v_out jsonb := '[]'::jsonb;
  v_n bigint;
  v_m bigint;
  v_x bigint;
  v_people jsonb;
  v_flow record;
  v_r record;
  v_days int;
  v_lim int;
  v_s numeric;
begin
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo'), coalesce(o.currency, 'EGP') into v_tz, v_ccy
    from public.organizations o where o.id = p_org;
  if v_tz is null or p_now is null then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  v_today := (p_now at time zone v_tz)::date;
  v_t := public.growth_thresholds(p_org);
  v_tests := array(select regexp_replace(x, '[^0-9]', '', 'g') from unnest(public._engine_test_numbers(p_org)) as x);
  v_avg := public._growth_avg_paid(p_org, p_now);

  -- 1. Answer faster.
  with fi as (
    select cv.id, min(m.occurred_at) as asked_at, coalesce(max(cc.reply_limit_minutes), 30) as lim
      from public.conversations cv
      join public.messages m on m.conversation_id = cv.id and m.direction = 'in' and m.deleted_at is null
      left join public.channel_connections cc on cc.id = cv.connection_id
     where cv.org_id = p_org and cv.deleted_at is null
       and m.occurred_at >= p_now - interval '7 days' and m.occurred_at < p_now
     group by cv.id),
  w as (
    select fi.lim,
           floor(extract(epoch from (coalesce((select min(o.occurred_at) from public.messages o
                                                where o.conversation_id = fi.id and o.direction = 'out'
                                                  and o.deleted_at is null and o.occurred_at > fi.asked_at
                                                  and o.occurred_at < p_now), p_now) - fi.asked_at)) / 60)::int as mins
      from fi)
  select count(*) filter (where w.mins > w.lim), percentile_disc(0.5) within group (order by w.mins - w.lim),
         percentile_disc(0.5) within group (order by w.mins), max(w.lim)
    into v_n, v_x, v_m, v_lim
    from w;
  if v_x is not null and v_x > 0 then
    v_out := v_out || jsonb_build_object('rule', 'answer_faster', 'rank', 1, 'count', v_n,
      'money_minor', v_n * v_avg, 'estimate', true, 'subject', '', 'label', null, 'button', 'open_list',
      'numbers', jsonb_build_object('median_minutes', v_m, 'limit_minutes', v_lim, 'days', 7));
  end if;

  -- 2. Turn on the 72-hour race; 3. turn on appointment reminders.
  v_days := coalesce((v_t ->> 'sugg_race_days')::int, 14);
  select count(*) into v_n
    from public._growth_leads(p_org, p_now - make_interval(days => v_days), p_now, null) l where l.bucket = 'ad';
  if v_n >= coalesce((v_t ->> 'sugg_race_min_leads')::int, 5)
     and not exists (select 1 from public.flows f
                      where f.org_id = p_org and f.deleted_at is null and f.state = 'active'
                        and f.report_group = 'new_leads'
                        and exists (select 1 from public.rules r where r.org_id = p_org and r.deleted_at is null
                                       and r.event_key = 'lead_created'
                                       and r.actions @> jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', f.id)))) then
    select f.id, coalesce(f.name_en, f.key) as name into v_flow
      from public.flows f
     where f.org_id = p_org and f.deleted_at is null and f.state = 'paused' and f.report_group = 'new_leads'
       and exists (select 1 from public.rules r where r.org_id = p_org and r.deleted_at is null
                      and r.event_key = 'lead_created'
                      and r.actions @> jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', f.id)))
     order by f.updated_at desc, f.id limit 1;
    v_out := v_out || jsonb_build_object('rule', 'turn_on_race', 'rank', 2, 'count', v_n,
      'money_minor', v_n * v_avg, 'estimate', true, 'subject', coalesce(v_flow.id::text, ''), 'label', v_flow.name,
      'button', case when v_flow.id is null then 'ask_team' else 'turn_on_flow' end,
      'numbers', jsonb_build_object('leads', v_n, 'days', v_days));
  end if;

  v_days := coalesce((v_t ->> 'sugg_reminder_days')::int, 30);
  if not exists (select 1 from public.flows f
                  where f.org_id = p_org and f.deleted_at is null and f.state = 'active' and f.report_group = 'care'
                    and exists (select 1 from public.rules r where r.org_id = p_org and r.deleted_at is null
                                   and r.event_key = 'appointment_booked'
                                   and r.actions @> jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', f.id)))) then
    select count(*), count(*) filter (where ap.status = 'no_show') into v_m, v_n
      from public.appointments ap
     where ap.org_id = p_org and ap.deleted_at is null and ap.status <> 'cancelled'
       and ap.date between v_today - v_days and v_today - 1;
    if v_m > 0 and v_n > 0 and v_n * 100 >= v_m * coalesce((v_t ->> 'sugg_reminder_noshow_pct')::int, 10) then
      select f.id, coalesce(f.name_en, f.key) as name into v_flow
        from public.flows f
       where f.org_id = p_org and f.deleted_at is null and f.state = 'paused' and f.report_group = 'care'
         and exists (select 1 from public.rules r where r.org_id = p_org and r.deleted_at is null
                        and r.event_key = 'appointment_booked'
                        and r.actions @> jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', f.id)))
       order by f.updated_at desc, f.id limit 1;
      v_out := v_out || jsonb_build_object('rule', 'turn_on_reminders', 'rank', 3, 'count', v_n,
        'money_minor', v_n * v_avg, 'estimate', true, 'subject', coalesce(v_flow.id::text, ''), 'label', v_flow.name,
        'button', case when v_flow.id is null then 'ask_team' else 'turn_on_flow' end,
        'numbers', jsonb_build_object('no_shows', v_n, 'due', v_m, 'rate_pct', round(100.0 * v_n / v_m), 'days', v_days));
    end if;
  end if;

  -- 4. Call the Ready leads.
  v_days := coalesce((v_t ->> 'sugg_ready_hours')::int, 48);
  select count(*), coalesce(jsonb_agg(c.id order by c.ready_at, c.id), '[]'::jsonb) into v_n, v_people
    from public.contacts c
   where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null and c.temperature = 'hot'
     and c.ready_at is not null and c.ready_at <= p_now - make_interval(hours => v_days)
     and (c.phone_e164 is null or not (regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (v_tests)))
     and not exists (select 1 from public.appointments a where a.org_id = p_org and a.contact_id = c.id
                        and a.deleted_at is null and a.created_at >= c.ready_at and a.created_at < p_now)
     and not exists (select 1 from public.conversations cv join public.messages m on m.conversation_id = cv.id
                      where cv.org_id = p_org and cv.contact_id = c.id and m.direction = 'out' and m.deleted_at is null
                        and m.occurred_at >= p_now - make_interval(hours => v_days) and m.occurred_at < p_now)
     and not exists (select 1 from public.flow_tasks k where k.org_id = p_org and k.contact_id = c.id
                        and k.deleted_at is null
                        and ((k.status = 'done' and k.done_at >= p_now - make_interval(hours => v_days)
                              and k.done_at < p_now)
                             or (k.status = 'open' and k.suggestion_key = 'call_ready')));
  if v_n > 0 then
    v_out := v_out || jsonb_build_object('rule', 'call_ready', 'rank', 4, 'count', v_n, 'money_minor', v_n * v_avg,
      'estimate', true, 'subject', '', 'label', null, 'button', 'make_call_tasks',
      'numbers', jsonb_build_object('hours', v_days), 'people', v_people);
  end if;

  -- 5. Recall not booked.
  v_days := coalesce((v_t ->> 'sugg_recall_days')::int, 14);
  select count(*), coalesce(jsonb_agg(x.contact_id order by x.reached, x.contact_id), '[]'::jsonb) into v_n, v_people
    from (select fr.contact_id, min(fr.reached_at) as reached
            from public.flow_runs fr
            join public.contacts c on c.id = fr.contact_id
           where fr.org_id = p_org and not fr.is_test and fr.reached_at is not null
             and fr.report_group in ('bring_back', 'next_treatment') and fr.status not in ('goal', 'merged')
             and fr.reached_at <= p_now - make_interval(days => v_days)
             and fr.entered_at >= p_now - make_interval(days => coalesce((v_t ->> 'flow_window_days')::int, 120))
             and c.deleted_at is null and c.merged_into_id is null
             and (c.phone_e164 is null or not (regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (v_tests)))
             and not exists (select 1 from public.appointments a where a.org_id = p_org and a.contact_id = fr.contact_id
                                and a.deleted_at is null and a.created_at >= fr.entered_at and a.created_at < p_now)
             and not exists (select 1 from public.flow_tasks k where k.org_id = p_org and k.contact_id = fr.contact_id
                                and k.deleted_at is null and k.status = 'open'
                                and k.suggestion_key = 'recall_not_booked')
           group by fr.contact_id) x;
  if v_n >= coalesce((v_t ->> 'sugg_recall_min')::int, 5) then
    v_out := v_out || jsonb_build_object('rule', 'recall_not_booked', 'rank', 5, 'count', v_n,
      'money_minor', v_n * v_avg, 'estimate', true, 'subject', '', 'label', null, 'button', 'make_call_tasks',
      'numbers', jsonb_build_object('days', v_days), 'people', v_people);
  end if;

  -- 6. Treatment not done.
  v_days := coalesce((v_t ->> 'sugg_plan_days')::int, 30);
  select count(distinct o.contact_id),
         coalesce(jsonb_agg(distinct o.contact_id), '[]'::jsonb),
         sum(case when o.subject_kind = 'item' then ci.default_price_minor end)
    into v_n, v_people, v_m
    from public.opportunities o
    join public.contacts c on c.id = o.contact_id
    left join public.catalog_items ci on o.subject_kind = 'item' and ci.id = o.subject_id
   where o.org_id = p_org and o.deleted_at is null and o.stage = 'plan'
     and o.stage_at <= p_now - make_interval(days => v_days)
     and c.deleted_at is null and c.merged_into_id is null
     and (c.phone_e164 is null or not (regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (v_tests)))
     and not exists (select 1 from public.appointments a where a.org_id = p_org and a.contact_id = o.contact_id
                        and a.deleted_at is null and a.created_at >= o.stage_at and a.created_at < p_now)
     and not exists (select 1 from public.flow_tasks k where k.org_id = p_org and k.contact_id = o.contact_id
                        and k.deleted_at is null and k.status = 'open' and k.suggestion_key = 'plan_not_done');
  if v_n > 0 then
    v_out := v_out || jsonb_build_object('rule', 'plan_not_done', 'rank', 6, 'count', v_n,
      'money_minor', nullif(v_m, 0), 'estimate', false, 'subject', '', 'label', null, 'button', 'make_call_tasks',
      'numbers', jsonb_build_object('days', v_days), 'people', v_people);
  end if;

  -- 7. Services with no next step.
  v_days := coalesce((v_t ->> 'sugg_service_days')::int, 30);
  select x.item_id, x.no_next, x.recorded, x.name into v_r
    from (
      with rec as (
        select vi.item_id, vi.kind, v.contact_id, count(*) as n, max(v.visited_at) as last_at
          from public.visit_items vi join public.visits v on v.id = vi.visit_id
         where vi.org_id = p_org and vi.deleted_at is null and v.deleted_at is null
           and vi.kind in ('service', 'diagnosis')
           and v.visited_at >= p_now - make_interval(days => v_days) and v.visited_at < p_now
         group by vi.item_id, vi.kind, v.contact_id)
      select rec.item_id, sum(rec.n) as recorded,
             count(*) filter (where not exists (
                 select 1 from public.appointments a where a.org_id = p_org and a.contact_id = rec.contact_id
                    and a.deleted_at is null and a.status not in ('cancelled', 'no_show')
                    and (a.date > (rec.last_at at time zone 'UTC')::date or a.created_at > rec.last_at))
               and not exists (
                 select 1 from public.flow_runs fr where fr.org_id = p_org and fr.contact_id = rec.contact_id
                    and fr.status in ('active', 'waiting') and not fr.is_test)) as no_next,
             (select ci.name from public.catalog_items ci where ci.id = rec.item_id) as name
        from rec
       where not exists (select 1 from public.rules ru where ru.org_id = p_org and ru.deleted_at is null
                            and ru.state = 'active' and ru.event_item_id = rec.item_id
                            and ru.event_key = case rec.kind when 'diagnosis' then 'diagnosis_recorded'
                                                             else 'service_recorded' end)
       group by rec.item_id) x
   where x.recorded >= coalesce((v_t ->> 'sugg_service_min')::int, 10) and x.no_next > 0
   order by x.no_next desc, x.recorded desc, x.item_id
   limit 1;
  if v_r.item_id is not null then
    v_out := v_out || jsonb_build_object('rule', 'service_no_next_step', 'rank', 7, 'count', v_r.no_next,
      'money_minor', v_r.no_next * v_avg, 'estimate', true, 'subject', v_r.item_id::text,
      'label', left(v_r.name, 200), 'button', 'open_next_steps',
      'numbers', jsonb_build_object('recorded', v_r.recorded, 'days', v_days));
  end if;

  -- 8. Weak ad (reports.money_ads only).
  if p_money then
    v_days := greatest(coalesce((v_t ->> 'sugg_weak_ad_days')::int, 14), 1);
    v_s := coalesce((v_t ->> 'sugg_weak_ad_multiple')::numeric, 2);
    with ft as (
      select distinct on (t.contact_id) t.contact_id, t.ad_id from public.ad_touches t
       where t.org_id = p_org and t.contact_id is not null and t.touched_at < p_now
       order by t.contact_id, t.touched_at, t.id),
    bk as (
      select ft.ad_id, count(*) as n from public.appointments ap
        join ft on ft.contact_id = ap.contact_id and ft.ad_id is not null
       where ap.org_id = p_org and ap.deleted_at is null and ap.created_at < p_now
         and ap.created_at >= (v_today - (v_days - 1))::timestamp at time zone v_tz
       group by ft.ad_id),
    sp as (
      select d.ad_meta_id as ad_id, sum(d.spend_minor)::bigint as spend
        from public.ad_spend_days d join public.ad_accounts a on a.id = d.account_id
       where d.org_id = p_org and a.state = 'connected' and a.currency = v_ccy
         and d.day between v_today - (v_days - 1) and v_today
       group by d.ad_meta_id),
    ad as (
      select sp.ad_id, sp.spend, coalesce(bk.n, 0) as n from sp left join bk on bk.ad_id = sp.ad_id),
    tot as (select coalesce(sum(ad.spend), 0)::numeric as s, (select coalesce(sum(bk.n), 0) from bk) as b from ad),
    weak as (
      select ad.*, round(ad.spend - ad.n * tot.s / tot.b)::bigint as excess,
             round(ad.spend * tot.b / (tot.s * greatest(ad.n, 1)), 1) as multiple, tot.s, tot.b
        from ad, tot
       where tot.b > 0 and tot.s > 0 and ad.spend * tot.b >= tot.s
         and (ad.n = 0 or ad.spend * tot.b > v_s * tot.s * ad.n))
    select w.ad_id, w.spend, w.n, w.excess, w.multiple, round(w.s / w.b)::bigint as cpb,
           (select o.name from public.ad_objects o where o.org_id = p_org and o.level = 'ad' and o.meta_id = w.ad_id
             limit 1) as name,
           (select b2.ad_id from ad b2 where b2.n > 0 order by b2.spend::numeric / b2.n, b2.n desc, b2.ad_id limit 1)
             as best_id
      into v_r
      from weak w
     order by w.excess desc, w.ad_id
     limit 1;
    if v_r.ad_id is not null then
      v_out := v_out || jsonb_build_object('rule', 'weak_ad', 'rank', 8, 'count', 1, 'money_minor', v_r.excess,
        'estimate', false, 'subject', v_r.ad_id, 'label', left(coalesce(v_r.name, v_r.ad_id), 200), 'button', 'open_ad',
        'numbers', jsonb_build_object('spend_minor', v_r.spend, 'bookings', v_r.n, 'multiple', v_r.multiple,
          'cost_per_booking_minor', v_r.cpb, 'days', v_days, 'best_ad_id', v_r.best_id,
          'best_label', (select o.name from public.ad_objects o where o.org_id = p_org and o.level = 'ad'
                           and o.meta_id = v_r.best_id limit 1)));
    end if;
  end if;

  -- 9. Change a message.
  v_people := coalesce((select jsonb_agg(e order by (e ->> 'stopped')::bigint desc, (e ->> 'sent')::bigint desc,
                                                  e ->> 'step_id')
                          from jsonb_array_elements(public._growth_messages(p_org, v_today - 29, v_today) -> 'per_step') e
                         where jsonb_array_length(e -> 'warnings') > 0), '[]'::jsonb);
  v_n := jsonb_array_length(v_people);
  if v_n > 0 then
    v_out := v_out || jsonb_build_object('rule', 'change_message', 'rank', 9, 'count', v_n, 'money_minor', null,
      'estimate', false, 'subject', coalesce(v_people -> 0 ->> 'step_id', ''),
      'label', coalesce(v_people -> 0 ->> 'name_en', v_people -> 0 ->> 'flow_key'), 'button', 'open_message',
      'numbers', jsonb_build_object('flow_id', v_people -> 0 ->> 'flow_id', 'step_key', v_people -> 0 ->> 'step_key',
                                    'warnings', v_people -> 0 -> 'warnings', 'days', 30));
  end if;

  -- 10. Collect old balances (the Debts report's rule).
  v_days := coalesce((v_t ->> 'sugg_debt_days')::int, 30);
  select count(distinct x.contact_id), coalesce(sum(x.owed), 0)::bigint into v_n, v_m
    from (select i.contact_id,
                 i.total_minor - coalesce((select sum(p.amount_minor) from public.payments p
                                            where p.org_id = p_org and p.invoice_id = i.id), 0) as owed
            from public.invoices i
            join public.contacts c on c.id = i.contact_id
           where i.org_id = p_org and i.issued_at <= p_now - make_interval(days => v_days)
             and c.deleted_at is null and c.merged_into_id is null
             and not exists (select 1 from public.invoice_voids v where v.invoice_id = i.id)) x
   where x.owed > 0;
  if v_n > 0 then
    v_out := v_out || jsonb_build_object('rule', 'old_balances', 'rank', 10, 'count', v_n, 'money_minor', v_m,
      'estimate', false, 'subject', '', 'label', null, 'button', 'open_debts',
      'numbers', jsonb_build_object('days', v_days));
  end if;

  -- Marks (FR-039): the latest Done / Not now still within its `until` hides the rule (or only its subject).
  return coalesce((
    select jsonb_agg(s.e || jsonb_build_object('marked', s.marked)
                     order by (s.e ->> 'money_minor')::bigint desc nulls last, (s.e ->> 'rank')::int)
      from (select e, exists (select 1 from public.growth_suggestion_marks k
                               where k.org_id = p_org and k.rule_key = e ->> 'rule'
                                 and (k.subject_key = '' or k.subject_key = e ->> 'subject')
                                 and k.until > p_now and k.created_at <= p_now) as marked
              from jsonb_array_elements(v_out) e) s
     where p_include_marked or not s.marked), '[]'::jsonb);
end;
$$;
comment on function public._growth_suggestions(uuid, timestamptz, boolean, boolean) is
  'specs/019 R20, FR-034 to FR-039: the suggestions that hold at a moment, ordered by money at stake then rule order. Server only.';

create or replace function public.growth_suggestions(p_org uuid, p_as_of date, p_include_marked boolean default false)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_money boolean;
  v_tz text;
  v_now timestamptz;
begin
  v_money := public.has_permission(p_org, 'reports.money_ads') or public.is_platform_admin()
             or coalesce((select auth.role()), '') = 'service_role';
  if not (v_money or public.has_permission(p_org, 'reports.growth')) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  if v_tz is null or p_as_of is null then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  v_now := least(now(), (p_as_of + 1)::timestamp at time zone v_tz);
  return public._growth_suggestions(p_org, v_now, v_money, coalesce(p_include_marked, false));
end;
$$;
comment on function public.growth_suggestions(uuid, date, boolean) is
  'specs/019 FR-034 to FR-039: the suggestions as of a clinic day (today = now). reports.growth; weak_ad and money keys for reports.money_ads.';

revoke all on function public._growth_avg_paid(uuid, timestamptz) from public, anon, authenticated;
revoke all on function public._growth_suggestions(uuid, timestamptz, boolean, boolean) from public, anon, authenticated;
revoke all on function public.growth_suggestions(uuid, date, boolean) from public, anon;
grant execute on function public._growth_suggestions(uuid, timestamptz, boolean, boolean) to service_role;
grant execute on function public.growth_suggestions(uuid, date, boolean) to authenticated, service_role;
