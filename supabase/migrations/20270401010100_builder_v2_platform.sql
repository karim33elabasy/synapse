-- Spec 025 Phase A: platform controls and the clinic storage quota. Non-destructive (new table, new functions,
-- `create or replace` of platform_site_set / platform_sites / site_media_quota with the same signatures, one
-- platform setting added if missing). No DELETE / DROP / TRUNCATE.
--
--   * platform_site_set {custom_code: on|off, credit_footer: on|light|off, palette_locked: bool, colors: {…}} with a
--     reason (credit_footer and custom_code need one); written to `sites.settings` / `sites.theme`, audited in
--     site_audit (settings_changed, by the admin) and platform_audit (site_set). Defaults: custom code ON, credit ON.
--   * Storage: one limit per clinic for every upload (site media, bill photos, brand, others): 100 MB by default
--     (`platform_settings.storage.limit_bytes`), a per-clinic override only from the console (`platform_org_set`,
--     audited). `org_storage_usage(org)` reports used / limit by kind; `site_media_quota` (the editor's signed upload,
--     asked before the URL is issued and again when the bytes arrive) refuses with `quota` over the limit; the
--     Supabase Storage buckets get a restrictive insert policy in 20270401010300 (applied separately).

insert into public.platform_settings (key, value) values ('storage', '{"limit_bytes": 104857600}'::jsonb)
on conflict (key) do nothing;

create table if not exists public.org_storage_limits (
  org_id      uuid primary key references public.organizations (id),
  limit_bytes bigint not null check (limit_bytes between 1048576 and 107374182400),
  reason      text check (char_length(reason) <= 300),
  set_by      uuid,
  set_at      timestamptz not null default now()
);
alter table public.org_storage_limits enable row level security;
revoke all on public.org_storage_limits from anon, authenticated;

create or replace function public._org_storage_limit(p_org uuid)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select l.limit_bytes from public.org_storage_limits l where l.org_id = p_org),
                  (select (s.value ->> 'limit_bytes')::bigint from public.platform_settings s where s.key = 'storage'),
                  104857600)
$$;

