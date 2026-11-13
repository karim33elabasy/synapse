-- set_role_money: the owner changes a role's money permissions and discount limit from Settings
-- (specs/005 research R15). The full role editor is slice 007.

create or replace function public.set_role_money(p_role uuid, p_patch jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_key text;
  v_member uuid;
  v_role_key text;
  v_perms jsonb;
  v_limits jsonb;
  v_old jsonb;
begin
  select r.org_id, r.key, r.permissions, r.limits into v_org, v_role_key, v_perms, v_limits
  from public.roles r where r.id = p_role for update;
  if v_org is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(v_org);
  if v_member is null or not public.has_permission(v_org, 'settings.clinic') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  v_old := jsonb_build_object('permissions', v_perms, 'limits', v_limits);

  for v_key in select jsonb_object_keys(p_patch) loop
    if v_key in ('visits.record', 'billing.collect', 'billing.void', 'billing.refund', 'billing.review') then
      if jsonb_typeof(p_patch -> v_key) <> 'boolean' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      if v_key = 'billing.review' and v_role_key = 'owner' and (p_patch ->> v_key) <> 'true' then
        raise exception 'owner_keeps_review' using errcode = 'P0001';
      end if;
      v_perms := v_perms || jsonb_build_object(v_key, (p_patch ->> v_key)::boolean);
    elsif v_key = 'max_discount_pct' then
      if jsonb_typeof(p_patch -> v_key) = 'null' then
        v_limits := v_limits - 'max_discount_pct';
      elsif jsonb_typeof(p_patch -> v_key) = 'number'
            and (p_patch ->> v_key) ~ '^[0-9]{1,3}$' and (p_patch ->> v_key)::int <= 100 then
        v_limits := v_limits || jsonb_build_object('max_discount_pct', (p_patch ->> v_key)::int);
      else
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    else
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end loop;

  update public.roles set permissions = v_perms, limits = v_limits where id = p_role;

  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
  values (v_org, v_member, 'roles', p_role, 'role_money_changed',
          jsonb_build_object('patch', p_patch, 'from', v_old));

  return jsonb_build_object('permissions', v_perms, 'limits', v_limits);
end;
$$;

revoke all on function public.set_role_money(uuid, jsonb) from public, anon;
grant execute on function public.set_role_money(uuid, jsonb) to authenticated;
