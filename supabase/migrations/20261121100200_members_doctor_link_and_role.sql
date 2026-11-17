-- Slice 010 / T019: link a member to a doctor and add the preset `doctor` role.

alter table public.members add column if not exists doctor_id uuid;

alter table public.members
  add constraint members_doctor_fk
  foreign key (doctor_id, org_id) references public.doctors (id, org_id);

create index if not exists members_doctor_fk_idx on public.members (doctor_id, org_id)
  where doctor_id is not null;

create unique index if not exists members_org_doctor_uniq
  on public.members (org_id, doctor_id)
  where doctor_id is not null;

alter table public.roles drop constraint if exists roles_key_check;
alter table public.roles add constraint roles_key_check
  check (key is null or key in ('owner', 'receptionist', 'accountant', 'branch_manager', 'doctor'));

-- Preset roles copied into every new clinic: same body as slice 009 plus the `doctor` role.
create or replace function public.role_templates()
returns table (key text, name text, is_system boolean, permissions jsonb)
language sql
immutable
set search_path = ''
as $$
  select 'owner', 'owner', true,
         (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c)
  union all
  select 'receptionist', 'receptionist', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true, "patients.alerts.view": true,
           "appointments.manage": true, "queue.manage": true,
           "visits.record": true, "billing.collect": true, "billing.void": true,
           "cash.manage": true}'::jsonb
  union all
  select 'accountant', 'accountant', true,
         '{"patients.view": true, "billing.review": true, "cash.manage": true, "cash.oversee": true,
           "admin.view_audit_log": true}'::jsonb
  union all
  select 'branch_manager', 'branch_manager', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "patients.alerts.view": true, "patients.merge": true,
           "appointments.manage": true, "queue.manage": true, "visits.record": true,
           "billing.collect": true, "billing.void": true, "billing.refund": true, "billing.review": true,
           "cash.manage": true, "admin.approve_requests": true, "admin.view_audit_log": true}'::jsonb
  union all
  select 'doctor', 'doctor', true,
         '{"room.use": true, "visits.record": true, "patients.view": true, "patients.alerts.view": true}'::jsonb
$$;

revoke all on function public.role_templates() from public, anon, authenticated;
