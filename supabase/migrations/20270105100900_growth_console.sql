-- Growth reports (specs/019, M10, US8): the console's Growth card and clinic › Growth tab (FR-045, FR-046).
--
--   platform_growth_list()            one row per clinic with a growth_settings row: "earned you" this month
--                                     (the clinic's month to today, whole clinic), open alerts by kind, the last
--                                     weekly report, the start date, week start, the last daily run, the switch.
--   platform_growth_clinic(org)       the clinic's settings (start date, who set it and when, week start, last daily
--                                     run, months prepared), thresholds (platform default, the clinic's value, the
--                                     effective one, per known key), "earned you" this month, the prepared months
--                                     of the last 13 months, the alerts of the last 30 days and the last 12 weekly
--                                     reports (state, earned, late entries).
--   platform_growth_set(org, changes) changes: start_date (date or null) with reason (required when the start date
--                                     changes), week_start (1–7, ISO day), thresholds ({key: number | null}; known
--                                     keys of platform_settings.growth_thresholds only; whole numbers 0–100000,
--                                     percentages 0–100; null resets the key to the default). One platform_audit
--                                     row per kind of change (growth_start_set, growth_week_set,
--                                     growth_thresholds_set) with old and new. Months are prepared again on the next
--                                     daily run (months_prepared_at cleared when the start date changes).
--   platform_growth_prepare(org)      the clinic's daily work now (growth_daily forced), to try a change; audited
--                                     (growth_prepare_now) with the answer.
-- Platform admins and the service role only (not_allowed otherwise); revoked from public and anon. The
-- platform-admin Edge Function's actions growth_status, growth_set and growth_prepare call them with the admin's own
-- token. Read only but for platform_growth_set and platform_growth_prepare. Additive only: functions (create or
-- replace); nothing is removed. Safe to run again. Needs M1–M9.

create or replace function public._growth_console_ok()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_platform_admin() or coalesce((select auth.role()), '') = 'service_role'
$$;
revoke all on function public._growth_console_ok() from public, anon, authenticated;

