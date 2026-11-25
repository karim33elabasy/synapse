-- Growth reports (specs/019, M7, US5): the clinic's daily Growth work (research R22).
--
--   _growth_daily_due(org, now)   the clinic's local time is 04:00 or later, today's work has not run, and either
--                                 the clinic has no connected ad account, or 018's pull ended today (ad_settings.
--                                 last_pull_at on today's clinic date), or it is 06:00 or later.
--   growth_daily(org, force)      once per clinic day (or now, with force: the console's "Prepare now", M10):
--                                 growth_prepare_months(org), growth_checks(org, yesterday), and on the week's first
--                                 day (growth_settings.week_start) growth_weekly_prepare(org, the week before) — called
--                                 only once M9 exists (to_regprocedure), and also for a switched-off clinic (it writes
--                                 a `clinic_off` report, R21). Months and checks run only when the clinic's `growth`
--                                 switch is on and its licence can write. Each step in its own block: a failure writes
--                                 one platform_audit `growth_error` an hour and the other steps still run.
--                                 growth_settings.last_daily_at / last_daily_day record the run. Server only.
--   growth_late_entries()         a stub returning 0; M9 (20270105100800_growth_weekly) replaces it.
--   growth_tick()                 anchor patch, marker `(growth) daily`: after 018's blocks, up to 20 clinics whose
--                                 daily work is due, oldest run first.
-- growth_nightly's part (life rules, flags, late entries, the `wa_health` engine call) is
-- 20270105100610_growth_nightly.sql.
--
-- Additive only: functions (create or replace) and an anchor patch of growth_tick (raises when the anchor is not
-- found exactly once, skips when already applied). No drop, delete or truncate. Safe to run again. Needs M1–M6.

create or replace function public._growth_daily_due(p_org uuid, p_now timestamptz default now())
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  with z as (
    select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') as tz from public.organizations o where o.id = p_org),
  l as (select (p_now at time zone z.tz) as local_now, (p_now at time zone z.tz)::date as today, z.tz from z)
  select coalesce((
    select l.local_now::time >= time '04:00'
       and (g.last_daily_day is null or g.last_daily_day < l.today)
       and (l.local_now::time >= time '06:00'
            or not exists (select 1 from public.ad_settings s where s.org_id = p_org and s.deleted_at is null
                              and s.mode in ('live', 'sample') and s.state = 'connected')
            or exists (select 1 from public.ad_settings s where s.org_id = p_org and s.deleted_at is null
                          and s.last_pull_at is not null and (s.last_pull_at at time zone l.tz)::date = l.today))
      from l join public.growth_settings g on g.org_id = p_org), false)
$$;
comment on function public._growth_daily_due(uuid, timestamptz) is
  'specs/019 R22: whether the clinic''s daily Growth work is due now. Server only.';

create or replace function public.growth_late_entries()
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select 0
$$;
comment on function public.growth_late_entries() is
  'specs/019 M7 stub; M9 (growth_weekly) counts the entries that arrived after each weekly report was prepared.';

create or replace function public.growth_daily(p_org uuid, p_force boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_tz text;
  v_today date;
  v_week smallint;
  v_on boolean;
  v_out jsonb;
  v_r jsonb;
begin
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  if v_tz is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if not coalesce(p_force, false) and not public._growth_daily_due(p_org, now()) then
    return jsonb_build_object('skipped', 'not_due');
  end if;
  v_today := (now() at time zone v_tz)::date;
  select g.week_start into v_week from public.growth_settings g where g.org_id = p_org;
  v_on := public._engine_switch_on(p_org, 'growth')
          and coalesce((public._licence_compute(p_org, now())).can_write, false);
  v_out := jsonb_build_object('day', v_today, 'on', v_on);

  if v_on then
    begin
      v_out := v_out || jsonb_build_object('months', public.growth_prepare_months(p_org));
    exception when others then
      perform public._growth_error(p_org, 'growth_daily_months', sqlstate, sqlerrm);
      v_out := v_out || jsonb_build_object('months', 'failed');
    end;
    begin
      v_out := v_out || jsonb_build_object('checks', public.growth_checks(p_org, v_today - 1));
    exception when others then
      perform public._growth_error(p_org, 'growth_daily_checks', sqlstate, sqlerrm);
      v_out := v_out || jsonb_build_object('checks', 'failed');
    end;
  end if;

  if v_week is not null and extract(isodow from v_today)::int = v_week
     and to_regprocedure('public.growth_weekly_prepare(uuid,date)') is not null then
    begin
      execute 'select to_jsonb(public.growth_weekly_prepare($1, $2))' into v_r using p_org, v_today - 7;
      v_out := v_out || jsonb_build_object('weekly', v_r);
    exception when others then
      perform public._growth_error(p_org, 'growth_daily_weekly', sqlstate, sqlerrm);
      v_out := v_out || jsonb_build_object('weekly', 'failed');
    end;
  end if;

  update public.growth_settings set last_daily_at = now(), last_daily_day = v_today, updated_at = now()
   where org_id = p_org;
  return v_out;
end;
$$;
comment on function public.growth_daily(uuid, boolean) is
  'specs/019 R22: the clinic''s daily Growth work (months, alerts, and the weekly report on the week''s first day). Server only.';

revoke all on function public._growth_daily_due(uuid, timestamptz) from public, anon, authenticated;
revoke all on function public.growth_late_entries() from public, anon, authenticated;
revoke all on function public.growth_daily(uuid, boolean) from public, anon, authenticated;
grant execute on function public.growth_daily(uuid, boolean) to service_role;

-- growth_tick: the daily work of up to 20 due clinics a minute, after 018's blocks.
do $mig$
declare
  v_def text := pg_get_functiondef('public.growth_tick()'::regprocedure);
  v_anchor text := E'  end;\nend;';
begin
  if v_def like '%(growth) daily%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'growth_tick anchor not found exactly once (growth)';
  end if;
  execute replace(v_def, v_anchor, $a$  end;
  -- (growth) daily: the Growth work of up to 20 clinics whose day is due, oldest run first (specs/019 R22).
  begin
    perform public.growth_daily(g.org_id, false)
       from (select x.org_id from public.growth_settings x
              where public._growth_daily_due(x.org_id, now())
              order by x.last_daily_at nulls first, x.org_id
              limit 20) g;
  exception when others then
    perform public._growth_error(null, 'growth_tick', sqlstate, sqlerrm);
  end;
end;$a$);
end;
$mig$;
