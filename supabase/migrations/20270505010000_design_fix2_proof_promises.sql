-- Spec 026 design fix round 2 (critique P0-2, «claims bound to facts»): the trust data («بيانات الثقة», sites.proof)
-- also keeps «وعود العيادة» — the standard promises the owner ticks (`promises`: up to 16 distinct keys, ^[a-z_]{2,24}$,
-- the renderer knows them from sites/src/honesty.ts PROMISES and ignores any other) and the owner's own promise lines
-- (`promises_custom`: up to 6 non-empty i18n texts of at most 80 characters). Template claim lines («أدوات معقّمة»,
-- «نفس الدكتور»…) render only for the promises ticked here. Everything else fix round 2 saves is already accepted: a
-- landing page's `page.sells_service` / `page.sells_match` (the v2 draft check accepts any `page` object; the editor and
-- Worker validate them with validateSite) and the offer's `offer_example` prop (node props are free-form on the server).
-- Non-destructive (create or replace only); same checks as 20270504010000 plus the two keys.
create or replace function public._site_proof_check(p_site uuid, p_org uuid, p jsonb)
returns void language plpgsql stable security definer set search_path to '' as $$
declare
  v_year int := extract(year from now())::int;
  x jsonb;
begin
  if p is null or jsonb_typeof(p) <> 'object'
     or exists (select 1 from jsonb_object_keys(p) k where k not in ('rating', 'founded', 'cases', 'accreditations', 'insurers', 'branch_photos', 'payments', 'instalments', 'promises', 'promises_custom'))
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
  x := coalesce(p -> 'payments', '[]'::jsonb);
  if jsonb_typeof(x) <> 'array' or jsonb_array_length(x) > 12 or exists (
       select 1 from jsonb_array_elements(x) e
        where jsonb_typeof(e) <> 'string' or char_length(btrim(e #>> '{}')) not between 1 and 30 or (e #>> '{}') ~ '[\x01-\x1f<>]')
     or (select count(distinct lower(btrim(e #>> '{}'))) from jsonb_array_elements(x) e) <> jsonb_array_length(x) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  x := p -> 'instalments';
  if x is not null and jsonb_typeof(x) not in ('null', 'boolean') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  x := coalesce(p -> 'promises', '[]'::jsonb);
  if jsonb_typeof(x) <> 'array' or jsonb_array_length(x) > 16 or exists (
       select 1 from jsonb_array_elements(x) e
        where jsonb_typeof(e) <> 'string' or (e #>> '{}') !~ '^[a-z_]{2,24}$')
     or (select count(distinct e #>> '{}') from jsonb_array_elements(x) e) <> jsonb_array_length(x) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  x := coalesce(p -> 'promises_custom', '[]'::jsonb);
  if jsonb_typeof(x) <> 'array' or jsonb_array_length(x) > 6 or exists (
       select 1 from jsonb_array_elements(x) e
        where jsonb_typeof(e) <> 'object' or e = '{}'::jsonb or not public._site_i18n_ok(e, 80)) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
exception
  when invalid_text_representation or numeric_value_out_of_range or invalid_parameter_value then
    raise exception 'invalid_value' using errcode = 'P0001';
end;
$$;
revoke all on function public._site_proof_check(uuid, uuid, jsonb) from public, anon, authenticated;
