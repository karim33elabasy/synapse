-- Spec 026 design gaps (2026-12-03): the clinic's own website facts the design language needs and the database did not
-- hold. Non-destructive: one new table, one new column, new functions, and CREATE OR REPLACE of _site_data and
-- _site_media_refs (same signatures, more output).
--
-- 1. site_doctor_profiles: the website profile of a doctor (photo from the picture library or a starter photo, its
--    focal point, professional title, credentials lines, languages, short bio, featured flag, order, practising since).
--    Org-scoped, RLS: read with sites.view, write with sites.edit (the editor writes through site_editor_gaps).
-- 2. sites.proof: clinic-level proof the heroes show, entered by the owner, never invented — rating + review count +
--    source, founding year, treated cases, accreditations, insurers, branch photos.
-- 3. _site_data: doctors carry their profile (featured first, then the owner's order); `proof` at the top.
-- 4. _site_media_refs: a picture used by a doctor profile or the proof is "in use" (not deletable).
-- 5. site_doctor_profiles_list / site_doctor_profile_save / site_proof_save (member JWT) and site_editor_gaps (editor
--    session, same checks as site_editor_more).

create table if not exists public.site_doctor_profiles (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  doctor_id uuid not null references public.doctors (id),
  photo text,
  stock jsonb,
  fx smallint not null default 50,
  fy smallint not null default 35,
  title jsonb not null default '{}'::jsonb,
  creds jsonb not null default '[]'::jsonb,
  langs jsonb not null default '[]'::jsonb,
  bio jsonb not null default '{}'::jsonb,
  featured boolean not null default false,
  sort smallint not null default 100,
  since smallint,
  updated_at timestamptz not null default now(),
  updated_by uuid,
  constraint site_doctor_profiles_one unique (org_id, doctor_id),
  constraint site_doctor_profiles_photo check (photo is null or photo ~ '^/media/[0-9a-f]{32}\.(webp|jpg|png)$'),
  constraint site_doctor_profiles_focal check (fx between 0 and 100 and fy between 0 and 100),
  constraint site_doctor_profiles_sort check (sort between 0 and 999),
  constraint site_doctor_profiles_since check (since is null or since between 1950 and 2100)
);
create index if not exists site_doctor_profiles_doctor on public.site_doctor_profiles (doctor_id);

alter table public.site_doctor_profiles enable row level security;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'site_doctor_profiles' and policyname = 'site_doctor_profiles_select') then
    create policy site_doctor_profiles_select on public.site_doctor_profiles for select to authenticated
      using (public.has_permission(org_id, 'sites.view'));
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'site_doctor_profiles' and policyname = 'site_doctor_profiles_insert') then
    create policy site_doctor_profiles_insert on public.site_doctor_profiles for insert to authenticated
      with check (public.has_permission(org_id, 'sites.edit')
                  and exists (select 1 from public.doctors d where d.id = doctor_id and d.org_id = site_doctor_profiles.org_id));
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'site_doctor_profiles' and policyname = 'site_doctor_profiles_update') then
    create policy site_doctor_profiles_update on public.site_doctor_profiles for update to authenticated
      using (public.has_permission(org_id, 'sites.edit'))
      with check (public.has_permission(org_id, 'sites.edit')
                  and exists (select 1 from public.doctors d where d.id = doctor_id and d.org_id = site_doctor_profiles.org_id));
  end if;
end;
$$;
revoke all on public.site_doctor_profiles from anon;
grant select, insert, update on public.site_doctor_profiles to authenticated;

alter table public.sites add column if not exists proof jsonb not null default '{}'::jsonb;

