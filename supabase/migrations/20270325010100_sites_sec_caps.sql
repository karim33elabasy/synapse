-- Spec 024 T070 finding F2 (SEC-011, SEC-012): finite monthly caps, the view cap enforced, alerts at 80 % and 100 %.
--
-- * Platform defaults (applied where a site's own cap is null): 1,000 submissions and 200,000 page views per site per
--   month (`platform_settings.sites.submission_cap` / `view_cap`, set only where still null). New column
--   `sites.view_cap` (null = the default); the console raises it per site with platform_site_set {view_cap} (audited
--   `cap_changed` with kind views), like submission_cap.
-- * The view cap is enforced without a database call per page: the Worker counts visits in memory and flushes them with
--   the stats batch (site_stats_add); site_resolve (at most once a minute per site and data centre) returns the form as
--   closed when the month's views reach the cap, plus `vl`, the views left rounded down (so the KV pointer changes
--   rarely); the Worker closes the form / booking as soon as its own count since that pointer passes `vl`. Over the
--   cap the site stays up (pages are static and cached); the form and booking close; `/media/*` is not served to
--   obvious bots. Raising the cap reopens it at the next refresh (no stored state to undo).
-- * Alerts: site_stats_add checks the sites of each batch: at 80 % and 100 % of either cap one platform_audit row per
--   site, kind and month (`site_cap_80` / `site_cap_100`, detail {site_id, subdomain, kind, used, cap, month}), the
--   mechanism the console already uses for spending alerts (`spend_80` / `spend_100`); platform_sites lists them per
--   site (`alerts`) with `month_views`, `view_cap`, `views_cap`. No email.
-- Non-destructive: one column added, settings filled where null, helpers added, live functions patched by exact anchors.

alter table public.sites add column if not exists view_cap integer
  check (view_cap is null or view_cap between 1 and 100000000);

update public.platform_settings
   set value = value
     || jsonb_build_object('submission_cap', case when coalesce(jsonb_typeof(value -> 'submission_cap'), 'null') = 'null'
                                                  then to_jsonb(1000) else value -> 'submission_cap' end,
                           'view_cap', case when coalesce(jsonb_typeof(value -> 'view_cap'), 'null') = 'null'
                                            then to_jsonb(200000) else value -> 'view_cap' end)
 where key = 'sites';

create or replace function pg_temp.sec_patch(p_fn regprocedure, p_pairs text[][])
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
    if v_n <> 1 then
      raise exception '% anchor % found % times, expected 1 (sec)', p_fn, i, v_n;
    end if;
    v_def := replace(v_def, p_pairs[i][1], p_pairs[i][2]);
  end loop;
  execute v_def;
end;
$f$;

-- The built-in fallback of the settings carries the same defaults (used only when the settings row has no value).
select pg_temp.sec_patch('public._site_settings()'::regprocedure, array[
  array[$a$"submission_cap": null,$a$, $a$"submission_cap": 1000, "view_cap": 200000,$a$]]);

-- Helpers ------------------------------------------------------------------------------------------------------------
create or replace function public._site_view_cap(p_site uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(s.view_cap, (public._site_settings() ->> 'view_cap')::int) from public.sites s where s.id = p_site
$$;

create or replace function public._site_month_views(p_site uuid)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(d.visits), 0)::bigint
    from public.sites s join public.organizations o on o.id = s.org_id
    join public.site_daily_stats d on d.site_id = s.id
   where s.id = p_site
     and d.day >= (public._site_month_start(s.org_id) at time zone coalesce(o.timezone, 'UTC'))::date
$$;

