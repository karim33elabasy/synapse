-- Spec 025 Phase A (builder v2 foundation). Non-destructive: new tables, new columns with defaults, new functions,
-- `create or replace` of existing function bodies (same signatures), data updates of the three platform templates.
-- No DELETE / DROP / TRUNCATE.
--
--   * Drafts: `site_pages.draft` holds v1 (`{v: 1, sections}`) or v2 (`{schema: 2, sections, page?, header?, footer?}`).
--     `_site_draft_check` is the server's floor for both (shape, sizes, node types, nesting, ids, custom code limits);
--     the full check is validateSite in the Worker / editor (sites/src/schema2.ts). Lists are generated from
--     sites/src/catalog.ts (sites/build_sql.ts).
--   * Custom code (owner decision 2026-12-02): saving a page whose custom code elements are new or changed needs the
--     permission `sites.custom_code` and the platform switch on (`sites.settings.custom_code` <> 'off'); audited
--     as settings_changed {what: custom_code_saved, page, nodes: [{id, bytes}]} (never the code itself).
--   * Saved blocks (`site_blocks`, org-scoped, RLS, `sites.edit` to write) and the platform section library
--     (`site_library`, read by members).
--   * Media metadata: alt text, focal point, folder on `site_images`; usage counted on read.
--   * Theme: v2 design tokens (colours, swatches, fonts, buttons); a palette locked by the platform is refused.
--   * Consent: testimonials / before-after widgets anywhere in a v2 tree are checked like v1 sections.
--   * AI: `draft_page` with kind `section` (one section, spec 025 «ابنيلي سكشن») shares the clinic's AI allowance.

-- Draft check --------------------------------------------------------------------------------------------------------
create or replace function public._site_draft_check_v2(p_draft jsonb)
returns void
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_types text[] := public._site_node_types();
  v_layouts jsonb := public._site_layouts();
  r record;
  v_count int := 0;
  v_ids text[] := '{}';
  v_codes int := 0;
  v_kind text;
