-- Growth reports (specs/019, M6, US5): the five alerts (FR-028 to FR-033, research R19).
--
--   growth_checks(org, as_of date)   evaluates the five conditions of FR-031 for the clinic day `as_of` (normally
--                                    yesterday) with the clinic's thresholds (growth_thresholds) and keeps
--                                    growth_alerts in step: one open row per kind and subject (the unique key),
--                                    opened once, `last_seen_day` moved each day the condition still holds, closed
--                                    (`closed_at`) the first check it does not; a closed alert is never reopened (a
--                                    new row the next time) and never twice the same day (SC-005). Server only;
--                                    called by growth_daily (M7), the console's "Prepare now" (M10) and pgTAP.
--
-- The conditions (defaults in brackets, platform_settings.growth_thresholds and growth_settings.thresholds):
--   ad_no_result   (money_ads, subject the ad id) an ad of a connected account that spent on each of the last
--                  [ad_no_result_days 3] clinic days up to as_of with no new lead whose first touch is it (the
--                  leads of 019's dashboard, R11; reason `no_lead`), or that spent over the last
--                  [ad_cost_window_days 14] more than [ad_cost_multiple 3] × the clinic's cost per booking from ads
--                  of that window (all ad spend ÷ appointments created by people whose first touch is an ad) with
--                  no such booking itself (reason `cost_no_booking`; silent when the window has no ad booking).
--                  The same rules as 018's ads_nightly_checks, evaluated for the day asked: the team's 018 rows
--                  (platform_audit) are neither read nor written (FR-033: the owner's copy, never a second team
--                  alert).
--   late_messages  (growth, subject `clinic`) of the conversations whose first inbound message of as_of fell in
--                  that day, at least [late_min_conversations 5] and [late_share_pct 20] % or more answered after
--                  their connection's reply limit (or not yet, once past it) — the dashboard's rule (R11) — or one
--                  that waited more than [late_single_hours 4] hours after a question asked inside opening hours.
--                  Synapse keeps no opening-hours setting yet: opening hours are taken as 09:00–21:00 clinic time.
--   noshow_rising  (growth, subject `clinic`) over the [noshow_window_days 14] days up to as_of at least
--                  [noshow_min 5] no-shows and a no-show rate (no-shows ÷ appointments due, cancellations left out)
--                  at least [noshow_points 10] points above the rate of the [noshow_base_weeks 8] weeks before;
--                  silent with under [noshow_min_weeks 4] weeks of appointments before the window (spec US5-5).
--   tracking       reason `ad_ids_missing` (money_ads): as_of had ad spend and fewer than [tracking_share_pct 50] %
--                  of its new WhatsApp leads (from an ad, a boosted post or direct) carried an ad id (018's rule on
--                  019's leads); `spend_stale` (money_ads): a live ad connection whose spend was not updated for
--                  more than [spend_stale_hours 48] hours by the end of as_of; `ads_broken` (money_ads): a live ad
--                  connection broken; `whatsapp_broken` (growth, subject the connection id): a WhatsApp connection
--                  broken. Subjects: the reason, or the connection id for WhatsApp.
--   wa_quality     (growth, subject the connection id) the latest reading by the end of as_of is `low` or `medium`,
--                  or ranks below the reading before it (high > medium > low; `unknown` never alerts), or its
--                  daily limit tier is lower than before (reason `limit_down`; rare since 2025-10-07, R16).
--
-- Additive only: functions (create or replace). No drop, delete or truncate. Safe to run again. Needs M1–M5.

create or replace function public._growth_tier_rank(p_tier text)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case upper(coalesce(p_tier, ''))
           when 'TIER_50' then 1 when 'TIER_250' then 2 when 'TIER_1K' then 3 when 'TIER_2K' then 4
           when 'TIER_10K' then 5 when 'TIER_100K' then 6 when 'TIER_UNLIMITED' then 7 end
$$;
comment on function public._growth_tier_rank(text) is
  'specs/019 R16: the rank of a WhatsApp messaging limit tier (null when unknown), to see a lower tier.';

-- Late messages of one clinic day: [] or one finding (kind late_messages).
create or replace function public._growth_check_late(p_org uuid, p_from timestamptz, p_end timestamptz, p_tz text,
                                                     p_t jsonb)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with fi as (
    select cv.id, min(m.occurred_at) as asked_at, coalesce(max(cc.reply_limit_minutes), 30) as lim
      from public.conversations cv
      join public.messages m on m.conversation_id = cv.id and m.direction = 'in' and m.deleted_at is null
      left join public.channel_connections cc on cc.id = cv.connection_id
     where cv.org_id = p_org and cv.deleted_at is null and m.occurred_at >= p_from and m.occurred_at < p_end
     group by cv.id),
  fr as (
    select fi.*, (select min(o.occurred_at) from public.messages o
                   where o.conversation_id = fi.id and o.direction = 'out' and o.deleted_at is null
                     and o.occurred_at > fi.asked_at) as replied_at
      from fi),
  x as (
    select fr.lim, (coalesce(fr.replied_at, now()) > fr.asked_at + make_interval(mins => fr.lim)) as late,
           floor(extract(epoch from (coalesce(fr.replied_at, now()) - fr.asked_at)) / 60)::int as wait_mins,
           ((fr.asked_at at time zone p_tz)::time >= time '09:00'
            and (fr.asked_at at time zone p_tz)::time < time '21:00') as in_hours
      from fr),
  s as (
    select count(*) as n, count(*) filter (where x.late) as late, max(x.lim) as lim,
           max(x.wait_mins) as longest,
           coalesce(bool_or(x.in_hours and x.wait_mins > coalesce((p_t ->> 'late_single_hours')::int, 4) * 60), false)
             as single
      from x)
  select case when s.n > 0 and (
                (s.n >= coalesce((p_t ->> 'late_min_conversations')::int, 5)
                 and s.late * 100 >= s.n * coalesce((p_t ->> 'late_share_pct')::int, 20))
                or s.single)
         then jsonb_build_array(jsonb_build_object('kind', 'late_messages', 'audience', 'growth', 'subject', 'clinic',
                'label', null, 'reason', null,
                'numbers', jsonb_build_object('conversations', s.n, 'late', s.late,
                                              'share_pct', round(100.0 * s.late / s.n), 'limit_minutes', s.lim,
                                              'longest_minutes', s.longest, 'single', s.single)))
         else '[]'::jsonb end
    from s
$$;
comment on function public._growth_check_late(uuid, timestamptz, timestamptz, text, jsonb) is
  'specs/019 FR-031.2: the late-messages condition of one clinic day ([] or one finding). Server only.';

create or replace function public.growth_checks(p_org uuid, p_as_of date)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_tz text;
  v_t jsonb;
  v_from timestamptz;
  v_end timestamptz;
  v_found jsonb := '[]'::jsonb;
  v_keys text[] := array[]::text[];
  v_ads record;
  v_n int;
  v_m int;
  v_from_n timestamptz;
  v_lead_ads text[];
  v_win int;
  v_mult numeric;
  v_spend_w numeric;
  v_book_w bigint;
  v_r record;
  v_due_w bigint;
  v_ns_w bigint;
  v_due_b bigint;
  v_ns_b bigint;
  v_first date;
  v_wfrom date;
  v_bfrom date;
  v_bto date;
  v_day_spend bigint;
  v_with bigint;
  v_all bigint;
  v_f jsonb;
  v_opened int := 0;
  v_kept int := 0;
  v_closed int := 0;
begin
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  if v_tz is null or p_as_of is null then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  v_t := public.growth_thresholds(p_org);
  v_from := p_as_of::timestamp at time zone v_tz;
  v_end := (p_as_of + 1)::timestamp at time zone v_tz;

  -- 1. Ads with no result (only with a connected ad account, live or sample).
  if exists (select 1 from public.ad_settings s where s.org_id = p_org and s.deleted_at is null
                and s.mode in ('live', 'sample') and s.state = 'connected') then
    v_n := greatest(coalesce((v_t ->> 'ad_no_result_days')::int, 3), 1);
    v_from_n := (p_as_of - (v_n - 1))::timestamp at time zone v_tz;
    v_lead_ads := array(select distinct l.ad_id from public._growth_leads(p_org, v_from_n, v_end, null) l
                         where l.ad_id is not null);
    for v_ads in
      select d.ad_meta_id, sum(d.spend_minor)::bigint as spend, max(a.currency) as ccy,
             (select o.name from public.ad_objects o where o.org_id = p_org and o.level = 'ad'
                 and o.meta_id = d.ad_meta_id limit 1) as name
        from public.ad_spend_days d
        join public.ad_accounts a on a.id = d.account_id and a.state = 'connected'
       where d.org_id = p_org and d.day between p_as_of - (v_n - 1) and p_as_of and d.spend_minor > 0
       group by d.ad_meta_id
      having count(distinct d.day) = v_n and not (d.ad_meta_id = any (v_lead_ads))
    loop
      v_found := v_found || jsonb_build_object('kind', 'ad_no_result', 'audience', 'money_ads',
        'subject', v_ads.ad_meta_id, 'label', left(coalesce(v_ads.name, v_ads.ad_meta_id), 200), 'reason', 'no_lead',
        'numbers', jsonb_build_object('ad_id', v_ads.ad_meta_id, 'days', v_n, 'spend_minor', v_ads.spend,
                                      'currency', v_ads.ccy));
      v_keys := v_keys || ('ad_no_result|' || v_ads.ad_meta_id);
    end loop;

    -- Spend over the multiple of the window's cost per booking from ads, with no booking.
    v_win := greatest(coalesce((v_t ->> 'ad_cost_window_days')::int, 14), 1);
    v_mult := coalesce((v_t ->> 'ad_cost_multiple')::numeric, 3);
    v_from_n := (p_as_of - (v_win - 1))::timestamp at time zone v_tz;
    select coalesce(sum(d.spend_minor), 0) into v_spend_w
      from public.ad_spend_days d join public.ad_accounts a on a.id = d.account_id and a.state = 'connected'
     where d.org_id = p_org and d.day between p_as_of - (v_win - 1) and p_as_of;
    with ft as (
      select distinct on (t.contact_id) t.contact_id, t.ad_id from public.ad_touches t
       where t.org_id = p_org and t.contact_id is not null and t.touched_at < v_end
       order by t.contact_id, t.touched_at, t.id)
    select count(*) into v_book_w from public.appointments ap
      join ft on ft.contact_id = ap.contact_id and ft.ad_id is not null
     where ap.org_id = p_org and ap.deleted_at is null and ap.created_at >= v_from_n and ap.created_at < v_end;
    if v_book_w > 0 and v_spend_w > 0 then
      for v_ads in
        with ft as (
          select distinct on (t.contact_id) t.contact_id, t.ad_id from public.ad_touches t
           where t.org_id = p_org and t.contact_id is not null and t.touched_at < v_end
           order by t.contact_id, t.touched_at, t.id),
        bk as (
          select distinct ft.ad_id from public.appointments ap
            join ft on ft.contact_id = ap.contact_id and ft.ad_id is not null
           where ap.org_id = p_org and ap.deleted_at is null and ap.created_at >= v_from_n and ap.created_at < v_end)
        select d.ad_meta_id, sum(d.spend_minor)::bigint as spend, max(a.currency) as ccy,
               (select o.name from public.ad_objects o where o.org_id = p_org and o.level = 'ad'
                   and o.meta_id = d.ad_meta_id limit 1) as name
          from public.ad_spend_days d
          join public.ad_accounts a on a.id = d.account_id and a.state = 'connected'
         where d.org_id = p_org and d.day between p_as_of - (v_win - 1) and p_as_of
         group by d.ad_meta_id
        having sum(d.spend_minor) * v_book_w > v_mult * v_spend_w
           and not exists (select 1 from bk where bk.ad_id = d.ad_meta_id)
      loop
        continue when ('ad_no_result|' || v_ads.ad_meta_id) = any (v_keys);
        v_found := v_found || jsonb_build_object('kind', 'ad_no_result', 'audience', 'money_ads',
          'subject', v_ads.ad_meta_id, 'label', left(coalesce(v_ads.name, v_ads.ad_meta_id), 200),
          'reason', 'cost_no_booking',
          'numbers', jsonb_build_object('ad_id', v_ads.ad_meta_id, 'days', v_win, 'spend_minor', v_ads.spend,
                                        'currency', v_ads.ccy, 'cost_per_booking_minor',
                                        round(v_spend_w / v_book_w)::bigint, 'multiple', v_mult));
        v_keys := v_keys || ('ad_no_result|' || v_ads.ad_meta_id);
      end loop;
    end if;
  end if;

  -- 2. Late messages on as_of (the dashboard's first-reply rule, R11).
  v_found := v_found || public._growth_check_late(p_org, v_from, v_end, v_tz, v_t);

  -- 3. Rising no-shows.
  v_win := greatest(coalesce((v_t ->> 'noshow_window_days')::int, 14), 1);
  v_wfrom := p_as_of - (v_win - 1);
  v_bto := v_wfrom - 1;
  v_bfrom := v_bto - 7 * greatest(coalesce((v_t ->> 'noshow_base_weeks')::int, 8), 1) + 1;
  select min(ap.date) into v_first from public.appointments ap
   where ap.org_id = p_org and ap.deleted_at is null and ap.status <> 'cancelled';
  if v_first is not null
     and v_first <= v_wfrom - 7 * greatest(coalesce((v_t ->> 'noshow_min_weeks')::int, 4), 1) then
    select count(*) filter (where ap.date >= v_wfrom), count(*) filter (where ap.date >= v_wfrom and ap.status = 'no_show'),
           count(*) filter (where ap.date <= v_bto), count(*) filter (where ap.date <= v_bto and ap.status = 'no_show')
      into v_due_w, v_ns_w, v_due_b, v_ns_b
      from public.appointments ap
     where ap.org_id = p_org and ap.deleted_at is null and ap.status <> 'cancelled'
       and ap.date between greatest(v_bfrom, v_first) and p_as_of;
    if v_ns_w >= coalesce((v_t ->> 'noshow_min')::int, 5) and v_due_w > 0 and v_due_b > 0
       and 100 * v_ns_w * v_due_b - 100 * v_ns_b * v_due_w
           >= coalesce((v_t ->> 'noshow_points')::int, 10) * v_due_w * v_due_b then
      v_found := v_found || jsonb_build_object('kind', 'noshow_rising', 'audience', 'growth', 'subject', 'clinic',
        'label', null, 'reason', null,
        'numbers', jsonb_build_object('no_shows', v_ns_w, 'due', v_due_w, 'rate_pct', round(100.0 * v_ns_w / v_due_w),
                                      'base_no_shows', v_ns_b, 'base_due', v_due_b,
                                      'base_rate_pct', round(100.0 * v_ns_b / v_due_b), 'days', v_win,
                                      'base_from', greatest(v_bfrom, v_first), 'base_to', v_bto));
    end if;
  end if;

  -- 4. Tracking.
  select coalesce(sum(d.spend_minor), 0) into v_day_spend
    from public.ad_spend_days d join public.ad_accounts a on a.id = d.account_id and a.state = 'connected'
   where d.org_id = p_org and d.day = p_as_of;
  if v_day_spend > 0 then
    select count(*) filter (where l.bucket in ('ad', 'post')), count(*) filter (where l.bucket in ('ad', 'post', 'direct'))
      into v_with, v_all
      from public._growth_leads(p_org, v_from, v_end, null) l;
    if v_all > 0 and v_with * 100 < v_all * coalesce((v_t ->> 'tracking_share_pct')::int, 50) then
      v_found := v_found || jsonb_build_object('kind', 'tracking', 'audience', 'money_ads', 'subject', 'ad_ids_missing',
        'label', null, 'reason', 'ad_ids_missing',
        'numbers', jsonb_build_object('day', p_as_of, 'with_ad', v_with, 'whatsapp_new', v_all,
                                      'rate_pct', round(100.0 * v_with / v_all)));
    end if;
  end if;
  for v_r in
    select s.state, s.spend_updated_at, s.created_at, s.broken_reason from public.ad_settings s
     where s.org_id = p_org and s.deleted_at is null and s.mode = 'live' and s.state in ('connected', 'broken')
  loop
    if v_r.state = 'broken' then
      v_found := v_found || jsonb_build_object('kind', 'tracking', 'audience', 'money_ads', 'subject', 'ads_broken',
        'label', null, 'reason', 'ads_broken', 'numbers', jsonb_build_object('broken_reason', v_r.broken_reason));
    elsif coalesce(v_r.spend_updated_at, v_r.created_at)
          < v_end - make_interval(hours => coalesce((v_t ->> 'spend_stale_hours')::int, 48)) then
      v_found := v_found || jsonb_build_object('kind', 'tracking', 'audience', 'money_ads', 'subject', 'spend_stale',
        'label', null, 'reason', 'spend_stale',
        'numbers', jsonb_build_object('spend_updated_at', v_r.spend_updated_at,
                                      'hours', coalesce((v_t ->> 'spend_stale_hours')::int, 48)));
    end if;
  end loop;
  for v_r in
    select c.id, c.display_phone, c.broken_reason from public.channel_connections c
     where c.org_id = p_org and c.channel = 'whatsapp' and c.deleted_at is null and c.status = 'broken'
  loop
    v_found := v_found || jsonb_build_object('kind', 'tracking', 'audience', 'growth', 'subject', v_r.id::text,
      'label', left(v_r.display_phone, 200), 'reason', 'whatsapp_broken',
      'numbers', jsonb_build_object('broken_reason', v_r.broken_reason));
  end loop;

  -- 5. The WhatsApp number's quality.
  for v_r in
    select c.id, c.display_phone, cur.quality as q, cur.limit_tier as lt, cur.read_at, prev.quality as pq,
           prev.limit_tier as plt
      from public.channel_connections c
      join lateral (select r.quality, r.limit_tier, r.read_at from public.wa_quality_readings r
                     where r.connection_id = c.id and r.read_at < v_end order by r.read_at desc limit 1) cur on true
      left join lateral (select r.quality, r.limit_tier from public.wa_quality_readings r
                          where r.connection_id = c.id and r.read_at < cur.read_at
                          order by r.read_at desc limit 1) prev on true
     where c.org_id = p_org and c.channel = 'whatsapp' and c.deleted_at is null and c.status = 'connected'
  loop
    v_n := case v_r.q when 'high' then 3 when 'medium' then 2 when 'low' then 1 end;
    v_m := case v_r.pq when 'high' then 3 when 'medium' then 2 when 'low' then 1 end;
    v_f := jsonb_build_object('quality', v_r.q, 'before', v_r.pq, 'limit_tier', v_r.lt, 'limit_before', v_r.plt,
                              'read_at', v_r.read_at);
    if v_r.q in ('low', 'medium') or (v_n is not null and v_m is not null and v_n < v_m) then
      v_found := v_found || jsonb_build_object('kind', 'wa_quality', 'audience', 'growth', 'subject', v_r.id::text,
        'label', left(v_r.display_phone, 200),
        'reason', case when v_r.q = 'low' then 'low' when v_r.q = 'medium' then 'medium' else 'dropped' end,
        'numbers', v_f);
    elsif public._growth_tier_rank(v_r.lt) < public._growth_tier_rank(v_r.plt) then
      v_found := v_found || jsonb_build_object('kind', 'wa_quality', 'audience', 'growth', 'subject', v_r.id::text,
        'label', left(v_r.display_phone, 200), 'reason', 'limit_down', 'numbers', v_f);
    end if;
  end loop;

  -- Keep the open rows in step: move or open what holds, close what no longer does.
  v_keys := array[]::text[];
  for v_f in select e from jsonb_array_elements(v_found) e loop
    v_keys := v_keys || ((v_f ->> 'kind') || '|' || (v_f ->> 'subject'));
    update public.growth_alerts a set
      last_seen_day = greatest(a.last_seen_day, p_as_of), numbers = v_f -> 'numbers', reason = v_f ->> 'reason',
      subject_label = coalesce(v_f ->> 'label', a.subject_label), updated_at = now()
     where a.org_id = p_org and a.kind = v_f ->> 'kind' and a.subject_key = v_f ->> 'subject' and a.closed_at is null;
    if found then
      v_kept := v_kept + 1;
    elsif not exists (select 1 from public.growth_alerts a
                       where a.org_id = p_org and a.kind = v_f ->> 'kind' and a.subject_key = v_f ->> 'subject'
                         and (a.opened_day >= p_as_of or a.last_seen_day >= p_as_of)) then
      insert into public.growth_alerts (org_id, kind, audience, subject_key, subject_label, reason, numbers, opened_at,
                                        opened_day, last_seen_day)
      values (p_org, v_f ->> 'kind', v_f ->> 'audience', v_f ->> 'subject', v_f ->> 'label', v_f ->> 'reason',
              v_f -> 'numbers', now(), p_as_of, p_as_of)
      on conflict (org_id, kind, subject_key) where closed_at is null do nothing;
      if found then
        v_opened := v_opened + 1;
      end if;
    end if;
  end loop;
  update public.growth_alerts a set closed_at = now(), updated_at = now()
   where a.org_id = p_org and a.closed_at is null
     and a.kind in ('ad_no_result', 'late_messages', 'noshow_rising', 'tracking', 'wa_quality')
     and a.opened_day <= p_as_of and a.last_seen_day <= p_as_of
     and not ((a.kind || '|' || a.subject_key) = any (v_keys));
  get diagnostics v_closed = row_count;

  return jsonb_build_object('as_of', p_as_of, 'opened', v_opened, 'kept', v_kept, 'closed', v_closed,
                            'holding', to_jsonb(v_keys));
end;
$$;
comment on function public.growth_checks(uuid, date) is
  'specs/019 R19: opens, keeps or closes the clinic''s growth_alerts for the five kinds as of a clinic day. Server only.';

revoke all on function public._growth_tier_rank(text) from public, anon, authenticated;
revoke all on function public._growth_check_late(uuid, timestamptz, timestamptz, text, jsonb) from public, anon, authenticated;
revoke all on function public.growth_checks(uuid, date) from public, anon, authenticated;
grant execute on function public.growth_checks(uuid, date) to service_role;