-- 80 % / 100 % of either cap: one platform_audit row per site, kind, level and month. Returns the rows written.
create or replace function public._site_cap_alerts(p_site uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites;
  v_month timestamptz;
  v_kind text;
  v_used bigint;
  v_cap int;
  v_level int;
  v_n int := 0;
begin
  select * into s from public.sites x where x.id = p_site and x.deleted_at is null;
  if s.id is null then
    return 0;
  end if;
  v_month := public._site_month_start(s.org_id);
  foreach v_kind in array array['views', 'submissions'] loop
    if v_kind = 'views' then
      v_cap := public._site_view_cap(s.id);
      v_used := public._site_month_views(s.id);
    else
      v_cap := coalesce(s.submission_cap, (public._site_settings() ->> 'submission_cap')::int);
      v_used := (select count(*) from public.site_submissions x where x.site_id = s.id and x.created_at >= v_month);
    end if;
    continue when v_cap is null or v_cap < 1;
    foreach v_level in array array[80, 100] loop
      if v_used * 100 >= v_cap::bigint * v_level
         and not exists (select 1 from public.platform_audit a
                          where a.action = 'site_cap_' || v_level and a.at >= v_month
                            and a.detail ->> 'site_id' = s.id::text and a.detail ->> 'kind' = v_kind) then
        insert into public.platform_audit (admin_id, action, org_id, detail)
        values (null, 'site_cap_' || v_level, s.org_id,
                jsonb_build_object('site_id', s.id, 'subdomain', s.subdomain, 'kind', v_kind, 'used', v_used,
                                   'cap', v_cap, 'month', to_char(v_month, 'YYYY-MM')));
        v_n := v_n + 1;
      end if;
    end loop;
  end loop;
  return v_n;
end;
$$;

revoke all on function public._site_view_cap(uuid) from public, anon, authenticated;
revoke all on function public._site_month_views(uuid) from public, anon, authenticated;
revoke all on function public._site_cap_alerts(uuid) from public, anon, authenticated;

-- site_resolve: the form closes at the view cap; `vl` = views left (rounded down), `vo` = over ---------------------
select pg_temp.sec_patch('public.site_resolve(text)'::regprocedure, array[
  array[$a$  v_ab jsonb;
$a$,
        $a$  v_ab jsonb;
  v_vcap int;
  v_views bigint;
  v_over boolean := false;
  v_left bigint;
$a$],
  array[$a$  if s.state = 'live' and s.live_version is not null then
    -- Variant pairs$a$,
        $a$  -- T070 F2: the month's views against the view cap (the site stays up; the form and booking close).
  v_vcap := public._site_view_cap(s.id);
  if v_vcap is not null then
    v_views := public._site_month_views(s.id);
    v_over := v_views >= v_vcap;
    v_left := greatest(v_vcap - v_views, 0);
    v_left := case when v_left >= 10000 then v_left / 1000 * 1000
                   when v_left >= 1000 then v_left / 100 * 100
                   else v_left / 10 * 10 end;
  end if;
  if s.state = 'live' and s.live_version is not null then
    -- Variant pairs$a$],
  array[$a$'form', case when s.form_state = 'open' and s.state = 'live' then 'open' else 'closed' end,$a$,
        $a$'form', case when s.form_state = 'open' and s.state = 'live' and not v_over then 'open' else 'closed' end,
                            'vl', v_left, 'vo', v_over,$a$]]);

-- site_stats_add: the alerts of the sites in the batch ---------------------------------------------------------------
select pg_temp.sec_patch('public.site_stats_add(jsonb)'::regprocedure, array[
  array[$a$  v_n int := 0;
$a$,
        $a$  v_n int := 0;
  v_sites uuid[] := '{}';
  v_site uuid;
$a$],
  array[$a$    v_n := v_n + 1;
$a$,
        $a$    v_n := v_n + 1;
    v_sites := array_append(v_sites, s.id);
$a$],
  array[$a$  return v_n;
end;$a$,
        $a$  for v_site in select distinct x from unnest(v_sites) x loop
    perform public._site_cap_alerts(v_site);
  end loop;
  return v_n;
end;$a$]]);

-- platform_site_set: {view_cap} per site (null = the default), audited ----------------------------------------------
select pg_temp.sec_patch('public.platform_site_set(uuid,jsonb)'::regprocedure, array[
  array[$a$if k not in ('form_state', 'submission_cap', 'state', 'subdomain', 'reason') then$a$,
        $a$if k not in ('form_state', 'submission_cap', 'view_cap', 'state', 'subdomain', 'reason') then$a$],
  array[$a$  if p_patch ? 'state' then
$a$,
        $a$  if p_patch ? 'view_cap' then
    if jsonb_typeof(p_patch -> 'view_cap') = 'null' then
      v_cap := null;
    elsif jsonb_typeof(p_patch -> 'view_cap') = 'number'
          and (p_patch ->> 'view_cap') ~ '^[0-9]{1,9}$' and (p_patch ->> 'view_cap')::int between 1 and 100000000 then
      v_cap := (p_patch ->> 'view_cap')::int;
    else
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_cap is distinct from s.view_cap then
      update public.sites set view_cap = v_cap, updated_at = now() where id = s.id;
      insert into public.site_audit (org_id, site_id, admin_id, action, detail)
      values (s.org_id, s.id, v_admin, 'cap_changed',
              jsonb_build_object('kind', 'views', 'before', s.view_cap, 'after', v_cap, 'reason', v_reason));
      v_changed := v_changed || '["view_cap"]'::jsonb;
    end if;
  end if;

  if p_patch ? 'state' then
$a$]]);

-- platform_sites: views, the view cap and this month's cap alerts per site -----------------------------------------
select pg_temp.sec_patch('public.platform_sites()'::regprocedure, array[
  array[$a$'default_cap', cfg -> 'submission_cap',$a$,
        $a$'default_cap', cfg -> 'submission_cap',
    'default_view_cap', cfg -> 'view_cap',$a$],
  array[$a$               'created_at', s.created_at)$a$,
        $a$               'view_cap', s.view_cap,
               'views_cap', public._site_view_cap(s.id),
               'month_views', public._site_month_views(s.id),
               'alerts', (select coalesce(jsonb_agg(jsonb_build_object('action', a.action, 'at', a.at,
                                                                       'kind', a.detail ->> 'kind', 'used', a.detail -> 'used',
                                                                       'cap', a.detail -> 'cap') order by a.at desc), '[]'::jsonb)
                            from public.platform_audit a
                           where a.action in ('site_cap_80', 'site_cap_100') and a.detail ->> 'site_id' = s.id::text
                             and a.at >= public._site_month_start(s.org_id)),
               'created_at', s.created_at)$a$]]);
