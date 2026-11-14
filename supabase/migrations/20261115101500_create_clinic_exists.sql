-- A clinic's PCs ask whether their clinic still exists, so a PC of a deleted clinic wipes its
-- local clinic data and registration and goes back to the sign-in screen.
--
-- Callable without a session (anon) on purpose: after a delete the clinic's staff accounts are
-- gone, so the PC has no session left to ask with. It answers yes or no for one clinic id
-- (an unguessable uuid the PC already holds) and reveals nothing else.
create or replace function public.clinic_exists(p_org uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.organizations where id = p_org);
$$;

revoke all on function public.clinic_exists(uuid) from public;
grant execute on function public.clinic_exists(uuid) to anon, authenticated;
