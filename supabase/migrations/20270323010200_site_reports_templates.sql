-- specs/024 US11 (T049, phase 2 part): templates from the team. The platform console (platform-admin, which runs the
-- section JSON through the renderer's own `validateSite` first) lists, adds, edits, retires and restores templates and
-- marks their vertical; clinics see active ones in `site_templates_list` (unchanged). A clinic page can be the start
-- of a template ("save as template"): `platform_template_from_site` returns it stripped of clinic data, images and
-- phone numbers, and the platform admin saves it after review (the approval step). Every change is in
-- `platform_audit`. SQL checks again: shape (`_site_draft_check`), slugs, no image and no phone-like number anywhere.
-- Non-destructive.

/** Raises when a template holds an image reference or a phone-like number (platform templates hold no clinic data). */
create or replace function public._site_template_clean(p_pages jsonb)
returns void
language plpgsql
immutable
set search_path = ''
as $$
declare
  v text := coalesce(p_pages::text, '');
begin
  if v ~ '"(image|images|photo|logo_url)"\s*:\s*("[^"]|\[\s*[{"])' or v ~* '/media/|data:image/' then
    raise exception 'template_has_image' using errcode = 'P0001';
  end if;
  if regexp_replace(v, '[^0-9٠-٩+]+', ' ', 'g') ~ '[0-9٠-٩+]{7,}' then
    raise exception 'template_has_phone' using errcode = 'P0001';
  end if;
end;
$$;

/** Platform admin: every template (active and retired) with its pages. */
create or replace function public.platform_templates()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
      'key', t.key, 'name', t.name, 'description', t.description, 'kind', t.kind, 'vertical', t.vertical,
      'position', t.position, 'is_active', t.is_active, 'theme', t.theme, 'pages', t.pages, 'updated_at', t.updated_at,
      'sites_using', (select count(*) from public.sites x where x.template_key = t.key and x.deleted_at is null))
      order by t.position, t.key) from public.site_templates t), '[]'::jsonb);
end;
$$;

/**
 * Platform admin: add or replace a template. `p_row` = {name: {ar, en}, description: {ar?, en?}, kind: clinic|landing,
 * vertical: null|[a-z_]{2,30}, position: 0..999, theme: {}, pages: [{slug, kind, title, draft}]} (1–12 pages, the
 * first is the root). A new key starts active. The section JSON was checked by validateSite in platform-admin.
 */
