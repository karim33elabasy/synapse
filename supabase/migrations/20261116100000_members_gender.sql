-- Staff gender, used only to pick the Egyptian Arabic wording (male or female forms) when
-- this member is signed in. Optional: a member without it gets the male forms.
alter table public.members
  add column gender text check (gender in ('male', 'female'));

-- Set by a manager of the clinic (same right as creating or changing a member).
create or replace function public.staff_set_gender(
  p_org_id uuid,
  p_caller_member_id uuid,
  p_member_id uuid,
  p_gender text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.staff_assert_manager(p_org_id, p_caller_member_id);
  if p_gender is not null and p_gender not in ('male', 'female') then
    raise exception 'invalid_gender' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.members m where m.id = p_member_id and m.org_id = p_org_id) then
    raise exception 'member_not_found' using errcode = 'P0001';
  end if;
  update public.members
     set gender = p_gender, updated_at = now()
   where id = p_member_id and org_id = p_org_id;
end;
$$;

revoke all on function public.staff_set_gender(uuid, uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.staff_set_gender(uuid, uuid, uuid, text) to service_role;
