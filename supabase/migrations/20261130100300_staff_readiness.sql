-- Setup wizard (specs/012, US8, M4): which members can actually work (research R10, data-model §7).
--
-- `staff_readiness()` returns one row per active member of the caller's clinic:
-- - `ready`: the member chose their own password (`must_change_password = false`) and has signed in on
--   at least one PC (a `member_devices` row; revoked enrolments count, the member did sign in);
-- - `first_device_at`: when they first signed in on a PC, or null.
--
-- `member_devices` is server-only (device binding, Constitution IV), so the app asks this function
-- instead of syncing the table. The actor and the clinic come from the session; a caller without
-- `staff.manage` (or without an active membership) gets an empty set, never an error.

create or replace function public.staff_readiness()
returns table (member_id uuid, ready boolean, first_device_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_member uuid;
  v_org uuid;
begin
  select m.id, m.org_id into v_member, v_org
  from public.members m
  where m.user_id = (select auth.uid()) and m.is_active;
  if v_member is null or not public.member_has(v_member, 'staff.manage') then
    return;
  end if;
  return query
    select m.id,
           (not coalesce(m.must_change_password, true) and d.first_at is not null),
           d.first_at
    from public.members m
    left join lateral (
      select min(md.enrolled_at) as first_at
      from public.member_devices md
      where md.member_id = m.id and md.org_id = m.org_id
    ) d on true
    where m.org_id = v_org and m.is_active
    order by m.display_name;
end;
$$;

revoke all on function public.staff_readiness() from public, anon;
grant execute on function public.staff_readiness() to authenticated;
