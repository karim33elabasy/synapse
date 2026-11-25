-- Review fixes for specs/019 (M8 20270105100700_growth_suggestions, M10 20270105100900_growth_console). Both are
-- applied; this forward migration replaces the functions it changes (create or replace; grants unchanged).
--
-- _growth_suggestions(org, now, money, include_marked):
--   * without money (reports.growth only), no rule carries money: money_minor is null on every rule (the balances,
--     the plans' list prices and every estimate), and the order is then the rule order alone (money cannot leak
--     through the order). weak_ad is still worked out only with money.
--   * people: answer_faster, service_no_next_step and old_balances leave out deleted and merged contacts and test
--     numbers, as rules 4-6 do (a conversation with no contact yet still counts for answer_faster).
--   * service_no_next_step: "a booking after the latest visit" compares the booking's day with the visit's clinic day
--     (the clinic's time zone), not the UTC day.
--   * weak_ad: the bookings total is the bookings of the ads in the spend set (sum of ad.n), as the spend is.
-- platform_growth_set(org, changes), platform_growth_prepare(org): a real platform admin only (auth.uid() set and in
--   platform_admins); the service role is refused (not_allowed), so every platform_audit row has its admin. The
--   platform-admin Edge Function already calls them with the admin's own token. The start date may be at most the
--   clinic's own today (its time zone), no longer UTC today + 1.
-- The PC mirrors the suggestion changes (lib/features/growth/domain/rules/suggestion_rules.dart,
-- data/rules_sql.dart, data/local_suggestions_datasource.dart). Safe to run again. Needs M1-M10.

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
       and (cv.contact_id is null
            or exists (select 1 from public.contacts c
                        where c.id = cv.contact_id and c.deleted_at is null and c.merged_into_id is null
                          and (c.phone_e164 is null
                               or not (regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (v_tests)))))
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
          join public.contacts c on c.id = v.contact_id
         where vi.org_id = p_org and vi.deleted_at is null and v.deleted_at is null
           and c.deleted_at is null and c.merged_into_id is null
           and (c.phone_e164 is null or not (regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (v_tests)))
           and vi.kind in ('service', 'diagnosis')
           and v.visited_at >= p_now - make_interval(days => v_days) and v.visited_at < p_now
         group by vi.item_id, vi.kind, v.contact_id)
      select rec.item_id, sum(rec.n) as recorded,
             count(*) filter (where not exists (
                 select 1 from public.appointments a where a.org_id = p_org and a.contact_id = rec.contact_id
                    and a.deleted_at is null and a.status not in ('cancelled', 'no_show')
                    and (a.date > (rec.last_at at time zone v_tz)::date or a.created_at > rec.last_at))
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
    tot as (select coalesce(sum(ad.spend), 0)::numeric as s, coalesce(sum(ad.n), 0) as b from ad),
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
             and (c.phone_e164 is null or not (regexp_replace(c.phone_e164, '[^0-9]', '', 'g') = any (v_tests)))
             and not exists (select 1 from public.invoice_voids v where v.invoice_id = i.id)) x
   where x.owed > 0;
  if v_n > 0 then
    v_out := v_out || jsonb_build_object('rule', 'old_balances', 'rank', 10, 'count', v_n, 'money_minor', v_m,
      'estimate', false, 'subject', '', 'label', null, 'button', 'open_debts',
      'numbers', jsonb_build_object('days', v_days));
  end if;

  -- Without reports.money_ads no rule carries money (FR-003): every money_minor is null before the order, so the
  -- order is the rule order alone.
  if not coalesce(p_money, false) then
    v_out := coalesce((select jsonb_agg(e || jsonb_build_object('money_minor', null) order by ord)
                         from jsonb_array_elements(v_out) with ordinality as x(e, ord)), '[]'::jsonb);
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
  'specs/019 R20, FR-034 to FR-039: the suggestions that hold at a moment, ordered by money at stake then rule order; without money no rule carries money (money_minor null). Server only.';

comment on function public.growth_suggestions(uuid, date, boolean) is
  'specs/019 FR-034 to FR-039: the suggestions as of a clinic day (today = now). reports.growth; weak_ad and money (money_minor) only for reports.money_ads, platform admins and the service role.';

