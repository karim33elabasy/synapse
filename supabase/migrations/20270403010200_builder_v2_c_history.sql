-- Spec 025 Phase D (T304): version history in the editor. Non-destructive: one new table, new functions and
-- `create or replace` of site_editor_c (same signature, all earlier actions kept). No DELETE / DROP / TRUNCATE: the
-- history is capped per page by overwriting the oldest row of its kind (a ring), never by deleting.
--
--   * site_draft_history: snapshots of a page's SAVED draft: `auto` (the editor asks at most every 10 minutes while
--     someone edits; identical drafts are not stored twice) and `checkpoint` (the owner's named "checkpoint" button).
--     At most 20 of each per page.
--   * site_history_list(org, page): the page's snapshots (who, when, size) and the site's published versions (last
--     20, who, when, live, whether that version has this page).
--   * site_history_get(org, id) → the snapshot's draft; site_version_page(org, number, slug) → that page as published
--     in a version (and the home page's header / footer then). Restoring is an ordinary save from the editor (undo
--     works); rolling the live site back stays the existing route (`POST /_admin/rollback`, member JWT) through the app.

create table if not exists public.site_draft_history (
  id         uuid primary key default gen_random_uuid(),
  org_id     uuid not null references public.organizations (id),
  site_id    uuid not null,
  page_id    uuid not null references public.site_pages (id),
  kind       text not null check (kind in ('auto', 'checkpoint')),
  name       text check (char_length(name) <= 60),
  draft      jsonb not null check (jsonb_typeof(draft) = 'object' and octet_length(draft::text) <= 200000),
  title      jsonb not null default '{}'::jsonb check (jsonb_typeof(title) = 'object'),
  rev        int,
  hash       text not null,
  created_by uuid references public.members (id),
  created_at timestamptz not null default now(),
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create index if not exists site_draft_history_page_idx on public.site_draft_history (page_id, kind, created_at desc);
create index if not exists site_draft_history_site_idx on public.site_draft_history (site_id, org_id);
create index if not exists site_draft_history_org_idx on public.site_draft_history (org_id);
create index if not exists site_draft_history_by_idx on public.site_draft_history (created_by);
alter table public.site_draft_history enable row level security;
revoke all on public.site_draft_history from anon, authenticated;

/** Stores the page's saved draft as a snapshot (`auto` skipped within 10 minutes or when unchanged). */
create or replace function public.site_history_save(p_org uuid, p_page uuid, p_kind text, p_name text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
  pg public.site_pages;
  v_hash text;
  v_last public.site_draft_history;
  v_old uuid;
  v_id uuid;
  v_name text := nullif(btrim(coalesce(p_name, '')), '');
begin
  if coalesce(p_kind, '') not in ('auto', 'checkpoint') or char_length(coalesce(v_name, '')) > 60
     or coalesce(v_name, '') ~ '[\x01-\x1f\x7f]' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select * into pg from public.site_pages x where x.id = p_page and x.site_id = s.id and x.deleted_at is null;
  if pg.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_hash := encode(sha256(convert_to(pg.draft::text || pg.title::text, 'UTF8')), 'hex');
  select * into v_last from public.site_draft_history h where h.page_id = pg.id order by h.created_at desc limit 1;
  if p_kind = 'auto' and v_last.id is not null and (v_last.hash = v_hash or v_last.created_at > now() - interval '10 minutes') then
    return jsonb_build_object('skipped', true);
  end if;
  -- Ring of 20 per page and kind: the oldest row is overwritten once full.
  if (select count(*) from public.site_draft_history h where h.page_id = pg.id and h.kind = p_kind) >= 20 then
    select h.id into v_old from public.site_draft_history h where h.page_id = pg.id and h.kind = p_kind order by h.created_at asc limit 1 for update;
    update public.site_draft_history h set name = v_name, draft = pg.draft, title = pg.title, rev = null, hash = v_hash,
           created_by = public.my_member_id(p_org), created_at = now()
     where h.id = v_old;
    v_id := v_old;
  else
    insert into public.site_draft_history (org_id, site_id, page_id, kind, name, draft, title, hash, created_by)
    values (p_org, s.id, pg.id, p_kind, v_name, pg.draft, pg.title, v_hash, public.my_member_id(p_org))
    returning id into v_id;
  end if;
  return jsonb_build_object('id', v_id, 'kind', p_kind, 'name', v_name, 'at', now());
end;
$$;

create or replace function public.site_history_list(p_org uuid, p_page uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
  v_slug text;
begin
  select x.slug into v_slug from public.site_pages x where x.id = p_page and x.site_id = s.id and x.deleted_at is null;
  if v_slug is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  return jsonb_build_object(
    'drafts', coalesce((select jsonb_agg(jsonb_build_object('id', h.id, 'kind', h.kind, 'name', h.name, 'at', h.created_at,
                                                            'by', m.display_name, 'bytes', octet_length(h.draft::text))
                                         order by h.created_at desc)
                          from public.site_draft_history h left join public.members m on m.id = h.created_by
                         where h.page_id = p_page), '[]'::jsonb),
    'versions', coalesce((select jsonb_agg(jsonb_build_object('number', v.number, 'at', v.published_at, 'by', m.display_name,
                                                              'live', v.number = s.live_version and s.state = 'live',
                                                              'has_page', exists (select 1 from jsonb_array_elements(v.pages) e where e ->> 'slug' = v_slug))
                                           order by v.number desc)
                            from (select * from public.site_versions y where y.site_id = s.id order by y.number desc limit 20) v
                            left join public.members m on m.id = v.published_by), '[]'::jsonb),
    'live_version', s.live_version, 'state', s.state);
end;
$$;

create or replace function public.site_history_get(p_org uuid, p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
  h public.site_draft_history;
begin
  select * into h from public.site_draft_history x where x.id = p_id and x.site_id = s.id;
  if h.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  return jsonb_build_object('id', h.id, 'page', h.page_id, 'kind', h.kind, 'name', h.name, 'at', h.created_at, 'draft', h.draft, 'title', h.title);
end;
$$;

/** A page as published in a version (and the home page's header / footer of that version). */
create or replace function public.site_version_page(p_org uuid, p_number int, p_slug text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
  v public.site_versions;
  e jsonb;
  home jsonb;
begin
  select * into v from public.site_versions x where x.site_id = s.id and x.number = p_number;
  if v.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  select x into e from jsonb_array_elements(v.pages) x where x ->> 'slug' = coalesce(p_slug, '') limit 1;
  select x into home from jsonb_array_elements(v.pages) x where x ->> 'slug' = '' limit 1;
  return jsonb_build_object('number', v.number, 'at', v.published_at, 'found', e is not null,
                            'draft', e -> 'draft', 'title', e -> 'title', 'kind', e ->> 'kind',
                            'header', home -> 'draft' -> 'header', 'footer', home -> 'draft' -> 'footer');
end;
$$;

-- Editor session door (Phase C actions, now with history).
create or replace function public.site_editor_c(p_session text, p_host text, p_action text, p_args jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.site_editor_sessions := public._site_editor_session(p_session, p_host);
  a jsonb := coalesce(p_args, '{}'::jsonb);
  v_files text[];
begin
  begin
    if jsonb_typeof(a -> 'files') = 'array' then
      select array_agg(x) into v_files from jsonb_array_elements_text(a -> 'files') x;
    end if;
    case p_action
      when 'media_delete' then
        return public.site_media_delete(e.org_id, v_files);
      when 'media_folder' then
        return public.site_media_folder(e.org_id, a ->> 'op', a ->> 'name', a ->> 'to');
      when 'media_move' then
        return public.site_media_move(e.org_id, v_files, a ->> 'folder');
      when 'media_variant_add' then
        return public.site_media_variant_add(e.org_id, a ->> 'file', (a ->> 'w')::int, (a ->> 'bytes')::int,
                                             (a ->> 'width')::int, (a ->> 'height')::int);
      when 'media_derive' then
        return public.site_media_derive(e.org_id, a ->> 'file', a ->> 'from');
      when 'history_list' then
        return public.site_history_list(e.org_id, (a ->> 'page')::uuid);
      when 'history_save' then
        return public.site_history_save(e.org_id, (a ->> 'page')::uuid, a ->> 'kind', a ->> 'name');
      when 'history_get' then
        return public.site_history_get(e.org_id, (a ->> 'id')::uuid);
      when 'version_get' then
        return public.site_version_page(e.org_id, (a ->> 'number')::int, a ->> 'slug');
      else
        raise exception 'not_found' using errcode = 'P0001';
    end case;
  exception
    when invalid_text_representation or numeric_value_out_of_range or invalid_parameter_value then
      raise exception 'invalid_value' using errcode = 'P0001';
  end;
end;
$$;

revoke all on function public.site_history_save(uuid, uuid, text, text) from public, anon;
revoke all on function public.site_history_list(uuid, uuid) from public, anon;
revoke all on function public.site_history_get(uuid, uuid) from public, anon;
revoke all on function public.site_version_page(uuid, int, text) from public, anon;
grant execute on function public.site_history_save(uuid, uuid, text, text) to authenticated;
grant execute on function public.site_history_list(uuid, uuid) to authenticated;
grant execute on function public.site_history_get(uuid, uuid) to authenticated;
grant execute on function public.site_version_page(uuid, int, text) to authenticated;
revoke all on function public.site_editor_c(text, text, text, jsonb) from public, authenticated;
grant execute on function public.site_editor_c(text, text, text, jsonb) to anon;
