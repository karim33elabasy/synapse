-- specs/031 owner decision A: the owner opens or closes things for a ROLE and also for a SPECIFIC PERSON.
--
-- members.permission_overrides  {key: "allow" | "deny"}; a key not in it follows the role ("inherit").
-- members.effective_permissions {key: true} = role permissions + allows - denies (deny wins), worked out by
--   public.effective_permissions() in a trigger whenever the member or their role changes. It is the ONE place
--   that combines role and person: has_permission(), every SQL function that read r.permissions for a member,
--   and the PowerSync streams (which cannot call functions) all read this column.
-- Rules: the owner role (and the Synapse team) ignore overrides; a key whose requirement is denied goes too;
--   moving a member to another role starts them clean on that role (overrides cleared);
--   limits (discount cap, edit days, branches, payout caps) stay per role.
-- Writing: set_member_permissions() only (roles.edit; never your own; never the owner; a key that would newly be
--   granted must be held by the caller; audited as role_changed on members).
-- Also fixes: authenticated could not read members.assists_doctor_id (column grant missing since 20270560040000),
--   so the password sign-in, which selects it, failed with "permission denied for column".

alter table public.members add column if not exists permission_overrides jsonb not null default '{}'::jsonb;
alter table public.members add column if not exists effective_permissions jsonb not null default '{}'::jsonb;

do $$
begin
  if not exists (select 1 from pg_constraint where conrelid = 'public.members'::regclass
                 and conname = 'members_permission_overrides_shape') then
    alter table public.members add constraint members_permission_overrides_shape
      check (jsonb_typeof(permission_overrides) = 'object');
  end if;
end $$;

grant select (assists_doctor_id, permission_overrides, effective_permissions) on public.members to authenticated;

-- The single rule. Mirrored by lib/core/auth/domain/entities/effective_permissions.dart (same tests).
create or replace function public.effective_permissions(p_role_perms jsonb, p_role_key text, p_overrides jsonb)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  v jsonb;
  v_drop text[];
begin
  select coalesce(jsonb_object_agg(e.k, true), '{}'::jsonb) into v
    from jsonb_each_text(coalesce(p_role_perms, '{}'::jsonb)) e(k, val) where e.val = 'true';
  if p_role_key in ('owner', 'synapse_team') or p_overrides is null or jsonb_typeof(p_overrides) <> 'object'
     or p_overrides = '{}'::jsonb then
    return v;
  end if;
  v := v || coalesce((select jsonb_object_agg(e.k, true) from jsonb_each_text(p_overrides) e(k, val)
                       where e.val = 'allow' and e.k <> 'reports.money_ads'
                         and e.k in (select c.key from public.permission_catalogue() c)), '{}'::jsonb);
  v := v - coalesce((select array_agg(e.k) from jsonb_each_text(p_overrides) e(k, val) where e.val = 'deny'),
                    array[]::text[]);
  -- A key whose requirement is no longer held goes too (deny patients.view and patients.edit goes with it).
  loop
    select array_agg(c.key) into v_drop from public.permission_catalogue() c
     where v ? c.key and exists (select 1 from unnest(c.requires) r(k) where not v ? r.k);
    exit when v_drop is null;
    v := v - v_drop;
  end loop;
  return v;
end;
$$;

create or replace function public._members_effective()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_perms jsonb;
  v_key text;
begin
  if tg_op = 'UPDATE' and new.role_id is distinct from old.role_id
     and new.permission_overrides is not distinct from old.permission_overrides then
    new.permission_overrides := '{}'::jsonb;
  end if;
  select r.permissions, r.key into v_perms, v_key from public.roles r
   where r.id = new.role_id and r.org_id = new.org_id;
  new.effective_permissions := public.effective_permissions(v_perms, v_key, new.permission_overrides);
  return new;
end;
$$;
revoke all on function public._members_effective() from public, anon, authenticated;

drop trigger if exists members_effective on public.members;
create trigger members_effective before insert or update on public.members
  for each row execute function public._members_effective();

create or replace function public._roles_effective()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.permissions is distinct from old.permissions or new.key is distinct from old.key then
    update public.members m set effective_permissions = m.effective_permissions
     where m.role_id = new.id and m.org_id = new.org_id;
  end if;
  return null;
end;
$$;
revoke all on function public._roles_effective() from public, anon, authenticated;

drop trigger if exists roles_effective on public.roles;
create trigger roles_effective after update on public.roles
  for each row execute function public._roles_effective();

-- Backfill.
update public.members m set effective_permissions = m.effective_permissions;

-- has_permission reads the effective set.
create or replace function public.has_permission(p_org_id uuid, p_key text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select m.effective_permissions ->> p_key = 'true'
     from public.members m
     where m.user_id = (select auth.uid())
       and m.org_id = p_org_id
       and m.is_active and (select public._session_ok())),
    false)
$$;

-- Every other function that read the role's permissions FOR A MEMBER (members m join roles r ... r.permissions)
-- now reads m.effective_permissions. Functions that read a ROLE's own permissions (save_role, copy_role,
-- set_role_money, set_clinic_rules, create_clinic, role_templates) are role-level and stay as they are.
-- pgTAP 031_member_overrides fails if a new function reads r.permissions next to members again.
do $mig$
declare
  f text;
  v_def text;
  v_new text;
