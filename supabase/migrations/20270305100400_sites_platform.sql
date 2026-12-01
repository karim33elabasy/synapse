-- Spec 024, T027: platform functions for the admin console Sites tab (US11). Non-destructive.
-- (The limits and the cap of T027 live inside site_form_submit, 20270305100300_sites_form.)
--
-- platform_sites() → every site for the console; platform_site_set(p_site, p_patch) (form_state, submission_cap,
-- state, subdomain); platform_site_reserved(p_name, p_on) (a name is switched off, never removed). Each needs a real
-- platform admin (is_platform_admin(), the service role is refused) and writes site_audit and platform_audit.

create or replace function public.platform_sites()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public._site_settings();
begin
  if (select auth.uid()) is null or not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return jsonb_build_object(
    'root_domain', cfg ->> 'root_domain',
    'default_cap', cfg -> 'submission_cap',
    'reserved', (select coalesce(jsonb_agg(r.name order by r.name), '[]'::jsonb) from public.site_reserved_names r
                 where r.is_active),
    'sites', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', s.id, 'org_id', s.org_id, 'org_name', o.name, 'subdomain', s.subdomain, 'state', s.state,
               'live_version', s.live_version, 'form_state', s.form_state, 'submission_cap', s.submission_cap,
               'cap', coalesce(s.submission_cap, (cfg ->> 'submission_cap')::int),
               'month_submissions', (select count(*) from public.site_submissions x where x.site_id = s.id
                                       and x.created_at >= (date_trunc('month', now() at time zone o.timezone)
                                                            at time zone o.timezone)),
               'visits_30d', coalesce((select sum(d.visits) from public.site_daily_stats d
                                       where d.site_id = s.id and d.day > current_date - 30), 0),
               'refused_30d', coalesce((select sum(d.refused) from public.site_daily_stats d
                                        where d.site_id = s.id and d.day > current_date - 30), 0),
               'last_published_at', (select max(v.published_at) from public.site_versions v where v.site_id = s.id),
               'audit', (select coalesce(jsonb_agg(jsonb_build_object('action', a.action, 'at', a.at, 'detail', a.detail,
                                                                      'by_member', a.actor_member_id, 'by_admin', a.admin_id)
                                                   order by a.at desc), '[]'::jsonb)
                         from (select * from public.site_audit y where y.site_id = s.id order by y.at desc limit 20) a),
               'created_at', s.created_at)
             order by o.name, s.subdomain)
      from public.sites s join public.organizations o on o.id = s.org_id
      where s.deleted_at is null), '[]'::jsonb));
end;
$$;

create or replace function public.platform_site_set(p_site uuid, p_patch jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_admin uuid := (select auth.uid());
  s public.sites;
  v_val text;
  v_cap int;
  v_name text;
  v_changed jsonb := '[]'::jsonb;
  k text;
begin
  if v_admin is null or not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_site is null or jsonb_typeof(p_patch) is distinct from 'object' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  for k in select jsonb_object_keys(p_patch) loop
    if k not in ('form_state', 'submission_cap', 'state', 'subdomain', 'reason') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end loop;
  if char_length(p_patch ->> 'reason') > 300 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select * into s from public.sites x where x.id = p_site and x.deleted_at is null for update;
  if s.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;

  if p_patch ? 'form_state' then
    v_val := p_patch ->> 'form_state';
    if v_val not in ('open', 'closed_admin') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_val is distinct from s.form_state then
      update public.sites set form_state = v_val, updated_at = now() where id = s.id;
      insert into public.site_audit (org_id, site_id, admin_id, action, detail)
      values (s.org_id, s.id, v_admin, case when v_val = 'open' then 'form_reopened' else 'form_closed_admin' end,
              jsonb_build_object('before', s.form_state, 'after', v_val, 'reason', p_patch ->> 'reason'));
      v_changed := v_changed || '["form_state"]'::jsonb;
    end if;
  end if;

  if p_patch ? 'submission_cap' then
    if jsonb_typeof(p_patch -> 'submission_cap') = 'null' then
      v_cap := null;
    elsif jsonb_typeof(p_patch -> 'submission_cap') = 'number'
          and (p_patch ->> 'submission_cap') ~ '^[0-9]{1,7}$' and (p_patch ->> 'submission_cap')::int <= 1000000 then
      v_cap := (p_patch ->> 'submission_cap')::int;
    else
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_cap is distinct from s.submission_cap then
      update public.sites set submission_cap = v_cap, updated_at = now() where id = s.id;
      insert into public.site_audit (org_id, site_id, admin_id, action, detail)
      values (s.org_id, s.id, v_admin, 'cap_changed',
              jsonb_build_object('before', s.submission_cap, 'after', v_cap, 'reason', p_patch ->> 'reason'));
      v_changed := v_changed || '["submission_cap"]'::jsonb;
    end if;
  end if;

  if p_patch ? 'state' then
    v_val := p_patch ->> 'state';
    if v_val not in ('live', 'taken_down') or (v_val = 'live' and s.live_version is null) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_val is distinct from s.state then
      update public.sites set state = v_val, updated_at = now() where id = s.id;
      insert into public.site_audit (org_id, site_id, admin_id, action, detail)
      values (s.org_id, s.id, v_admin, case when v_val = 'taken_down' then 'taken_down' else 'restored' end,
              jsonb_build_object('before', s.state, 'after', v_val, 'reason', p_patch ->> 'reason'));
      v_changed := v_changed || '["state"]'::jsonb;
    end if;
  end if;

  if p_patch ? 'subdomain' then
    v_name := public._site_check_subdomain(p_patch ->> 'subdomain', s.id);
    if v_name is distinct from s.subdomain then
      update public.sites set subdomain = v_name, updated_at = now() where id = s.id;
      insert into public.site_audit (org_id, site_id, admin_id, action, detail)
      values (s.org_id, s.id, v_admin, 'subdomain_changed',
              jsonb_build_object('before', s.subdomain, 'after', v_name, 'reason', p_patch ->> 'reason'));
      v_changed := v_changed || '["subdomain"]'::jsonb;
    end if;
  end if;

  if jsonb_array_length(v_changed) > 0 then
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (v_admin, 'site_set', s.org_id,
            jsonb_build_object('site_id', s.id, 'changed', v_changed, 'patch', p_patch));
  end if;
  return jsonb_build_object('changed', v_changed);
end;
$$;

create or replace function public.platform_site_reserved(p_name text, p_on boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_admin uuid := (select auth.uid());
  v text := lower(btrim(coalesce(p_name, '')));
begin
  if v_admin is null or not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v !~ '^[a-z0-9-]{1,40}$' or p_on is null then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  insert into public.site_reserved_names (name, is_active) values (v, p_on)
  on conflict (name) do update set is_active = excluded.is_active;
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (v_admin, 'site_reserved_set', null, jsonb_build_object('name', v, 'on', p_on));
end;
$$;

revoke all on function public.platform_sites() from public, anon;
revoke all on function public.platform_site_set(uuid, jsonb) from public, anon;
revoke all on function public.platform_site_reserved(text, boolean) from public, anon;
grant execute on function public.platform_sites() to authenticated;
grant execute on function public.platform_site_set(uuid, jsonb) to authenticated;
grant execute on function public.platform_site_reserved(text, boolean) to authenticated;