create or replace function public.platform_template_save(p_key text, p_row jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_key text := lower(btrim(coalesce(p_key, '')));
  v_pages jsonb := p_row -> 'pages';
  v_vertical text := nullif(btrim(coalesce(p_row ->> 'vertical', '')), '');
  v_kind text := p_row ->> 'kind';
  v_pos int;
  pg jsonb;
  v_slugs text[] := '{}';
  v_new boolean;
  i int := 0;
begin
  if not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_key !~ '^[a-z0-9_]{2,40}$' or jsonb_typeof(p_row) is distinct from 'object'
     or v_kind is null or v_kind not in ('clinic', 'landing')
     or (v_vertical is not null and v_vertical !~ '^[a-z_]{2,30}$')
     or jsonb_typeof(p_row -> 'name') is distinct from 'object'
     or coalesce(btrim(p_row -> 'name' ->> 'ar'), '') = '' or char_length(p_row -> 'name' ->> 'ar') > 60
     or char_length(coalesce(p_row -> 'name' ->> 'en', '')) > 60
     or (p_row ? 'description' and jsonb_typeof(p_row -> 'description') is distinct from 'object')
     or char_length(coalesce(p_row -> 'description' ->> 'ar', '')) > 200
     or char_length(coalesce(p_row -> 'description' ->> 'en', '')) > 200
     or (p_row ? 'theme' and jsonb_typeof(p_row -> 'theme') is distinct from 'object')
     or jsonb_typeof(v_pages) is distinct from 'array' or jsonb_array_length(v_pages) not between 1 and 12
     or octet_length(v_pages::text) > 600000 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  v_pos := case when coalesce(p_row ->> 'position', '') ~ '^[0-9]{1,3}$' then (p_row ->> 'position')::int else 100 end;
  for pg in select * from jsonb_array_elements(v_pages) loop
    if jsonb_typeof(pg) <> 'object' or coalesce(pg ->> 'kind', '') not in ('home', 'page', 'landing')
       or jsonb_typeof(pg -> 'title') is distinct from 'object'
       or (i = 0 and (pg ->> 'slug' is distinct from '' or pg ->> 'kind' not in ('home', 'landing')))
       or (i > 0 and (coalesce(pg ->> 'slug', '') !~ '^[a-z0-9]+(-[a-z0-9]+)*$' or char_length(pg ->> 'slug') > 40
                      or pg ->> 'kind' = 'home'))
       or (pg ->> 'slug') = any (v_slugs)
       or public._site_health_word(pg ->> 'slug') is not null then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    perform public._site_draft_check(pg -> 'draft');
    v_slugs := v_slugs || (pg ->> 'slug');
    i := i + 1;
  end loop;
  perform public._site_template_clean(v_pages);
  v_new := not exists (select 1 from public.site_templates t where t.key = v_key);
  insert into public.site_templates (key, name, description, kind, vertical, position, theme, pages, is_active, updated_at)
  values (v_key, p_row -> 'name', coalesce(p_row -> 'description', '{}'::jsonb), v_kind, v_vertical, v_pos,
          coalesce(p_row -> 'theme', '{}'::jsonb), v_pages, true, now())
  on conflict (key) do update
    set name = excluded.name, description = excluded.description, kind = excluded.kind, vertical = excluded.vertical,
        position = excluded.position, theme = excluded.theme, pages = excluded.pages, updated_at = now();
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values ((select auth.uid()), case when v_new then 'site_template_added' else 'site_template_saved' end, null,
          jsonb_build_object('key', v_key, 'kind', v_kind, 'vertical', v_vertical, 'pages', jsonb_array_length(v_pages)));
  return jsonb_build_object('key', v_key, 'created', v_new);
end;
$$;

/** Platform admin: retire (`false`) or restore (`true`) a template. Sites made from it keep their pages. */
create or replace function public.platform_template_active(p_key text, p_on boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_on is null then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.site_templates set is_active = p_on, updated_at = now() where key = p_key;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values ((select auth.uid()), case when p_on then 'site_template_restored' else 'site_template_retired' end, null,
          jsonb_build_object('key', p_key));
  return jsonb_build_object('key', p_key, 'is_active', p_on);
end;
$$;

/** A JSON value with clinic data taken out: image fields removed, phone-like numbers and the clinic's name replaced. */
create or replace function public._site_template_strip(p_value jsonb, p_clinic text)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  k text;
  v jsonb;
  out jsonb;
  t text;
begin
  case jsonb_typeof(p_value)
    when 'object' then
      out := '{}'::jsonb;
      for k, v in select * from jsonb_each(p_value) loop
        continue when k in ('image', 'images', 'photo', 'logo_url');
        out := out || jsonb_build_object(k, public._site_template_strip(v, p_clinic));
      end loop;
      return out;
    when 'array' then
      return coalesce((select jsonb_agg(public._site_template_strip(e, p_clinic) order by n)
                         from jsonb_array_elements(p_value) with ordinality as a(e, n)), '[]'::jsonb);
    when 'string' then
      t := p_value #>> '{}';
      if char_length(coalesce(p_clinic, '')) >= 3 then
        t := replace(t, p_clinic, '{clinic}');
      end if;
      t := regexp_replace(t, '[+0-9٠-٩][0-9٠-٩ ()-]{5,}[0-9٠-٩]', '', 'g');
      return to_jsonb(t);
    else
      return p_value;
  end case;
end;
$$;

/**
 * Platform admin ("save as template", reviewed in the console before `platform_template_save`): one page of a clinic's
 * site, stripped: gallery sections dropped, images, the clinic's name (→ `{clinic}`) and phone-like numbers removed.
 */
create or replace function public.platform_template_from_site(p_site uuid, p_slug text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  p public.site_pages;
  v_clinic text;
begin
  if not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select x.* into p from public.site_pages x
   where x.site_id = p_site and x.slug = coalesce(p_slug, '') and x.deleted_at is null;
  if p.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  select o.name into v_clinic from public.organizations o where o.id = p.org_id;
  return jsonb_build_object(
    'slug', p.slug, 'kind', p.kind,
    'title', public._site_template_strip(p.title, v_clinic),
    'draft', jsonb_build_object('v', 1, 'sections', coalesce((
      select jsonb_agg(public._site_template_strip(e, v_clinic) order by n)
        from jsonb_array_elements(p.draft -> 'sections') with ordinality as a(e, n)
       where e ->> 'type' not in ('gallery', 'testimonials', 'before_after')), '[]'::jsonb)));
end;
$$;

revoke all on function public._site_template_clean(jsonb) from public, anon, authenticated;
revoke all on function public._site_template_strip(jsonb, text) from public, anon, authenticated;
revoke all on function public.platform_templates() from public, anon;
revoke all on function public.platform_template_save(text, jsonb) from public, anon;
revoke all on function public.platform_template_active(text, boolean) from public, anon;
revoke all on function public.platform_template_from_site(uuid, text) from public, anon;
grant execute on function public.platform_templates() to authenticated;
grant execute on function public.platform_template_save(text, jsonb) to authenticated;
grant execute on function public.platform_template_active(text, boolean) to authenticated;
grant execute on function public.platform_template_from_site(uuid, text) to authenticated;
