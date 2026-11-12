-- The Owner gets the two new permissions of slice 003; the Receptionist keeps only the patient
-- ones (specs/003 data-model "roles.permissions").

create or replace function public.role_templates()
returns table (key text, name text, is_system boolean, permissions jsonb)
language sql
immutable
set search_path = ''
as $$
  select 'owner', 'owner', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "devices.register": true, "staff.manage": true, "settings.clinic": true,
           "sync.discard": true, "catalog.manage": true, "doctors.manage": true}'::jsonb
  union all
  select 'receptionist', 'receptionist', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true}'::jsonb
$$;

revoke all on function public.role_templates() from public, anon, authenticated;

-- Clinics that already exist: the Owner role gains the two keys.
update public.roles
set permissions = permissions || '{"catalog.manage": true, "doctors.manage": true}'::jsonb
where key = 'owner';
