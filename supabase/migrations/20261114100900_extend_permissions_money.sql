-- Money permissions (specs/005 research R15, clarification 4). Owner: all five. Receptionist: record
-- visits, collect, and void unpaid invoices; refunds are the owner's until granted. The receptionist's
-- starting discount limit is 10% (roles.limits.max_discount_pct); the Owner has none.

create or replace function public.role_templates()
returns table (key text, name text, is_system boolean, permissions jsonb)
language sql
immutable
set search_path = ''
as $$
  select 'owner', 'owner', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "devices.register": true, "staff.manage": true, "settings.clinic": true,
           "sync.discard": true, "catalog.manage": true, "doctors.manage": true,
           "appointments.manage": true, "queue.manage": true,
           "visits.record": true, "billing.collect": true, "billing.void": true,
           "billing.refund": true, "billing.review": true}'::jsonb
  union all
  select 'receptionist', 'receptionist', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "appointments.manage": true, "queue.manage": true,
           "visits.record": true, "billing.collect": true, "billing.void": true}'::jsonb
$$;

revoke all on function public.role_templates() from public, anon, authenticated;

update public.roles
set permissions = permissions || '{"visits.record": true, "billing.collect": true, "billing.void": true,
                                   "billing.refund": true, "billing.review": true}'::jsonb
where key = 'owner';

update public.roles
set permissions = permissions || '{"visits.record": true, "billing.collect": true, "billing.void": true}'::jsonb,
    limits = case when limits ? 'max_discount_pct' then limits
                  else limits || '{"max_discount_pct": 10}'::jsonb end
where key = 'receptionist';

-- New clinics: the receptionist starts with the 10% limit.
create or replace function public.create_clinic(
  p_name text,
  p_branches jsonb,
  p_owner_user_id uuid,
  p_owner_display_name text,
  p_owner_sign_in_name text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid := gen_random_uuid();
  v_owner_role uuid;
  v_branch jsonb;
  v_claims_role text := coalesce(
    nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
begin
  if not (public.is_platform_admin() or v_claims_role = 'service_role') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  if jsonb_typeof(p_branches) is distinct from 'array' or jsonb_array_length(p_branches) < 1 then
    raise exception 'branches_required' using errcode = 'P0001';
  end if;

  insert into public.organizations (id, name) values (v_org, p_name);

  for v_branch in select * from jsonb_array_elements(p_branches) loop
    insert into public.branches (org_id, name, code)
    values (v_org, v_branch ->> 'name', upper(v_branch ->> 'code'));
  end loop;

  insert into public.roles (org_id, key, name, is_system, permissions, limits)
  select v_org, t.key, t.name, t.is_system, t.permissions,
         case when t.key = 'receptionist' then '{"max_discount_pct": 10}'::jsonb else '{}'::jsonb end
  from public.role_templates() t;

  select r.id into v_owner_role from public.roles r where r.org_id = v_org and r.key = 'owner';

  insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
  values (v_org, p_owner_user_id, v_owner_role, p_owner_display_name, p_owner_sign_in_name);

  perform public.seed_payment_methods(v_org);

  return v_org;
end;
$$;

revoke all on function public.create_clinic(text, jsonb, uuid, text, text) from public, anon, authenticated;
grant execute on function public.create_clinic(text, jsonb, uuid, text, text) to authenticated, service_role;
