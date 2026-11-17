-- Link a member to a doctor of the clinic (slice 010, US7): the room screen shows that doctor's
-- queue. Same right as creating or changing a member. One doctor per member (unique index).
create or replace function public.staff_set_doctor(
  p_org_id uuid,
  p_caller_member_id uuid,
  p_member_id uuid,
  p_doctor_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.staff_assert_manager(p_org_id, p_caller_member_id);
  perform public._licence_assert_write(p_org_id, now());
  if not exists (select 1 from public.members m where m.id = p_member_id and m.org_id = p_org_id) then
    raise exception 'member_not_found' using errcode = 'P0001';
  end if;
  if p_doctor_id is not null and not exists (
    select 1 from public.doctors d where d.id = p_doctor_id and d.org_id = p_org_id
  ) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if p_doctor_id is not null and exists (
    select 1 from public.members m
     where m.org_id = p_org_id and m.doctor_id = p_doctor_id and m.id <> p_member_id
  ) then
    raise exception 'doctor_already_linked' using errcode = 'P0001';
  end if;
  update public.members
     set doctor_id = p_doctor_id, updated_at = now()
   where id = p_member_id and org_id = p_org_id;
end;
$$;

revoke all on function public.staff_set_doctor(uuid, uuid, uuid, uuid) from public, anon, authenticated;
grant execute on function public.staff_set_doctor(uuid, uuid, uuid, uuid) to service_role;
