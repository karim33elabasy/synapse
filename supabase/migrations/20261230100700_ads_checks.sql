-- Growth engine part 3 (specs/018, M8, US5): the nightly checks that alert the Synapse team before a doctor sees a
-- wrong number (FR-040). Alerts are platform_audit rows (admin console and Admin activity), never a clinic staff
-- alert, one per kind per clinic per UTC day:
--   * ads_token_expiring   a live token ends within 14 days (an ended one marks the connection broken,
--                          `token_expired`, through ads_mark_broken: `ads_token_broken`);
--   * ads_token_broken     every night while the connection stays broken (M2 writes the first one when it breaks);
--   * ads_pull_failed      an account's pulls of the last night all failed or were throttled (no pull done in
--                          26 hours), with the number of nights in a row;
--   * ads_spend_stale      an account two or more of its days behind with no failing pull to explain it (nothing
--                          pulled at all: a stuck job, a missing functions address);
--   * ads_no_result        an ad with spend on each of the account's last 3 stored days and no new person whose
--                          first touch is that ad in those days;
--   * ads_tracking_broken  the clinic's latest stored spend day had spend and fewer than half of that day's new
--                          WhatsApp people came with an ad id (tracking rate of FR-020, same buckets as ads_report);
--   * ads_outcomes_refused any outcome refused by Meta yesterday (UTC), with the counts per reason (M6 already
--                          raises one at once on a restricted-event refusal; same kind, same one-a-day rule).
-- The day key is detail.day (the UTC date of the check) under a partial unique index, so a second run of the night
-- (or a manual one) adds nothing.
--
-- ads_nightly_checks() runs from growth_nightly (anchor patch, marker "(ads) checks", before M4's "(ads) pull"
-- block, in its own begin … exception block: a failure writes one `ads_error` an hour and never stops the night).
-- Each clinic is checked in its own block too. Needs M1–M7. No drop, delete or truncate. Safe to run again.

-- 1. One alert of a kind per clinic per day.
create unique index if not exists platform_audit_ads_alert_day
  on public.platform_audit (org_id, action, ((detail ->> 'day')))
  where action in ('ads_token_expiring', 'ads_token_broken', 'ads_pull_failed', 'ads_spend_stale', 'ads_no_result',
                   'ads_tracking_broken', 'ads_outcomes_refused')
    and detail ? 'day';
create index if not exists platform_audit_org_action_idx on public.platform_audit (org_id, action, at desc);

-- Writes one alert for the clinic's UTC day, unless one of that kind was already written today (also the rows M2 and
-- M6 write without a day key). Answers whether a row was written.
create or replace function public._ads_alert(p_org uuid, p_action text, p_detail jsonb)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_day date := (now() at time zone 'UTC')::date;
begin
  if p_org is null or p_action not in ('ads_token_expiring', 'ads_token_broken', 'ads_pull_failed', 'ads_spend_stale',
                                       'ads_no_result', 'ads_tracking_broken', 'ads_outcomes_refused') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.platform_audit a where a.org_id = p_org and a.action = p_action
               and a.at >= (v_day::timestamp at time zone 'UTC')) then
    return false;
  end if;
  begin
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (null, p_action, p_org, coalesce(p_detail, '{}'::jsonb) || jsonb_build_object('day', v_day));
  exception when unique_violation then
    return false;
  end;
  return true;
end;
$$;

-- "Yesterday" of an ad account in its own zone; a sample account's never passes the sample's last day (M2).
create or replace function public._ads_account_yday(p_tz text, p_is_sample boolean)
returns date
language sql
stable
set search_path = ''
as $$
  select case when p_is_sample then least((now() at time zone p_tz)::date - 1, public._ads_sample_last_day())
              else (now() at time zone p_tz)::date - 1 end
$$;

