-- audit_log learns the catalog and doctor entities and actions (specs/003 data-model "audit_log").
-- The insert policy keeps its checks and adds the permission each new entity needs.

alter table public.audit_log drop constraint audit_log_entity_check;
alter table public.audit_log add constraint audit_log_entity_check check (entity in (
  'members', 'devices', 'organizations', 'sync_issues',
  'departments', 'catalog_items', 'doctors', 'doctor_periods'));

alter table public.audit_log drop constraint audit_log_action_check;
alter table public.audit_log add constraint audit_log_action_check check (action in (
  'member_created', 'password_reset', 'member_disabled', 'member_enabled', 'role_changed',
  'device_registered', 'idle_lock_changed', 'sync_change_discarded',
  'department_changed', 'item_changed', 'doctor_changed', 'period_changed', 'period_ended'));

drop policy audit_log_insert on public.audit_log;

create policy audit_log_insert on public.audit_log
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and actor_member_id = public.my_member_id(org_id)
    and updated_by = public.my_member_id(org_id)
    and (action <> 'sync_change_discarded' or public.has_permission(org_id, 'sync.discard'))
    and (entity not in ('departments', 'catalog_items') or public.has_permission(org_id, 'catalog.manage'))
    and (entity not in ('doctors', 'doctor_periods') or public.has_permission(org_id, 'doctors.manage'))
  );
