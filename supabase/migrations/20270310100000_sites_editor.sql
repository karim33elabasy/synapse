-- Spec 024 phase 2, US5 (T036, T038): the visual editor's server side. Non-destructive: new columns with
-- defaults, new tables, new functions; no existing function body changes.
--
-- Tables (org_id + RLS; not synced; written only by the functions below):
--   site_editor_links     one-time sign-in links (sha-256 of the token only), valid 2 minutes, single use, bound to
--                         one member, one clinic and one site (FR-014, SEC-021).
--   site_editor_sessions  the editor session a link is exchanged for (sha-256 only), 4 hours, one site, one member.
--   site_images           pictures uploaded through the editor; the files live in R2 `media/<subdomain>/<file>`
--                         (never Supabase Storage, FR-020a); per-site quota.
--   site_consents         recorded consent for testimonials / before-after (T040 uses it; read with sites.view).
-- Columns: sites.draft_rev (theme and page list), site_pages.rev (one page): optimistic version checks.
--
-- Member functions (authenticated; `sites.edit`; refusals: not_allowed, needs_site, not_found, version_conflict,
-- invalid_value, slug_invalid, slug_reserved, slug_taken, too_many, quota):
--   site_editor_load(p_org)                                         → site, languages, pages with drafts, clinic data,
--                                                                     media, limits
--   site_page_save(p_org, p_page, p_rev, p_draft, p_title, p_slug)  → {id, rev, slug, draft_at}
--   site_page_add(p_org, p_site_rev, p_kind, p_slug, p_title, p_draft) → {id, rev, slug, position, site_rev}
--   site_page_delete(p_org, p_page, p_site_rev)                     → {site_rev} (soft: deleted_at; home refused)
--   site_pages_order(p_org, p_site_rev, p_ids)                      → {site_rev}
--   site_theme_save(p_org, p_site_rev, p_theme)                     → {site_rev, theme}
--   site_media_quota(p_org, p_bytes) / site_media_add(…) / site_media_list(p_org)
--   site_editor_link_create(p_org)                                  → {token, subdomain, root_domain, expires_in}
-- Worker functions (role anon through PostgREST, but only with the Worker's shared secret in the request header
-- `x-sites-secret`, checked by sites_secret_ok; anything else answers not_found):
--   site_editor_open(p_link, p_host)                     link → session {session, expires_at, max_age}
--   site_editor_call(p_session, p_host, p_action, p_args) one editor request on behalf of the session's member:
--                                                         the member's identity is set for this transaction only, so
--                                                         every member function above checks `sites.edit` itself.
-- Audit: site_audit has a fixed action list (changing it means replacing the constraint); editor changes are written as
-- `settings_changed` with detail.what = page_saved (at most one row per page and member per 10 minutes), page_added,
-- page_deleted, page_renamed, pages_ordered, theme_saved, editor_opened, image_added.

-- Columns ----------------------------------------------------------------------------------------------------------
alter table public.sites add column if not exists draft_rev int not null default 1 check (draft_rev > 0);
alter table public.site_pages add column if not exists rev int not null default 1 check (rev > 0);