-- New people of a clinic's days in its zone, in the buckets of ads_report (R22): known_ad (first touch with an ad
-- id: a connected account's ad, a boosted post or another account's ad), direct (a first message without an ad),
-- unknown (no message at all). New and returning together; deleted and merged people never count.
create or replace function public._ads_tracking(p_org uuid, p_from date, p_to date)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with z as (
    select coalesce(o.timezone, 'Africa/Cairo') as tz from public.organizations o where o.id = p_org),
  w as (
    select (p_from::timestamp at time zone z.tz) as f, ((p_to + 1)::timestamp at time zone z.tz) as t from z),
  live as (
    select c.id, c.first_touch_id, c.created_at from public.contacts c
     where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null
       and c.lifecycle is distinct from 'merged'),
  p as (
    select 'known_ad' as bucket from live c join public.ad_touches t on t.id = c.first_touch_id, w
     where t.ad_id is not null and t.touched_at >= w.f and t.touched_at < w.t
    union all
    select 'direct' from live c, w
     where c.first_touch_id is null
       and (select min(x.touched_at) from public.ad_touches x where x.org_id = p_org and x.contact_id = c.id
             and x.ad_id is null) >= w.f
       and (select min(x.touched_at) from public.ad_touches x where x.org_id = p_org and x.contact_id = c.id
             and x.ad_id is null) < w.t
    union all
    select 'unknown' from live c, w
     where c.first_touch_id is null and c.created_at >= w.f and c.created_at < w.t
       and not exists (select 1 from public.ad_touches x where x.org_id = p_org and x.contact_id = c.id))
  select jsonb_build_object('from', p_from, 'to', p_to,
    'known_ad', count(*) filter (where p.bucket = 'known_ad'),
    'direct', count(*) filter (where p.bucket = 'direct'),
    'unknown', count(*) filter (where p.bucket = 'unknown'),
    'new_people', count(*))
    from p
$$;

-- 2. The night's checks (FR-040). Answers how many alerts of each kind were written.
create or replace function public.ads_nightly_checks()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s record;
  a record;
  v_out jsonb := '{"ads_token_expiring": 0, "ads_token_broken": 0, "ads_pull_failed": 0, "ads_spend_stale": 0,
                   "ads_no_result": 0, "ads_tracking_broken": 0, "ads_outcomes_refused": 0, "clinics": 0}'::jsonb;
  v_pulls_on boolean;
  v_failed jsonb;
  v_stale jsonb;
  v_ads jsonb;
  v_n int;
  v_nights int;
  v_last_done timestamptz;
  v_yday date;
  v_d date;
  v_day date;
  v_spend bigint;
  v_track jsonb;
  v_known int;
  v_all int;
  v_today_utc timestamptz := ((now() at time zone 'UTC')::date)::timestamp at time zone 'UTC';
