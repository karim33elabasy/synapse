-- Rebrand: the hidden platform team member and its role are named "BondX team" (was "Synapse team").
-- The role key 'synapse_team' and the '@synapse_team' marker are internal identifiers and stay.

create or replace function public.platform_team_member(p_org uuid, p_user uuid, p_sign_in_name text, p_display_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role uuid;
  v_member uuid;
begin
  if not exists (select 1 from public.organizations where id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  select id into v_role from public.roles where org_id = p_org and key = 'synapse_team';
  if v_role is null then
    insert into public.roles (org_id, key, name, is_system, permissions)
    values (p_org, 'synapse_team', 'BondX team', true,
            (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c))
    returning id into v_role;
  else
    update public.roles set permissions = (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c)
     where id = v_role;
  end if;
  select id into v_member from public.members where org_id = p_org and user_id = p_user;
  if v_member is null then
    insert into public.members (org_id, user_id, role_id, display_name, sign_in_name, is_active, is_system)
    values (p_org, p_user, v_role, left(coalesce(nullif(btrim(p_display_name), ''), 'BondX team'), 60), p_sign_in_name, true, true)
    returning id into v_member;
  else
    update public.members set is_active = true, disabled_reason = null, role_id = v_role, is_system = true
     where id = v_member;
  end if;
  return v_member;
end;
$$;

update public.roles set name = 'BondX team' where key = 'synapse_team' and name = 'Synapse team';
update public.members set display_name = 'BondX team' where is_system and display_name = 'Synapse team';
