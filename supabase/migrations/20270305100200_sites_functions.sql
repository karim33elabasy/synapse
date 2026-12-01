-- Spec 024, T015: site functions (contracts/sql-functions.md). Non-destructive (create or replace, upserts).
--
-- Internal (no grants): _site_settings, _site_host_label, _site_lang_map, _site_data, _site_pages_snapshot,
--   _site_page_code, _site_check_subdomain, _site_audit, _site_for_member.
-- Member (authenticated, each checks has_permission): site_get, site_templates_list, site_create, site_set_languages,
--   site_apply_template, site_publish_begin, site_publish_commit, site_rollback.
-- Public (service role only, called by the Edge Function `sites-public`): site_resolve, site_stats_add,
--   sites_secret_ok. The org is always resolved from the host name, never taken from the caller (SEC-002).
-- Seed: site_templates general, dental, landing_offer (section JSON v1, contracts/section-schema.md).
-- Refusals: not_allowed, needs_site, name_taken, name_reserved, name_invalid, version_conflict, plus site_exists,
--   not_found, invalid_value.

-- Internal helpers ---------------------------------------------------------------------------------------------------
create or replace function public._site_settings()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select '{"root_domain": "bondxtech.com", "submission_cap": null, "rate_ip_per_min": 5, "rate_ip_per_day": 30,
           "rate_phone_per_day": 3, "rate_site_per_hour": 120, "min_seconds": 3}'::jsonb
         || coalesce((select s.value from public.platform_settings s where s.key = 'sites'), '{}'::jsonb)
$$;

-- `<label>.<root_domain>` → label, else null. Port and a trailing dot are ignored; anything else is refused.
create or replace function public._site_host_label(p_host text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_root text := lower(public._site_settings() ->> 'root_domain');
  v_host text := lower(btrim(coalesce(p_host, '')));
  v_label text;
begin
  if char_length(v_host) > 120 then
    return null;
  end if;
  v_host := regexp_replace(regexp_replace(v_host, ':[0-9]{1,5}$', ''), '\.$', '');
  if right(v_host, char_length(v_root) + 1) <> '.' || v_root then
    return null;
  end if;
  v_label := left(v_host, char_length(v_host) - char_length(v_root) - 1);
  if v_label !~ '^[a-z0-9]([a-z0-9-]{1,38})[a-z0-9]$' or v_label ~ '--' then
    return null;
  end if;
  return v_label;
end;
$$;

-- A name per language: the base name under the default language, then every translation the site shows.
create or replace function public._site_lang_map(p_default text, p_langs text[], p_name text, p_i18n jsonb)
returns jsonb
language sql
immutable
security definer
set search_path = ''
as $$
  select jsonb_build_object(p_default, p_name)
         || coalesce((select jsonb_object_agg(e.key, e.value)
                      from jsonb_each(case when jsonb_typeof(p_i18n) = 'object' then p_i18n else '{}'::jsonb end) e
                      where e.key = any (p_langs) and jsonb_typeof(e.value) = 'string'
                        and btrim(e.value #>> '{}') <> ''
                        and not (e.key = p_default and nullif(btrim(p_name), '') is not null)), '{}'::jsonb)
$$;

-- The clinic data a site shows: only active, not deleted, shown_online rows; prices only when the site allows them.
create or replace function public._site_data(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites;
  o public.organizations;
  v_langs text[];
  v_prices boolean;
  v_today date;
begin
  select * into s from public.sites x where x.org_id = p_org and x.deleted_at is null;
  select * into o from public.organizations x where x.id = p_org;
  if o.id is null then
    return null;
  end if;
  v_langs := array[coalesce(s.default_lang, 'ar')] || coalesce(s.extra_langs, '{}'::text[]);
  v_prices := coalesce((s.settings ->> 'show_prices')::boolean, false);
  v_today := (now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo'))::date;
  return jsonb_build_object(
    'clinic', jsonb_build_object(
      'name', o.name,
      'logo_path', nullif(o.brand ->> 'logo_path', ''),
      'phone', coalesce(nullif(s.settings ->> 'phone', ''), nullif(o.brand ->> 'phone', ''),
                        (select nullif(b.phone, '') from public.branches b
                          where b.org_id = p_org and b.is_active and nullif(b.phone, '') is not null
                          order by b.created_at, b.id limit 1)),
      'whatsapp', nullif(s.settings ->> 'whatsapp', ''),
      'address', nullif(o.brand ->> 'address', ''),
      'currency', o.currency,
      'timezone', o.timezone),
    'branches', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', b.id, 'name', b.name, 'address', nullif(b.address, ''), 'phone', nullif(b.phone, ''),
               'hours', coalesce((
                 select jsonb_agg(jsonb_build_object('weekday', h.weekday, 'from', h.f, 'to', h.t) order by h.weekday)
                 from (select p.weekday, min(p.starts) f, max(p.ends) t
                       from public.doctor_periods p
                       join public.doctor_schedules sc on sc.id = p.schedule_id and sc.deleted_at is null
                        and sc.valid_from <= v_today and (sc.valid_to is null or sc.valid_to >= v_today)
                       join public.doctors d on d.id = p.doctor_id and d.org_id = p_org and d.is_active
                        and d.deleted_at is null and d.shown_online
                       where p.org_id = p_org and p.branch_id = b.id and p.deleted_at is null
                       group by p.weekday) h), '[]'::jsonb))
             order by b.created_at, b.id)
      from public.branches b where b.org_id = p_org and b.is_active), '[]'::jsonb),
    'specialties', coalesce((
      select jsonb_agg(jsonb_build_object('id', dp.id, 'name', public._site_lang_map(v_langs[1], v_langs, dp.name, dp.name_i18n))
                       order by dp.name, dp.id)
      from public.departments dp
      where dp.org_id = p_org and dp.is_active and dp.deleted_at is null
        and (exists (select 1 from public.doctors d where d.department_id = dp.id and d.is_active and d.deleted_at is null
                     and d.shown_online)
             or exists (select 1 from public.catalog_items c where c.department_id = dp.id and c.is_active
                        and c.deleted_at is null and c.shown_online and c.kind in ('service', 'course')))), '[]'::jsonb),
    'doctors', coalesce((
      select jsonb_agg(jsonb_build_object('id', d.id, 'name', public._site_lang_map(v_langs[1], v_langs, d.name, d.name_i18n),
                                          'title', d.title, 'specialty_id', d.department_id, 'gender', d.gender,
                                          'branch_ids', d.branch_ids)
                       order by d.name, d.id)
      from public.doctors d
      where d.org_id = p_org and d.is_active and d.deleted_at is null and d.shown_online), '[]'::jsonb),
    'services', coalesce((
      select jsonb_agg(jsonb_build_object('id', c.id, 'name', public._site_lang_map(v_langs[1], v_langs, c.name, c.name_i18n),
                                          'specialty_id', c.department_id, 'duration_min', c.duration_min)
                       || case when v_prices and c.default_price_minor is not null
                               then jsonb_build_object('price_minor', c.default_price_minor) else '{}'::jsonb end
                       order by c.name, c.id)
      from public.catalog_items c
      where c.org_id = p_org and c.is_active and c.deleted_at is null and c.shown_online
        and c.kind in ('service', 'course')), '[]'::jsonb));
