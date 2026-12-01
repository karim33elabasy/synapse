-- Spec 024 WP6 (review gaps): unpublish, the cap meter and form opens in site_get, template descriptions, and the
-- console's Sites tab numbers. Non-destructive (add column if not exists, updates of seeds, create or replace with the
-- same signatures). The new list shape of site_templates_list needs the old function removed first and lives in
-- 20270305100810_sites_templates_description.sql (applied in the main session).
--
-- site_unpublish(p_org)       sites.publish; live → draft, live_version cleared, audit `unpublished`. A site taken
--                             down by the platform stays taken down (not_allowed). The Worker's /_admin/unpublish
--                             calls it and clears the KV pointer.
-- site_get(p_org)             numbers also carry form_opens (30 days), month_submissions (this month in the clinic's
--                             time zone, as the cap counts) and cap (the site's own cap, else the platform default;
--                             null = no cap).
-- platform_sites()            also month_visits and month_form_opens.
-- platform_site_set(…)        a state change or a new subdomain needs a reason (reason_required); a site taken down
--                             before its first publish is restored to draft.

-- Template descriptions: one short line per language, shown under the design's name in the app.
alter table public.site_templates
  add column if not exists description jsonb not null default '{}' check (jsonb_typeof(description) = 'object');

update public.site_templates set description = d.description, updated_at = now()
from (values
  ('general', '{"ar": "الرئيسية والخدمات والأطباء والمواعيد والتواصل ونموذج طلب.",
                "en": "Home, services, doctors, hours, contact and a request form."}'::jsonb),
  ('dental', '{"ar": "لعيادات الأسنان: العلاجات ونموذج طلب.",
               "en": "For dental clinics: treatments and a request form."}'::jsonb),
  ('landing_offer', '{"ar": "صفحة واحدة لعرض واحد، فيها نموذج طلب.",
                      "en": "One page for one offer, with a request form."}'::jsonb)
) as d (key, description)
where site_templates.key = d.key and site_templates.description is distinct from d.description;

-- The first day of this month in the clinic's time zone, as a timestamp (what the cap counts from).
create or replace function public._site_month_start(p_org uuid)
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select date_trunc('month', now() at time zone coalesce(o.timezone, 'UTC')) at time zone coalesce(o.timezone, 'UTC')
  from public.organizations o where o.id = p_org
$$;
revoke all on function public._site_month_start(uuid) from public, anon, authenticated;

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
  cfg jsonb := public._site_settings();
  v_root text := cfg ->> 'root_domain';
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
      'form_opens', coalesce((select sum(d.form_opens) from public.site_daily_stats d
                              where d.site_id = s.id and d.day > current_date - 30), 0),
      'submissions', (select count(*) from public.site_submissions x
                      where x.site_id = s.id and x.created_at > now() - interval '30 days'),
      'leads', (select count(*) from public.site_submissions x
                where x.site_id = s.id and x.is_new_lead and x.created_at > now() - interval '30 days'),
      'month_submissions', (select count(*) from public.site_submissions x
                            where x.site_id = s.id and x.created_at >= public._site_month_start(p_org)),
      'cap', coalesce(s.submission_cap, (cfg ->> 'submission_cap')::int)),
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
revoke all on function public.site_get(uuid) from public, anon;
grant execute on function public.site_get(uuid) to authenticated;

create or replace function public.site_unpublish(p_org uuid)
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
  if s.state = 'live' or s.live_version is not null then
    update public.sites set state = 'draft', live_version = null, updated_at = now() where id = s.id;
    perform public._site_audit(p_org, s.id, 'unpublished',
                               jsonb_build_object('before', s.live_version, 'state_before', s.state));
  end if;
  return jsonb_build_object('subdomain', s.subdomain, 'state', 'draft', 'live_version', null);
end;
$$;
revoke all on function public.site_unpublish(uuid) from public, anon;
grant execute on function public.site_unpublish(uuid) to authenticated;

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
    if k not in ('form_state', 'submission_cap', 'state', 'subdomain', 'reason') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end loop;
  v_reason := nullif(btrim(coalesce(p_patch ->> 'reason', '')), '');
  if char_length(v_reason) > 300 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if (p_patch ? 'state' or p_patch ? 'subdomain') and coalesce(char_length(v_reason), 0) < 3 then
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

  if p_patch ? 'state' then
    v_val := p_patch ->> 'state';
    -- Restoring a site that was taken down before its first publish (or after an unpublish) puts it back to draft.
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

  if jsonb_array_length(v_changed) > 0 then
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (v_admin, 'site_set', s.org_id,
            jsonb_build_object('site_id', s.id, 'changed', v_changed, 'patch', p_patch));
  end if;
  return jsonb_build_object('changed', v_changed);
end;
$$;

revoke all on function public.platform_sites() from public, anon;
revoke all on function public.platform_site_set(uuid, jsonb) from public, anon;
grant execute on function public.platform_sites() to authenticated;
grant execute on function public.platform_site_set(uuid, jsonb) to authenticated;
