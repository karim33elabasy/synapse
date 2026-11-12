-- A member signs out of one PC: their open enrolment on that device is closed (contracts/
-- server-contract.md). Only the caller's own row is touched, found through the session.

create or replace function public.revoke_member_device(p_device_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.member_devices md
  set revoked_at = now()
  where md.device_id = p_device_id
    and md.revoked_at is null
    and md.member_id in (
      select m.id from public.members m
      where m.user_id = (select auth.uid()) and m.org_id = md.org_id);
end;
$$;

revoke all on function public.revoke_member_device(uuid) from public, anon;
grant execute on function public.revoke_member_device(uuid) to authenticated;