end;
$$;

-- Every live page of a site as stored in a version: slug, kind, title, position, draft (stable order).
create or replace function public._site_pages_snapshot(p_site uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('slug', p.slug, 'kind', p.kind, 'title', p.title,
                                               'position', p.position, 'draft', p.draft)
                            order by p.position, p.slug), '[]'::jsonb)
  from public.site_pages p where p.site_id = p_site and p.deleted_at is null
$$;

-- One fixed WhatsApp code per page (FR-026): derived from the site and the slug, so the code is known before publish.
create or replace function public._site_page_code(p_site uuid, p_slug text)
returns text
language plpgsql
immutable
security definer
set search_path = ''
as $$
declare
  v_abc constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_h bytea := sha256(convert_to(p_site::text || '/' || coalesce(p_slug, ''), 'UTF8'));
  v_code text := 'SP-';
  i int;
begin
  for i in 0 .. 5 loop
    v_code := v_code || substr(v_abc, (get_byte(v_h, i) % 32) + 1, 1);
  end loop;
  return v_code;
end;
$$;

-- Subdomain rules (FR-021, SEC-026, SEC-027): format, reserved list, names that look like the company, unique among
-- live sites and sites removed less than 12 months ago.
create or replace function public._site_check_subdomain(p_name text, p_except uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v text := lower(btrim(coalesce(p_name, '')));
begin
  if v !~ '^[a-z0-9]([a-z0-9-]{1,38})[a-z0-9]$' or v ~ '--' then
    raise exception 'name_invalid' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.site_reserved_names r where r.name = v and r.is_active)
     or v ~ '(synapse|bondx|bondxtech)' then
    raise exception 'name_reserved' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.sites s where s.subdomain = v and s.id is distinct from p_except
             and (s.deleted_at is null or s.deleted_at > now() - interval '12 months')) then
    raise exception 'name_taken' using errcode = 'P0001';
  end if;
  return v;
end;
$$;

create or replace function public._site_audit(p_org uuid, p_site uuid, p_action text, p_detail jsonb)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.site_audit (org_id, site_id, actor_member_id, admin_id, action, detail)
  values (p_org, p_site, public.my_member_id(p_org),
          case when public.my_member_id(p_org) is null then (select auth.uid()) end,
          p_action, coalesce(p_detail, '{}'::jsonb))
$$;

-- The caller's site for a member function: the key is checked first, then the site must exist.
create or replace function public._site_for_member(p_org uuid, p_key text, p_lock boolean)
returns public.sites
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites;
begin
  if p_org is null or (select auth.uid()) is null or not public.has_permission(p_org, p_key) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_lock then
    select * into s from public.sites x where x.org_id = p_org and x.deleted_at is null for update;
  else
    select * into s from public.sites x where x.org_id = p_org and x.deleted_at is null;
  end if;
  if s.id is null then
    raise exception 'needs_site' using errcode = 'P0001';
  end if;
  return s;
