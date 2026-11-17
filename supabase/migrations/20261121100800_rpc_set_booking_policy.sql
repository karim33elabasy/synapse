-- Slice 010 / T025: set_booking_policy RPC (server-contract: set_booking_policy).
-- Extends the audit_log entity/action lists (supersets of 20261120100700).
alter table public.audit_log drop constraint audit_log_entity_check;
alter table public.audit_log add constraint audit_log_entity_check check (entity in (
  'members', 'devices', 'organizations', 'sync_issues',
  'departments', 'catalog_items', 'doctors', 'doctor_periods', 'doctor_schedules',
  'doctor_booking_settings', 'appointments', 'queue_tickets',
  'visits', 'invoices', 'invoice_voids', 'payments', 'payment_methods', 'review_flags', 'roles',
  'cash_days', 'cash_day_closings', 'cash_transfers', 'cash_accounts', 'approvals',
  'contacts', 'contact_alerts', 'payers', 'patient_flags', 'channel_consents', 'contact_merges',
  'booking_policy_settings'));

alter table public.audit_log drop constraint audit_log_action_check;
alter table public.audit_log add constraint audit_log_action_check check (action in (
  'member_created', 'password_reset', 'member_disabled', 'member_enabled', 'role_changed',
  'device_registered', 'idle_lock_changed', 'sync_change_discarded',
  'department_changed', 'item_changed', 'doctor_changed', 'period_changed', 'period_ended',
  'schedule_changed',
  'queue_moved', 'queue_urgent', 'queue_arrival_undone', 'appointment_cancelled',
  'appointment_rescheduled', 'appointment_no_show', 'booking_settings_changed',
  'clinic_rules_changed',
  'visit_changed', 'price_typed', 'price_edited', 'discount_given', 'invoice_voided',
  'payment_refunded', 'payment_method_changed', 'money_settings_changed', 'role_money_changed',
  'review_accepted', 'review_reversed', 'void_duplicate',
  'cash_day_opened', 'cash_day_closed', 'cash_transfer_made', 'cash_transfer_reversed',
  'cash_settings_changed', 'diagnosis_changed', 'visit_kind_overridden',
  'role_created', 'role_saved', 'role_copied', 'role_deleted', 'member_role_reassigned',
  'approval_requested', 'approval_decided', 'approval_expired', 'approval_pin_locked',
  'approval_policy_changed',
  'patient_family_changed', 'patient_guardian_changed', 'alert_added', 'alert_changed',
  'alert_removed', 'payer_changed', 'payer_catalogue_changed', 'flag_changed',
  'flag_catalogue_changed', 'consent_changed', 'patient_merged', 'patient_rules_changed',
  'booking_policy.set', 'booking_policy.follow'));

create or replace function public.set_booking_policy(
  p_org uuid, p_level text, p_branch uuid, p_department uuid, p_doctor uuid,
  p_key text, p_value jsonb, p_apply_down text default 'none', p_apply_ids uuid[] default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_member uuid;
  v_scope uuid;
  v_id uuid;
  v_old jsonb;
  v_live boolean;
  v_ids uuid[] := '{}';
  r record;
begin
  v_member := public.my_member_id(p_org);
  if v_member is null or not public.has_permission(p_org, 'booking.settings') then
    raise exception using errcode = 'P0001', message = 'forbidden';
  end if;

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

  if p_value is not null and jsonb_typeof(p_value) <> 'null'
     and not public._booking_policy_value_ok(p_key, p_value) then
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

  -- Apply down: lower levels in scope go back to following.
  if p_apply_down <> 'none' and p_level <> 'doctor' then
    for r in
      select s.id, s.level, s.value
        from public.booking_policy_settings s
       where s.org_id = p_org and s.key = p_key and s.deleted_at is null
         and case p_level
               when 'institution' then s.level in ('branch', 'department', 'doctor')
               when 'branch' then s.level in ('department', 'doctor')
                 and (s.department_id is not null or s.doctor_id is not null)
               else s.level = 'doctor'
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
$$;

revoke all on function public.set_booking_policy(uuid, text, uuid, uuid, uuid, text, jsonb, text, uuid[]) from public, anon;
grant execute on function public.set_booking_policy(uuid, text, uuid, uuid, uuid, text, jsonb, text, uuid[]) to authenticated;
