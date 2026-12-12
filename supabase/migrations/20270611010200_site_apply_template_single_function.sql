-- QA2 F66 (owner update: no compatibility layers). One function, not two overloads: the two-argument form from
-- 20270611010000 is dropped (DESTRUCTIVE, function only, no data) and the three-argument one gets a default, so a call
-- without p_keep_extra still means "replace".
drop function if exists public.site_apply_template(uuid, text);
create or replace function public.site_apply_template(p_org uuid, p_template text, p_keep_extra boolean default false)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  t public.site_templates;
  v_member uuid := public.my_member_id(p_org);
  e jsonb;
  i int := 0;
begin
  select * into t from public.site_templates x where x.key = p_template and x.is_active;
  if t.key is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if s.template_key is not distinct from t.key then
    return;
  end if;
  if not coalesce(p_keep_extra, false) then
    update public.site_pages p set deleted_at = now()
     where p.site_id = s.id and p.deleted_at is null
       and not exists (select 1 from jsonb_array_elements(t.pages) x where coalesce(x ->> 'slug', '') = p.slug);
  end if;
  for e in select * from jsonb_array_elements(t.pages) loop
    update public.site_pages p
       set kind = e ->> 'kind', title = coalesce(e -> 'title', '{}'::jsonb), position = i,
           draft = coalesce(e -> 'draft', '{"v": 1, "sections": []}'::jsonb), draft_at = now(), draft_by = v_member
     where p.site_id = s.id and p.deleted_at is null and p.slug = coalesce(e ->> 'slug', '');
    if not found then
      insert into public.site_pages (org_id, site_id, kind, slug, title, position, draft, draft_by)
      values (p_org, s.id, e ->> 'kind', coalesce(e ->> 'slug', ''), coalesce(e -> 'title', '{}'::jsonb), i,
              coalesce(e -> 'draft', '{"v": 1, "sections": []}'::jsonb), v_member);
    end if;
    i := i + 1;
  end loop;
  update public.sites set template_key = t.key, theme = t.theme, updated_at = now() where id = s.id;
  perform public._site_audit(p_org, s.id, 'template_applied',
                             jsonb_build_object('before', s.template_key, 'after', t.key, 'kept_extra', coalesce(p_keep_extra, false)));
end;
$$;
revoke all on function public.site_apply_template(uuid, text, boolean) from public, anon;
grant execute on function public.site_apply_template(uuid, text, boolean) to authenticated;