-- Bytes stored by a clinic, by kind: R2 site media (site_images) and the Supabase Storage buckets until they move to R2.
create or replace function public._org_storage_used(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with media as (
    select coalesce(sum(i.bytes), 0)::bigint as b from public.site_images i where i.org_id = p_org and i.deleted_at is null
  ), objs as (
    select o.bucket_id, (storage.foldername(o.name))[2] as folder, coalesce((o.metadata ->> 'size')::bigint, 0) as b
      from storage.objects o
     where o.bucket_id in ('clinic-files', 'clinic-brand') and (storage.foldername(o.name))[1] = p_org::text
  )
  select jsonb_build_object(
    'site_media', (select b from media),
    'bill_photos', (select coalesce(sum(b), 0) from objs where bucket_id = 'clinic-files' and folder = 'expenses'),
    'brand', (select coalesce(sum(b), 0) from objs where bucket_id = 'clinic-brand'),
    'other', (select coalesce(sum(b), 0) from objs where bucket_id = 'clinic-files' and folder is distinct from 'expenses'),
    'total', (select b from media) + (select coalesce(sum(b), 0) from objs))
$$;

/** Used and limit for a clinic: its members (any role), the platform console. */
create or replace function public.org_storage_usage(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  u jsonb;
  l bigint;
begin
  if p_org is null or (select auth.uid()) is null
     or not (p_org in (select t.x from public.my_org_ids() as t(x)) or public.is_platform_admin()) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  u := public._org_storage_used(p_org);
  l := public._org_storage_limit(p_org);
  return u || jsonb_build_object('limit', l, 'left', greatest(l - (u ->> 'total')::bigint, 0),
                                 'over', (u ->> 'total')::bigint >= l);
end;
$$;

/** Refuses (`quota`) when `p_bytes` more would pass the clinic's limit. */
create or replace function public._org_storage_check(p_org uuid, p_bytes bigint)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if ((public._org_storage_used(p_org) ->> 'total')::bigint + greatest(coalesce(p_bytes, 0), 0)) > public._org_storage_limit(p_org) then
    raise exception 'quota' using errcode = 'P0001';
  end if;
end;
$$;

/** For the Storage insert policy: may this folder's clinic add a file? (Its size is not known there: used < limit.) */
create or replace function public.org_storage_ok(p_folder text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_org uuid;
begin
  if coalesce(p_folder, '') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return true; -- not a clinic folder: the bucket's own policies decide
  end if;
  v_org := p_folder::uuid;
  return (public._org_storage_used(v_org) ->> 'total')::bigint < public._org_storage_limit(v_org);
end;
$$;

-- The editor's upload: 5 MB per picture and the clinic's storage limit (replaces 300 files / 300 MB per site).
create or replace function public.site_media_quota(p_org uuid, p_bytes integer)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
  l jsonb := public._site_editor_limits();
  v_n int;
  v_b bigint;
begin
  if p_bytes is null or p_bytes < 1 or p_bytes > (l ->> 'media_max_bytes')::int then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  perform public._org_storage_check(p_org, p_bytes);
  select count(*), coalesce(sum(i.bytes), 0) into v_n, v_b
    from public.site_images i where i.site_id = s.id and i.deleted_at is null;
  return jsonb_build_object('subdomain', s.subdomain, 'site_id', s.id, 'files', v_n, 'bytes', v_b,
                            'storage', public.org_storage_usage(p_org));
end;
$$;

create or replace function public.platform_org_set(p_org uuid, p_patch jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_admin uuid := (select auth.uid());
  v_reason text := nullif(btrim(coalesce(p_patch ->> 'reason', '')), '');
  v_before bigint;
  v_after bigint;
  k text;
begin
  if v_admin is null or not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_org is null or jsonb_typeof(p_patch) is distinct from 'object'
     or not exists (select 1 from public.organizations o where o.id = p_org) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  for k in select jsonb_object_keys(p_patch) loop
    if k not in ('storage_limit_bytes', 'reason') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end loop;
  if coalesce(char_length(v_reason), 0) < 3 or char_length(v_reason) > 300 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  if p_patch ? 'storage_limit_bytes' then
    select l.limit_bytes into v_before from public.org_storage_limits l where l.org_id = p_org;
    if jsonb_typeof(p_patch -> 'storage_limit_bytes') = 'null' then
      -- null = back to the platform default (the row stays, holding the default, for the audit trail).
      v_after := null;
      update public.org_storage_limits l set limit_bytes = (select (s.value ->> 'limit_bytes')::bigint from public.platform_settings s
                                                            where s.key = 'storage'), reason = v_reason, set_by = v_admin, set_at = now()
       where l.org_id = p_org;
    elsif jsonb_typeof(p_patch -> 'storage_limit_bytes') = 'number' and (p_patch ->> 'storage_limit_bytes') ~ '^[0-9]{7,12}$' then
      v_after := (p_patch ->> 'storage_limit_bytes')::bigint;
      insert into public.org_storage_limits (org_id, limit_bytes, reason, set_by)
      values (p_org, v_after, v_reason, v_admin)
      on conflict (org_id) do update set limit_bytes = excluded.limit_bytes, reason = excluded.reason, set_by = excluded.set_by, set_at = now();
    else
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (v_admin, 'org_set', p_org, jsonb_build_object('storage_limit_bytes', jsonb_build_object('before', v_before, 'after', v_after),
                                                          'reason', v_reason));
  end if;
  return public.org_storage_usage(p_org);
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
  v_reason text;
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
    if k not in ('form_state', 'submission_cap', 'view_cap', 'state', 'subdomain', 'reason',
                 'custom_code', 'credit_footer', 'palette_locked', 'colors') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end loop;
  v_reason := nullif(btrim(coalesce(p_patch ->> 'reason', '')), '');
  if char_length(v_reason) > 300 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if (p_patch ? 'state' or p_patch ? 'subdomain' or p_patch ? 'credit_footer' or p_patch ? 'custom_code')
     and coalesce(char_length(v_reason), 0) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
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
              jsonb_build_object('before', s.form_state, 'after', v_val, 'reason', v_reason));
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
              jsonb_build_object('before', s.submission_cap, 'after', v_cap, 'reason', v_reason));
      v_changed := v_changed || '["submission_cap"]'::jsonb;
    end if;
  end if;

  if p_patch ? 'view_cap' then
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
    v_val := p_patch ->> 'state';
    if v_val = 'live' and s.live_version is null then
      v_val := 'draft';
    end if;
    if v_val not in ('live', 'draft', 'taken_down') or (v_val = 'draft' and s.live_version is not null) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_val is distinct from s.state then
      update public.sites set state = v_val, updated_at = now() where id = s.id;
      insert into public.site_audit (org_id, site_id, admin_id, action, detail)
      values (s.org_id, s.id, v_admin, case when v_val = 'taken_down' then 'taken_down' else 'restored' end,
              jsonb_build_object('before', s.state, 'after', v_val, 'reason', v_reason));
      v_changed := v_changed || '["state"]'::jsonb;
    end if;
  end if;

  if p_patch ? 'subdomain' then
    v_name := public._site_check_subdomain(p_patch ->> 'subdomain', s.id);
    if v_name is distinct from s.subdomain then
      update public.sites set subdomain = v_name, updated_at = now() where id = s.id;
      insert into public.site_audit (org_id, site_id, admin_id, action, detail)
      values (s.org_id, s.id, v_admin, 'subdomain_changed',
              jsonb_build_object('before', s.subdomain, 'after', v_name, 'reason', v_reason));
      v_changed := v_changed || '["subdomain"]'::jsonb;
    end if;
  end if;

  -- Spec 025: platform switches kept in sites.settings (the renderer reads them; the clinic cannot change them).
  foreach k in array array['custom_code', 'credit_footer', 'palette_locked'] loop
    if not (p_patch ? k) then
      continue;
    end if;
    if (k = 'custom_code' and coalesce(p_patch ->> k, '') not in ('on', 'off'))
       or (k = 'credit_footer' and coalesce(p_patch ->> k, '') not in ('on', 'light', 'off'))
       or (k = 'palette_locked' and jsonb_typeof(p_patch -> k) is distinct from 'boolean') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if (s.settings -> k) is distinct from (p_patch -> k) then
      update public.sites set settings = settings || jsonb_build_object(k, p_patch -> k), updated_at = now()
       where id = s.id returning * into s;
      insert into public.site_audit (org_id, site_id, admin_id, action, detail)
      values (s.org_id, s.id, v_admin, 'settings_changed',
              jsonb_build_object('what', k, 'after', p_patch -> k, 'reason', v_reason));
      v_changed := v_changed || jsonb_build_array(k);
    end if;
  end loop;

  -- Agency mode: the platform sets the clinic's brand colours (and may lock them with palette_locked).
  if p_patch ? 'colors' then
    if jsonb_typeof(p_patch -> 'colors') is distinct from 'object' or exists (
         select 1 from jsonb_each(p_patch -> 'colors') c
          where c.key not in ('primary', 'accent', 'text', 'muted', 'bg', 'surface', 'soft', 'success', 'danger')
             or jsonb_typeof(c.value) <> 'string' or (c.value #>> '{}') !~ '^#[0-9a-fA-F]{6}$') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    update public.sites set theme = theme || jsonb_build_object('colors', p_patch -> 'colors'), draft_rev = draft_rev + 1,
                            updated_at = now() where id = s.id;
    insert into public.site_audit (org_id, site_id, admin_id, action, detail)
    values (s.org_id, s.id, v_admin, 'settings_changed',
            jsonb_build_object('what', 'colors', 'before', s.theme -> 'colors', 'after', p_patch -> 'colors', 'reason', v_reason));
    v_changed := v_changed || '["colors"]'::jsonb;
  end if;

  if jsonb_array_length(v_changed) > 0 then
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (v_admin, 'site_set', s.org_id,
            jsonb_build_object('site_id', s.id, 'changed', v_changed, 'patch', p_patch));
  end if;
  return jsonb_build_object('changed', v_changed);
end;
$$;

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
    'default_view_cap', cfg -> 'view_cap',
    'default_storage_limit', (select (x.value ->> 'limit_bytes')::bigint from public.platform_settings x where x.key = 'storage'),
    'reserved', (select coalesce(jsonb_agg(r.name order by r.name), '[]'::jsonb) from public.site_reserved_names r
                 where r.is_active),
    'sites', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', s.id, 'org_id', s.org_id, 'org_name', o.name, 'subdomain', s.subdomain, 'state', s.state,
               'live_version', s.live_version, 'form_state', s.form_state, 'submission_cap', s.submission_cap,
               'cap', coalesce(s.submission_cap, (cfg ->> 'submission_cap')::int),
               'month_submissions', (select count(*) from public.site_submissions x where x.site_id = s.id
                                       and x.created_at >= public._site_month_start(s.org_id)),
               'month_visits', coalesce((select sum(d.visits) from public.site_daily_stats d where d.site_id = s.id
                                           and d.day >= (public._site_month_start(s.org_id) at time zone coalesce(o.timezone, 'UTC'))::date), 0),
               'month_form_opens', coalesce((select sum(d.form_opens) from public.site_daily_stats d where d.site_id = s.id
                                               and d.day >= (public._site_month_start(s.org_id) at time zone coalesce(o.timezone, 'UTC'))::date), 0),
               'visits_30d', coalesce((select sum(d.visits) from public.site_daily_stats d
                                       where d.site_id = s.id and d.day > current_date - 30), 0),
               'refused_30d', coalesce((select sum(d.refused) from public.site_daily_stats d
                                        where d.site_id = s.id and d.day > current_date - 30), 0),
               'last_published_at', (select max(v.published_at) from public.site_versions v where v.site_id = s.id),
               'audit', (select coalesce(jsonb_agg(jsonb_build_object('action', a.action, 'at', a.at, 'detail', a.detail,
                                                                      'by_member', a.actor_member_id, 'by_admin', a.admin_id)
                                                   order by a.at desc), '[]'::jsonb)
                         from (select * from public.site_audit y where y.site_id = s.id order by y.at desc limit 20) a),
               'view_cap', s.view_cap,
               'views_cap', public._site_view_cap(s.id),
               'month_views', public._site_month_views(s.id),
               'alerts', (select coalesce(jsonb_agg(jsonb_build_object('action', a.action, 'at', a.at,
                                                                       'kind', a.detail ->> 'kind', 'used', a.detail -> 'used',
                                                                       'cap', a.detail -> 'cap') order by a.at desc), '[]'::jsonb)
                            from public.platform_audit a
                           where a.action in ('site_cap_80', 'site_cap_100') and a.detail ->> 'site_id' = s.id::text
                             and a.at >= public._site_month_start(s.org_id)),
               -- spec 025
               'custom_code', coalesce(s.settings ->> 'custom_code', 'on'),
               'credit_footer', coalesce(s.settings ->> 'credit_footer', 'on'),
               'palette_locked', coalesce((s.settings ->> 'palette_locked')::boolean, false),
               'storage', public._org_storage_used(s.org_id) || jsonb_build_object('limit', public._org_storage_limit(s.org_id)),
               'created_at', s.created_at)
             order by o.name, s.subdomain)
      from public.sites s join public.organizations o on o.id = s.org_id
      where s.deleted_at is null), '[]'::jsonb));
end;
$$;

revoke all on function public._org_storage_limit(uuid) from public, anon, authenticated;
revoke all on function public._org_storage_used(uuid) from public, anon, authenticated;
revoke all on function public._org_storage_check(uuid, bigint) from public, anon, authenticated;
revoke all on function public.org_storage_usage(uuid) from public, anon;
revoke all on function public.platform_org_set(uuid, jsonb) from public, anon;
grant execute on function public.org_storage_usage(uuid) to authenticated;
grant execute on function public.platform_org_set(uuid, jsonb) to authenticated;
grant execute on function public.org_storage_ok(text) to authenticated;
