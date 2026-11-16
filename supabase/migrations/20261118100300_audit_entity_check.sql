-- audit_log entities: `roles` is already allowed; `approvals` is new (specs/007 data-model §6).
alter table public.audit_log drop constraint audit_log_entity_check;
alter table public.audit_log add constraint audit_log_entity_check check (entity in (
  'members', 'devices', 'organizations', 'sync_issues',
  'departments', 'catalog_items', 'doctors', 'doctor_periods', 'doctor_schedules',
  'doctor_booking_settings', 'appointments', 'queue_tickets',
  'visits', 'invoices', 'invoice_voids', 'payments', 'payment_methods', 'review_flags', 'roles',
  'cash_days', 'cash_day_closings', 'cash_transfers', 'cash_accounts', 'approvals'));
