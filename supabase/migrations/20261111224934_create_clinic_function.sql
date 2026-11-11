-- create_clinic: one transaction creates the organization, its branches, the two roles and
-- the first Owner. Callable by a platform admin or by the service role (the Edge Function).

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

  insert into public.roles (org_id, key, name, is_system, permissions)
  select v_org, t.key, t.name, t.is_system, t.permissions from public.role_templates() t;

  select r.id into v_owner_role from public.roles r where r.org_id = v_org and r.key = 'owner';

  insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
  values (v_org, p_owner_user_id, v_owner_role, p_owner_display_name, p_owner_sign_in_name);

  return v_org;
end;
$$;

revoke all on function public.create_clinic(text, jsonb, uuid, text, text) from public, anon, authenticated;
grant execute on function public.create_clinic(text, jsonb, uuid, text, text) to authenticated, service_role;
