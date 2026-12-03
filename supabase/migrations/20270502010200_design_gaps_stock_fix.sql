-- Spec 026 design gaps, fix: Postgres regular expressions allow at most 255 repetitions, so `{0,400}` in the starter
-- photo check raised 2201B and every profile or branch photo with a starter photo failed to save (found by
-- supabase/tests/026_design_gaps.test.sql); the rating link check had the same `{4,300}`. Both are now bounded by
-- length instead. Non-destructive (create or replace).
create or replace function public._site_stock_ok(p jsonb)
returns boolean language sql immutable set search_path to '' as $$
  select p is not null and jsonb_typeof(p) = 'object'
     and not exists (select 1 from jsonb_object_keys(p) k where k not in ('provider', 'id', 'url', 'author', 'author_url', 'source_url', 'w', 'h', 'people'))
     and p ->> 'provider' = 'unsplash'
     and coalesce(p ->> 'id', '') ~ '^[A-Za-z0-9_-]{6,40}$'
     and char_length(coalesce(p ->> 'url', '')) <= 540
     and coalesce(p ->> 'url', '') ~ '^https://images\.unsplash\.com/[A-Za-z0-9_-]{6,90}(\?[A-Za-z0-9=&%._,-]*)?$'
     and char_length(btrim(coalesce(p ->> 'author', ''))) between 1 and 80 and coalesce(p ->> 'author', '') !~ '[\x01-\x1f<>]'
     and coalesce(p ->> 'author_url', '') ~ '^https://unsplash\.com/@[A-Za-z0-9_.-]{1,60}$'
     and coalesce(p ->> 'source_url', '') ~ '^https://unsplash\.com/photos/[A-Za-z0-9_-]{6,120}$'
     and (p -> 'w' is null or (jsonb_typeof(p -> 'w') = 'number' and (p ->> 'w') ~ '^[0-9]{1,5}$'))
     and (p -> 'h' is null or (jsonb_typeof(p -> 'h') = 'number' and (p ->> 'h') ~ '^[0-9]{1,5}$'))
     and (p -> 'people' is null or jsonb_typeof(p -> 'people') = 'boolean')
$$;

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
       or (x -> 'url' is not null and (char_length(coalesce(x ->> 'url', '')) > 308 or coalesce(x ->> 'url', '') !~ '^https://[^\s<>"]{4,}$'))) then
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
