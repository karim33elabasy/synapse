-- Spec 024 WP6: site_templates_list also returns each design's short description per language (seeded in
-- 20270305100800_sites_close). The result columns change, so the function is dropped and made again (DROP FUNCTION:
-- applied in the main session, not by the WP6 agent). Until it is applied the app shows its own local lines.

drop function if exists public.site_templates_list();

create function public.site_templates_list()
returns table (key text, name jsonb, kind text, vertical text, description jsonb)
language sql
stable
security definer
set search_path = ''
as $$
  select t.key, t.name, t.kind, t.vertical, t.description from public.site_templates t
  where t.is_active and (select auth.uid()) is not null
  order by t.position, t.key
$$;

revoke all on function public.site_templates_list() from public, anon;
grant execute on function public.site_templates_list() to authenticated;
