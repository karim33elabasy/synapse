-- Slice 007 review fixes (roles): a member with staff.manage who is not an owner can no
-- longer raise anyone (or any role) above themselves.
--  * set_member_role: only an owner may give or take away the owner role.
--  * copy_role: only an owner may copy the owner role.
--  * delete_role_reassign: only an owner may move members onto the owner role.
--  * save_role: a non-owner may only add permissions they hold and may not set a limit
--    above their own; the merged limits are validated again.
--  * role_limits_valid also checks max_discount_minor.
-- All refusals use the existing `not_allowed` code, which the app already maps.

create or replace function public._caller_is_owner(p_org uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.members m
    join public.roles r on r.id = m.role_id and r.org_id = m.org_id
    where m.user_id = (select auth.uid()) and m.org_id = p_org and m.is_active and r.key = 'owner')
$$;

-- Refuses permissions the caller lacks and limits above the caller's own (owners are exempt).
create or replace function public._check_no_escalation(p_org uuid, p_added text[], p_limits jsonb)
returns void
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_mine jsonb;
  k text;
begin
  if public._caller_is_owner(p_org) then
    return;
  end if;
  foreach k in array coalesce(p_added, array[]::text[]) loop
    if not public.has_permission(p_org, k) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
  end loop;
  select r.limits into v_mine
  from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
  where m.user_id = (select auth.uid()) and m.org_id = p_org and m.is_active;
  v_mine := coalesce(v_mine, '{}'::jsonb);
  if coalesce((p_limits ->> 'max_discount_pct')::numeric, 0)
       > coalesce((v_mine ->> 'max_discount_pct')::numeric, 0)
     or coalesce((p_limits ->> 'can_approve_up_to_pct')::numeric, 0)
       > coalesce((v_mine ->> 'can_approve_up_to_pct')::numeric, 0)
     or (p_limits ? 'max_discount_minor' and v_mine ? 'max_discount_minor'
         and (p_limits ->> 'max_discount_minor')::numeric > (v_mine ->> 'max_discount_minor')::numeric)
     -- edit_days_back: null means "no limit".
     or (v_mine ->> 'edit_days_back' is not null
         and (p_limits ->> 'edit_days_back' is null and p_limits ? 'edit_days_back'
              or coalesce((p_limits ->> 'edit_days_back')::int, 0) > (v_mine ->> 'edit_days_back')::int))
     or (v_mine -> 'branch_ids' is not null and v_mine -> 'branch_ids' <> '"all"'::jsonb
         and p_limits ? 'branch_ids'
         and case when jsonb_typeof(p_limits -> 'branch_ids') = 'array'
                  then exists (select 1 from jsonb_array_elements_text(p_limits -> 'branch_ids') b(id)
                               where not (v_mine -> 'branch_ids') ? b.id)
                  else true end) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
end;
$$;

revoke all on function public._caller_is_owner(uuid) from public, anon;
revoke all on function public._check_no_escalation(uuid, text[], jsonb) from public, anon;

create or replace function public.role_limits_valid(p jsonb)
returns boolean
language sql immutable set search_path = ''
as $$
  select p is not null and jsonb_typeof(p) = 'object'
    and (not p ? 'max_discount_pct' or (jsonb_typeof(p -> 'max_discount_pct') = 'number'
         and (p ->> 'max_discount_pct') ~ '^[0-9]{1,3}$' and (p ->> 'max_discount_pct')::int <= 100))
    and (not p ? 'max_discount_minor' or jsonb_typeof(p -> 'max_discount_minor') = 'null'
         or (jsonb_typeof(p -> 'max_discount_minor') = 'number'
             and (p ->> 'max_discount_minor') ~ '^[0-9]{1,15}$'))
    and (not p ? 'edit_days_back' or jsonb_typeof(p -> 'edit_days_back') = 'null'
         or (jsonb_typeof(p -> 'edit_days_back') = 'number'
             and (p ->> 'edit_days_back') ~ '^[0-9]{1,3}$' and (p ->> 'edit_days_back')::int <= 365))
    and (not p ? 'branch_ids' or p -> 'branch_ids' = '"all"'::jsonb
         or (jsonb_typeof(p -> 'branch_ids') = 'array' and jsonb_array_length(p -> 'branch_ids') > 0))
    and (not p ? 'can_approve_up_to_pct' or (jsonb_typeof(p -> 'can_approve_up_to_pct') = 'number'
         and (p ->> 'can_approve_up_to_pct') ~ '^[0-9]{1,3}$'
         and (p ->> 'can_approve_up_to_pct')::int <= coalesce((p ->> 'max_discount_pct')::int, 100)))
$$;