end;
$$;

-- Member functions ---------------------------------------------------------------------------------------------------
create or replace function public.site_templates_list()
returns table (key text, name jsonb, kind text, vertical text)
language sql
stable
security definer
set search_path = ''
as $$
  select t.key, t.name, t.kind, t.vertical from public.site_templates t
  where t.is_active and (select auth.uid()) is not null
  order by t.position, t.key
$$;

create or replace function public.site_get(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites;
  v public.site_versions;
  v_snap jsonb;
  v_root text := public._site_settings() ->> 'root_domain';
begin
  if p_org is null or (select auth.uid()) is null or not public.has_permission(p_org, 'sites.view') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select * into s from public.sites x where x.org_id = p_org and x.deleted_at is null;
  if s.id is null then
    return jsonb_build_object('site', null,
      'languages', (select coalesce(jsonb_agg(jsonb_build_object('code', l.code, 'dir', l.dir, 'name', l.name)
                                              order by l.position), '[]'::jsonb)
                    from public.site_languages l where l.is_active),
      'can_edit', public.has_permission(p_org, 'sites.edit'),
      'can_publish', public.has_permission(p_org, 'sites.publish'));
  end if;
  select * into v from public.site_versions x where x.site_id = s.id and x.number = s.live_version;
  v_snap := public._site_pages_snapshot(s.id);
  return jsonb_build_object(
    'site', jsonb_build_object('id', s.id, 'subdomain', s.subdomain, 'url', 'https://' || s.subdomain || '.' || v_root,
                               'template_key', s.template_key, 'default_lang', s.default_lang,
                               'extra_langs', to_jsonb(s.extra_langs), 'theme', s.theme, 'settings', s.settings,
                               'state', s.state, 'live_version', s.live_version, 'form_state', s.form_state,
                               'created_at', s.created_at),
    'pages', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', p.id, 'kind', p.kind, 'slug', p.slug, 'title', p.title, 'position', p.position,
               'draft_at', p.draft_at,
               'state', case
                 when v.id is null or not exists (select 1 from jsonb_array_elements(v.pages) e where e ->> 'slug' = p.slug)
                   then 'draft'
                 when exists (select 1 from jsonb_array_elements(v.pages) e
                              where e ->> 'slug' = p.slug and e -> 'draft' = p.draft and e -> 'title' = p.title
                                and e ->> 'kind' = p.kind) then 'live'
                 else 'changed' end)
             order by p.position, p.slug)
      from public.site_pages p where p.site_id = s.id and p.deleted_at is null), '[]'::jsonb),
    'versions', coalesce((
      select jsonb_agg(jsonb_build_object('number', x.number, 'published_at', x.published_at, 'bytes', x.bytes,
                                          'by', m.display_name) order by x.number desc)
      from (select * from public.site_versions y where y.site_id = s.id order by y.number desc limit 20) x
      left join public.members m on m.id = x.published_by), '[]'::jsonb),
    'numbers', jsonb_build_object(
      'visits', coalesce((select sum(d.visits) from public.site_daily_stats d
                          where d.site_id = s.id and d.day > current_date - 30), 0),
      'submissions', (select count(*) from public.site_submissions x
                      where x.site_id = s.id and x.created_at > now() - interval '30 days'),
      'leads', (select count(*) from public.site_submissions x
                where x.site_id = s.id and x.is_new_lead and x.created_at > now() - interval '30 days')),
    'behind_data', v.id is not null
                   and s.data_hash is distinct from encode(sha256(convert_to(public._site_data(p_org)::text, 'UTF8')), 'hex'),
    'behind_draft', v.id is not null and v.pages is distinct from v_snap,
    'languages', (select coalesce(jsonb_agg(jsonb_build_object('code', l.code, 'dir', l.dir, 'name', l.name)
                                            order by l.position), '[]'::jsonb)
                  from public.site_languages l where l.is_active),
    'can_edit', public.has_permission(p_org, 'sites.edit'),
    'can_publish', public.has_permission(p_org, 'sites.publish'));
end;
$$;

