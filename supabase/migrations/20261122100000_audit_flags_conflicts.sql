-- Beta fix (2026-11-17): two audit rows the system itself writes were refused by the audit checks,
-- so the change they belong to never reached the clinic and was undone on the PC.
--
-- 1. `merge_row` audits a patient flag being put on or taken off with entity `contact_flags`
--    (20261120100900), but the entity list never had it: every flag change failed with 23514.
-- 2. The conflict sheet writes `conflict_kept_both`, `conflict_moved` and `conflict_renumbered`
--    (entity `appointments`); the action list never had them.
--
-- Both lists are supersets of the latest ones (20261121100800 / 20261121101400), so no row can fail.
alter table public.audit_log drop constraint audit_log_entity_check;
alter table public.audit_log add constraint audit_log_entity_check check (entity in (
  'members', 'devices', 'organizations', 'sync_issues',
  'departments', 'catalog_items', 'doctors', 'doctor_periods', 'doctor_schedules',
  'doctor_booking_settings', 'appointments', 'queue_tickets',
  'visits', 'invoices', 'invoice_voids', 'payments', 'payment_methods', 'review_flags', 'roles',
  'cash_days', 'cash_day_closings', 'cash_transfers', 'cash_accounts', 'approvals',
  'contacts', 'contact_alerts', 'payers', 'patient_flags', 'contact_flags', 'channel_consents',
  'contact_merges', 'booking_policy_settings'));

alter table public.audit_log drop constraint audit_log_action_check;
alter table public.audit_log add constraint audit_log_action_check check (action in (
  'member_created', 'password_reset', 'member_disabled', 'member_enabled', 'role_changed',
  'device_registered', 'idle_lock_changed', 'sync_change_discarded', 'department_changed',
  'item_changed', 'doctor_changed', 'period_changed', 'period_ended', 'schedule_changed',
  'queue_moved', 'queue_urgent', 'queue_arrival_undone', 'appointment_cancelled',
  'appointment_rescheduled', 'appointment_no_show', 'booking_settings_changed',
  'clinic_rules_changed', 'visit_changed', 'price_typed', 'price_edited', 'discount_given',
  'invoice_voided', 'payment_refunded', 'payment_method_changed', 'money_settings_changed',
  'role_money_changed', 'review_accepted', 'review_reversed', 'void_duplicate',
  'cash_day_opened', 'cash_day_closed', 'cash_transfer_made', 'cash_transfer_reversed',
  'cash_settings_changed', 'diagnosis_changed', 'visit_kind_overridden', 'role_created',
  'role_saved', 'role_copied', 'role_deleted', 'member_role_reassigned', 'approval_requested',
  'approval_decided', 'approval_expired', 'approval_pin_locked', 'approval_policy_changed',
  'patient_family_changed', 'patient_guardian_changed', 'alert_added', 'alert_changed',
  'alert_removed', 'payer_changed', 'payer_catalogue_changed', 'flag_changed',
  'flag_catalogue_changed', 'consent_changed', 'patient_merged', 'patient_rules_changed',
  'booking_policy.set', 'booking_policy.follow', 'appointment_overbooked',
  'conflict_kept_both', 'conflict_moved', 'conflict_renumbered'));
