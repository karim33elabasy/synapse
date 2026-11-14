-- audit_log learns the cash entities and actions (specs/006 data-model §10). The insert policy gains
-- the permission each new entity needs; the server functions write the rest as security definer.

alter table public.audit_log drop constraint audit_log_entity_check;
alter table public.audit_log add constraint audit_log_entity_check check (entity in (
  'members', 'devices', 'organizations', 'sync_issues',
  'departments', 'catalog_items', 'doctors', 'doctor_periods', 'doctor_schedules',
  'doctor_booking_settings', 'appointments', 'queue_tickets',
  'visits', 'invoices', 'invoice_voids', 'payments', 'payment_methods', 'review_flags', 'roles',
  'cash_days', 'cash_day_closings', 'cash_transfers', 'cash_accounts'));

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
  'cash_settings_changed', 'diagnosis_changed'));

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
    and (entity <> 'visits' or public.has_permission(org_id, 'visits.record'))
    and (entity <> 'payment_methods' or public.has_permission(org_id, 'settings.clinic'))
    and (entity not in ('invoices', 'payments')
         or (case
               when action = 'invoice_voided' then public.has_permission(org_id, 'billing.void')
               when action = 'payment_refunded' then public.has_permission(org_id, 'billing.refund')
               when action in ('price_typed', 'price_edited', 'discount_given')
                 then public.has_permission(org_id, 'visits.record')
               else public.has_permission(org_id, 'billing.collect') end))
    and (entity not in ('cash_days', 'cash_day_closings', 'cash_transfers')
         or public.has_permission(org_id, 'cash.manage'))
    and (entity <> 'cash_accounts'
         or public.has_permission(org_id, 'settings.clinic') or public.has_permission(org_id, 'cash.manage'))
    and entity not in ('invoice_voids', 'review_flags', 'roles')
  );