-- "Earned you" from the first of the clinic's month to today, whole clinic; null when it cannot be worked out.
create or replace function public._growth_month_earned(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_today date;
  v_e jsonb;
begin
  select (now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo'))::date into v_today
    from public.organizations o where o.id = p_org;
  if v_today is null then
    return null;
  end if;
  begin
    v_e := public._growth_earned(p_org, date_trunc('month', v_today)::date, v_today, null, false);
  exception when others then
    return null;
  end;
  return jsonb_build_object('from', date_trunc('month', v_today)::date, 'to', v_today,
                            'amount_minor', (v_e #>> '{total,amount_minor}')::bigint,
                            'people', (v_e #>> '{total,people}')::int,
                            'parts', jsonb_build_object(
                              'ads', (v_e #>> '{parts,ads,amount_minor}')::bigint,
                              'flows_new', (v_e #>> '{parts,flows_new,amount_minor}')::bigint,
                              'brought_back', (v_e #>> '{parts,brought_back,amount_minor}')::bigint),
                            'still_counting', coalesce((v_e ->> 'still_counting')::boolean, false));
end;
$$;
revoke all on function public._growth_month_earned(uuid) from public, anon, authenticated;

create or replace function public.platform_growth_list()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_out jsonb := '[]'::jsonb;
  r record;
begin
  if not public._growth_console_ok() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  for r in
    select o.id, o.name, coalesce(o.currency, 'EGP') as currency, g.start_date, g.week_start, g.last_daily_at,
           g.last_daily_day, g.months_prepared_at
      from public.growth_settings g join public.organizations o on o.id = g.org_id
     order by o.name
  loop
    v_out := v_out || jsonb_build_array(jsonb_build_object(
      'org_id', r.id, 'name', r.name, 'currency', r.currency, 'start_date', r.start_date, 'week_start', r.week_start,
      'last_daily_at', r.last_daily_at, 'last_daily_day', r.last_daily_day, 'months_prepared_at', r.months_prepared_at,
      'growth_on', public._engine_switch_on(r.id, 'growth'),
      'earned_month', public._growth_month_earned(r.id),
      'open_alerts', coalesce((select jsonb_object_agg(x.kind, x.n) from (
                         select a.kind, count(*) as n from public.growth_alerts a
                          where a.org_id = r.id and a.closed_at is null and a.kind <> 'weekly_ready'
                          group by a.kind) x), '{}'::jsonb),
      'last_weekly', (select jsonb_build_object('week_start', w.week_start, 'week_end', w.week_end, 'state', w.state,
                                                'prepared_at', w.prepared_at, 'late_entries', w.late_entries)
                        from public.growth_weekly_reports w where w.org_id = r.id
                       order by w.week_start desc limit 1)));
  end loop;
  return v_out;
end;
$$;
comment on function public.platform_growth_list() is
  'specs/019 FR-045: the console''s Growth card, one row per clinic. Platform admins and the service role.';

create or replace function public.platform_growth_clinic(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_g public.growth_settings%rowtype;
  v_tz text;
  v_today date;
  v_defaults jsonb;
begin
  if not public._growth_console_ok() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  select * into v_g from public.growth_settings g where g.org_id = p_org;
  if v_tz is null or v_g.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_today := (now() at time zone v_tz)::date;
  v_defaults := coalesce((select s.value from public.platform_settings s where s.key = 'growth_thresholds'), '{}'::jsonb);
  return jsonb_build_object(
    'org_id', p_org,
    'today', v_today,
    'currency', (select coalesce(o.currency, 'EGP') from public.organizations o where o.id = p_org),
    'growth_on', public._engine_switch_on(p_org, 'growth'),
    'settings', jsonb_build_object(
      'start_date', v_g.start_date, 'start_set_at', v_g.start_set_at,
      'start_set_by', (select u.email from auth.users u where u.id = v_g.start_set_by),
      'week_start', v_g.week_start, 'last_daily_at', v_g.last_daily_at, 'last_daily_day', v_g.last_daily_day,
      'months_prepared_at', v_g.months_prepared_at),
    'thresholds', coalesce((select jsonb_agg(jsonb_build_object(
                                'key', d.key, 'default', d.value, 'clinic', v_g.thresholds -> d.key,
                                'effective', coalesce(v_g.thresholds -> d.key, d.value)) order by d.key)
                              from jsonb_each(v_defaults) d), '[]'::jsonb),
    'earned_month', public._growth_month_earned(p_org),
    'months', coalesce((select jsonb_agg(jsonb_build_object(
                           'month', m.month, 'kind', m.kind, 'part', m.part, 'amount_minor', m.amount_minor,
                           'people', m.people, 'still_counting', m.still_counting, 'prepared_at', m.prepared_at)
                           order by m.month desc, m.kind, m.part)
                         from public.growth_months m
                        where m.org_id = p_org and m.month >= (date_trunc('month', v_today) - interval '12 months')::date),
                       '[]'::jsonb),
    'alerts', coalesce((select jsonb_agg(jsonb_build_object(
                           'kind', a.kind, 'audience', a.audience, 'subject_key', a.subject_key,
                           'subject_label', a.subject_label, 'reason', a.reason, 'numbers', a.numbers,
                           'opened_day', a.opened_day, 'last_seen_day', a.last_seen_day, 'closed_at', a.closed_at,
                           'hidden_until', a.hidden_until) order by a.opened_day desc, a.kind)
                         from public.growth_alerts a
                        where a.org_id = p_org
                          and (a.closed_at is null or a.opened_day >= v_today - 30
                               or a.closed_at >= now() - interval '30 days')), '[]'::jsonb),
    'weekly', coalesce((select jsonb_agg(x.j order by x.week_start desc) from (
                           select w.week_start, jsonb_build_object(
                                    'week_start', w.week_start, 'week_end', w.week_end, 'state', w.state,
                                    'prepared_at', w.prepared_at, 'late_entries', w.late_entries,
                                    'earned_minor', (w.figures #>> '{earned,this}')::bigint,
                                    'earned_before_minor', (w.figures #>> '{earned,before}')::bigint) as j
                             from public.growth_weekly_reports w where w.org_id = p_org
                            order by w.week_start desc limit 12) x), '[]'::jsonb));
end;
$$;
comment on function public.platform_growth_clinic(uuid) is
  'specs/019 FR-045: the console''s clinic › Growth tab. Platform admins and the service role.';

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
  v_reason text;
  v_start date;
  v_week int;
  v_new jsonb;
  v_changed jsonb := '[]'::jsonb;
  e record;
  v_n numeric;
  v_max numeric;
begin
  if not public._growth_console_ok() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_org is null or p_changes is null or jsonb_typeof(p_changes) <> 'object' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select * into v_g from public.growth_settings g where g.org_id = p_org for update;
  if v_g.id is null then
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
      if v_start > (now() at time zone 'utc')::date + 1 or v_start < date '2020-01-01' then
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
  'specs/019 FR-046: the console sets a clinic''s Growth start date (with a reason), week start and thresholds; audited with old and new. Platform admins and the service role.';

create or replace function public.platform_growth_prepare(p_org uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_r jsonb;
begin
  if not public._growth_console_ok() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.growth_settings g where g.org_id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_r := public.growth_daily(p_org, true);
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values ((select auth.uid()), 'growth_prepare_now', p_org, jsonb_build_object('result', v_r));
  return v_r;
end;
$$;
comment on function public.platform_growth_prepare(uuid) is
  'specs/019 FR-045: the console''s Prepare now: the clinic''s daily Growth work at once (months, checks, the weekly report on the week''s first day); audited. Platform admins and the service role.';

revoke all on function public.platform_growth_list() from public, anon;
revoke all on function public.platform_growth_clinic(uuid) from public, anon;
revoke all on function public.platform_growth_set(uuid, jsonb) from public, anon;
revoke all on function public.platform_growth_prepare(uuid) from public, anon;
grant execute on function public.platform_growth_list() to authenticated, service_role;
grant execute on function public.platform_growth_clinic(uuid) to authenticated, service_role;
grant execute on function public.platform_growth_set(uuid, jsonb) to authenticated, service_role;
grant execute on function public.platform_growth_prepare(uuid) to authenticated, service_role;
