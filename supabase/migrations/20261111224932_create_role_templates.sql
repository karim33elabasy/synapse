-- The two fixed roles of slice 002, copied into every new clinic by create_clinic.
-- Kept in a migration (not only in supabase/seed) so the cloud project has it too.
-- Owner: everything. Receptionist: patients only (data-model.md "Permissions").

create or replace function public.role_templates()
returns table (key text, name text, is_system boolean, permissions jsonb)
language sql
immutable
set search_path = ''
as $$
  select 'owner', 'owner', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "devices.register": true, "staff.manage": true, "settings.clinic": true,
           "sync.discard": true}'::jsonb
  union all
  select 'receptionist', 'receptionist', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true}'::jsonb
$$;

revoke all on function public.role_templates() from public, anon, authenticated;
