-- specs/031 decision B: the R2 file gate (_clinic_file_may, migration 20270570010000 of agent files-r2) reads patient files
-- through the one definition (can_read_patient_files / can_write_patient_files). Applied live here; the R2 migration
-- file carries the same body, so a fresh replay ends the same way.
create or replace function public._clinic_file_may(p_org uuid, p_area text, p_write boolean)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (select auth.uid()) is not null
     and p_org in (select t.x from public.my_org_ids() as t(x))
     and case
       -- Owner decision (specs/031 B): patient files need `patients.files` (off for the accountant and cashier presets;
       -- a role or a person may be given it). The helpers are the one definition (migration 20270560050100).
       when p_area = 'patients' and not p_write then public.can_read_patient_files(p_org)
       when p_area = 'patients' then public.can_write_patient_files(p_org)
       when p_area in ('expenses', 'vendor_bills') and p_write then
         public.has_permission(p_org, 'expenses.record') or public.has_permission(p_org, 'expenses.manage')
       when p_area = 'expenses' then public.has_permission(p_org, 'expenses.record')
         or public.has_permission(p_org, 'expenses.manage') or public.has_permission(p_org, 'cash.oversee')
       when p_area = 'vendor_bills' then public.has_permission(p_org, 'expenses.record')
         or public.has_permission(p_org, 'expenses.manage') or public.has_permission(p_org, 'cash.oversee')
         or public.has_permission(p_org, 'cash.manage') or public.has_permission(p_org, 'reports.view')
       when p_area = 'logo' and p_write then public.has_permission(p_org, 'settings.clinic')
       when p_area = 'logo' then true
       else false
     end
$$;