create or replace function public.set_member_role(p_member uuid, p_role uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_target public.members;
  v_new public.roles;
  v_old public.roles;
  v_actor uuid;
begin
  select * into v_target from public.members where id = p_member for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_actor := public._roles_caller(v_target.org_id);
  select * into v_new from public.roles where id = p_role and org_id = v_target.org_id and deleted_at is null;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  select * into v_old from public.roles where id = v_target.role_id;
  if (v_new.key = 'owner' or v_old.key = 'owner') and not public._caller_is_owner(v_target.org_id) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_old.key = 'owner' and v_new.key is distinct from 'owner' and not exists (
       select 1 from public.members m join public.roles r on r.id = m.role_id
       where m.org_id = v_target.org_id and m.is_active and r.key = 'owner' and m.id <> p_member) then
    raise exception 'last_owner' using errcode = 'P0001';
  end if;
  update public.members set role_id = p_role where id = p_member;
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
  values (v_target.org_id, v_actor, 'members', p_member, 'member_role_reassigned',
          jsonb_build_object('from', v_target.role_id, 'to', p_role));
  return jsonb_build_object('member', p_member, 'role', p_role);
end;
$$;

create or replace function public.copy_role(p_source uuid, p_new_id uuid, p_name text)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_src public.roles;
  v_member uuid;
begin
  select * into v_src from public.roles where id = p_source and deleted_at is null;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public._roles_caller(v_src.org_id);
  if v_src.key = 'owner' and not public._caller_is_owner(v_src.org_id) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  perform public._check_role_input(v_src.org_id, p_name,
    (select coalesce(array_agg(k), array[]::text[]) from jsonb_each_text(v_src.permissions) e(k, v) where v = 'true'),
    v_src.limits - 'max_discount_minor', null);
  insert into public.roles (id, org_id, key, name, is_system, permissions, limits, copied_from, updated_by)
  values (p_new_id, v_src.org_id, null, btrim(p_name), false, v_src.permissions,
          case when v_src.key = 'owner'
               then jsonb_build_object('max_discount_pct', 100, 'edit_days_back', 365, 'branch_ids', 'all',
                                       'can_approve_up_to_pct', 100)
               else v_src.limits end,
          p_source, v_member);
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
  values (v_src.org_id, v_member, 'roles', p_new_id, 'role_copied',
          jsonb_build_object('copied_from', p_source, 'name', btrim(p_name)));
  return jsonb_build_object('id', p_new_id);
end;
$$;

create or replace function public.delete_role_reassign(p_role uuid, p_replacement uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_role public.roles;
  v_rep public.roles;
  v_member uuid;
  v_count int;
begin
  select * into v_role from public.roles where id = p_role and deleted_at is null for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public._roles_caller(v_role.org_id);
  if v_role.key = 'owner' then
    raise exception 'owner_role_locked' using errcode = 'P0001';
  end if;
  select count(*) into v_count from public.members where role_id = p_role and is_active;
  if v_count > 0 then
    select * into v_rep from public.roles
    where id = p_replacement and org_id = v_role.org_id and deleted_at is null and id <> p_role;
    if not found then
      raise exception 'role_in_use' using errcode = 'P0001';
    end if;
    if v_rep.key = 'owner' and not public._caller_is_owner(v_role.org_id) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    update public.members set role_id = p_replacement where role_id = p_role;
  end if;
  update public.roles set deleted_at = now(), updated_by = v_member where id = p_role;
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
  values (v_role.org_id, v_member, 'roles', p_role, 'role_deleted',
          jsonb_build_object('name', v_role.name, 'members_moved', v_count, 'replacement', p_replacement));
  return jsonb_build_object('moved', v_count);
end;
$$;

create or replace function public.save_role(p_id uuid, p_name text, p_permissions text[], p_limits jsonb)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_org uuid;
  v_member uuid;
  v_old public.roles;
  v_perms jsonb;
  v_old_keys text[] := array[]::text[];
  v_pol jsonb;
  v_limits jsonb;
begin
  select * into v_old from public.roles where id = p_id and deleted_at is null for update;
  if found then
    v_org := v_old.org_id;
  else
    select m.org_id into v_org from public.members m
    where m.user_id = (select auth.uid()) and m.is_active order by m.created_at limit 1;
    if v_org is null then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
  end if;
  v_member := public._roles_caller(v_org);
  if v_old.id is not null and v_old.key = 'owner' then
    raise exception 'owner_role_locked' using errcode = 'P0001';
  end if;
  p_permissions := (select coalesce(array_agg(distinct k), array[]::text[]) from unnest(p_permissions) k);
  perform public._check_role_input(v_org, p_name, p_permissions, p_limits, p_id);
  select coalesce(jsonb_object_agg(k, true), '{}'::jsonb) into v_perms from unnest(p_permissions) k;
  if v_old.id is not null then
    select coalesce(array_agg(k), array[]::text[]) into v_old_keys
    from jsonb_each_text(v_old.permissions) e(k, v) where v = 'true';
    v_limits := v_old.limits || p_limits;
  else
    v_pol := public.approval_policy(v_org);
    v_limits := coalesce(v_pol -> 'new_role_defaults', '{}'::jsonb) || p_limits;
  end if;
  if not public.role_limits_valid(v_limits) then
    raise exception 'limits_invalid' using errcode = 'P0001';
  end if;
  perform public._check_no_escalation(v_org,
    (select coalesce(array_agg(k), array[]::text[]) from unnest(p_permissions) k where k <> all (v_old_keys)),
    p_limits);

  if v_old.id is null then
    insert into public.roles (id, org_id, key, name, is_system, permissions, limits, updated_by)
    values (p_id, v_org, null, btrim(p_name), false, v_perms, v_limits, v_member);
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
    values (v_org, v_member, 'roles', p_id, 'role_created',
            jsonb_build_object('name', btrim(p_name), 'permissions', to_jsonb(p_permissions), 'limits', p_limits));
  else
    update public.roles
       set name = case when v_old.is_system then v_old.name else btrim(p_name) end,
           permissions = v_perms, limits = v_limits, updated_by = v_member
     where id = p_id;
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
    values (v_org, v_member, 'roles', p_id, 'role_saved',
            jsonb_build_object(
              'added', (select coalesce(to_jsonb(array_agg(k)), '[]'::jsonb) from unnest(p_permissions) k
                        where k <> all (v_old_keys)),
              'removed', (select coalesce(to_jsonb(array_agg(k)), '[]'::jsonb) from unnest(v_old_keys) k
                          where k <> all (p_permissions)),
              'limits_before', v_old.limits, 'limits_after', v_limits));
  end if;
  return jsonb_build_object('id', p_id);
end;
$$;