-- Tables -----------------------------------------------------------------------------------------------------------
create table if not exists public.site_editor_links (
  id         uuid primary key default gen_random_uuid(),
  org_id     uuid not null references public.organizations (id),
  site_id    uuid not null,
  member_id  uuid not null references public.members (id),
  user_id    uuid not null,
  token_sha  text not null unique check (token_sha ~ '^[0-9a-f]{64}$'),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  used_at    timestamptz,
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create index if not exists site_editor_links_site_idx on public.site_editor_links (site_id, org_id);
create index if not exists site_editor_links_org_idx on public.site_editor_links (org_id);
create index if not exists site_editor_links_member_idx on public.site_editor_links (member_id, created_at);

create table if not exists public.site_editor_sessions (
  id           uuid primary key default gen_random_uuid(),
  org_id       uuid not null references public.organizations (id),
  site_id      uuid not null,
  member_id    uuid not null references public.members (id),
  user_id      uuid not null,
  link_id      uuid not null references public.site_editor_links (id),
  token_sha    text not null unique check (token_sha ~ '^[0-9a-f]{64}$'),
  created_at   timestamptz not null default now(),
  expires_at   timestamptz not null,
  last_seen_at timestamptz not null default now(),
  ended_at     timestamptz,
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create index if not exists site_editor_sessions_site_idx on public.site_editor_sessions (site_id, org_id);
create index if not exists site_editor_sessions_org_idx on public.site_editor_sessions (org_id);
create index if not exists site_editor_sessions_member_idx on public.site_editor_sessions (member_id);
create index if not exists site_editor_sessions_link_idx on public.site_editor_sessions (link_id);

create table if not exists public.site_images (
  id           uuid primary key default gen_random_uuid(),
  org_id       uuid not null references public.organizations (id),
  site_id      uuid not null,
  file         text not null unique check (file ~ '^[0-9a-f]{32}\.(webp|jpg|png)$'),
  r2_key       text not null check (char_length(r2_key) <= 200),
  content_type text not null check (content_type in ('image/webp', 'image/jpeg', 'image/png')),
  bytes        int not null check (bytes between 1 and 5242880),
  width        int not null check (width between 1 and 8000),
  height       int not null check (height between 1 and 8000),
  sha256       text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  created_by   uuid references public.members (id),
  created_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create index if not exists site_images_site_idx on public.site_images (site_id, org_id);
create index if not exists site_images_org_idx on public.site_images (org_id);
create index if not exists site_images_by_idx on public.site_images (created_by);

create table if not exists public.site_consents (
  id            uuid primary key default gen_random_uuid(),
  org_id        uuid not null references public.organizations (id),
  site_id       uuid not null,
  kind          text not null check (kind in ('testimonial', 'before_after', 'photo')),
  -- Initials or a first name only: never a phone, a file number or a full name.
  subject_label text not null check (char_length(subject_label) between 1 and 40),
  scope         jsonb not null default '{}' check (jsonb_typeof(scope) = 'object'),
  recorded_by   uuid references public.members (id),
  recorded_at   timestamptz not null default now(),
  withdrawn_at  timestamptz,
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create index if not exists site_consents_site_idx on public.site_consents (site_id, org_id);
create index if not exists site_consents_org_idx on public.site_consents (org_id);
create index if not exists site_consents_by_idx on public.site_consents (recorded_by);

alter table public.site_editor_links enable row level security;
alter table public.site_editor_sessions enable row level security;
alter table public.site_images enable row level security;
alter table public.site_consents enable row level security;
revoke all on public.site_editor_links, public.site_editor_sessions from anon, authenticated;
revoke all on public.site_images, public.site_consents from anon, authenticated;
grant select on public.site_images, public.site_consents to authenticated;

do $p$
begin
  if not exists (select 1 from pg_policies where tablename = 'site_images' and policyname = 'site_images_select') then
    create policy site_images_select on public.site_images for select to authenticated
      using (public.has_permission(org_id, 'sites.view'));
  end if;
  if not exists (select 1 from pg_policies where tablename = 'site_consents' and policyname = 'site_consents_select') then
    create policy site_consents_select on public.site_consents for select to authenticated
      using (public.has_permission(org_id, 'sites.view'));
  end if;
end
$p$;

-- Helpers ----------------------------------------------------------------------------------------------------------
create or replace function public._site_editor_limits()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"max_pages": 20, "max_sections": 30, "draft_bytes": 200000, "link_seconds": 120, "session_seconds": 14400,
           "media_max_bytes": 5242880, "media_quota_files": 300, "media_quota_bytes": 314572800}'::jsonb
$$;

-- Same lists as sites/src/schema.ts (LIBRARY, RESERVED_SLUGS_LIST) and sites/src/theme.ts.
create or replace function public._site_section_types()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['hero', 'text', 'services', 'doctors', 'hours', 'offer', 'faq', 'form', 'whatsapp', 'contact',
               'footer', 'gallery']
$$;

-- A page slug: pattern, reserved words (Worker routes, asset folders, language codes) and unique in the site.
create or replace function public._site_slug_check(p_site uuid, p_slug text, p_except uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v text := lower(btrim(coalesce(p_slug, '')));
begin
  if v !~ '^[a-z0-9-]{1,40}$' or v ~ '^-|-$|--' then
    raise exception 'slug_invalid' using errcode = 'P0001';
  end if;
  if v = any (array['assets', 'media', 'q', 'api', 'admin', 'preview', 'editor', '404', 'robots', 'sitemap', 'index'])
     or exists (select 1 from public.site_languages l where l.code = v) then
    raise exception 'slug_reserved' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.site_pages p where p.site_id = p_site and p.deleted_at is null and p.slug = v
             and p.id is distinct from p_except) then
    raise exception 'slug_taken' using errcode = 'P0001';
  end if;
  return v;
end;
$$;

-- Shape and size of a page draft (the full check is validateSite in the Worker; this is the server's floor).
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
  if p_draft is null or jsonb_typeof(p_draft) <> 'object' or octet_length(p_draft::text) > 200000
     or (select count(*) from jsonb_object_keys(p_draft) k where k not in ('v', 'sections')) > 0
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

-- A title: language code → text of at most 80 characters.
create or replace function public._site_title_check(p_title jsonb)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
begin
  if p_title is null or jsonb_typeof(p_title) <> 'object'
     or exists (select 1 from jsonb_each(p_title) e
                where e.key !~ '^[a-z]{2,3}(-[A-Z]{2})?$' or jsonb_typeof(e.value) <> 'string'
                   or char_length(e.value #>> '{}') > 80 or (e.value #>> '{}') ~ '[\x01-\x1f\x7f]') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  return p_title;
end;
$$;

create or replace function public._site_editor_audit(p_org uuid, p_site uuid, p_what text, p_detail jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_member uuid := public.my_member_id(p_org);
begin
  -- Autosave writes a draft every few seconds: one audit row per page and member per 10 minutes is enough.
  if p_what = 'page_saved' and exists (
       select 1 from public.site_audit a
        where a.site_id = p_site and a.action = 'settings_changed' and a.actor_member_id is not distinct from v_member
          and a.detail ->> 'what' = 'page_saved' and a.detail ->> 'page' = p_detail ->> 'page'
          and a.at > now() - interval '10 minutes') then
    return;
  end if;
  perform public._site_audit(p_org, p_site, 'settings_changed', jsonb_build_object('what', p_what) || coalesce(p_detail, '{}'));
end;
$$;

-- Member functions -------------------------------------------------------------------------------------------------
create or replace function public.site_editor_load(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
begin
  return jsonb_build_object(
    'site', jsonb_build_object('id', s.id, 'subdomain', s.subdomain, 'root_domain', public._site_settings() ->> 'root_domain',
                               'default_lang', s.default_lang, 'extra_langs', to_jsonb(s.extra_langs), 'theme', s.theme,
                               'settings', s.settings, 'state', s.state, 'live_version', s.live_version,
                               'draft_rev', s.draft_rev),
    'languages', (select coalesce(jsonb_agg(jsonb_build_object('code', l.code, 'dir', l.dir, 'name', l.name)
                                            order by l.position), '[]'::jsonb)
                  from public.site_languages l where l.code = s.default_lang or l.code = any (s.extra_langs)),
    'pages', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'slug', p.slug, 'kind', p.kind, 'title', p.title,
                                                           'position', p.position, 'draft', p.draft, 'rev', p.rev,
                                                           'draft_at', p.draft_at)
                                        order by p.position, p.slug), '[]'::jsonb)
              from public.site_pages p where p.site_id = s.id and p.deleted_at is null),
    'data', public._site_data(p_org),
    'page_codes', (select coalesce(jsonb_object_agg(p.slug, public._site_page_code(s.id, p.slug)), '{}'::jsonb)
                   from public.site_pages p where p.site_id = s.id and p.deleted_at is null),
    'media', public.site_media_list(p_org),
    'limits', public._site_editor_limits());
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
  v_slug := p.slug;
  v_old_slug := p.slug;
  if p_slug is not null and p_slug is distinct from p.slug then
    if p.slug = '' then
      raise exception 'slug_invalid' using errcode = 'P0001';  -- the home page has no slug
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
  v_draft jsonb := coalesce(p_draft, '{"v": 1, "sections": []}'::jsonb);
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
  select coalesce(max(x.position), -1) + 1 into v_pos from public.site_pages x where x.site_id = s.id and x.deleted_at is null;
  insert into public.site_pages (org_id, site_id, kind, slug, title, position, draft, draft_by)
  values (p_org, s.id, p_kind, v_slug, public._site_title_check(coalesce(p_title, '{}'::jsonb)), v_pos, v_draft,
          public.my_member_id(p_org))
  returning * into p;
  update public.sites set draft_rev = draft_rev + 1, updated_at = now() where id = s.id returning draft_rev into s.draft_rev;
  perform public._site_editor_audit(p_org, s.id, 'page_added', jsonb_build_object('page', p.id, 'slug', p.slug, 'kind', p.kind));
  return jsonb_build_object('id', p.id, 'rev', p.rev, 'slug', p.slug, 'kind', p.kind, 'title', p.title,
                            'position', p.position, 'draft', p.draft, 'site_rev', s.draft_rev);
end;
$$;

create or replace function public.site_page_delete(p_org uuid, p_page uuid, p_site_rev int)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  p public.site_pages;
begin
  if p_site_rev is distinct from s.draft_rev then
    raise exception 'version_conflict' using errcode = 'P0001';
  end if;
  select * into p from public.site_pages x where x.id = p_page and x.site_id = s.id and x.deleted_at is null for update;
  if p.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if p.slug = '' then
    raise exception 'not_allowed' using errcode = 'P0001';  -- the site root stays
  end if;
  -- Retired, not removed: kept for history like site_apply_template does; the slug becomes free again.
  update public.site_pages set deleted_at = now() where id = p.id;
  update public.sites set draft_rev = draft_rev + 1, updated_at = now() where id = s.id returning draft_rev into s.draft_rev;
  perform public._site_editor_audit(p_org, s.id, 'page_deleted', jsonb_build_object('page', p.id, 'slug', p.slug));
  return jsonb_build_object('site_rev', s.draft_rev);
end;
$$;

create or replace function public.site_pages_order(p_org uuid, p_site_rev int, p_ids uuid[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  v_live uuid[];
begin
  if p_site_rev is distinct from s.draft_rev then
    raise exception 'version_conflict' using errcode = 'P0001';
  end if;
  select coalesce(array_agg(x.id order by x.id), '{}') into v_live
    from public.site_pages x where x.site_id = s.id and x.deleted_at is null;
  if p_ids is null or cardinality(p_ids) <> cardinality(v_live)
     or (select array_agg(i order by i) from unnest(p_ids) i) is distinct from v_live then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.site_pages x set position = o.n - 1
    from unnest(p_ids) with ordinality as o (id, n)
   where x.id = o.id and x.position is distinct from (o.n - 1)::smallint;
  update public.sites set draft_rev = draft_rev + 1, updated_at = now() where id = s.id returning draft_rev into s.draft_rev;
  perform public._site_editor_audit(p_org, s.id, 'pages_ordered', jsonb_build_object('pages', to_jsonb(p_ids)));
  return jsonb_build_object('site_rev', s.draft_rev);
end;
$$;

create or replace function public.site_theme_save(p_org uuid, p_site_rev int, p_theme jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
begin
  if p_site_rev is distinct from s.draft_rev then
    raise exception 'version_conflict' using errcode = 'P0001';
  end if;
  if p_theme is null or jsonb_typeof(p_theme) <> 'object' or exists (
       select 1 from jsonb_each(p_theme) e
        where jsonb_typeof(e.value) <> 'string'
           or not case e.key
                    when 'palette' then (e.value #>> '{}') in ('teal', 'blue', 'coral', 'green', 'plum', 'slate')
                    when 'font' then (e.value #>> '{}') in ('sans', 'serif', 'rounded')
                    when 'corners' then (e.value #>> '{}') in ('square', 'soft', 'round')
                    when 'style' then (e.value #>> '{}') in ('classic', 'bold', 'landing')
                    else false end) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.sites set theme = p_theme, draft_rev = draft_rev + 1, updated_at = now() where id = s.id
  returning draft_rev into s.draft_rev;
  perform public._site_editor_audit(p_org, s.id, 'theme_saved', jsonb_build_object('before', s.theme, 'after', p_theme));
  return jsonb_build_object('site_rev', s.draft_rev, 'theme', p_theme);
end;
$$;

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
                                                       'at', i.created_at) order by i.created_at desc), '[]'::jsonb)
          from public.site_images i where i.site_id = s.id and i.deleted_at is null);
end;
$$;

-- Room for one more image of p_bytes: refused with `quota` (count or bytes) or `invalid_value` (size).
create or replace function public.site_media_quota(p_org uuid, p_bytes int)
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
  select count(*), coalesce(sum(i.bytes), 0) into v_n, v_b
    from public.site_images i where i.site_id = s.id and i.deleted_at is null;
  if v_n + 1 > (l ->> 'media_quota_files')::int or v_b + p_bytes > (l ->> 'media_quota_bytes')::bigint then
    raise exception 'quota' using errcode = 'P0001';
  end if;
  return jsonb_build_object('subdomain', s.subdomain, 'site_id', s.id, 'files', v_n, 'bytes', v_b);
end;
$$;

create or replace function public.site_media_add(p_org uuid, p_file text, p_type text, p_bytes int, p_width int,
                                                 p_height int, p_sha256 text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  q jsonb := public.site_media_quota(p_org, p_bytes);
begin
  if p_file !~ '^[0-9a-f]{32}\.(webp|jpg|png)$' or p_type not in ('image/webp', 'image/jpeg', 'image/png')
     or p_width not between 1 and 8000 or p_height not between 1 and 8000 or p_sha256 !~ '^[0-9a-f]{64}$' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  insert into public.site_images (org_id, site_id, file, r2_key, content_type, bytes, width, height, sha256, created_by)
  values (p_org, s.id, p_file, 'media/' || s.subdomain || '/' || p_file, p_type, p_bytes, p_width, p_height, p_sha256,
          public.my_member_id(p_org));
  perform public._site_editor_audit(p_org, s.id, 'image_added', jsonb_build_object('file', p_file, 'bytes', p_bytes));
  return jsonb_build_object('file', p_file, 'url', '/media/' || p_file, 'type', p_type, 'bytes', p_bytes,
                            'width', p_width, 'height', p_height, 'files', (q ->> 'files')::int + 1);
end;
$$;

-- A one-time sign-in link for the editor (FR-014): 2 minutes, single use; only its hash is kept.
create or replace function public.site_editor_link_create(p_org uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
  v_member uuid := public.my_member_id(p_org);
  v_token text := encode(extensions.gen_random_bytes(32), 'hex');
  v_secs int := (public._site_editor_limits() ->> 'link_seconds')::int;
begin
  if v_member is null then
    raise exception 'not_allowed' using errcode = 'P0001';  -- the platform console has its own door
  end if;
  if (select count(*) from public.site_editor_links l
       where l.member_id = v_member and l.created_at > now() - interval '10 minutes') >= 20 then
    raise exception 'limited' using errcode = 'P0001';
  end if;
  insert into public.site_editor_links (org_id, site_id, member_id, user_id, token_sha, expires_at)
  values (p_org, s.id, v_member, (select auth.uid()), encode(sha256(convert_to(v_token, 'UTF8')), 'hex'),
          now() + make_interval(secs => v_secs));
  return jsonb_build_object('token', v_token, 'subdomain', s.subdomain,
                            'root_domain', public._site_settings() ->> 'root_domain', 'expires_in', v_secs);
end;
$$;

-- Worker functions -------------------------------------------------------------------------------------------------
-- The Worker sends its shared secret in a request header (never in the body, so it is not in statement logs).
create or replace function public._site_worker_ok()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.sites_secret_ok(nullif(current_setting('request.headers', true), '')::json ->> 'x-sites-secret')
$$;

-- Acts as the member for the rest of this transaction (only the function that called this runs after it).
create or replace function public._site_editor_as(p_user uuid)
returns void
language plpgsql
set search_path = ''
as $$
begin
  perform set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', p_user::text, true);
end;
$$;

create or replace function public.site_editor_open(p_link text, p_host text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_label text := public._site_host_label(p_host);
  l public.site_editor_links;
  s public.sites;
  v_token text;
  v_secs int := (public._site_editor_limits() ->> 'session_seconds')::int;
  v_exp timestamptz := now() + make_interval(secs => v_secs);
begin
  if not public._site_worker_ok() or coalesce(p_link, '') !~ '^[0-9a-f]{64}$' or v_label is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  select * into l from public.site_editor_links x
   where x.token_sha = encode(sha256(convert_to(p_link, 'UTF8')), 'hex') for update;
  if l.id is null or l.used_at is not null or l.expires_at <= now() then
    raise exception 'link_expired' using errcode = 'P0001';
  end if;
  -- Used now, whatever follows: a link never opens twice.
  update public.site_editor_links set used_at = now() where id = l.id;
  select * into s from public.sites x where x.id = l.site_id and x.deleted_at is null;
  if s.id is null or s.subdomain <> v_label then
    return jsonb_build_object('error', 'link_expired');
  end if;
  perform public._site_editor_as(l.user_id);
  if not exists (select 1 from public.members m where m.id = l.member_id and m.user_id = l.user_id and m.is_active)
     or not public.has_permission(l.org_id, 'sites.edit') then
    return jsonb_build_object('error', 'not_allowed');
  end if;
  v_token := encode(extensions.gen_random_bytes(32), 'hex');
  insert into public.site_editor_sessions (org_id, site_id, member_id, user_id, link_id, token_sha, expires_at)
  values (l.org_id, l.site_id, l.member_id, l.user_id, l.id, encode(sha256(convert_to(v_token, 'UTF8')), 'hex'), v_exp);
  perform public._site_editor_audit(l.org_id, l.site_id, 'editor_opened', jsonb_build_object('until', v_exp));
  return jsonb_build_object('session', v_token, 'expires_at', v_exp, 'max_age', v_secs);
end;
$$;

create or replace function public.site_editor_call(p_session text, p_host text, p_action text, p_args jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_label text := public._site_host_label(p_host);
  e public.site_editor_sessions;
  s public.sites;
  a jsonb := coalesce(p_args, '{}'::jsonb);
  v_ids uuid[];
begin
  if not public._site_worker_ok() or coalesce(p_session, '') !~ '^[0-9a-f]{64}$' or v_label is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  select * into e from public.site_editor_sessions x
   where x.token_sha = encode(sha256(convert_to(p_session, 'UTF8')), 'hex');
  if e.id is null or e.ended_at is not null or e.expires_at <= now() then
    raise exception 'unauthorized' using errcode = 'P0001';
  end if;
  select * into s from public.sites x where x.id = e.site_id and x.deleted_at is null;
  -- The session belongs to one site: another host (another clinic's subdomain) is refused.
  if s.id is null or s.subdomain <> v_label then
    raise exception 'unauthorized' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.members m where m.id = e.member_id and m.user_id = e.user_id and m.is_active) then
    raise exception 'unauthorized' using errcode = 'P0001';
  end if;
  perform public._site_editor_as(e.user_id);
  if p_action = 'end' then
    update public.site_editor_sessions set ended_at = now() where id = e.id;
    return jsonb_build_object('ok', true);
  end if;
  if not public.has_permission(e.org_id, 'sites.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if e.last_seen_at < now() - interval '1 minute' then
    update public.site_editor_sessions set last_seen_at = now() where id = e.id;
  end if;
  begin
    case p_action
      when 'check' then
        return jsonb_build_object('ok', true, 'subdomain', s.subdomain, 'expires_at', e.expires_at);
      when 'load' then
        return public.site_editor_load(e.org_id);
      when 'page_save' then
        return public.site_page_save(e.org_id, (a ->> 'page')::uuid, (a ->> 'rev')::int, a -> 'draft',
                                     case when jsonb_typeof(a -> 'title') = 'object' then a -> 'title' end, a ->> 'slug');
      when 'page_add' then
        return public.site_page_add(e.org_id, (a ->> 'site_rev')::int, a ->> 'kind', a ->> 'slug',
                                    coalesce(a -> 'title', '{}'::jsonb),
                                    case when jsonb_typeof(a -> 'draft') = 'object' then a -> 'draft' end);
      when 'page_delete' then
        return public.site_page_delete(e.org_id, (a ->> 'page')::uuid, (a ->> 'site_rev')::int);
      when 'pages_order' then
        select array_agg(x::uuid) into v_ids from jsonb_array_elements_text(a -> 'ids') x;
        return public.site_pages_order(e.org_id, (a ->> 'site_rev')::int, v_ids);
      when 'theme_save' then
        return public.site_theme_save(e.org_id, (a ->> 'site_rev')::int, a -> 'theme');
      when 'media_list' then
        return public.site_media_list(e.org_id);
      when 'media_quota' then
        return public.site_media_quota(e.org_id, (a ->> 'bytes')::int);
      when 'media_add' then
        return public.site_media_add(e.org_id, a ->> 'file', a ->> 'type', (a ->> 'bytes')::int, (a ->> 'width')::int,
                                     (a ->> 'height')::int, a ->> 'sha256');
      else
        raise exception 'not_found' using errcode = 'P0001';
    end case;
  exception
    when invalid_text_representation or numeric_value_out_of_range or invalid_parameter_value then
      raise exception 'invalid_value' using errcode = 'P0001';
  end;
end;
$$;

-- Grants -----------------------------------------------------------------------------------------------------------
revoke all on function public._site_editor_limits() from public, anon, authenticated;
revoke all on function public._site_section_types() from public, anon, authenticated;
revoke all on function public._site_slug_check(uuid, text, uuid) from public, anon, authenticated;
revoke all on function public._site_draft_check(jsonb) from public, anon, authenticated;
revoke all on function public._site_title_check(jsonb) from public, anon, authenticated;
revoke all on function public._site_editor_audit(uuid, uuid, text, jsonb) from public, anon, authenticated;
revoke all on function public._site_worker_ok() from public, anon, authenticated;
revoke all on function public._site_editor_as(uuid) from public, anon, authenticated;

revoke all on function public.site_editor_load(uuid) from public, anon;
revoke all on function public.site_page_save(uuid, uuid, int, jsonb, jsonb, text) from public, anon;
revoke all on function public.site_page_add(uuid, int, text, text, jsonb, jsonb) from public, anon;
revoke all on function public.site_page_delete(uuid, uuid, int) from public, anon;
revoke all on function public.site_pages_order(uuid, int, uuid[]) from public, anon;
revoke all on function public.site_theme_save(uuid, int, jsonb) from public, anon;
revoke all on function public.site_media_list(uuid) from public, anon;
revoke all on function public.site_media_quota(uuid, int) from public, anon;
revoke all on function public.site_media_add(uuid, text, text, int, int, int, text) from public, anon;
revoke all on function public.site_editor_link_create(uuid) from public, anon;
grant execute on function public.site_editor_load(uuid) to authenticated;
grant execute on function public.site_page_save(uuid, uuid, int, jsonb, jsonb, text) to authenticated;
grant execute on function public.site_page_add(uuid, int, text, text, jsonb, jsonb) to authenticated;
grant execute on function public.site_page_delete(uuid, uuid, int) to authenticated;
grant execute on function public.site_pages_order(uuid, int, uuid[]) to authenticated;
grant execute on function public.site_theme_save(uuid, int, jsonb) to authenticated;
grant execute on function public.site_media_list(uuid) to authenticated;
grant execute on function public.site_media_quota(uuid, int) to authenticated;
grant execute on function public.site_media_add(uuid, text, text, int, int, int, text) to authenticated;
grant execute on function public.site_editor_link_create(uuid) to authenticated;

-- The Worker reaches these through PostgREST with the publishable key (role anon) and its secret header.
revoke all on function public.site_editor_open(text, text) from public, authenticated;
revoke all on function public.site_editor_call(text, text, text, jsonb) from public, authenticated;
grant execute on function public.site_editor_open(text, text) to anon, service_role;
grant execute on function public.site_editor_call(text, text, text, jsonb) to anon, service_role;