begin
  foreach f in array array[
    'public._money_hold()',
    'public._money_hold_check(text,jsonb,jsonb,uuid,uuid)',
    'public.approver_ok(uuid,uuid,uuid,uuid,numeric,text)',
    'public.doctor_owed_lines(uuid,uuid)',
    'public.member_has(uuid,text)',
    'public.my_orgs_with_any(text[])',
    'public.record_doctor_money(jsonb)',
    'public.record_expense(jsonb)',
    'public.record_money(text,jsonb)',
    'public.record_vendor_bill(jsonb)',
    'public.save_payment_schedule(jsonb)',
    'public.staff_assert_manager(uuid,uuid)'] loop
    if to_regprocedure(f) is null then
      continue;
    end if;
    v_def := pg_get_functiondef(to_regprocedure(f));
    if v_def !~ '\mr\.permissions\M' then
      continue;
    end if;
    if v_def !~ 'public\.members m\M' then
      raise exception '% reads r.permissions without members m', f;
    end if;
    v_new := regexp_replace(v_def, '\mr\.permissions\M', 'm.effective_permissions', 'g');
    execute v_new;
  end loop;
end
$mig$;

-- Settings > Team > member > "Own permissions". p_overrides replaces the member's whole map.
create or replace function public.set_member_permissions(p_member uuid, p_overrides jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_target public.members;
  v_role public.roles;
  v_actor uuid;
  v_clean jsonb := '{}'::jsonb;
  v_new_eff jsonb;
  v_reason text;
  v_k text;
  v_v text;
begin
  select * into v_target from public.members where id = p_member for update;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_actor := public.my_member_id(v_target.org_id);
  if v_actor is null or not public.has_permission(v_target.org_id, 'roles.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_actor = p_member then
    raise exception 'own_permissions' using errcode = 'P0001';
  end if;
  perform public._licence_assert_write(v_target.org_id, now());
  select * into v_role from public.roles where id = v_target.role_id and org_id = v_target.org_id;
  if v_role.key in ('owner', 'synapse_team') or v_target.is_system then
    raise exception 'owner_protected' using errcode = 'P0001';
  end if;
  if p_overrides is null or jsonb_typeof(p_overrides) <> 'object' then
    raise exception 'overrides_invalid' using errcode = 'P0001';
  end if;
  for v_k, v_v in select e.k, e.val from jsonb_each_text(p_overrides) e(k, val) loop
    if v_k not in (select c.key from public.permission_catalogue() c) then
      raise exception 'unknown_permission' using errcode = 'P0001';
    end if;
    if v_v not in ('allow', 'deny', 'inherit') then
      raise exception 'overrides_invalid' using errcode = 'P0001';
    end if;
    if v_v = 'allow' and v_k = 'reports.money_ads' then
      raise exception 'owner_only_permission' using errcode = 'P0001';
    end if;
    -- Only what differs from the role is kept (allow of a role key / deny of a missing key say nothing).
    if (v_v = 'allow' and coalesce(v_role.permissions ->> v_k, '') <> 'true')
       or (v_v = 'deny' and coalesce(v_role.permissions ->> v_k, '') = 'true') then
      v_clean := v_clean || jsonb_build_object(v_k, v_v);
    end if;
  end loop;
  v_new_eff := public.effective_permissions(v_role.permissions, v_role.key, v_clean);
  -- Nobody grants what they do not hold: every key the member newly gets must be the caller's.
  for v_k in select e.k from jsonb_object_keys(v_new_eff) e(k)
              where not v_target.effective_permissions ? e.k loop
    if not public.has_permission(v_target.org_id, v_k) then
      raise exception 'not_allowed_escalation' using errcode = 'P0001';
    end if;
  end loop;
  -- An allow must bring what it needs (the editor ticks the requirement with it, like the role editor).
  if exists (select 1 from jsonb_each_text(v_clean) e(k, val) where e.val = 'allow' and not v_new_eff ? e.k) then
    raise exception 'missing_dependency' using errcode = 'P0001';
  end if;
  v_reason := public.role_permissions_valid(array(select jsonb_object_keys(v_new_eff)));
  if v_reason = 'missing_dependency' then
    raise exception 'missing_dependency' using errcode = 'P0001';
  end if;
  if v_clean is distinct from v_target.permission_overrides then
    update public.members set permission_overrides = v_clean where id = p_member;
    perform public._audit_safe(v_target.org_id, v_actor, 'members', p_member, 'role_changed',
      jsonb_build_object('kind', 'permission_overrides', 'before', v_target.permission_overrides,
                         'after', v_clean));
  end if;
  return jsonb_build_object('member', p_member, 'overrides', v_clean, 'effective', v_new_eff);
end;
$$;
revoke all on function public.set_member_permissions(uuid, jsonb) from public, anon;
grant execute on function public.set_member_permissions(uuid, jsonb) to authenticated;