begin
  if (select count(*) from jsonb_object_keys(p_draft) k where k not in ('schema', 'sections', 'page', 'header', 'footer')) > 0
     or p_draft -> 'schema' is distinct from '2'::jsonb or jsonb_typeof(p_draft -> 'sections') is distinct from 'array'
     or jsonb_array_length(p_draft -> 'sections') > 40
     or (p_draft ? 'page' and jsonb_typeof(p_draft -> 'page') <> 'object')
     or (p_draft ? 'header' and jsonb_typeof(p_draft -> 'header') <> 'object')
     or (p_draft ? 'footer' and jsonb_typeof(p_draft -> 'footer') <> 'object') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  for r in
    with recursive t(n, depth) as (
      select s, 0 from jsonb_array_elements(p_draft -> 'sections') s
      union all select p_draft -> 'header', 0 where p_draft ? 'header'
      union all select p_draft -> 'footer', 0 where p_draft ? 'footer'
      union all
      select c, t.depth + 1 from t,
             jsonb_array_elements(case when jsonb_typeof(t.n -> 'children') = 'array' then t.n -> 'children' else '[]'::jsonb end) c
       where t.depth < 4
    )
    select n, depth from t
  loop
    v_count := v_count + 1;
    if v_count > 800 or jsonb_typeof(r.n) <> 'object' or r.depth > 3
       or (select count(*) from jsonb_object_keys(r.n) k where k not in ('id', 'type', 'props', 'style', 'children')) > 0
       or coalesce(r.n ->> 'id', '') !~ '^[a-z0-9]{1,12}$' or (r.n ->> 'id') = any (v_ids)
       or not ((r.n ->> 'type') = any (v_types))
       or (r.n ? 'props' and jsonb_typeof(r.n -> 'props') <> 'object')
       or (r.n ? 'style' and jsonb_typeof(r.n -> 'style') <> 'object') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    v_ids := v_ids || (r.n ->> 'id');
    v_kind := case r.n ->> 'type' when 'section' then 'section' when 'row' then 'row' when 'column' then 'column' else 'item' end;
    -- Nesting: page → section → row → column → item; nothing else.
    if v_kind <> (array['section', 'row', 'column', 'item'])[r.depth + 1] then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_kind = 'item' and r.n ? 'children' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_kind <> 'item' and jsonb_typeof(r.n -> 'children') is distinct from 'array' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_kind = 'section' and jsonb_array_length(r.n -> 'children') not between 1 and 12 then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_kind = 'row' and jsonb_array_length(r.n -> 'children')
       is distinct from (v_layouts ->> coalesce(r.n #>> '{props,layout}', '1'))::int then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_kind = 'column' and jsonb_array_length(r.n -> 'children') > 30 then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if r.n ->> 'type' = 'code' then
      v_codes := v_codes + 1;
      if v_codes > 5
         or coalesce(octet_length(r.n #>> '{props,html}'), 0) + coalesce(octet_length(r.n #>> '{props,css}'), 0)
            + coalesce(octet_length(r.n #>> '{props,js}'), 0) > 61440 then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end if;
  end loop;
end;
$$;

create or replace function public._site_draft_check(p_draft jsonb)
returns void
language plpgsql
immutable
set search_path = ''
as $$
declare
  s jsonb;
  ids text[] := '{}';
begin
  if p_draft is null or jsonb_typeof(p_draft) <> 'object' or octet_length(p_draft::text) > 200000 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  -- Builder v2 (spec 025).
  if p_draft ? 'schema' then
    perform public._site_draft_check_v2(p_draft);
    return;
  end if;
  if (select count(*) from jsonb_object_keys(p_draft) k where k not in ('v', 'sections')) > 0
     or p_draft -> 'v' is distinct from '1'::jsonb or jsonb_typeof(p_draft -> 'sections') is distinct from 'array'
     or jsonb_array_length(p_draft -> 'sections') > 30 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  for s in select * from jsonb_array_elements(p_draft -> 'sections') loop
    if jsonb_typeof(s) <> 'object'
       or (select count(*) from jsonb_object_keys(s) k where k not in ('id', 'type', 'version', 'content', 'settings')) > 0
       or coalesce(s ->> 'id', '') !~ '^[a-z0-9]{1,12}$' or (s ->> 'id') = any (ids)
       or not ((s ->> 'type') = any (public._site_section_types()))
       or jsonb_typeof(s -> 'version') is distinct from 'number'
       or jsonb_typeof(s -> 'content') is distinct from 'object'
       or (s ? 'settings' and jsonb_typeof(s -> 'settings') <> 'object')
       or (s ? 'settings' and (select count(*) from jsonb_object_keys(s -> 'settings') k
                               where k not in ('desktop', 'tablet', 'mobile')) > 0) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    ids := ids || (s ->> 'id');
  end loop;
end;
$$;

-- Every node of a v2 draft (header, sections, footer), depth first; empty for a v1 draft.
create or replace function public._site_draft_nodes(p_draft jsonb)
returns setof jsonb
language sql
immutable
set search_path = ''
as $$
  with recursive t(n, depth) as (
    select s, 0 from jsonb_array_elements(case when p_draft ? 'schema' and jsonb_typeof(p_draft -> 'sections') = 'array'
                                                then p_draft -> 'sections' else '[]'::jsonb end) s
    union all select p_draft -> 'header', 0 where p_draft ? 'schema' and jsonb_typeof(p_draft -> 'header') = 'object'
    union all select p_draft -> 'footer', 0 where p_draft ? 'schema' and jsonb_typeof(p_draft -> 'footer') = 'object'
    union all
    select c, t.depth + 1 from t,
           jsonb_array_elements(case when jsonb_typeof(t.n -> 'children') = 'array' then t.n -> 'children' else '[]'::jsonb end) c
     where t.depth < 4
  )
  select n from t where jsonb_typeof(n) = 'object'
$$;

-- Custom code elements of a draft: [{id, bytes, sha}] by id (what changed is compared, never shown).
create or replace function public._site_code_nodes(p_draft jsonb)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', n ->> 'id',
           'bytes', coalesce(octet_length(n #>> '{props,html}'), 0) + coalesce(octet_length(n #>> '{props,css}'), 0)
                    + coalesce(octet_length(n #>> '{props,js}'), 0),
           'sha', encode(sha256(convert_to(coalesce(n -> 'props', '{}'::jsonb)::text, 'UTF8')), 'hex')) order by n ->> 'id'), '[]'::jsonb)
  from public._site_draft_nodes(coalesce(p_draft, '{}'::jsonb)) n
  where n ->> 'type' = 'code'
$$;

-- New or changed custom code needs `sites.custom_code` and the platform switch on; removing it does not.
create or replace function public._site_code_guard(p_org uuid, p_site uuid, p_page uuid, p_old jsonb, p_new jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old jsonb := public._site_code_nodes(p_old);
  v_new jsonb := public._site_code_nodes(p_new);
  v_added boolean;
begin
  if v_old = v_new then
    return;
  end if;
  select exists (select 1 from jsonb_array_elements(v_new) x where not (v_old @> jsonb_build_array(x))) into v_added;
  if v_added then
    if not public.has_permission(p_org, 'sites.custom_code') then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    if (select s.settings ->> 'custom_code' from public.sites s where s.id = p_site) = 'off' then
      raise exception 'custom_code_off' using errcode = 'P0001';
    end if;
  end if;
  perform public._site_audit(p_org, p_site, 'settings_changed', jsonb_build_object(
    'what', 'custom_code_saved', 'page', p_page,
    'nodes', (select coalesce(jsonb_agg(jsonb_build_object('id', x ->> 'id', 'bytes', (x ->> 'bytes')::int)), '[]'::jsonb)
              from jsonb_array_elements(v_new) x),
    'removed', (select count(*) from jsonb_array_elements(v_old) x
                 where not exists (select 1 from jsonb_array_elements(v_new) y where y ->> 'id' = x ->> 'id'))));
end;
$$;

create or replace function public.site_page_save(p_org uuid, p_page uuid, p_rev int, p_draft jsonb,
                                                 p_title jsonb default null, p_slug text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
  p public.site_pages;
  v_slug text;
  v_old_slug text;
begin
  select * into p from public.site_pages x where x.id = p_page and x.site_id = s.id and x.deleted_at is null for update;
  if p.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if p_rev is distinct from p.rev then
    raise exception 'version_conflict' using errcode = 'P0001';
  end if;
  perform public._site_draft_check(p_draft);
  -- Spec 025: header / footer of the site live on the home page only.
  if p.slug <> '' and (p_draft ? 'header' or p_draft ? 'footer') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  perform public._site_code_guard(p_org, s.id, p.id, p.draft, p_draft);
  v_slug := p.slug;
  v_old_slug := p.slug;
  if p_slug is not null and p_slug is distinct from p.slug then
    if p.slug = '' then
      raise exception 'slug_invalid' using errcode = 'P0001';
    end if;
    v_slug := public._site_slug_check(s.id, p_slug, p.id);
  end if;
  update public.site_pages
     set draft = p_draft, title = case when p_title is null then title else public._site_title_check(p_title) end,
         slug = v_slug, rev = rev + 1,
         draft_at = now(), draft_by = public.my_member_id(p_org)
   where id = p.id
  returning * into p;
  perform public._site_editor_audit(p_org, s.id, 'page_saved', jsonb_build_object('page', p.id, 'rev', p.rev));
  if v_slug is distinct from v_old_slug then
    perform public._site_editor_audit(p_org, s.id, 'page_renamed',
                                      jsonb_build_object('page', p.id, 'before', v_old_slug, 'after', v_slug));
  end if;
  return jsonb_build_object('id', p.id, 'rev', p.rev, 'slug', p.slug, 'title', p.title, 'draft_at', p.draft_at);
end;
$$;

create or replace function public.site_page_add(p_org uuid, p_site_rev int, p_kind text, p_slug text, p_title jsonb,
                                                p_draft jsonb default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  v_slug text;
  v_draft jsonb := coalesce(p_draft, '{"schema": 2, "sections": []}'::jsonb);
  v_pos int;
  p public.site_pages;
begin
  if p_site_rev is distinct from s.draft_rev then
    raise exception 'version_conflict' using errcode = 'P0001';
  end if;
  if p_kind is null or p_kind not in ('page', 'landing') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if (select count(*) from public.site_pages x where x.site_id = s.id and x.deleted_at is null)
     >= (public._site_editor_limits() ->> 'max_pages')::int then
    raise exception 'too_many' using errcode = 'P0001';
  end if;
  v_slug := public._site_slug_check(s.id, p_slug, null);
  perform public._site_draft_check(v_draft);
  if v_draft ? 'header' or v_draft ? 'footer' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select coalesce(max(x.position), -1) + 1 into v_pos from public.site_pages x where x.site_id = s.id and x.deleted_at is null;
  insert into public.site_pages (org_id, site_id, kind, slug, title, position, draft, draft_by)
  values (p_org, s.id, p_kind, v_slug, public._site_title_check(coalesce(p_title, '{}'::jsonb)), v_pos, v_draft,
          public.my_member_id(p_org))
  returning * into p;
  perform public._site_code_guard(p_org, s.id, p.id, null, v_draft);
  update public.sites set draft_rev = draft_rev + 1, updated_at = now() where id = s.id returning draft_rev into s.draft_rev;
  perform public._site_editor_audit(p_org, s.id, 'page_added', jsonb_build_object('page', p.id, 'slug', p.slug, 'kind', p.kind));
  return jsonb_build_object('id', p.id, 'rev', p.rev, 'slug', p.slug, 'kind', p.kind, 'title', p.title,
                            'position', p.position, 'draft', p.draft, 'site_rev', s.draft_rev);
end;
$$;

-- Consent (SEC-022): v1 sections and v2 widgets anywhere in the tree (section = the widget's node id).
create or replace function public._site_consent_gaps(p_site uuid, p_pages jsonb)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with secs as (
    select coalesce(pg ->> 'slug', '') as page, sec ->> 'id' as section, sec ->> 'type' as type, sec -> 'content' as content
      from jsonb_array_elements(case when jsonb_typeof(p_pages) = 'array' then p_pages else '[]' end) pg,
           jsonb_array_elements(case when jsonb_typeof(pg #> '{draft,sections}') = 'array' and not (pg -> 'draft' ? 'schema')
                                     then pg #> '{draft,sections}' else '[]' end) sec
     where sec ->> 'type' in ('testimonials', 'before_after')
    union all
    select coalesce(pg ->> 'slug', ''), n ->> 'id', n ->> 'type', coalesce(n -> 'props', '{}'::jsonb)
      from jsonb_array_elements(case when jsonb_typeof(p_pages) = 'array' then p_pages else '[]' end) pg,
           public._site_draft_nodes(pg -> 'draft') n
     where n ->> 'type' in ('testimonials', 'before_after')
  ), items as (
    select s.page, s.section, s.type, it.value as item, it.ordinality as n
      from secs s,
           jsonb_array_elements(case
             when s.type = 'testimonials' and jsonb_typeof(s.content -> 'items') = 'array' then s.content -> 'items'
             when s.type = 'before_after' and jsonb_typeof(s.content -> 'pairs') = 'array' then s.content -> 'pairs'
             else '[]' end) with ordinality it
  ), gaps as (
    select i.page, i.section, i.type, i.n,
           case
             when i.type = 'testimonials' then
               case when i.item -> 'consented' = 'true'::jsonb then null else 'consent_missing' end
             when coalesce(i.item ->> 'consent', '') = '' then 'consent_missing'
             when (i.item ->> 'consent') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                  or not exists (select 1 from public.site_consents c
                                  where c.id = (i.item ->> 'consent')::uuid and c.site_id = p_site
                                    and c.kind = 'before_after' and c.withdrawn_at is null) then 'consent_unknown'
           end as code
      from items i
  )
  select coalesce(jsonb_agg(jsonb_build_object('page', g.page, 'section', g.section, 'type', g.type, 'item', g.n,
                                               'code', g.code) order by g.page, g.section, g.n), '[]'::jsonb)
    from gaps g where g.code is not null
$$;

-- Theme (v2 tokens) ---------------------------------------------------------------------------------------------------
create or replace function public.site_theme_save(p_org uuid, p_site_rev int, p_theme jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  v_fonts text[] := array['sans', 'serif', 'rounded', 'cairo', 'tajawal', 'plex', 'almarai'];
begin
  if p_site_rev is distinct from s.draft_rev then
    raise exception 'version_conflict' using errcode = 'P0001';
  end if;
  if p_theme is null or jsonb_typeof(p_theme) <> 'object' or octet_length(p_theme::text) > 4000 or exists (
       select 1 from jsonb_each(p_theme) e
        where not case e.key
                    when 'palette' then (e.value #>> '{}') in ('teal', 'blue', 'coral', 'green', 'plum', 'slate')
                    when 'font' then (e.value #>> '{}') = any (v_fonts)
                    when 'font_heading' then (e.value #>> '{}') = any (v_fonts)
                    when 'corners' then (e.value #>> '{}') in ('square', 'soft', 'round')
                    when 'style' then (e.value #>> '{}') in ('classic', 'bold', 'landing')
                    when 'buttons' then (e.value #>> '{}') in ('solid', 'soft', 'outline')
                    when 'colors' then jsonb_typeof(e.value) = 'object' and not exists (
                      select 1 from jsonb_each(e.value) c
                       where c.key not in ('primary', 'accent', 'text', 'muted', 'bg', 'surface', 'soft', 'success', 'danger')
                          or jsonb_typeof(c.value) <> 'string' or (c.value #>> '{}') !~ '^#[0-9a-fA-F]{6}$')
                    when 'swatches' then jsonb_typeof(e.value) = 'array' and jsonb_array_length(e.value) <= 6 and not exists (
                      select 1 from jsonb_array_elements(e.value) w
                       where jsonb_typeof(w) <> 'object' or coalesce(w ->> 'name', '') !~ '^[a-z0-9]{1,12}$'
                          or coalesce(w ->> 'hex', '') !~ '^#[0-9a-fA-F]{6}$'
                          or (select count(*) from jsonb_object_keys(w) k where k not in ('name', 'hex')) > 0)
                    else false end) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  -- A palette the platform locked (agency mode) keeps its colours.
  if coalesce((s.settings ->> 'palette_locked')::boolean, false)
     and (p_theme -> 'colors' is distinct from s.theme -> 'colors' or p_theme -> 'swatches' is distinct from s.theme -> 'swatches'
          or p_theme -> 'palette' is distinct from s.theme -> 'palette') then
    raise exception 'palette_locked' using errcode = 'P0001';
  end if;
  update public.sites set theme = p_theme, draft_rev = draft_rev + 1, updated_at = now() where id = s.id
  returning draft_rev into s.draft_rev;
  perform public._site_editor_audit(p_org, s.id, 'theme_saved', jsonb_build_object('before', s.theme, 'after', p_theme));
  return jsonb_build_object('site_rev', s.draft_rev, 'theme', p_theme);
end;
$$;

-- Saved blocks ---------------------------------------------------------------------------------------------------------
create table if not exists public.site_blocks (
  id         uuid primary key default gen_random_uuid(),
  org_id     uuid not null references public.organizations (id),
  site_id    uuid not null,
  name       text not null check (char_length(name) between 1 and 60),
  kind       text not null check (kind in ('section', 'row')),
  node       jsonb not null check (jsonb_typeof(node) = 'object' and octet_length(node::text) <= 100000),
  created_by uuid references public.members (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create index if not exists site_blocks_site_idx on public.site_blocks (site_id, org_id) where deleted_at is null;
create index if not exists site_blocks_org_idx on public.site_blocks (org_id);
alter table public.site_blocks enable row level security;
revoke all on public.site_blocks from anon, authenticated;
grant select on public.site_blocks to authenticated;
do $p$
begin
  if not exists (select 1 from pg_policies where tablename = 'site_blocks' and policyname = 'site_blocks_select') then
    create policy site_blocks_select on public.site_blocks for select to authenticated
      using (public.has_permission(org_id, 'sites.view'));
  end if;
end
$p$;

create or replace function public.site_block_list(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
begin
  return (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'name', b.name, 'kind', b.kind, 'node', b.node,
                                                       'updated_at', b.updated_at) order by b.updated_at desc), '[]'::jsonb)
          from public.site_blocks b where b.site_id = s.id and b.deleted_at is null);
end;
$$;

-- Saves (p_id null: new) a section or a row the clinic reuses. The node is validated in full by the Worker
-- (validateSite on a page that holds it); here: shape, size, type, count (at most 100 blocks per site).
create or replace function public.site_block_save(p_org uuid, p_id uuid, p_name text, p_kind text, p_node jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  v_name text := btrim(coalesce(p_name, ''));
  v_draft jsonb;
  b public.site_blocks;
begin
  if char_length(v_name) not between 1 and 60 or v_name ~ '[\x01-\x1f\x7f]' or p_kind not in ('section', 'row')
     or jsonb_typeof(p_node) is distinct from 'object' or p_node ->> 'type' is distinct from p_kind then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  v_draft := jsonb_build_object('schema', 2, 'sections', jsonb_build_array(
    case when p_kind = 'section' then p_node
         else jsonb_build_object('id', 'blk0wrap', 'type', 'section', 'children', jsonb_build_array(p_node)) end));
  perform public._site_draft_check(v_draft);
  if jsonb_array_length(public._site_code_nodes(v_draft)) > 0 and not public.has_permission(p_org, 'sites.custom_code') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_id is null then
    if (select count(*) from public.site_blocks x where x.site_id = s.id and x.deleted_at is null) >= 100 then
      raise exception 'too_many' using errcode = 'P0001';
    end if;
    insert into public.site_blocks (org_id, site_id, name, kind, node, created_by)
    values (p_org, s.id, v_name, p_kind, p_node, public.my_member_id(p_org)) returning * into b;
  else
    update public.site_blocks x set name = v_name, kind = p_kind, node = p_node, updated_at = now()
     where x.id = p_id and x.site_id = s.id and x.deleted_at is null returning * into b;
    if b.id is null then
      raise exception 'not_found' using errcode = 'P0001';
    end if;
  end if;
  perform public._site_editor_audit(p_org, s.id, 'block_saved', jsonb_build_object('block', b.id, 'kind', b.kind));
  return jsonb_build_object('id', b.id, 'name', b.name, 'kind', b.kind, 'updated_at', b.updated_at);
end;
$$;

create or replace function public.site_block_delete(p_org uuid, p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
begin
  update public.site_blocks x set deleted_at = now() where x.id = p_id and x.site_id = s.id and x.deleted_at is null;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  perform public._site_editor_audit(p_org, s.id, 'block_deleted', jsonb_build_object('block', p_id));
  return jsonb_build_object('ok', true);
end;
$$;

-- Section library (platform, read by members) ----------------------------------------------------------------------
create table if not exists public.site_library (
  key        text primary key check (key ~ '^[a-z0-9_]{2,40}$'),
  name       jsonb not null check (jsonb_typeof(name) = 'object'),
  category   text not null check (category ~ '^[a-z_]{2,20}$'),
  vertical   text,
  section    jsonb not null check (jsonb_typeof(section) = 'object' and octet_length(section::text) <= 100000),
  position   smallint not null default 0,
  is_active  boolean not null default true,
  updated_at timestamptz not null default now()
);
alter table public.site_library enable row level security;
revoke all on public.site_library from anon, authenticated;

create or replace function public.site_library_list()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('key', l.key, 'name', l.name, 'category', l.category, 'vertical', l.vertical,
                                               'section', l.section) order by l.position, l.key), '[]'::jsonb)
    from public.site_library l where l.is_active and (select auth.uid()) is not null
$$;

-- Media metadata -------------------------------------------------------------------------------------------------------
alter table public.site_images add column if not exists alt jsonb not null default '{}'::jsonb
  check (jsonb_typeof(alt) = 'object' and octet_length(alt::text) <= 2000);
alter table public.site_images add column if not exists focal_x smallint not null default 50 check (focal_x between 0 and 100);
alter table public.site_images add column if not exists focal_y smallint not null default 50 check (focal_y between 0 and 100);
alter table public.site_images add column if not exists folder text not null default ''
  check (folder ~ '^[\w \-]{0,40}$');

create or replace function public.site_media_list(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
begin
  return (select coalesce(jsonb_agg(jsonb_build_object('file', i.file, 'url', '/media/' || i.file, 'type', i.content_type,
                                                       'bytes', i.bytes, 'width', i.width, 'height', i.height,
                                                       'alt', i.alt, 'fx', i.focal_x, 'fy', i.focal_y, 'folder', i.folder,
                                                       -- usage: pages whose draft uses the file (theme logo not counted)
                                                       'usage', (select count(*) from public.site_pages p
                                                                  where p.site_id = s.id and p.deleted_at is null
                                                                    and strpos(p.draft::text, '/media/' || i.file) > 0),
                                                       'at', i.created_at) order by i.created_at desc), '[]'::jsonb)
          from public.site_images i where i.site_id = s.id and i.deleted_at is null);
end;
$$;

create or replace function public.site_media_update(p_org uuid, p_file text, p_alt jsonb, p_fx int, p_fy int, p_folder text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
begin
  if p_alt is null or jsonb_typeof(p_alt) <> 'object' or exists (
       select 1 from jsonb_each(p_alt) e where e.key !~ '^[a-z]{2,3}$' or jsonb_typeof(e.value) <> 'string'
                                           or char_length(e.value #>> '{}') > 160 or (e.value #>> '{}') ~ '[\x01-\x1f\x7f]')
     or coalesce(p_fx, -1) not between 0 and 100 or coalesce(p_fy, -1) not between 0 and 100
     or coalesce(p_folder, '') !~ '^[\w \-]{0,40}$' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.site_images i set alt = p_alt, focal_x = p_fx, focal_y = p_fy, folder = btrim(coalesce(p_folder, ''))
   where i.site_id = s.id and i.file = p_file and i.deleted_at is null;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  return jsonb_build_object('file', p_file, 'alt', p_alt, 'fx', p_fx, 'fy', p_fy, 'folder', btrim(coalesce(p_folder, '')));
end;
$$;

-- AI: one section (`draft_page` + kind `section`) ------------------------------------------------------------------------
create or replace function public.site_ai_begin(p_org uuid, p_action text, p_kind text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  a public.ai_settings;
  q jsonb;
  v_id uuid;
  v_today_requests bigint;
begin
  if coalesce(p_action, '') not in ('draft_page', 'rewrite_section')
     or (p_action = 'draft_page' and coalesce(p_kind, '') not in ('home', 'page', 'landing', 'section'))
     or (p_action = 'rewrite_section' and coalesce(p_kind, '') not in ('improve', 'shorten', 'translate')) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select * into a from public.ai_settings x where x.id = 1;
  select coalesce(sum(u.requests), 0) into v_today_requests from public.ai_usage u where u.day = current_date;
  if a.id is null or a.key_secret_id is null or (a.paused_until is not null and a.paused_until > now())
     or v_today_requests >= coalesce(a.daily_requests, 0) then
    raise exception 'ai_off' using errcode = 'P0001';
  end if;
  q := public._site_ai_quota(p_org);
  if (q ->> 'day_used')::int >= (q ->> 'day_max')::int then
    raise exception 'quota_day' using errcode = 'P0001';
  end if;
  if (q ->> 'month_used')::int >= (q ->> 'month_max')::int then
    raise exception 'quota_month' using errcode = 'P0001';
  end if;
  insert into public.site_ai_usage (org_id, site_id, member_id, action, kind, model)
  values (p_org, s.id, public.my_member_id(p_org), p_action, p_kind, a.model)
  returning id into v_id;
  return jsonb_build_object(
    'usage_id', v_id,
    'model', a.model,
    'site', jsonb_build_object('id', s.id, 'subdomain', s.subdomain, 'default_lang', s.default_lang,
                               'extra_langs', to_jsonb(s.extra_langs), 'theme', s.theme),
    'languages', (select coalesce(jsonb_agg(jsonb_build_object('code', l.code, 'dir', l.dir, 'name', l.name)
                                            order by l.position), '[]'::jsonb)
                  from public.site_languages l where l.code = s.default_lang or l.code = any (s.extra_langs)),
    'data', case when p_action = 'draft_page' then public._site_data(p_org) end,
    -- The site's own media (an image the owner picked for the AI section must be one of these).
    'media', case when p_kind = 'section' then (select coalesce(jsonb_agg('/media/' || i.file), '[]'::jsonb)
                                                  from public.site_images i where i.site_id = s.id and i.deleted_at is null) end,
    'quota', public._site_ai_quota(p_org));
end;
$$;

-- Editor door: blocks, library, media metadata, code check ---------------------------------------------------------------
create or replace function public.site_editor_more(p_session text, p_host text, p_action text, p_args jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.site_editor_sessions := public._site_editor_session(p_session, p_host);
  a jsonb := coalesce(p_args, '{}'::jsonb);
begin
  begin
    case p_action
      when 'consent_list' then
        return public.site_consent_list(e.org_id);
      when 'consent_add' then
        return public.site_consent_add(e.org_id, a ->> 'kind', a ->> 'subject_label', a ->> 'what', a ->> 'how');
      when 'ai_begin' then
        return public.site_ai_begin(e.org_id, a ->> 'action', a ->> 'kind');
      when 'ai_quota' then
        return public.site_ai_quota(e.org_id);
      when 'block_list' then
        return public.site_block_list(e.org_id);
      when 'block_save' then
        return public.site_block_save(e.org_id, (a ->> 'id')::uuid, a ->> 'name', a ->> 'kind', a -> 'node');
      when 'block_delete' then
        return public.site_block_delete(e.org_id, (a ->> 'id')::uuid);
      when 'library_list' then
        return public.site_library_list();
      when 'media_update' then
        return public.site_media_update(e.org_id, a ->> 'file', a -> 'alt', (a ->> 'fx')::int, (a ->> 'fy')::int, a ->> 'folder');
      when 'code_check' then
        -- The live preview of custom code (code origin, 1 hour) is for members who may save it.
        if not public.has_permission(e.org_id, 'sites.custom_code') then
          raise exception 'not_allowed' using errcode = 'P0001';
        end if;
        if (select s.settings ->> 'custom_code' from public.sites s where s.id = e.site_id) = 'off' then
          raise exception 'custom_code_off' using errcode = 'P0001';
        end if;
        return jsonb_build_object('ok', true);
      when 'storage_usage' then
        return public.org_storage_usage(e.org_id);
      else
        raise exception 'not_found' using errcode = 'P0001';
    end case;
  exception
    when invalid_text_representation or numeric_value_out_of_range or invalid_parameter_value then
      raise exception 'invalid_value' using errcode = 'P0001';
  end;
end;
$$;

revoke all on function public._site_draft_check_v2(jsonb) from public, anon, authenticated;
revoke all on function public._site_draft_nodes(jsonb) from public, anon, authenticated;
revoke all on function public._site_code_nodes(jsonb) from public, anon, authenticated;
revoke all on function public._site_code_guard(uuid, uuid, uuid, jsonb, jsonb) from public, anon, authenticated;
revoke all on function public.site_block_list(uuid) from public, anon;
revoke all on function public.site_block_save(uuid, uuid, text, text, jsonb) from public, anon;
revoke all on function public.site_block_delete(uuid, uuid) from public, anon;
revoke all on function public.site_library_list() from public, anon;
revoke all on function public.site_media_update(uuid, text, jsonb, int, int, text) from public, anon;
grant execute on function public.site_block_list(uuid) to authenticated;
grant execute on function public.site_block_save(uuid, uuid, text, text, jsonb) to authenticated;
grant execute on function public.site_block_delete(uuid, uuid) to authenticated;
grant execute on function public.site_library_list() to authenticated;
grant execute on function public.site_media_update(uuid, text, jsonb, int, int, text) to authenticated;