begin
  for s in
    select x.*, coalesce(o.timezone, 'Africa/Cairo') as tz
      from public.ad_settings x join public.organizations o on o.id = x.org_id
     where x.mode in ('live', 'sample') and x.deleted_at is null
     order by x.org_id
  loop
    begin
      v_out := jsonb_set(v_out, '{clinics}', to_jsonb((v_out ->> 'clinics')::int + 1));

      -- Token: ended → broken (token_expired, M2 writes ads_token_broken); within 14 days → expiring; broken → a
      -- reminder every night until it is reconnected.
      if s.state = 'connected' and s.mode = 'live' and s.token_expires_at is not null
         and s.token_expires_at <= now() then
        perform public.ads_mark_broken(s.org_id, 'token_expired');
        s.state := 'broken';
        s.broken_reason := 'token_expired';
        v_out := jsonb_set(v_out, '{ads_token_broken}', to_jsonb((v_out ->> 'ads_token_broken')::int + 1));
      elsif s.state = 'connected' and s.mode = 'live' and s.token_expires_at is not null
            and s.token_expires_at <= now() + interval '14 days' then
        if public._ads_alert(s.org_id, 'ads_token_expiring', jsonb_build_object(
             'expires_at', s.token_expires_at,
             'days_left', greatest(0, ceil(extract(epoch from s.token_expires_at - now()) / 86400)::int))) then
          v_out := jsonb_set(v_out, '{ads_token_expiring}', to_jsonb((v_out ->> 'ads_token_expiring')::int + 1));
        end if;
      elsif s.state = 'broken' then
        if public._ads_alert(s.org_id, 'ads_token_broken', jsonb_build_object(
             'reason', s.broken_reason, 'since', s.last_pull_at, 'reminder', true)) then
          v_out := jsonb_set(v_out, '{ads_token_broken}', to_jsonb((v_out ->> 'ads_token_broken')::int + 1));
        end if;
      end if;

      -- Pulls: only where pulls are meant to run (not broken: that has its own alert; the switch on; the licence
      -- can write).
      v_pulls_on := s.state = 'connected' and public._engine_switch_on(s.org_id, 'ads')
                    and coalesce((public._licence_compute(s.org_id, now())).can_write, false);
      v_failed := '[]'::jsonb;
      v_stale := '[]'::jsonb;
      v_ads := '[]'::jsonb;
      for a in
        select x.* from public.ad_accounts x
         where x.org_id = s.org_id and x.state = 'connected' and x.is_sample = (s.mode = 'sample')
         order by x.connected_at
      loop
        v_yday := public._ads_account_yday(a.timezone_name, a.is_sample);
        if v_pulls_on then
          select max(coalesce(r.ended_at, r.started_at)) into v_last_done
            from public.ad_pull_runs r where r.account_id = a.id and r.state = 'done';
          select count(*) into v_n from public.ad_pull_runs r
           where r.account_id = a.id and r.state in ('failed', 'throttled')
             and r.started_at > now() - interval '26 hours';
          if v_n > 0 and coalesce(v_last_done, '-infinity'::timestamptz) < now() - interval '26 hours' then
            -- Nights in a row (24-hour stretches back from now) with a failing pull and no pull done.
            v_nights := 0;
            loop
              exit when v_nights >= 30;
              exit when not exists (select 1 from public.ad_pull_runs r where r.account_id = a.id
                                      and r.state in ('failed', 'throttled')
                                      and r.started_at >= now() - make_interval(days => v_nights + 1)
                                      and r.started_at < now() - make_interval(days => v_nights))
                        or exists (select 1 from public.ad_pull_runs r where r.account_id = a.id and r.state = 'done'
                                      and r.started_at >= now() - make_interval(days => v_nights + 1)
                                      and r.started_at < now() - make_interval(days => v_nights));
              v_nights := v_nights + 1;
            end loop;
            v_failed := v_failed || jsonb_build_object(
              'meta_account_id', a.meta_account_id, 'tries', v_n, 'nights', greatest(v_nights, 1),
              'error_code', (select r.error_code from public.ad_pull_runs r
                              where r.account_id = a.id and r.state in ('failed', 'throttled')
                              order by r.started_at desc limit 1),
              'pulled_through', a.pulled_through);
          elsif (a.pulled_through is null and a.connected_at < now() - interval '36 hours')
                or a.pulled_through < v_yday - 1 then
            v_stale := v_stale || jsonb_build_object(
              'meta_account_id', a.meta_account_id, 'pulled_through', a.pulled_through,
              'days_behind', case when a.pulled_through is not null then v_yday - a.pulled_through end,
              'last_pull_at', (select max(r.started_at) from public.ad_pull_runs r where r.account_id = a.id));
          end if;
        end if;

        -- Ads with spend on each of the account's last 3 stored days and no new person whose first touch is them.
        if a.pulled_through is not null then
          v_d := least(a.pulled_through, v_yday);
          v_ads := v_ads || coalesce((
            select jsonb_agg(jsonb_build_object('ad_meta_id', q.ad_meta_id, 'name', q.name,
                                                'spend_minor', q.spend, 'currency', a.currency) order by q.spend desc)
              from (select d.ad_meta_id, sum(d.spend_minor) as spend,
                           (select o.name from public.ad_objects o where o.org_id = s.org_id and o.level = 'ad'
                              and o.meta_id = d.ad_meta_id) as name
                      from public.ad_spend_days d
                     where d.org_id = s.org_id and d.account_id = a.id and d.day between v_d - 2 and v_d
                       and d.spend_minor > 0
                     group by d.ad_meta_id
                    having count(distinct d.day) = 3
                       and not exists (
                         select 1 from public.contacts c join public.ad_touches t on t.id = c.first_touch_id
                          where c.org_id = s.org_id and c.deleted_at is null and c.merged_into_id is null
                            and t.ad_id = d.ad_meta_id
                            and t.touched_at >= ((v_d - 2)::timestamp at time zone a.timezone_name)
                            and t.touched_at < ((v_d + 1)::timestamp at time zone a.timezone_name))) q), '[]'::jsonb);
        end if;
      end loop;

      if jsonb_array_length(v_failed) > 0
         and public._ads_alert(s.org_id, 'ads_pull_failed', jsonb_build_object(
               'accounts', v_failed, 'nights', (select max((e ->> 'nights')::int) from jsonb_array_elements(v_failed) e))) then
        v_out := jsonb_set(v_out, '{ads_pull_failed}', to_jsonb((v_out ->> 'ads_pull_failed')::int + 1));
      end if;
      if jsonb_array_length(v_stale) > 0
         and public._ads_alert(s.org_id, 'ads_spend_stale', jsonb_build_object(
               'accounts', v_stale, 'spend_updated_at', s.spend_updated_at)) then
        v_out := jsonb_set(v_out, '{ads_spend_stale}', to_jsonb((v_out ->> 'ads_spend_stale')::int + 1));
      end if;
      if jsonb_array_length(v_ads) > 0
         and public._ads_alert(s.org_id, 'ads_no_result', jsonb_build_object(
               'ads', (select jsonb_agg(e) from (select e from jsonb_array_elements(v_ads) e limit 20) x),
               'count', jsonb_array_length(v_ads), 'days', 3)) then
        v_out := jsonb_set(v_out, '{ads_no_result}', to_jsonb((v_out ->> 'ads_no_result')::int + 1));
      end if;

      -- Tracking: the clinic's latest stored spend day (any connected account), if it had spend.
      select max(least(x.pulled_through, public._ads_account_yday(x.timezone_name, x.is_sample))) into v_day
        from public.ad_accounts x
       where x.org_id = s.org_id and x.state = 'connected' and x.is_sample = (s.mode = 'sample')
         and x.pulled_through is not null;
      if v_day is not null then
        select coalesce(sum(d.spend_minor), 0) into v_spend from public.ad_spend_days d
         where d.org_id = s.org_id and d.day = v_day;
        if v_spend > 0 then
          v_track := public._ads_tracking(s.org_id, v_day, v_day);
          v_known := (v_track ->> 'known_ad')::int;
          v_all := v_known + (v_track ->> 'direct')::int;
          if v_all > 0 and v_known * 2 < v_all
             and public._ads_alert(s.org_id, 'ads_tracking_broken', jsonb_build_object(
                   'clinic_day', v_day, 'with_ad', v_known, 'whatsapp_new', v_all,
                   'rate_pct', round(100.0 * v_known / v_all)::int)) then
            v_out := jsonb_set(v_out, '{ads_tracking_broken}', to_jsonb((v_out ->> 'ads_tracking_broken')::int + 1));
          end if;
        end if;
      end if;

      -- Outcomes refused by Meta yesterday (UTC), per reason.
      select count(*) into v_n from public.ad_outcomes o
       where o.org_id = s.org_id and o.state = 'refused'
         and o.answered_at >= v_today_utc - interval '1 day' and o.answered_at < v_today_utc;
      if v_n > 0 and public._ads_alert(s.org_id, 'ads_outcomes_refused', jsonb_build_object(
           'refused', v_n, 'on', ((v_today_utc - interval '1 day') at time zone 'UTC')::date,
           'reasons', (select jsonb_agg(jsonb_build_object('reason', r.reason, 'count', r.n) order by r.n desc, r.reason)
                         from (select o.reason, count(*) as n from public.ad_outcomes o
                                where o.org_id = s.org_id and o.state = 'refused'
                                  and o.answered_at >= v_today_utc - interval '1 day' and o.answered_at < v_today_utc
                                group by o.reason order by count(*) desc limit 5) r))) then
        v_out := jsonb_set(v_out, '{ads_outcomes_refused}', to_jsonb((v_out ->> 'ads_outcomes_refused')::int + 1));
      end if;
    exception when others then
      perform public._ads_error('ads_nightly_checks', sqlstate, sqlerrm);
    end;
  end loop;
  return v_out;