-- ------------------------------------------------------------------------------------------------ value checks
/** An I18n map: language keys, strings of at most p_max characters without control characters. */
create or replace function public._site_i18n_ok(p jsonb, p_max int)
returns boolean language sql immutable set search_path to '' as $$
  select p is not null and jsonb_typeof(p) = 'object' and not exists (
    select 1 from jsonb_each(p) e
     where e.key !~ '^[a-z]{2,3}$' or jsonb_typeof(e.value) <> 'string'
        or char_length(e.value #>> '{}') > p_max or (e.value #>> '{}') ~ '[\x01-\x09\x0b-\x1f\x7f<>]')
$$;

/** A hotlinked Unsplash reference (same rules as sites/src/stock.ts stockError). */
create or replace function public._site_stock_ok(p jsonb)
returns boolean language sql immutable set search_path to '' as $$
  select p is not null and jsonb_typeof(p) = 'object'
     and not exists (select 1 from jsonb_object_keys(p) k where k not in ('provider', 'id', 'url', 'author', 'author_url', 'source_url', 'w', 'h', 'people'))
     and p ->> 'provider' = 'unsplash'
     and coalesce(p ->> 'id', '') ~ '^[A-Za-z0-9_-]{6,40}$'
     and coalesce(p ->> 'url', '') ~ '^https://images\.unsplash\.com/[A-Za-z0-9_-]{6,90}(\?[A-Za-z0-9=&%._,-]{0,400})?$'
     and char_length(btrim(coalesce(p ->> 'author', ''))) between 1 and 80 and coalesce(p ->> 'author', '') !~ '[\x01-\x1f<>]'
     and coalesce(p ->> 'author_url', '') ~ '^https://unsplash\.com/@[A-Za-z0-9_.-]{1,60}$'
     and coalesce(p ->> 'source_url', '') ~ '^https://unsplash\.com/photos/[A-Za-z0-9_-]{6,120}$'
     and (p -> 'w' is null or (jsonb_typeof(p -> 'w') = 'number' and (p ->> 'w') ~ '^[0-9]{1,5}$'))
     and (p -> 'h' is null or (jsonb_typeof(p -> 'h') = 'number' and (p ->> 'h') ~ '^[0-9]{1,5}$'))
     and (p -> 'people' is null or jsonb_typeof(p -> 'people') = 'boolean')
$$;

/** A picture of the site's own library (not deleted) or null. */
create or replace function public._site_own_media(p_site uuid, p_src text)
returns boolean language sql stable security definer set search_path to '' as $$
  select p_src is null or (p_src ~ '^/media/[0-9a-f]{32}\.(webp|jpg|png)$'
    and exists (select 1 from public.site_images i where i.site_id = p_site and i.file = substr(p_src, 8) and i.deleted_at is null))
$$;
revoke all on function public._site_own_media(uuid, text) from public, anon, authenticated;

-- ------------------------------------------------------------------------------------------------ doctor profiles
create or replace function public.site_doctor_profiles_list(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path to '' as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
begin
  return jsonb_build_object('doctors', coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', d.id, 'name', coalesce(d.name_i18n, '{}'::jsonb) || jsonb_build_object(s.default_lang, d.name),
             'title_app', d.title, 'shown_online', d.shown_online,
             'profile', case when p.id is null then null else jsonb_build_object(
               'photo', p.photo, 'stock', p.stock, 'fx', p.fx, 'fy', p.fy, 'title', p.title, 'creds', p.creds, 'langs', p.langs,
               'bio', p.bio, 'featured', p.featured, 'sort', p.sort, 'since', p.since, 'updated_at', p.updated_at) end)
           order by coalesce(p.featured, false) desc, coalesce(p.sort, 100), d.name, d.id)
      from public.doctors d
      left join public.site_doctor_profiles p on p.doctor_id = d.id and p.org_id = p_org
     where d.org_id = p_org and d.is_active and d.deleted_at is null), '[]'::jsonb));
end;
$$;

create or replace function public.site_doctor_profile_save(p_org uuid, p_doctor uuid, p_profile jsonb)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
  a jsonb := coalesce(p_profile, '{}'::jsonb);
  v_photo text := nullif(a ->> 'photo', '');
  v_stock jsonb := case when jsonb_typeof(a -> 'stock') = 'object' then a -> 'stock' end;
  v_since int;
  r public.site_doctor_profiles;
