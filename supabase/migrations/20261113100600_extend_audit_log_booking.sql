-- audit_log learns the booking and queue entities and actions (specs/004 data-model §7). It also
-- adds 'doctor_schedules' and 'schedule_changed', which the slice 003 dated-schedule save already
-- writes but the check did not allow. The insert policy gains the permission each new entity needs.

alter table public.audit_log drop constraint audit_log_entity_check;
alter table public.audit_log add constraint audit_log_entity_check check (entity in (
  'members', 'devices', 'organizations', 'sync_issues',
  'departments', 'catalog_items', 'doctors', 'doctor_periods', 'doctor_schedules',
  'doctor_booking_settings', 'appointments', 'queue_tickets'));

alter table public.audit_log drop constraint audit_log_action_check;
alter table public.audit_log add constraint audit_log_action_check check (action in (
  'member_created', 'password_reset', 'member_disabled', 'member_enabled', 'role_changed',
  'device_registered', 'idle_lock_changed', 'sync_change_discarded',
  'department_changed', 'item_changed', 'doctor_changed', 'period_changed', 'period_ended',
  'schedule_changed',
  'queue_moved', 'queue_urgent', 'queue_arrival_undone', 'appointment_cancelled',
  'appointment_rescheduled', 'appointment_no_show', 'booking_settings_changed',
  'clinic_rules_changed'));

drop policy audit_log_insert on public.audit_log;

create policy audit_log_insert on public.audit_log
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and actor_member_id = public.my_member_id(org_id)
    and updated_by = public.my_member_id(org_id)
    and (action <> 'sync_change_discarded' or public.has_permission(org_id, 'sync.discard'))
    and (entity not in ('departments', 'catalog_items') or public.has_permission(org_id, 'catalog.manage'))
    and (entity not in ('doctors', 'doctor_periods', 'doctor_schedules', 'doctor_booking_settings')
         or public.has_permission(org_id, 'doctors.manage'))
    and (entity <> 'appointments' or public.has_permission(org_id, 'appointments.manage'))
    and (entity <> 'queue_tickets' or public.has_permission(org_id, 'queue.manage'))
  );
