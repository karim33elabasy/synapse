-- Tenant helpers (docs/SUPABASE.md §5.1) and the select policies of the tenancy tables.

create or replace function public.my_org_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.org_id
  from public.members m
  where m.user_id = (select auth.uid())
    and m.is_active
$$;

create or replace function public.my_member_id(p_org_id uuid)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.id
  from public.members m
  where m.user_id = (select auth.uid())
    and m.org_id = p_org_id
    and m.is_active
$$;

create or replace function public.has_permission(p_org_id uuid, p_key text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select r.permissions ->> p_key = 'true'
     from public.members m
     join public.roles r on r.id = m.role_id and r.org_id = m.org_id
     where m.user_id = (select auth.uid())
       and m.org_id = p_org_id
       and m.is_active),
    false)
$$;

create or replace function public.is_platform_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.platform_admins pa where pa.user_id = (select auth.uid())
  )
$$;

revoke all on function public.my_org_ids() from public, anon;
revoke all on function public.my_member_id(uuid) from public, anon;
revoke all on function public.has_permission(uuid, text) from public, anon;
revoke all on function public.is_platform_admin() from public, anon;
grant execute on function public.my_org_ids() to authenticated;
grant execute on function public.my_member_id(uuid) to authenticated;
grant execute on function public.has_permission(uuid, text) to authenticated;
grant execute on function public.is_platform_admin() to authenticated;

-- Select policies only: these tables are written by functions.
create policy organizations_select on public.organizations
  for select to authenticated
  using (id in (select public.my_org_ids()));

create policy branches_select on public.branches
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

create policy roles_select on public.roles
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

create policy members_select on public.members
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

create policy devices_select on public.devices
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

-- member_devices and platform_admins: RLS on, no policy for authenticated (functions only).
