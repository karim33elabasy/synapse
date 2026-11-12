-- Staff management (slice 002 US8). The Edge Function `staff-admin` verifies the caller's
-- token, finds the calling member, then calls one of these with the service role, so the rule
-- and the audit row are written in one transaction. Errors are raised as P0001 with the error
-- code as the message (contracts/server-contract.md).

-- The calling member must be active in the organization and hold staff.manage.
create or replace function public.staff_assert_manager(p_org_id uuid, p_caller_member_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1
    from public.members m
    join public.roles r on r.id = m.role_id and r.org_id = m.org_id
    where m.id = p_caller_member_id
      and m.org_id = p_org_id
      and m.is_active
      and r.permissions ->> 'staff.manage' = 'true'
  ) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
end;
$$;

-- True when [p_member_id] is the only active Owner of the organization.
create or replace function public.staff_is_last_owner(p_org_id uuid, p_member_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
      select 1 from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
      where m.id = p_member_id and m.org_id = p_org_id and m.is_active and r.key = 'owner')
    and not exists (
      select 1 from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
      where m.org_id = p_org_id and m.id <> p_member_id and m.is_active and r.key = 'owner')
$$;

create or replace function public.staff_create_member(
  p_org_id uuid,
  p_caller_member_id uuid,
  p_user_id uuid,
  p_display_name text,
  p_sign_in_name text,
  p_role_key text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role uuid;
  v_member uuid;
begin
  perform public.staff_assert_manager(p_org_id, p_caller_member_id);
  select r.id into v_role from public.roles r where r.org_id = p_org_id and r.key = p_role_key;
  if v_role is null then
    raise exception 'role_not_found' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.members m where m.sign_in_name = p_sign_in_name) then
    raise exception 'sign_in_name_taken' using errcode = 'P0001';
  end if;

  insert into public.members (org_id, user_id, role_id, display_name, sign_in_name, must_change_password)
  values (p_org_id, p_user_id, v_role, p_display_name, p_sign_in_name, true)
  returning id into v_member;

  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
  values (p_org_id, p_caller_member_id, 'members', v_member, 'member_created',
          jsonb_build_object('role', p_role_key));
  return v_member;
end;
$$;

-- The password itself is changed by the function in Auth; this sets what the app needs to see:
-- must change it at the next sign-in, and the old PIN is cleared everywhere.
create or replace function public.staff_reset_password_flags(
  p_org_id uuid,
  p_caller_member_id uuid,
  p_member_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.staff_assert_manager(p_org_id, p_caller_member_id);
  update public.members m
  set must_change_password = true, pin_hash = null, updated_at = now()
  where m.id = p_member_id and m.org_id = p_org_id;
  if not found then
    raise exception 'member_not_found' using errcode = 'P0001';
  end if;
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action)
  values (p_org_id, p_caller_member_id, 'members', p_member_id, 'password_reset');
end;
$$;

create or replace function public.staff_set_active(
  p_org_id uuid,
  p_caller_member_id uuid,
  p_member_id uuid,
  p_is_active boolean,
  p_reason text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  perform public.staff_assert_manager(p_org_id, p_caller_member_id);
  if not exists (select 1 from public.members m where m.id = p_member_id and m.org_id = p_org_id) then
    raise exception 'member_not_found' using errcode = 'P0001';
  end if;

  if not p_is_active then
    if v_reason is null then
      raise exception 'reason_required' using errcode = 'P0001';
    end if;
    if public.staff_is_last_owner(p_org_id, p_member_id) then
      raise exception 'last_owner' using errcode = 'P0001';
    end if;
    update public.members set is_active = false, disabled_reason = v_reason, updated_at = now()
    where id = p_member_id and org_id = p_org_id;
    -- A disabled member is signed out of every PC: their open enrolments are closed.
    update public.member_devices set revoked_at = now()
    where member_id = p_member_id and org_id = p_org_id and revoked_at is null;
  else
    update public.members set is_active = true, disabled_reason = null, updated_at = now()
    where id = p_member_id and org_id = p_org_id;
  end if;

  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, reason)
  values (p_org_id, p_caller_member_id, 'members', p_member_id,
          case when p_is_active then 'member_enabled' else 'member_disabled' end, v_reason);
end;
$$;

create or replace function public.staff_set_role(
  p_org_id uuid,
  p_caller_member_id uuid,
  p_member_id uuid,
  p_role_key text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role uuid;
  v_old text;
begin
  perform public.staff_assert_manager(p_org_id, p_caller_member_id);
  select r.id into v_role from public.roles r where r.org_id = p_org_id and r.key = p_role_key;
  if v_role is null then
    raise exception 'role_not_found' using errcode = 'P0001';
  end if;
  select r.key into v_old
  from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
  where m.id = p_member_id and m.org_id = p_org_id;
  if v_old is null then
    raise exception 'member_not_found' using errcode = 'P0001';
  end if;
  if v_old = 'owner' and p_role_key <> 'owner' and public.staff_is_last_owner(p_org_id, p_member_id) then
    raise exception 'last_owner' using errcode = 'P0001';
  end if;

  update public.members set role_id = v_role, updated_at = now()
  where id = p_member_id and org_id = p_org_id;
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
  values (p_org_id, p_caller_member_id, 'members', p_member_id, 'role_changed',
          jsonb_build_object('from', v_old, 'to', p_role_key));
end;
$$;

-- The idle lock time is a clinic setting an Owner changes directly from the app.
create or replace function public.set_idle_lock_minutes(p_org_id uuid, p_minutes int)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_member uuid := public.my_member_id(p_org_id);
  v_old int;
begin
  if v_member is null or not public.has_permission(p_org_id, 'settings.clinic') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_minutes is null or p_minutes < 1 or p_minutes > 30 then
    raise exception 'idle_minutes_range' using errcode = 'P0001';
  end if;
  select (o.settings ->> 'idle_lock_minutes')::int into v_old
  from public.organizations o where o.id = p_org_id;

  update public.organizations
  set settings = jsonb_set(settings, '{idle_lock_minutes}', to_jsonb(p_minutes))
  where id = p_org_id;
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
  values (p_org_id, v_member, 'organizations', p_org_id, 'idle_lock_changed',
          jsonb_build_object('from', v_old, 'to', p_minutes));
end;
$$;

revoke all on function public.staff_assert_manager(uuid, uuid) from public, anon, authenticated;
revoke all on function public.staff_is_last_owner(uuid, uuid) from public, anon, authenticated;
revoke all on function public.staff_create_member(uuid, uuid, uuid, text, text, text) from public, anon, authenticated;
revoke all on function public.staff_reset_password_flags(uuid, uuid, uuid) from public, anon, authenticated;
revoke all on function public.staff_set_active(uuid, uuid, uuid, boolean, text) from public, anon, authenticated;
revoke all on function public.staff_set_role(uuid, uuid, uuid, text) from public, anon, authenticated;
revoke all on function public.set_idle_lock_minutes(uuid, int) from public, anon;
grant execute on function public.staff_assert_manager(uuid, uuid) to service_role;
grant execute on function public.staff_is_last_owner(uuid, uuid) to service_role;
grant execute on function public.staff_create_member(uuid, uuid, uuid, text, text, text) to service_role;
grant execute on function public.staff_reset_password_flags(uuid, uuid, uuid) to service_role;
grant execute on function public.staff_set_active(uuid, uuid, uuid, boolean, text) to service_role;
grant execute on function public.staff_set_role(uuid, uuid, uuid, text) to service_role;
grant execute on function public.set_idle_lock_minutes(uuid, int) to authenticated;