create or replace function public.site_create(p_org uuid, p_subdomain text, p_template text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text;
  v_site uuid := gen_random_uuid();
  t public.site_templates;
  v_member uuid;
  e jsonb;
  i int := 0;
begin
  if p_org is null or (select auth.uid()) is null or not public.has_permission(p_org, 'sites.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(p_org);
  perform pg_advisory_xact_lock(hashtext('site_create'));
  if exists (select 1 from public.sites s where s.org_id = p_org and s.deleted_at is null) then
    raise exception 'site_exists' using errcode = 'P0001';
  end if;
  select * into t from public.site_templates x where x.key = p_template and x.is_active;
  if t.key is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_name := public._site_check_subdomain(p_subdomain, null);
  insert into public.sites (id, org_id, subdomain, template_key, created_by)
  values (v_site, p_org, v_name, t.key, v_member);
  for e in select * from jsonb_array_elements(t.pages) loop
    insert into public.site_pages (org_id, site_id, kind, slug, title, position, draft, draft_by)
    values (p_org, v_site, e ->> 'kind', coalesce(e ->> 'slug', ''), coalesce(e -> 'title', '{}'::jsonb), i,
            coalesce(e -> 'draft', '{"v": 1, "sections": []}'::jsonb), v_member);
    i := i + 1;
  end loop;
  perform public._site_audit(p_org, v_site, 'created', jsonb_build_object('subdomain', v_name, 'template', t.key));
  return v_site;
end;
$$;

create or replace function public.site_set_languages(p_org uuid, p_default text, p_extra text[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  v_extra text[] := coalesce(p_extra, '{}'::text[]);
begin
  if p_default is null
     or not exists (select 1 from public.site_languages l where l.code = p_default and l.is_active)
     or cardinality(v_extra) > 5
     or p_default = any (v_extra)
     or (select count(distinct x) from unnest(v_extra) x) <> cardinality(v_extra)
     or exists (select 1 from unnest(v_extra) x
                where x is null or not exists (select 1 from public.site_languages l where l.code = x and l.is_active)) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if s.default_lang = p_default and s.extra_langs = v_extra then
    return;
  end if;
  update public.sites set default_lang = p_default, extra_langs = v_extra, updated_at = now() where id = s.id;
  perform public._site_audit(p_org, s.id, 'settings_changed',
    jsonb_build_object('before', jsonb_build_object('default_lang', s.default_lang, 'extra_langs', to_jsonb(s.extra_langs)),
                       'after', jsonb_build_object('default_lang', p_default, 'extra_langs', to_jsonb(v_extra))));
end;
$$;

-- Replaces the drafts with the template's pages: same slug → new draft; pages the template lacks are retired
-- (deleted_at, kept for history); live versions are untouched until the next publish.
create or replace function public.site_apply_template(p_org uuid, p_template text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  t public.site_templates;
  v_member uuid := public.my_member_id(p_org);
  e jsonb;
  i int := 0;
begin
  select * into t from public.site_templates x where x.key = p_template and x.is_active;
  if t.key is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  update public.site_pages p set deleted_at = now()
   where p.site_id = s.id and p.deleted_at is null
     and not exists (select 1 from jsonb_array_elements(t.pages) x where coalesce(x ->> 'slug', '') = p.slug);
  for e in select * from jsonb_array_elements(t.pages) loop
    update public.site_pages p
       set kind = e ->> 'kind', title = coalesce(e -> 'title', '{}'::jsonb), position = i,
           draft = coalesce(e -> 'draft', '{"v": 1, "sections": []}'::jsonb), draft_at = now(), draft_by = v_member
     where p.site_id = s.id and p.deleted_at is null and p.slug = coalesce(e ->> 'slug', '');
    if not found then
      insert into public.site_pages (org_id, site_id, kind, slug, title, position, draft, draft_by)
      values (p_org, s.id, e ->> 'kind', coalesce(e ->> 'slug', ''), coalesce(e -> 'title', '{}'::jsonb), i,
              coalesce(e -> 'draft', '{"v": 1, "sections": []}'::jsonb), v_member);
    end if;
    i := i + 1;
  end loop;
  update public.sites set template_key = t.key, updated_at = now() where id = s.id;
  perform public._site_audit(p_org, s.id, 'template_applied',
                             jsonb_build_object('before', s.template_key, 'after', t.key));
end;
$$;

-- Everything the Worker needs to render: site, drafts, clinic data, next number, page codes. Writes nothing.
create or replace function public.site_publish_begin(p_org uuid, p_preview boolean)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, case when coalesce(p_preview, false) then 'sites.view'
                                                        else 'sites.publish' end, false);
  v_pages jsonb := public._site_pages_snapshot(s.id);
begin
  if not coalesce(p_preview, false) and s.state = 'taken_down' then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return jsonb_build_object(
    'site', jsonb_build_object('id', s.id, 'subdomain', s.subdomain, 'root_domain', public._site_settings() ->> 'root_domain',
                               'template_key', s.template_key, 'default_lang', s.default_lang,
                               'extra_langs', to_jsonb(s.extra_langs), 'theme', s.theme, 'settings', s.settings,
                               'state', s.state, 'form_state', s.form_state, 'live_version', s.live_version),
    'languages', (select coalesce(jsonb_agg(jsonb_build_object('code', l.code, 'dir', l.dir, 'name', l.name)
                                            order by l.position), '[]'::jsonb)
                  from public.site_languages l
                  where l.code = s.default_lang or l.code = any (s.extra_langs)),
    'pages', v_pages,
    'data', public._site_data(p_org),
    'number', coalesce((select max(v.number) from public.site_versions v where v.site_id = s.id), 0) + 1,
    'page_codes', (select coalesce(jsonb_object_agg(e ->> 'slug', public._site_page_code(s.id, e ->> 'slug')), '{}'::jsonb)
                   from jsonb_array_elements(v_pages) e),
    'preview', coalesce(p_preview, false));
end;
$$;

create or replace function public.site_publish_commit(p_org uuid, p_number int, p_pages jsonb, p_data jsonb,
                                                      p_files jsonb, p_bytes bigint, p_renderer text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.publish', true);
  v_max int;
  e jsonb;
begin
  if s.state = 'taken_down' then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_number is null or jsonb_typeof(p_pages) is distinct from 'array' or jsonb_array_length(p_pages) not between 1 and 20
     or jsonb_typeof(p_data) is distinct from 'object' or jsonb_typeof(p_files) is distinct from 'array'
     or jsonb_array_length(p_files) > 5000 or p_bytes is null or p_bytes < 0 or p_bytes > 100000000
     or octet_length(p_pages::text) > 4000000 or octet_length(p_data::text) > 1000000
     or octet_length(p_files::text) > 1000000 or char_length(p_renderer) > 40
     or exists (select 1 from jsonb_array_elements(p_pages) x
                where jsonb_typeof(x) <> 'object' or coalesce(x ->> 'slug', '-') !~ '^(|[a-z0-9-]{1,40})$') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select coalesce(max(v.number), 0) into v_max from public.site_versions v where v.site_id = s.id;
  if p_number <> v_max + 1 then
    raise exception 'version_conflict' using errcode = 'P0001';
  end if;
  insert into public.site_versions (org_id, site_id, number, pages, data, files, bytes, renderer, published_by)
  values (p_org, s.id, p_number, p_pages, p_data, p_files, p_bytes, p_renderer, public.my_member_id(p_org));
  for e in select * from jsonb_array_elements(p_pages) loop
    insert into public.site_page_codes (code, org_id, site_id, page_slug)
    values (public._site_page_code(s.id, e ->> 'slug'), p_org, s.id, e ->> 'slug')
    on conflict do nothing;
  end loop;
  update public.sites
     set live_version = p_number, state = 'live',
         data_hash = encode(sha256(convert_to(p_data::text, 'UTF8')), 'hex'), updated_at = now()
   where id = s.id;
  perform public._site_audit(p_org, s.id, 'published',
                             jsonb_build_object('before', s.live_version, 'after', p_number, 'bytes', p_bytes));
  return jsonb_build_object('number', p_number, 'subdomain', s.subdomain, 'state', 'live',
                            'form', case when s.form_state = 'open' then 'open' else 'closed' end,
                            'langs', to_jsonb(array[s.default_lang] || s.extra_langs), 'live_version', p_number);
end;
$$;

create or replace function public.site_rollback(p_org uuid, p_number int)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.publish', true);
begin
  if s.state = 'taken_down' then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.site_versions v where v.site_id = s.id and v.number = p_number) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  update public.sites set live_version = p_number, state = 'live',
         data_hash = (select encode(sha256(convert_to(v.data::text, 'UTF8')), 'hex') from public.site_versions v
                      where v.site_id = s.id and v.number = p_number),
         updated_at = now()
   where id = s.id;
  perform public._site_audit(p_org, s.id, 'rolled_back', jsonb_build_object('before', s.live_version, 'after', p_number));
  return jsonb_build_object('number', p_number, 'subdomain', s.subdomain, 'state', 'live',
                            'form', case when s.form_state = 'open' then 'open' else 'closed' end,
                            'langs', to_jsonb(array[s.default_lang] || s.extra_langs), 'live_version', p_number);
end;
$$;

-- Public functions (service role only) -------------------------------------------------------------------------------
create or replace function public.site_resolve(p_host text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_label text := public._site_host_label(p_host);
  s public.sites;
begin
  if v_label is null then
    return null;
  end if;
  select * into s from public.sites x where x.subdomain = v_label and x.deleted_at is null;
  if s.id is null then
    return null;
  end if;
  return jsonb_build_object('slug', s.subdomain, 'state', s.state, 'live_version', s.live_version,
                            'form', case when s.form_state = 'open' and s.state = 'live' then 'open' else 'closed' end,
                            'langs', to_jsonb(array[s.default_lang] || s.extra_langs));
end;
$$;

-- Visit and form-open totals from the Worker: rows name the host, never an org.
-- p_rows: [{"host", "page", "day" (YYYY-MM-DD, today or the two days before), "visits", "form_opens"}], ≤ 500 rows.
create or replace function public.site_stats_add(p_rows jsonb)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  r jsonb;
  s public.sites;
  v_day date;
  v_visits int;
  v_opens int;
  v_n int := 0;
begin
  if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) > 500 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  for r in select * from jsonb_array_elements(p_rows) loop
    continue when jsonb_typeof(r) <> 'object';
    select * into s from public.sites x
     where x.subdomain = public._site_host_label(r ->> 'host') and x.deleted_at is null;
    continue when s.id is null;
    continue when coalesce(r ->> 'page', '-') !~ '^(|[a-z0-9-]{1,40})$'
               or coalesce(r ->> 'day', '') !~ '^\d{4}-\d{2}-\d{2}$'
               or coalesce(r ->> 'visits', '0') !~ '^\d{1,6}$' or coalesce(r ->> 'form_opens', '0') !~ '^\d{1,6}$';
    v_day := (r ->> 'day')::date;
    continue when v_day not between current_date - 2 and current_date + 1;
    v_visits := coalesce((r ->> 'visits')::int, 0);
    v_opens := coalesce((r ->> 'form_opens')::int, 0);
    insert into public.site_daily_stats (site_id, page_slug, day, org_id, visits, form_opens)
    values (s.id, r ->> 'page', v_day, s.org_id, v_visits, v_opens)
    on conflict (site_id, page_slug, day) do update
      set visits = public.site_daily_stats.visits + excluded.visits,
          form_opens = public.site_daily_stats.form_opens + excluded.form_opens;
    v_n := v_n + 1;
  end loop;
  return v_n;
end;
$$;

-- The Edge Function's check of the Worker's shared secret (only the SHA-256 is stored, SEC-008).
create or replace function public.sites_secret_ok(p_secret text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(char_length(p_secret) between 32 and 200
                  and exists (select 1 from public.site_secrets k where k.key = 'worker'
                              and k.sha256 = encode(sha256(convert_to(p_secret, 'UTF8')), 'hex')), false)
$$;

-- Grants -------------------------------------------------------------------------------------------------------------
revoke all on function public._site_settings() from public, anon, authenticated;
revoke all on function public._site_host_label(text) from public, anon, authenticated;
revoke all on function public._site_lang_map(text, text[], text, jsonb) from public, anon, authenticated;
revoke all on function public._site_data(uuid) from public, anon, authenticated;
revoke all on function public._site_pages_snapshot(uuid) from public, anon, authenticated;
revoke all on function public._site_page_code(uuid, text) from public, anon, authenticated;
revoke all on function public._site_check_subdomain(text, uuid) from public, anon, authenticated;
revoke all on function public._site_audit(uuid, uuid, text, jsonb) from public, anon, authenticated;
revoke all on function public._site_for_member(uuid, text, boolean) from public, anon, authenticated;

revoke all on function public.site_templates_list() from public, anon;
revoke all on function public.site_get(uuid) from public, anon;
revoke all on function public.site_create(uuid, text, text) from public, anon;
revoke all on function public.site_set_languages(uuid, text, text[]) from public, anon;
revoke all on function public.site_apply_template(uuid, text) from public, anon;
revoke all on function public.site_publish_begin(uuid, boolean) from public, anon;
revoke all on function public.site_publish_commit(uuid, int, jsonb, jsonb, jsonb, bigint, text) from public, anon;
revoke all on function public.site_rollback(uuid, int) from public, anon;
grant execute on function public.site_templates_list() to authenticated;
grant execute on function public.site_get(uuid) to authenticated;
grant execute on function public.site_create(uuid, text, text) to authenticated;
grant execute on function public.site_set_languages(uuid, text, text[]) to authenticated;
grant execute on function public.site_apply_template(uuid, text) to authenticated;
grant execute on function public.site_publish_begin(uuid, boolean) to authenticated;
grant execute on function public.site_publish_commit(uuid, int, jsonb, jsonb, jsonb, bigint, text) to authenticated;
grant execute on function public.site_rollback(uuid, int) to authenticated;

revoke all on function public.site_resolve(text) from public, anon, authenticated;
revoke all on function public.site_stats_add(jsonb) from public, anon, authenticated;
revoke all on function public.sites_secret_ok(text) from public, anon, authenticated;
grant execute on function public.site_resolve(text) to service_role;
grant execute on function public.site_stats_add(jsonb) to service_role;
grant execute on function public.sites_secret_ok(text) to service_role;

-- Templates (T014 source: sites/src/templates/*.json; re-seeded from there when the section library changes) ---------
insert into public.site_templates (key, name, kind, vertical, position, pages) values
('general', '{"ar": "عيادة عامة", "en": "General clinic"}', 'clinic', null, 1, $tpl$[
  {"kind": "home", "slug": "", "title": {"ar": "الرئيسية", "en": "Home"}, "draft": {"v": 1, "sections": [
    {"id": "hero", "type": "hero", "version": 1, "content": {"title": {"ar": "{clinic}", "en": "{clinic}"},
      "subtitle": {"ar": "رعاية قريبة منك بمواعيد تناسبك", "en": "Care close to you, at times that suit you"},
      "button": "form"}, "settings": {}},
    {"id": "services", "type": "services", "version": 1, "content": {"title": {"ar": "خدماتنا", "en": "Our services"},
      "items": "all", "group_by_specialty": true}, "settings": {}},
    {"id": "doctors", "type": "doctors", "version": 1, "content": {"title": {"ar": "أطباؤنا", "en": "Our doctors"},
      "items": "all"}, "settings": {}},
    {"id": "hours", "type": "hours", "version": 1, "content": {"title": {"ar": "المواعيد والعنوان", "en": "Hours and address"},
      "show_map_link": true}, "settings": {}},
    {"id": "form", "type": "form", "version": 1, "content": {"title": {"ar": "اطلب موعدًا", "en": "Request a visit"},
      "intro": {"ar": "اترك اسمك ورقمك وسنتصل بك لتأكيد الموعد.", "en": "Leave your name and number and we will call you to confirm."},
      "ask_doctor": true, "ask_service": true, "ask_day": true, "button": {"ar": "أرسل الطلب", "en": "Send request"},
      "consent": "v1"}, "settings": {}},
    {"id": "whatsapp", "type": "whatsapp", "version": 1, "content": {"label": {"ar": "راسلنا على واتساب", "en": "Message us on WhatsApp"},
      "text": {"ar": "مرحبًا، أريد الاستفسار عن موعد", "en": "Hello, I would like to ask about a visit"}}, "settings": {}},
    {"id": "contact", "type": "contact", "version": 1, "content": {"call": true, "directions": true}, "settings": {}},
    {"id": "footer", "type": "footer", "version": 1, "content": {"text": {"ar": "{clinic}", "en": "{clinic}"},
      "privacy": "privacy", "report": true}, "settings": {}}]}},
  {"kind": "page", "slug": "privacy", "title": {"ar": "الخصوصية", "en": "Privacy"}, "draft": {"v": 1, "sections": [
    {"id": "text", "type": "text", "version": 1, "content": {"title": {"ar": "سياسة الخصوصية", "en": "Privacy policy"},
      "body": {"ar": "نستخدم اسمك ورقم هاتفك فقط للتواصل معك بخصوص طلبك في {clinic}. لا نبيع بياناتك ولا نشاركها مع أي جهة. يمكنك طلب حذف بياناتك بالاتصال بنا على {phone}.",
               "en": "We use your name and phone number only to contact you about your request at {clinic}. We never sell or share your data. You can ask us to remove your data by calling {phone}."}}, "settings": {}},
    {"id": "footer", "type": "footer", "version": 1, "content": {"text": {"ar": "{clinic}", "en": "{clinic}"},
      "privacy": "privacy", "report": true}, "settings": {}}]}}
]$tpl$::jsonb),
('dental', '{"ar": "عيادة أسنان", "en": "Dental clinic"}', 'clinic', 'dental', 2, $tpl$[
  {"kind": "home", "slug": "", "title": {"ar": "الرئيسية", "en": "Home"}, "draft": {"v": 1, "sections": [
    {"id": "hero", "type": "hero", "version": 1, "content": {"title": {"ar": "{clinic}", "en": "{clinic}"},
      "subtitle": {"ar": "ابتسامة صحية لكل العائلة", "en": "A healthy smile for the whole family"},
      "button": "form"}, "settings": {}},
    {"id": "services", "type": "services", "version": 1, "content": {"title": {"ar": "علاجات الأسنان", "en": "Dental treatments"},
      "items": "all", "group_by_specialty": false}, "settings": {}},
    {"id": "doctors", "type": "doctors", "version": 1, "content": {"title": {"ar": "أطباء الأسنان", "en": "Our dentists"},
      "items": "all"}, "settings": {}},
    {"id": "faq", "type": "faq", "version": 1, "content": {"title": {"ar": "أسئلة شائعة", "en": "Common questions"},
      "items": [
        {"q": {"ar": "هل أحتاج موعدًا مسبقًا؟", "en": "Do I need an appointment?"},
         "a": {"ar": "نعم، اطلب موعدًا من النموذج وسنتصل بك لتأكيده.", "en": "Yes, request a visit with the form and we will call you to confirm."}},
        {"q": {"ar": "كم تستغرق الزيارة الأولى؟", "en": "How long is the first visit?"},
         "a": {"ar": "عادة من ٣٠ إلى ٤٥ دقيقة للكشف والخطة.", "en": "Usually 30 to 45 minutes for the check-up and the plan."}}]},
      "settings": {}},
    {"id": "hours", "type": "hours", "version": 1, "content": {"title": {"ar": "المواعيد والعنوان", "en": "Hours and address"},
      "show_map_link": true}, "settings": {}},
    {"id": "form", "type": "form", "version": 1, "content": {"title": {"ar": "احجز كشفك", "en": "Book your check-up"},
      "intro": {"ar": "اترك اسمك ورقمك وسنتصل بك لتأكيد الموعد.", "en": "Leave your name and number and we will call you to confirm."},
      "ask_doctor": true, "ask_service": true, "ask_day": true, "button": {"ar": "أرسل الطلب", "en": "Send request"},
      "consent": "v1"}, "settings": {}},
    {"id": "whatsapp", "type": "whatsapp", "version": 1, "content": {"label": {"ar": "راسلنا على واتساب", "en": "Message us on WhatsApp"},
      "text": {"ar": "مرحبًا، أريد الاستفسار عن موعد", "en": "Hello, I would like to ask about a visit"}}, "settings": {}},
    {"id": "contact", "type": "contact", "version": 1, "content": {"call": true, "directions": true}, "settings": {}},
    {"id": "footer", "type": "footer", "version": 1, "content": {"text": {"ar": "{clinic}", "en": "{clinic}"},
      "privacy": "privacy", "report": true}, "settings": {}}]}},
  {"kind": "page", "slug": "privacy", "title": {"ar": "الخصوصية", "en": "Privacy"}, "draft": {"v": 1, "sections": [
    {"id": "text", "type": "text", "version": 1, "content": {"title": {"ar": "سياسة الخصوصية", "en": "Privacy policy"},
      "body": {"ar": "نستخدم اسمك ورقم هاتفك فقط للتواصل معك بخصوص طلبك في {clinic}. لا نبيع بياناتك ولا نشاركها مع أي جهة. يمكنك طلب حذف بياناتك بالاتصال بنا على {phone}.",
               "en": "We use your name and phone number only to contact you about your request at {clinic}. We never sell or share your data. You can ask us to remove your data by calling {phone}."}}, "settings": {}},
    {"id": "footer", "type": "footer", "version": 1, "content": {"text": {"ar": "{clinic}", "en": "{clinic}"},
      "privacy": "privacy", "report": true}, "settings": {}}]}}
]$tpl$::jsonb),
('landing_offer', '{"ar": "صفحة عرض", "en": "Offer landing page"}', 'landing', null, 3, $tpl$[
  {"kind": "home", "slug": "", "title": {"ar": "الرئيسية", "en": "Home"}, "draft": {"v": 1, "sections": [
    {"id": "hero", "type": "hero", "version": 1, "content": {"title": {"ar": "{clinic}", "en": "{clinic}"},
      "subtitle": {"ar": "اطلب موعدك الآن", "en": "Request your visit now"}, "button": "form"}, "settings": {}},
    {"id": "form", "type": "form", "version": 1, "content": {"title": {"ar": "اطلب موعدًا", "en": "Request a visit"},
      "intro": {"ar": "اترك اسمك ورقمك وسنتصل بك.", "en": "Leave your name and number and we will call you."},
      "ask_doctor": false, "ask_service": true, "ask_day": true, "button": {"ar": "أرسل الطلب", "en": "Send request"},
      "consent": "v1"}, "settings": {}},
    {"id": "footer", "type": "footer", "version": 1, "content": {"text": {"ar": "{clinic}", "en": "{clinic}"},
      "privacy": "privacy", "report": true}, "settings": {}}]}},
  {"kind": "landing", "slug": "offer", "title": {"ar": "العرض", "en": "Offer"}, "draft": {"v": 1, "sections": [
    {"id": "hero", "type": "hero", "version": 1, "content": {"title": {"ar": "عرض لفترة محدودة", "en": "A limited-time offer"},
      "subtitle": {"ar": "في {clinic}", "en": "At {clinic}"}, "button": "form"}, "settings": {}},
    {"id": "offer", "type": "offer", "version": 1, "content": {"title": {"ar": "كشف وخطة علاج", "en": "Check-up and treatment plan"},
      "body": {"ar": "احجز الآن واحصل على كشف شامل وخطة علاج واضحة.", "en": "Book now for a full check-up and a clear treatment plan."},
      "note": {"ar": "العرض لفترة محدودة.", "en": "For a limited time."}}, "settings": {}},
    {"id": "form", "type": "form", "version": 1, "content": {"title": {"ar": "احجز العرض", "en": "Claim the offer"},
      "intro": {"ar": "اترك اسمك ورقمك وسنتصل بك لتأكيد الموعد.", "en": "Leave your name and number and we will call you to confirm."},
      "ask_doctor": false, "ask_service": false, "ask_day": true, "button": {"ar": "أرسل الطلب", "en": "Send request"},
      "consent": "v1"}, "settings": {}},
    {"id": "whatsapp", "type": "whatsapp", "version": 1, "content": {"label": {"ar": "راسلنا على واتساب", "en": "Message us on WhatsApp"},
      "text": {"ar": "مرحبًا، أريد الاستفسار عن العرض", "en": "Hello, I would like to ask about the offer"}}, "settings": {}},
    {"id": "footer", "type": "footer", "version": 1, "content": {"text": {"ar": "{clinic}", "en": "{clinic}"},
      "privacy": "privacy", "report": true}, "settings": {}}]}},
  {"kind": "page", "slug": "privacy", "title": {"ar": "الخصوصية", "en": "Privacy"}, "draft": {"v": 1, "sections": [
    {"id": "text", "type": "text", "version": 1, "content": {"title": {"ar": "سياسة الخصوصية", "en": "Privacy policy"},
      "body": {"ar": "نستخدم اسمك ورقم هاتفك فقط للتواصل معك بخصوص طلبك في {clinic}. لا نبيع بياناتك ولا نشاركها مع أي جهة. يمكنك طلب حذف بياناتك بالاتصال بنا على {phone}.",
               "en": "We use your name and phone number only to contact you about your request at {clinic}. We never sell or share your data. You can ask us to remove your data by calling {phone}."}}, "settings": {}},
    {"id": "footer", "type": "footer", "version": 1, "content": {"text": {"ar": "{clinic}", "en": "{clinic}"},
      "privacy": "privacy", "report": true}, "settings": {}}]}}
]$tpl$::jsonb)
on conflict (key) do update
  set name = excluded.name, kind = excluded.kind, vertical = excluded.vertical, position = excluded.position,
      pages = excluded.pages, updated_at = now();
