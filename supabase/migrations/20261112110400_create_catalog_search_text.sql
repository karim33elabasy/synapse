-- The searchable text of a catalog item: name, every other-language name and the code, normalised
-- exactly as the app's SearchNormalizer does (specs/003 research R11). Recomputed by merge_row.

create or replace function public.catalog_search_text(p_name text, p_i18n jsonb, p_code text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_parts text[] := array[coalesce(p_name, '')];
  v_value text;
begin
  if p_i18n is not null and jsonb_typeof(p_i18n) = 'object' then
    for v_value in select jsonb_each_text.value from jsonb_each_text(p_i18n) loop
      v_parts := v_parts || v_value;
    end loop;
  end if;
  v_parts := v_parts || coalesce(p_code, '');
  return public.search_normalize(array_to_string(v_parts, ' '));
end;
$$;
