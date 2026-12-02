-- Spec 025 Phase B leftover: the sections cap per page goes from 40 to 60 (`LIMITS.sections` in sites/src/catalog.ts).
-- Measured 2026-12-02 with library designs (sites/test/phase_c.test.ts "sections cap"): 60 sections render in the
-- editor canvas in about 3 ms (one changed section about 1 ms); what really bounds a page stays as it was: 800 nodes,
-- 200 KB draft, 200 KB rendered page before images. Non-destructive: `create or replace` of _site_draft_check_v2 with
-- the same signature and body, one literal changed. No DELETE / DROP / TRUNCATE.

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
     or jsonb_array_length(p_draft -> 'sections') > 60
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

