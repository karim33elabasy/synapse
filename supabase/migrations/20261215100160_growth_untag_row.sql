-- specs/016: remove a tag by its contact_tags row id (the id is the same on the PC and the server), because
-- a delete uploaded from a PC carries only the id. A row already gone is fine (sent twice).
create or replace function public.untag_contact_row(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  ct public.contact_tags;
  v_member uuid;
  v_system boolean;
begin
  select * into ct from public.contact_tags where id = p_id;
  if ct.id is null then
    return;
  end if;
  v_member := public.my_member_id(ct.org_id);
  if v_member is null or not (public.has_permission(ct.org_id, 'tags.manage') or public.has_permission(ct.org_id, 'patients.edit')) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select is_system into v_system from public.members where id = v_member;
  perform public._untag(ct.org_id, ct.contact_id, ct.tag_id, 'removed',
                        case when v_system then 'synapse' else 'member' end, v_member::text);
end;
$$;
revoke all on function public.untag_contact_row(uuid) from public, anon;
grant execute on function public.untag_contact_row(uuid) to authenticated;
