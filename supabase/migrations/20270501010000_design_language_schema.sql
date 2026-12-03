-- Spec 026 · design language (schema). Non-destructive: new columns with defaults, `create or replace` of functions with
-- the same signatures. No DELETE / DROP / TRUNCATE.
--   * site_library.theme / site_templates.theme_key: the design-language theme of a design / template (atelier, clinical,
--     warm, bold, noir); site_library.state / site_templates.state: `live` or `retired` (the spec 025 designs and
--     templates are retired, never deleted: pages that copied them keep rendering).
--   * site_library_list: live designs only, with their theme.
--   * site_theme_save: accepts `pack` (the theme) and `numerals` (`latn` 300 default, `arab` ٣٠٠).

alter table public.site_library add column if not exists theme text
  check (theme is null or theme in ('atelier', 'clinical', 'warm', 'bold', 'noir'));
alter table public.site_library add column if not exists state text not null default 'live'
  check (state in ('live', 'retired'));
alter table public.site_templates add column if not exists theme_key text
  check (theme_key is null or theme_key in ('atelier', 'clinical', 'warm', 'bold', 'noir'));
alter table public.site_templates add column if not exists state text not null default 'live'
  check (state in ('live', 'retired'));

create or replace function public.site_library_list()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('key', l.key, 'name', l.name, 'category', l.category, 'vertical', l.vertical,
                                               'section', l.section, 'tags', l.tags, 'family', l.family, 'theme', l.theme,
                                               'thumb', '/_lib/' || l.key || '.webp?v=' || extract(epoch from l.updated_at)::bigint)
                            order by l.position, l.key), '[]'::jsonb)
    from public.site_library l where l.is_active and l.state = 'live' and (select auth.uid()) is not null
$$;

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
                    when 'pack' then (e.value #>> '{}') in ('atelier', 'clinical', 'warm', 'bold', 'noir')
                    when 'numerals' then (e.value #>> '{}') in ('latn', 'arab')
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
