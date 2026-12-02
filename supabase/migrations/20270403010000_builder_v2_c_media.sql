-- Spec 025 Phase C/D (T302, T303): the picture library, complete. Non-destructive: new columns with defaults, one new
-- table (folders), new functions, `create or replace` of `_org_storage_used`, `site_media_list` and
-- `site_publish_extras` with the same signatures. No DELETE / DROP / TRUNCATE anywhere (also not in function bodies):
-- a picture is deleted by marking its row (`deleted_at`), which frees the clinic's quota at once; the Worker then
-- removes the R2 objects whose keys the function returns.
--
--   * `_site_media_refs(site)`: where each picture is used: page drafts, the published versions that can still be
--     rolled back to (the live one and the last 20, the ones the app lists), the theme (logo, favicon) and saved
--     blocks. Draft checkpoints (history) are not counted: restoring one that names a deleted picture is flagged by
--     the checks before publish.
--   * `site_media_delete(org, files[])`: up to 100 at once; each file used anywhere above is refused with its uses,
--     the others are marked deleted (audit `image_deleted`) and their R2 keys (file and size variants) returned.
--   * Folders: `site_media_folders` (create / rename / remove; a removed folder's pictures go back to "no folder"),
--     `site_media_move(org, files[], folder)`.
--   * Size variants (T303): the browser makes 480 / 960 / 1600 px WebP copies at upload; each is uploaded like a
--     picture and recorded on the same row (`variants`, `variant_bytes`), counted in the clinic's 100 MB.
--     `site_publish_extras` hands the renderer `media: {file: {w, h, v: [widths]}}` for `srcset` / `image-set`.
--   * `site_editor_c(session, host, action, args)`: the editor session door for these actions (Phase C).

alter table public.site_images add column if not exists variants jsonb not null default '[]'::jsonb
  check (jsonb_typeof(variants) = 'array' and jsonb_array_length(variants) <= 3);
alter table public.site_images add column if not exists variant_bytes int not null default 0
  check (variant_bytes between 0 and 15728640);
-- A cropped / rotated copy remembers its original (shown in the library; the original stays until it is unused).
alter table public.site_images add column if not exists derived_from text
  check (derived_from is null or derived_from ~ '^[0-9a-f]{32}\.(webp|jpg|png)$');

create table if not exists public.site_media_folders (
  id         uuid primary key default gen_random_uuid(),
  org_id     uuid not null references public.organizations (id),
  site_id    uuid not null,
  name       text not null check (name ~ '^[\w \-]{1,40}$'),
  created_at timestamptz not null default now(),
  deleted_at timestamptz,
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create unique index if not exists site_media_folders_name on public.site_media_folders (site_id, lower(name)) where deleted_at is null;
create index if not exists site_media_folders_org_idx on public.site_media_folders (org_id);
alter table public.site_media_folders enable row level security;
revoke all on public.site_media_folders from anon, authenticated;

-- Storage: pictures count with their size variants.
create or replace function public._org_storage_used(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with media as (
    select coalesce(sum(i.bytes + i.variant_bytes), 0)::bigint as b
      from public.site_images i where i.org_id = p_org and i.deleted_at is null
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

/** Every use of a site picture: (file, src: draft | version | theme | block, ref, label). */
create or replace function public._site_media_refs(p_site uuid)
returns table (file text, src text, ref text, label text)
language sql
stable
security definer
set search_path = ''
as $$
  with pat as (select '/media/([0-9a-f]{32}\.(?:webp|jpg|png))'::text as re),
  vers as (
    select v.number, v.pages from public.site_versions v
     where v.site_id = p_site
       and (v.number > coalesce((select max(y.number) from public.site_versions y where y.site_id = p_site), 0) - 20
            or v.number = (select s.live_version from public.sites s where s.id = p_site))
  )
  select m[1], 'draft', p.id::text, case when p.slug = '' then '/' else p.slug end
    from public.site_pages p, pat, regexp_matches(p.draft::text, pat.re, 'g') m
   where p.site_id = p_site and p.deleted_at is null
  union
  select m[1], 'version', v.number::text, v.number::text
    from vers v, pat, regexp_matches(v.pages::text, pat.re, 'g') m
  union
  select m[1], 'theme', 'theme', 'theme'
    from public.sites s, pat, regexp_matches(s.theme::text, pat.re, 'g') m
   where s.id = p_site
  union
  select m[1], 'block', b.id::text, b.name
    from public.site_blocks b, pat, regexp_matches(b.node::text, pat.re, 'g') m
   where b.site_id = p_site and b.deleted_at is null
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
  return (
    with refs as (
      select r.file, jsonb_agg(jsonb_build_object('src', r.src, 'ref', r.ref, 'label', r.label) order by r.src, r.label) as refs,
             count(*) filter (where r.src = 'draft') as drafts
        from public._site_media_refs(s.id) r group by r.file
    )
    select coalesce(jsonb_agg(jsonb_build_object('file', i.file, 'url', '/media/' || i.file, 'type', i.content_type,
                                                 'bytes', i.bytes, 'width', i.width, 'height', i.height,
                                                 'alt', i.alt, 'fx', i.focal_x, 'fy', i.focal_y, 'folder', i.folder,
                                                 'variants', i.variants, 'variant_bytes', i.variant_bytes,
                                                 'derived_from', i.derived_from,
                                                 'usage', coalesce(r.drafts, 0), 'refs', coalesce(r.refs, '[]'::jsonb),
                                                 'by', m.display_name, 'at', i.created_at) order by i.created_at desc), '[]'::jsonb)
      from public.site_images i
      left join refs r on r.file = i.file
      left join public.members m on m.id = i.created_by
     where i.site_id = s.id and i.deleted_at is null);
end;
$$;

/** Marks unused pictures deleted (quota freed); refuses each used one with where it is used. */
create or replace function public.site_media_delete(p_org uuid, p_files text[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  v_refs jsonb;
  v_del jsonb := '[]'::jsonb;
  v_ref jsonb := '[]'::jsonb;
  v_missing jsonb := '[]'::jsonb;
  f text;
  i public.site_images;
begin
  if p_files is null or cardinality(p_files) not between 1 and 100
     or exists (select 1 from unnest(p_files) x where coalesce(x, '') !~ '^[0-9a-f]{32}\.(webp|jpg|png)$') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select coalesce(jsonb_object_agg(x.file, x.refs), '{}'::jsonb) into v_refs
    from (select r.file, jsonb_agg(jsonb_build_object('src', r.src, 'ref', r.ref, 'label', r.label) order by r.src, r.label) as refs
            from public._site_media_refs(s.id) r where r.file = any (p_files) group by r.file) x;
  for f in select distinct x from unnest(p_files) x loop
    select * into i from public.site_images x where x.site_id = s.id and x.file = f and x.deleted_at is null for update;
    if i.id is null then
      v_missing := v_missing || to_jsonb(f);
      continue;
    end if;
    if v_refs ? f then
      v_ref := v_ref || jsonb_build_object('file', f, 'refs', v_refs -> f);
      continue;
    end if;
    update public.site_images x set deleted_at = now() where x.id = i.id;
    v_del := v_del || jsonb_build_object('file', f, 'bytes', i.bytes + i.variant_bytes,
      'keys', jsonb_build_array(i.r2_key) || coalesce((select jsonb_agg('media/' || s.subdomain || '/' || (v ->> 'file'))
                                                        from jsonb_array_elements(i.variants) v
                                                       where (v ->> 'file') ~ '^[0-9a-f]{32}-(480|960|1600)\.webp$'), '[]'::jsonb));
    perform public._site_editor_audit(p_org, s.id, 'image_deleted', jsonb_build_object('file', f, 'bytes', i.bytes + i.variant_bytes));
  end loop;
  return jsonb_build_object('deleted', v_del, 'refused', v_ref, 'missing', v_missing, 'storage', public.org_storage_usage(p_org));
end;
$$;

/** Folders: list (named folders and those pictures carry), create, rename, remove (pictures back to no folder). */
create or replace function public.site_media_folder(p_org uuid, p_op text, p_name text, p_to text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', p_op <> 'list');
  v_name text := btrim(coalesce(p_name, ''));
  v_to text := btrim(coalesce(p_to, ''));
begin
  if coalesce(p_op, '') not in ('list', 'create', 'rename', 'remove')
     or (p_op <> 'list' and v_name !~ '^[\w \-]{1,40}$') or (p_op = 'rename' and v_to !~ '^[\w \-]{1,40}$') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if p_op = 'create' then
    if (select count(*) from public.site_media_folders x where x.site_id = s.id and x.deleted_at is null) >= 50 then
      raise exception 'limit' using errcode = 'P0001';
    end if;
    if not exists (select 1 from public.site_media_folders x where x.site_id = s.id and x.deleted_at is null and lower(x.name) = lower(v_name)) then
      insert into public.site_media_folders (org_id, site_id, name) values (p_org, s.id, v_name);
    end if;
  elsif p_op = 'rename' then
    if lower(v_to) <> lower(v_name) and exists (select 1 from public.site_media_folders x
                                                where x.site_id = s.id and x.deleted_at is null and lower(x.name) = lower(v_to)) then
      raise exception 'folder_taken' using errcode = 'P0001';
    end if;
    update public.site_media_folders x set name = v_to where x.site_id = s.id and x.deleted_at is null and lower(x.name) = lower(v_name);
    if not found then
      insert into public.site_media_folders (org_id, site_id, name) values (p_org, s.id, v_to);
    end if;
    update public.site_images i set folder = v_to where i.site_id = s.id and i.deleted_at is null and lower(i.folder) = lower(v_name);
  elsif p_op = 'remove' then
    update public.site_media_folders x set deleted_at = now() where x.site_id = s.id and x.deleted_at is null and lower(x.name) = lower(v_name);
    update public.site_images i set folder = '' where i.site_id = s.id and i.deleted_at is null and lower(i.folder) = lower(v_name);
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('name', n.name, 'count', n.c) order by lower(n.name)), '[]'::jsonb)
            from (select min(y.name) as name, count(i.id) as c
                    from (select x.name from public.site_media_folders x where x.site_id = s.id and x.deleted_at is null
                          union select i2.folder from public.site_images i2 where i2.site_id = s.id and i2.deleted_at is null and i2.folder <> '') y
                    left join public.site_images i on i.site_id = s.id and i.deleted_at is null and lower(i.folder) = lower(y.name)
                   group by lower(y.name)) n);
end;
$$;

create or replace function public.site_media_move(p_org uuid, p_files text[], p_folder text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  v_folder text := btrim(coalesce(p_folder, ''));
  v_n int;
begin
  if p_files is null or cardinality(p_files) not between 1 and 200 or v_folder !~ '^[\w \-]{0,40}$' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.site_images i set folder = v_folder where i.site_id = s.id and i.deleted_at is null and i.file = any (p_files);
  get diagnostics v_n = row_count;
  return jsonb_build_object('moved', v_n, 'folder', v_folder);
end;
$$;

/** A size variant (480 / 960 / 1600 px WebP) of a picture, uploaded by the editor after the picture itself. */
create or replace function public.site_media_variant_add(p_org uuid, p_file text, p_w int, p_bytes int, p_width int, p_height int)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  i public.site_images;
  v_file text;
  v_list jsonb;
begin
  if coalesce(p_file, '') !~ '^[0-9a-f]{32}\.(webp|jpg|png)$' or coalesce(p_w, 0) not in (480, 960, 1600)
     or coalesce(p_bytes, 0) not between 1 and 5242880 or coalesce(p_width, 0) not between 1 and p_w
     or coalesce(p_height, 0) not between 1 and 8000 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select * into i from public.site_images x where x.site_id = s.id and x.file = p_file and x.deleted_at is null for update;
  if i.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if p_w >= i.width then
    raise exception 'invalid_value' using errcode = 'P0001'; -- a variant is always smaller than the picture
  end if;
  perform public._org_storage_check(p_org, p_bytes);
  v_file := split_part(p_file, '.', 1) || '-' || p_w || '.webp';
  v_list := coalesce((select jsonb_agg(v order by (v ->> 'w')::int) from jsonb_array_elements(i.variants) v where (v ->> 'w')::int <> p_w), '[]'::jsonb)
            || jsonb_build_array(jsonb_build_object('w', p_w, 'file', v_file, 'bytes', p_bytes, 'width', p_width, 'height', p_height));
  v_list := (select jsonb_agg(v order by (v ->> 'w')::int) from jsonb_array_elements(v_list) v);
  update public.site_images x set variants = v_list,
         variant_bytes = (select coalesce(sum((v ->> 'bytes')::int), 0) from jsonb_array_elements(v_list) v)
   where x.id = i.id;
  return jsonb_build_object('file', p_file, 'variants', v_list);
end;
$$;

/** The original of a cropped / rotated copy (set right after the copy's upload). */
create or replace function public.site_media_derive(p_org uuid, p_file text, p_from text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
begin
  if coalesce(p_from, '') !~ '^[0-9a-f]{32}\.(webp|jpg|png)$'
     or not exists (select 1 from public.site_images x where x.site_id = s.id and x.file = p_from) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.site_images x set derived_from = p_from where x.site_id = s.id and x.file = p_file and x.deleted_at is null;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  return jsonb_build_object('file', p_file, 'derived_from', p_from);
end;
$$;

-- The renderer's picture sizes (srcset / image-set) with the pixel and variant map.
create or replace function public.site_publish_extras(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.view', false);
begin
  return jsonb_build_object(
    'pixel', public._site_pixel(s.id),
    'event', coalesce(nullif(public._site_settings() ->> 'meta_event', ''), 'Contact'),
    'variants', coalesce((select jsonb_object_agg(b.slug, a.slug)
                            from public.site_pages b join public.site_pages a on a.id = b.variant_of
                           where b.site_id = s.id and b.deleted_at is null and a.deleted_at is null), '{}'::jsonb),
    'media', coalesce((select jsonb_object_agg(i.file, jsonb_build_object('w', i.width, 'h', i.height,
                                                 'v', (select coalesce(jsonb_agg((v ->> 'w')::int order by (v ->> 'w')::int), '[]'::jsonb)
                                                         from jsonb_array_elements(i.variants) v)))
                         from public.site_images i where i.site_id = s.id and i.deleted_at is null), '{}'::jsonb));
end;
$$;

-- Editor session door for Phase C actions (same session checks as site_editor_more).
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
      else
        raise exception 'not_found' using errcode = 'P0001';
    end case;
  exception
    when invalid_text_representation or numeric_value_out_of_range or invalid_parameter_value then
      raise exception 'invalid_value' using errcode = 'P0001';
  end;
end;
$$;

revoke all on function public._site_media_refs(uuid) from public, anon, authenticated;
revoke all on function public.site_media_delete(uuid, text[]) from public, anon;
revoke all on function public.site_media_folder(uuid, text, text, text) from public, anon;
revoke all on function public.site_media_move(uuid, text[], text) from public, anon;
revoke all on function public.site_media_variant_add(uuid, text, int, int, int, int) from public, anon;
revoke all on function public.site_media_derive(uuid, text, text) from public, anon;
grant execute on function public.site_media_delete(uuid, text[]) to authenticated;
grant execute on function public.site_media_folder(uuid, text, text, text) to authenticated;
grant execute on function public.site_media_move(uuid, text[], text) to authenticated;
grant execute on function public.site_media_variant_add(uuid, text, int, int, int, int) to authenticated;
grant execute on function public.site_media_derive(uuid, text, text) to authenticated;
revoke all on function public.site_editor_c(text, text, text, jsonb) from public, authenticated;
grant execute on function public.site_editor_c(text, text, text, jsonb) to anon;
