-- Growth engine part 1 (specs/016, M2b): finding people by tags, and patient merge carrying the growth rows.

-- 1. People by tags (devices, patients.view): any of / all of / none of. Ids only, newest first.
create or replace function public.people_by_tags(p_org uuid, p_any uuid[] default null, p_all uuid[] default null,
                                                 p_none uuid[] default null, p_limit int default 500)
returns table (contact_id uuid)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.has_permission(p_org, 'patients.view') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if coalesce(cardinality(p_any), 0) = 0 and coalesce(cardinality(p_all), 0) = 0 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  return query
  select c.id from public.contacts c
  where c.org_id = p_org and c.deleted_at is null and c.lifecycle <> 'merged'
    and (coalesce(cardinality(p_any), 0) = 0 or exists (
          select 1 from public.contact_tags t where t.org_id = p_org and t.contact_id = c.id and t.tag_id = any (p_any)))
    and (coalesce(cardinality(p_all), 0) = 0 or (
          select count(distinct t.tag_id) from public.contact_tags t
          where t.org_id = p_org and t.contact_id = c.id and t.tag_id = any (p_all)) = cardinality(array(select distinct unnest(p_all))))
    and (coalesce(cardinality(p_none), 0) = 0 or not exists (
          select 1 from public.contact_tags t where t.org_id = p_org and t.contact_id = c.id and t.tag_id = any (p_none)))
  order by c.updated_at desc
  limit least(greatest(coalesce(p_limit, 500), 1), 5000);
end;
$$;
revoke all on function public.people_by_tags(uuid, uuid[], uuid[], uuid[], integer) from public, anon;
grant execute on function public.people_by_tags(uuid, uuid[], uuid[], uuid[], integer) to authenticated;

-- 2. merge_contacts: move identities, conversations, ad touches, opportunities and active tags to the survivor;
--    keep the earliest first touch; "do not message" wins; a lead merged into a patient is a patient.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_contacts(uuid,uuid,uuid,jsonb,text,timestamptz)'::regprocedure);
  v_anchor text := $a$  -- 9. close the merged row$a$;
begin
  if v_def like '%channel_identities%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'merge_contacts anchor not found exactly once (growth)';
  end if;
  execute replace(v_def, v_anchor, $a$  -- 8b. growth rows follow the survivor
  update public.channel_identities set contact_id = v_s.id, updated_at = now() where org_id = v_org and contact_id = v_m.id;
  update public.conversations set contact_id = v_s.id, needs_person = false, updated_at = now()
   where org_id = v_org and contact_id = v_m.id;
  update public.ad_touches set contact_id = v_s.id, updated_at = now() where org_id = v_org and contact_id = v_m.id;
  update public.opportunities set contact_id = v_s.id, updated_at = now(), updated_by = v_member
   where org_id = v_org and contact_id = v_m.id;
  insert into public.contact_tags (id, org_id, contact_id, tag_id, added_by_kind, added_by, added_at, expires_at,
                                   created_by, updated_by)
  select public._uuid_v5(v_org::text || 'contact_tag|' || v_s.id || '|' || ct.tag_id), v_org, v_s.id, ct.tag_id,
         ct.added_by_kind, ct.added_by, ct.added_at, ct.expires_at, ct.created_by, v_member
    from public.contact_tags ct where ct.org_id = v_org and ct.contact_id = v_m.id
  on conflict (org_id, contact_id, tag_id) do nothing;
  delete from public.contact_tags where org_id = v_org and contact_id = v_m.id;
  update public.contacts set
    first_touch_id = (select t.id from public.ad_touches t where t.id in (v_s.first_touch_id, v_m.first_touch_id)
                      order by t.touched_at limit 1),
    do_not_message = v_s.do_not_message or v_m.do_not_message,
    lifecycle = case when v_s.lifecycle = 'lead' and v_m.lifecycle <> 'lead' then 'active' else lifecycle end
   where id = v_s.id and org_id = v_org;

$a$ || v_anchor);
end;
$mig$;
revoke all on function public.merge_contacts(uuid, uuid, uuid, jsonb, text, timestamptz) from public, anon;
grant execute on function public.merge_contacts(uuid, uuid, uuid, jsonb, text, timestamptz) to authenticated;

-- set_temperature after a merge is done by the device's next read; the nightly job recomputes as well.
