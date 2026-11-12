-- Booking and the queue: two new permissions (specs/004 research R11). The Owner and the
-- Receptionist both get them: booking, arrival and the queue are reception's daily work.

create or replace function public.role_templates()
returns table (key text, name text, is_system boolean, permissions jsonb)
language sql
immutable
set search_path = ''
as $$
  select 'owner', 'owner', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "devices.register": true, "staff.manage": true, "settings.clinic": true,
           "sync.discard": true, "catalog.manage": true, "doctors.manage": true,
           "appointments.manage": true, "queue.manage": true}'::jsonb
  union all
  select 'receptionist', 'receptionist', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "appointments.manage": true, "queue.manage": true}'::jsonb
$$;

revoke all on function public.role_templates() from public, anon, authenticated;

-- Clinics that already exist: both roles gain the two keys.
update public.roles
set permissions = permissions || '{"appointments.manage": true, "queue.manage": true}'::jsonb
where key in ('owner', 'receptionist');