end;
$$;

-- 3. growth_nightly: the checks before M4's "(ads) pull" block, so they read last night's pulls and the day's people
--    before tonight's pull starts.
do $mig$
declare
  v_def text := pg_get_functiondef('public.growth_nightly()'::regprocedure);
  v_anchor text := $a$  -- (ads) pull: the PCs keep 13 months of spend;$a$;
begin
  if v_def like '%(ads) checks%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'growth_nightly anchor not found exactly once (ads checks)';
  end if;
  execute replace(v_def, v_anchor, $a$  -- (ads) checks: the Synapse team's alerts of the night (specs/018 FR-040, ads_nightly_checks).
  begin
    perform public.ads_nightly_checks();
  exception when others then
    perform public._ads_error('growth_nightly_checks', sqlstate, sqlerrm);
  end;
$a$ || v_anchor);
end;
$mig$;

-- 4. Grants: helpers for nobody; the checks for the service role (and growth_nightly, which runs as its owner).
revoke all on function public._ads_alert(uuid, text, jsonb) from public, anon, authenticated;
revoke all on function public._ads_account_yday(text, boolean) from public, anon, authenticated;
revoke all on function public._ads_tracking(uuid, date, date) from public, anon, authenticated;
revoke all on function public.ads_nightly_checks() from public, anon, authenticated;
grant execute on function public.ads_nightly_checks() to service_role;
