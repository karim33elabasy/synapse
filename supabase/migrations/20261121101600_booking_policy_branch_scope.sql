-- Slice 010 T025: a member whose role is limited to some branches (roles.limits.branch_ids) may only set booking
-- policies inside those branches: their own branch nodes and doctors who work only in them. The institution and
-- department levels apply in every branch, so they stay with members who cover all branches.
-- Apply-down now clears only rows under the node that was set (doctors of that branch or department), not every
-- lower row of the clinic. set_booking_policy_branches sets one key on several branches in one transaction.
create or replace function public.set_booking_policy(
  p_org uuid, p_level text, p_branch uuid, p_department uuid, p_doctor uuid, p_key text, p_value jsonb,
  p_apply_down text default 'none', p_apply_ids uuid[] default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_member uuid;
  v_scope uuid;
  v_id uuid;
  v_old jsonb;
  v_live boolean;
  v_ids uuid[] := '{}';
  v_branches jsonb;
  v_scoped boolean;
  r record;
begin
  v_member := public.my_member_id(p_org);
  if v_member is null or not public.has_permission(p_org, 'booking.settings') then
    raise exception using errcode = 'P0001', message = 'forbidden';
  end if;
  v_branches := public.my_role_limits(p_org) -> 'branch_ids';
  v_scoped := jsonb_typeof(v_branches) = 'array';

  if p_key not in ('policy', 'slot_minutes', 'period_max', 'allow_over', 'over_max', 'late_after_min',
                   'follow_up_days', 'queue_rule', 'walk_ins_between', 'work_mode', 'wait_limit_min')
     or (p_key = 'work_mode' and p_level = 'department')
     or (p_key = 'wait_limit_min' and p_level not in ('institution', 'branch')) then
    raise exception using errcode = 'P0001', message = 'bad_key';
  end if;

  if p_level = 'institution' and (p_branch is not null or p_department is not null or p_doctor is not null) then
    raise exception using errcode = 'P0001', message = 'bad_scope';
  elsif p_level = 'branch' and (p_branch is null or p_department is not null or p_doctor is not null
        or not exists (select 1 from public.branches b where b.id = p_branch and b.org_id = p_org)) then
    raise exception using errcode = 'P0001', message = 'bad_scope';
  elsif p_level = 'department' and (p_department is null or p_branch is not null or p_doctor is not null
        or not exists (select 1 from public.departments d where d.id = p_department and d.org_id = p_org)) then
    raise exception using errcode = 'P0001', message = 'bad_scope';
  elsif p_level = 'doctor' and (p_doctor is null or p_branch is not null or p_department is not null
        or not exists (select 1 from public.doctors d where d.id = p_doctor and d.org_id = p_org)) then
    raise exception using errcode = 'P0001', message = 'bad_scope';
  elsif p_level not in ('institution', 'branch', 'department', 'doctor') then
    raise exception using errcode = 'P0001', message = 'bad_scope';
  end if;

  -- Branch scope of the member's role.
  if v_scoped then
    if p_level in ('institution', 'department')
       or (p_level = 'branch' and not (v_branches ? p_branch::text))
       or (p_level = 'doctor' and not exists (
             select 1 from public.doctors d
              where d.id = p_doctor and jsonb_typeof(d.branch_ids) = 'array'
                and jsonb_array_length(d.branch_ids) > 0 and d.branch_ids <@ v_branches)) then
      raise exception using errcode = 'P0001', message = 'out_of_scope';
    end if;
  end if;

  if p_value is not null
     and not public._booking_policy_value_ok(p_key, jsonb_build_object('v', p_value)) then
    raise exception using errcode = 'P0001', message = 'bad_value';
  end if;
  if p_apply_down not in ('none', 'all', 'choose') then
    raise exception using errcode = 'P0001', message = 'bad_value';
  end if;

  v_scope := coalesce(p_branch, p_department, p_doctor);
  v_id := public._uuid_v5(p_org::text || ':' || p_level || ':' || coalesce(v_scope::text, '') || ':' || p_key);

  select s.value, (s.deleted_at is null) into v_old, v_live
    from public.booking_policy_settings s where s.id = v_id;

  if p_value is null then
    if v_live then
      update public.booking_policy_settings
         set deleted_at = now(), updated_at = now(), updated_by = v_member
       where id = v_id;
      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
      values (p_org, v_member, 'booking_policy_settings', v_id, 'booking_policy.follow',
              jsonb_build_object('key', p_key, 'level', p_level, 'before', v_old -> 'v', 'after', null),
              v_member, v_member);
      v_ids := array_append(v_ids, v_id);
    end if;
  elsif v_live is null then
    insert into public.booking_policy_settings
      (id, org_id, level, branch_id, department_id, doctor_id, key, value, created_by, updated_by)
    values (v_id, p_org, p_level, p_branch, p_department, p_doctor, p_key,
            jsonb_build_object('v', p_value), v_member, v_member);
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (p_org, v_member, 'booking_policy_settings', v_id, 'booking_policy.set',
            jsonb_build_object('key', p_key, 'level', p_level, 'before', null, 'after', p_value),
            v_member, v_member);
    v_ids := array_append(v_ids, v_id);
  elsif not v_live or (v_old -> 'v') is distinct from p_value then
    update public.booking_policy_settings
       set value = jsonb_build_object('v', p_value), deleted_at = null,
           updated_at = now(), updated_by = v_member
     where id = v_id;
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (p_org, v_member, 'booking_policy_settings', v_id, 'booking_policy.set',
            jsonb_build_object('key', p_key, 'level', p_level,
                               'before', case when v_live then v_old -> 'v' end, 'after', p_value),
            v_member, v_member);
    v_ids := array_append(v_ids, v_id);
  end if;

  -- Apply down: rows under the node just set go back to following.
  --   institution: every lower row (only members who cover all branches get here);
  --   branch: doctors who work in that branch (null/empty branch_ids = every branch), and for a scoped member
  --           only doctors wholly inside their branches; department rows only for unscoped members, because a
  --           department applies in every branch;
  --   department: doctors of that department.
  if p_apply_down <> 'none' and p_level <> 'doctor' then
    for r in
      select s.id, s.level, s.value
        from public.booking_policy_settings s
        left join public.doctors d on d.id = s.doctor_id
       where s.org_id = p_org and s.key = p_key and s.deleted_at is null
         and case p_level
               when 'institution' then s.level in ('branch', 'department', 'doctor')
               when 'branch' then
                 (s.level = 'department' and not v_scoped)
                 or (s.level = 'doctor' and d.id is not null
                     and (jsonb_typeof(d.branch_ids) is distinct from 'array'
                          or jsonb_array_length(d.branch_ids) = 0
                          or d.branch_ids ? p_branch::text)
                     and (not v_scoped
                          or (jsonb_typeof(d.branch_ids) = 'array' and jsonb_array_length(d.branch_ids) > 0
                              and d.branch_ids <@ v_branches)))
               else s.level = 'doctor' and d.department_id = p_department
             end
         and (p_apply_down = 'all' or s.id = any (coalesce(p_apply_ids, '{}')))
    loop
      update public.booking_policy_settings
         set deleted_at = now(), updated_at = now(), updated_by = v_member
       where id = r.id;
      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
      values (p_org, v_member, 'booking_policy_settings', r.id, 'booking_policy.follow',
              jsonb_build_object('key', p_key, 'level', r.level, 'before', r.value -> 'v', 'after', null),
              v_member, v_member);
      v_ids := array_append(v_ids, r.id);
    end loop;
  end if;

  return jsonb_build_object('changed', coalesce(array_length(v_ids, 1), 0), 'ids', to_jsonb(v_ids));
end;
$function$;

revoke all on function public.set_booking_policy(uuid, text, uuid, uuid, uuid, text, jsonb, text, uuid[])
  from public, anon;
grant execute on function public.set_booking_policy(uuid, text, uuid, uuid, uuid, text, jsonb, text, uuid[])
  to authenticated;

-- One key on several branches at once (all or nothing). Each branch goes through set_booking_policy, so the
-- permission, value and branch-scope checks are the same.
create or replace function public.set_booking_policy_branches(
  p_org uuid, p_branches uuid[], p_key text, p_value jsonb, p_apply_down text default 'none')
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_b uuid;
  v_res jsonb;
  v_changed int := 0;
  v_ids jsonb := '[]'::jsonb;
begin
  if p_branches is null or cardinality(p_branches) = 0 then
    raise exception using errcode = 'P0001', message = 'bad_scope';
  end if;
  if p_apply_down not in ('none', 'all') then
    raise exception using errcode = 'P0001', message = 'bad_value';
  end if;
  for v_b in select distinct b from unnest(p_branches) b where b is not null order by 1 loop
    v_res := public.set_booking_policy(p_org, 'branch', v_b, null, null, p_key, p_value, p_apply_down, null);
    v_changed := v_changed + (v_res ->> 'changed')::int;
    v_ids := v_ids || (v_res -> 'ids');
  end loop;
  return jsonb_build_object('changed', v_changed, 'ids', v_ids);
end;
$function$;

revoke all on function public.set_booking_policy_branches(uuid, uuid[], text, jsonb, text) from public, anon;
grant execute on function public.set_booking_policy_branches(uuid, uuid[], text, jsonb, text) to authenticated;
