-- QA2 F66: confirming the design the site already has replaced every draft page and soft-deleted the owner's own
-- pages (e.g. a landing page). Now: (1) the SAME design is a no-op (nothing touched, nothing audited); (2) a new
-- optional argument p_keep_extra keeps the pages the design does not have instead of setting them aside. The two-argument
-- form keeps its old meaning (replace) for older apps. Additive: create or replace + one new overload; no data changes.

create or replace function public.site_apply_template(p_org uuid, p_template text, p_keep_extra boolean)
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
  -- The design the site already has: nothing to do (re-confirming it must not touch the owner's drafts).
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

create or replace function public.site_apply_template(p_org uuid, p_template text)
returns void
language sql
security definer
set search_path = ''
as $$ select public.site_apply_template(p_org, p_template, false) $$;

revoke all on function public.site_apply_template(uuid, text, boolean) from public, anon;
revoke all on function public.site_apply_template(uuid, text) from public, anon;
grant execute on function public.site_apply_template(uuid, text, boolean) to authenticated;
grant execute on function public.site_apply_template(uuid, text) to authenticated;