begin
  if jsonb_typeof(a) <> 'object' or not exists (select 1 from public.doctors d where d.id = p_doctor and d.org_id = p_org and d.deleted_at is null) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_since := case when jsonb_typeof(a -> 'since') = 'number' then (a ->> 'since')::int end;
  if not public._site_own_media(s.id, v_photo)
     or (v_stock is not null and not public._site_stock_ok(v_stock))
     or coalesce((a ->> 'fx')::int, 50) not between 0 and 100 or coalesce((a ->> 'fy')::int, 35) not between 0 and 100
     or not public._site_i18n_ok(coalesce(a -> 'title', '{}'::jsonb), 80)
     or not public._site_i18n_ok(coalesce(a -> 'bio', '{}'::jsonb), 600)
     or jsonb_typeof(coalesce(a -> 'creds', '[]'::jsonb)) <> 'array' or jsonb_array_length(coalesce(a -> 'creds', '[]'::jsonb)) > 8
     or exists (select 1 from jsonb_array_elements(coalesce(a -> 'creds', '[]'::jsonb)) c where not public._site_i18n_ok(c, 120))
     or jsonb_typeof(coalesce(a -> 'langs', '[]'::jsonb)) <> 'array' or jsonb_array_length(coalesce(a -> 'langs', '[]'::jsonb)) > 6
     or exists (select 1 from jsonb_array_elements(coalesce(a -> 'langs', '[]'::jsonb)) l
                 where jsonb_typeof(l) <> 'string' or char_length(l #>> '{}') not between 1 and 24 or (l #>> '{}') ~ '[\x01-\x1f<>]')
     or (a -> 'featured' is not null and jsonb_typeof(a -> 'featured') <> 'boolean')
     or coalesce((a ->> 'sort')::int, 100) not between 0 and 999
     or (v_since is not null and v_since not between 1950 and extract(year from now())::int) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  insert into public.site_doctor_profiles as x (org_id, doctor_id, photo, stock, fx, fy, title, creds, langs, bio, featured, sort, since, updated_at, updated_by)
  values (p_org, p_doctor, v_photo, case when v_photo is null then v_stock end, coalesce((a ->> 'fx')::int, 50), coalesce((a ->> 'fy')::int, 35),
          coalesce(a -> 'title', '{}'::jsonb), coalesce(a -> 'creds', '[]'::jsonb), coalesce(a -> 'langs', '[]'::jsonb), coalesce(a -> 'bio', '{}'::jsonb),
          coalesce((a ->> 'featured')::boolean, false), coalesce((a ->> 'sort')::int, 100), v_since, now(), public.my_member_id(p_org))
  on conflict (org_id, doctor_id) do update set photo = excluded.photo, stock = excluded.stock, fx = excluded.fx, fy = excluded.fy,
    title = excluded.title, creds = excluded.creds, langs = excluded.langs, bio = excluded.bio, featured = excluded.featured,
    sort = excluded.sort, since = excluded.since, updated_at = now(), updated_by = excluded.updated_by
  returning * into r;
  perform public._site_editor_audit(p_org, s.id, 'doctor_profile_saved', jsonb_build_object('doctor', p_doctor));
  return jsonb_build_object('doctor', p_doctor, 'photo', r.photo, 'stock', r.stock, 'fx', r.fx, 'fy', r.fy, 'title', r.title, 'creds', r.creds,
    'langs', r.langs, 'bio', r.bio, 'featured', r.featured, 'sort', r.sort, 'since', r.since, 'updated_at', r.updated_at);
exception
  when invalid_text_representation or numeric_value_out_of_range or invalid_parameter_value then
    raise exception 'invalid_value' using errcode = 'P0001';
end;
$$;

-- ------------------------------------------------------------------------------------------------ proof
/** Checks the clinic's proof data; raises invalid_value. Empty object = nothing shown. */
create or replace function public._site_proof_check(p_site uuid, p_org uuid, p jsonb)
returns void language plpgsql stable security definer set search_path to '' as $$
declare
  v_year int := extract(year from now())::int;
  x jsonb;
begin
  if p is null or jsonb_typeof(p) <> 'object'
     or exists (select 1 from jsonb_object_keys(p) k where k not in ('rating', 'founded', 'cases', 'accreditations', 'insurers', 'branch_photos'))
     or length(p::text) > 20000 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  x := p -> 'rating';
  if x is not null and jsonb_typeof(x) <> 'null' and (jsonb_typeof(x) <> 'object'
       or jsonb_typeof(x -> 'value') <> 'number' or (x ->> 'value')::numeric not between 1 and 5 or (x ->> 'value') !~ '^[0-5](\.[0-9])?$'
       or (x -> 'count' is not null and (jsonb_typeof(x -> 'count') <> 'number' or (x ->> 'count') !~ '^[0-9]{1,8}$'))
       or char_length(btrim(coalesce(x ->> 'source', ''))) not between 2 and 40 or (x ->> 'source') ~ '[\x01-\x1f<>]'
       or (x -> 'url' is not null and coalesce(x ->> 'url', '') !~ '^https://[^\s<>"]{4,300}$')) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  x := p -> 'founded';
  if x is not null and jsonb_typeof(x) <> 'null' and (jsonb_typeof(x) <> 'number' or (x #>> '{}') !~ '^[0-9]{4}$' or (x #>> '{}')::int not between 1900 and v_year) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  x := p -> 'cases';
  if x is not null and jsonb_typeof(x) <> 'null' and (jsonb_typeof(x) <> 'object' or jsonb_typeof(x -> 'value') <> 'number'
       or (x ->> 'value') !~ '^[0-9]{1,8}$' or (x ->> 'value')::int < 1
       or (x -> 'label' is not null and not public._site_i18n_ok(x -> 'label', 60))) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  x := coalesce(p -> 'accreditations', '[]'::jsonb);
  if jsonb_typeof(x) <> 'array' or jsonb_array_length(x) > 12 or exists (
       select 1 from jsonb_array_elements(x) e
        where jsonb_typeof(e) <> 'object' or not public._site_i18n_ok(e -> 'name', 80) or e -> 'name' = '{}'::jsonb
           or not public._site_own_media(p_site, nullif(e ->> 'logo', ''))) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  x := coalesce(p -> 'insurers', '[]'::jsonb);
  if jsonb_typeof(x) <> 'array' or jsonb_array_length(x) > 40 or exists (
       select 1 from jsonb_array_elements(x) e
        where jsonb_typeof(e) <> 'object' or char_length(btrim(coalesce(e ->> 'name', ''))) not between 1 and 40 or (e ->> 'name') ~ '[\x01-\x1f<>]'
           or not public._site_own_media(p_site, nullif(e ->> 'logo', ''))) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  x := coalesce(p -> 'branch_photos', '{}'::jsonb);
  if jsonb_typeof(x) <> 'object' or exists (
       select 1 from jsonb_each(x) e
        where e.key !~ '^[0-9a-f-]{36}$' or not exists (select 1 from public.branches b where b.id::text = e.key and b.org_id = p_org)
           or jsonb_typeof(e.value) <> 'object'
           or not public._site_own_media(p_site, nullif(e.value ->> 'src', ''))
           or (e.value -> 'stock' is not null and not public._site_stock_ok(e.value -> 'stock'))
           or (e.value ->> 'src' is null and e.value -> 'stock' is null)
           or coalesce((e.value ->> 'fx')::int, 50) not between 0 and 100 or coalesce((e.value ->> 'fy')::int, 50) not between 0 and 100) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
exception
  when invalid_text_representation or numeric_value_out_of_range or invalid_parameter_value then
    raise exception 'invalid_value' using errcode = 'P0001';
end;
$$;
revoke all on function public._site_proof_check(uuid, uuid, jsonb) from public, anon, authenticated;

create or replace function public.site_proof_get(p_org uuid)
returns jsonb language plpgsql stable security definer set search_path to '' as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
begin
  return jsonb_build_object('proof', coalesce(s.proof, '{}'::jsonb),
    'branches', coalesce((select jsonb_agg(jsonb_build_object('id', b.id, 'name', b.name) order by b.created_at, b.id)
                            from public.branches b where b.org_id = p_org and b.is_active), '[]'::jsonb));
end;
$$;

create or replace function public.site_proof_save(p_org uuid, p_proof jsonb)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  v jsonb;
begin
  perform public._site_proof_check(s.id, p_org, p_proof);
  -- Empty parts are dropped (a widget shows nothing for them).
  select coalesce(jsonb_object_agg(e.key, e.value), '{}'::jsonb) into v from jsonb_each(p_proof) e
   where jsonb_typeof(e.value) <> 'null' and e.value not in ('[]'::jsonb, '{}'::jsonb);
  update public.sites x set proof = v, updated_at = now() where x.id = s.id;
  perform public._site_editor_audit(p_org, s.id, 'proof_saved', jsonb_build_object('keys', (select jsonb_agg(k) from jsonb_object_keys(v) k)));
  return jsonb_build_object('proof', v);
end;
$$;

-- ------------------------------------------------------------------------------------------------ editor session
create or replace function public.site_editor_gaps(p_session text, p_host text, p_action text, p_args jsonb)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare
  e public.site_editor_sessions := public._site_editor_session(p_session, p_host);
  a jsonb := coalesce(p_args, '{}'::jsonb);
begin
  begin
    case p_action
      when 'profiles_list' then return public.site_doctor_profiles_list(e.org_id);
      when 'profile_save' then return public.site_doctor_profile_save(e.org_id, (a ->> 'doctor')::uuid, a -> 'profile');
      when 'proof_get' then return public.site_proof_get(e.org_id);
      when 'proof_save' then return public.site_proof_save(e.org_id, a -> 'proof');
      else raise exception 'not_found' using errcode = 'P0001';
    end case;
  exception
    when invalid_text_representation or numeric_value_out_of_range or invalid_parameter_value then
      raise exception 'invalid_value' using errcode = 'P0001';
  end;
end;
$$;

revoke all on function public.site_doctor_profiles_list(uuid) from public, anon;
revoke all on function public.site_doctor_profile_save(uuid, uuid, jsonb) from public, anon;
revoke all on function public.site_proof_get(uuid) from public, anon;
revoke all on function public.site_proof_save(uuid, jsonb) from public, anon;
revoke all on function public.site_editor_gaps(text, text, text, jsonb) from public, authenticated;
grant execute on function public.site_doctor_profiles_list(uuid) to authenticated;
grant execute on function public.site_doctor_profile_save(uuid, uuid, jsonb) to authenticated;
grant execute on function public.site_proof_get(uuid) to authenticated;
grant execute on function public.site_proof_save(uuid, jsonb) to authenticated;
grant execute on function public.site_editor_gaps(text, text, text, jsonb) to anon;

-- ------------------------------------------------------------------------------------------------ media in use
create or replace function public._site_media_refs(p_site uuid)
 returns table(file text, src text, ref text, label text)
 language sql stable security definer set search_path to ''
as $function$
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
  union
  select m[1], 'theme', 'proof', 'proof'
    from public.sites s, pat, regexp_matches(s.proof::text, pat.re, 'g') m
   where s.id = p_site
  union
  select substr(dp.photo, 8), 'theme', 'doctor', d.name
    from public.site_doctor_profiles dp join public.sites s on s.id = p_site and s.org_id = dp.org_id
    join public.doctors d on d.id = dp.doctor_id
   where dp.photo is not null
$function$;

-- ------------------------------------------------------------------------------------------------ the data snapshot
create or replace function public._site_data(p_org uuid)
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare
  s public.sites;
  o public.organizations;
  v_def text;
  v_langs text[];
  v_prices boolean;
  v_today date;
  v_name jsonb;
  v_addr jsonb;
begin
  select * into s from public.sites x where x.org_id = p_org and x.deleted_at is null;
  select * into o from public.organizations x where x.id = p_org;
  if o.id is null then
    return null;
  end if;
  v_def := coalesce(s.default_lang, 'ar');
  v_langs := array[v_def] || coalesce(s.extra_langs, '{}'::text[]);
  v_prices := coalesce((s.settings ->> 'show_prices')::boolean, false);
  v_today := (now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo'))::date;
  v_name := jsonb_build_object(v_def, o.name)
            || case when 'en' = any (v_langs) and v_def <> 'en' and nullif(btrim(o.brand ->> 'name_en'), '') is not null
                    then jsonb_build_object('en', btrim(o.brand ->> 'name_en')) else '{}'::jsonb end;
  v_addr := case
    when jsonb_typeof(o.brand -> 'address') = 'string' and btrim(o.brand ->> 'address') <> ''
      then jsonb_build_object(v_def, btrim(o.brand ->> 'address'))
    when jsonb_typeof(o.brand -> 'address') = 'object'
      then nullif((select coalesce(jsonb_object_agg(e.key, e.value), '{}'::jsonb) from jsonb_each(o.brand -> 'address') e
                   where e.key = any (v_langs) and jsonb_typeof(e.value) = 'string' and btrim(e.value #>> '{}') <> ''),
                  '{}'::jsonb)
  end;
  return jsonb_build_object(
    'clinic', jsonb_build_object(
      'name', v_name,
      'logo_url', null,
      'brand', jsonb_build_object('primary', o.brand ->> 'primary', 'accent', o.brand ->> 'accent')),
    'logo_path', nullif(o.brand ->> 'logo_path', ''),
    'phone', coalesce(nullif(s.settings ->> 'phone', ''), nullif(o.brand ->> 'phone', ''),
                      (select nullif(b.phone, '') from public.branches b
                        where b.org_id = p_org and b.is_active and nullif(b.phone, '') is not null
                        order by b.created_at, b.id limit 1)),
    'whatsapp', nullif(s.settings ->> 'whatsapp', ''),
    'show_prices', v_prices,
    'currency', o.currency,
    'branches', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', b.id,
               'name', jsonb_build_object(v_def, b.name),
               'address', coalesce(case when nullif(btrim(b.address), '') is not null
                                        then jsonb_build_object(v_def, btrim(b.address)) end,
                                   case when b.rn = 1 then v_addr end),
               'phone', nullif(b.phone, ''),
               'map_url', null,
               'hours', coalesce((
                 select jsonb_agg(jsonb_build_object('day', h.weekday % 7, 'open', h.f, 'close', h.t)
                                  order by h.weekday % 7)
                 from (select p.weekday, min(p.starts) f, max(p.ends) t
                       from public.doctor_periods p
                       join public.doctor_schedules sc on sc.id = p.schedule_id and sc.deleted_at is null
                        and sc.valid_from <= v_today and (sc.valid_to is null or sc.valid_to >= v_today)
                       join public.doctors d on d.id = p.doctor_id and d.org_id = p_org and d.is_active
                        and d.deleted_at is null and d.shown_online
                       where p.org_id = p_org and p.branch_id = b.id and p.deleted_at is null
                       group by p.weekday) h), '[]'::jsonb))
             order by b.rn)
      from (select x.*, row_number() over (order by x.created_at, x.id) rn
            from public.branches x where x.org_id = p_org and x.is_active) b), '[]'::jsonb),
    'doctors', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', d.id,
               'name', public._site_lang_map(v_def, v_langs, d.name, d.name_i18n),
               'title', case when pr.title is not null and pr.title <> '{}'::jsonb then pr.title
                             when nullif(btrim(d.title), '') is not null then jsonb_build_object(v_def, btrim(d.title)) end,
               'specialty', case when dp.id is not null then public._site_lang_map(v_def, v_langs, dp.name, dp.name_i18n) end)
             || case when pr.id is null then '{}'::jsonb else jsonb_strip_nulls(jsonb_build_object(
                  'photo', pr.photo, 'stock', pr.stock, 'fx', pr.fx, 'fy', pr.fy,
                  'creds', nullif(pr.creds, '[]'::jsonb), 'langs', nullif(pr.langs, '[]'::jsonb), 'bio', nullif(pr.bio, '{}'::jsonb),
                  'featured', case when pr.featured then true end, 'since', pr.since)) end
             order by coalesce(pr.featured, false) desc, coalesce(pr.sort, 100), d.name, d.id)
      from public.doctors d
      left join public.departments dp on dp.id = d.department_id and dp.deleted_at is null
      left join public.site_doctor_profiles pr on pr.doctor_id = d.id and pr.org_id = p_org
      where d.org_id = p_org and d.is_active and d.deleted_at is null and d.shown_online), '[]'::jsonb),
    'services', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', c.id,
               'name', public._site_lang_map(v_def, v_langs, c.name, c.name_i18n),
               'specialty', case when dp.id is not null then public._site_lang_map(v_def, v_langs, dp.name, dp.name_i18n) end,
               'price', case when v_prices and c.default_price_minor is not null
                             then round(c.default_price_minor / 100.0, 2) end)
             order by c.name, c.id)
      from public.catalog_items c
      left join public.departments dp on dp.id = c.department_id and dp.deleted_at is null
      where c.org_id = p_org and c.is_active and c.deleted_at is null and c.shown_online
        and c.kind in ('service', 'course')), '[]'::jsonb))
    -- Spec 026 gaps: the owner's proof data, only when there is some (sites without it keep the same snapshot hash).
    || case when coalesce(s.proof, '{}'::jsonb) <> '{}'::jsonb then jsonb_build_object('proof', s.proof) else '{}'::jsonb end;
end;
$function$;
revoke all on function public._site_data(uuid) from public, anon, authenticated;