create or replace function public.platform_growth_set(p_org uuid, p_changes jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_g public.growth_settings%rowtype;
  v_defaults jsonb;
  v_admin uuid := (select auth.uid());
  v_tz text;
  v_reason text;
  v_start date;
  v_week int;
  v_new jsonb;
  v_changed jsonb := '[]'::jsonb;
  e record;
  v_n numeric;
  v_max numeric;
begin
  -- A real platform admin only: every platform_audit row names its admin (the service role is refused).
  if v_admin is null or not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_org is null or p_changes is null or jsonb_typeof(p_changes) <> 'object' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select * into v_g from public.growth_settings g where g.org_id = p_org for update;
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  if v_g.id is null or v_tz is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_reason := nullif(btrim(coalesce(p_changes ->> 'reason', '')), '');
  if v_reason is not null and char_length(v_reason) > 300 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  -- The start date ("since you started with Synapse"): a date not in the future, or null; a reason is required.
  if p_changes ? 'start_date' then
    if jsonb_typeof(p_changes -> 'start_date') = 'null' then
      v_start := null;
    else
      begin
        v_start := (p_changes ->> 'start_date')::date;
      exception when others then
        raise exception 'invalid_value' using errcode = 'P0001';
      end;
      if v_start > (now() at time zone v_tz)::date or v_start < date '2020-01-01' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end if;
    if v_start is distinct from v_g.start_date then
      if v_reason is null then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      update public.growth_settings
         set start_date = v_start, start_set_by = v_admin, start_set_at = now(), months_prepared_at = null,
             updated_at = now()
       where id = v_g.id;
      insert into public.platform_audit (admin_id, action, org_id, detail)
      values (v_admin, 'growth_start_set', p_org,
              jsonb_build_object('old', v_g.start_date, 'new', v_start, 'reason', v_reason));
      v_changed := v_changed || '["start_date"]'::jsonb;
    end if;
  end if;

  -- The week's first day (ISO: 1 Monday … 6 Saturday, 7 Sunday).
  if p_changes ? 'week_start' then
    if jsonb_typeof(p_changes -> 'week_start') <> 'number' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    v_n := (p_changes ->> 'week_start')::numeric;
    if v_n <> trunc(v_n) or v_n < 1 or v_n > 7 then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    v_week := v_n::int;
    if v_week <> v_g.week_start then
      update public.growth_settings set week_start = v_week, updated_at = now() where id = v_g.id;
      insert into public.platform_audit (admin_id, action, org_id, detail)
      values (v_admin, 'growth_week_set', p_org,
              jsonb_build_object('old', v_g.week_start, 'new', v_week, 'reason', v_reason));
      v_changed := v_changed || '["week_start"]'::jsonb;
    end if;
  end if;

  -- Thresholds: known keys only; a whole number 0–100000 (a percentage 0–100); null resets to the default.
  if p_changes ? 'thresholds' then
    if jsonb_typeof(p_changes -> 'thresholds') <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    v_defaults := coalesce((select s.value from public.platform_settings s where s.key = 'growth_thresholds'), '{}'::jsonb);
    v_new := v_g.thresholds;
    for e in select * from jsonb_each(p_changes -> 'thresholds') loop
      if not v_defaults ? e.key then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      if jsonb_typeof(e.value) = 'null' then
        v_new := v_new - e.key;
      elsif jsonb_typeof(e.value) = 'number' then
        v_n := (e.value #>> '{}')::numeric;
        v_max := 100000;
        if e.key like '%\_pct' then
          v_max := 100;
        end if;
        if v_n <> trunc(v_n) or v_n < 0 or v_n > v_max then
          raise exception 'invalid_value' using errcode = 'P0001';
        end if;
        v_new := v_new || jsonb_build_object(e.key, v_n::bigint);
      else
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    if v_new is distinct from v_g.thresholds then
      update public.growth_settings set thresholds = v_new, updated_at = now() where id = v_g.id;
      insert into public.platform_audit (admin_id, action, org_id, detail)
      values (v_admin, 'growth_thresholds_set', p_org,
              jsonb_build_object('old', v_g.thresholds, 'new', v_new, 'reason', v_reason));
      v_changed := v_changed || '["thresholds"]'::jsonb;
    end if;
  end if;

  return jsonb_build_object('changed', v_changed);
end;
$$;
comment on function public.platform_growth_set(uuid, jsonb) is
  'specs/019 FR-046: the console sets a clinic''s Growth start date (with a reason), week start and thresholds; audited with old and new. A real platform admin only (not the service role).';

create or replace function public.platform_growth_prepare(p_org uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_r jsonb;
  v_admin uuid := (select auth.uid());
begin
  -- A real platform admin only: the platform_audit row names its admin (the service role is refused).
  if v_admin is null or not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.growth_settings g where g.org_id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_r := public.growth_daily(p_org, true);
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (v_admin, 'growth_prepare_now', p_org, jsonb_build_object('result', v_r));
  return v_r;
end;
$$;
comment on function public.platform_growth_prepare(uuid) is
  'specs/019 FR-045: the console''s Prepare now: the clinic''s daily Growth work at once (months, checks, the weekly report on the week''s first day); audited. A real platform admin only (not the service role).';
