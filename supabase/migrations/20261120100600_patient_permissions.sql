-- Slice 009 / T020: patients.alerts.view and patients.merge.
do $mig$
declare
  v_def text := pg_get_functiondef('public.permission_catalogue()'::regprocedure);
  v_anchor constant text := E'    (\'appointments.manage\',';
  v_new constant text := E'    (\'patients.alerts.view\',    \'patients\',     array[\'patients.view\'],           false),\n'
                      || E'    (\'patients.merge\',          \'patients\',     array[\'patients.edit\'],           true),\n'
                      || E'    (\'appointments.manage\',';
begin
  if v_def not like '%patients.alerts.view%' then
    if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'permission_catalogue anchor not found exactly once';
    end if;
    execute replace(v_def, v_anchor, v_new);
  end if;
end;
$mig$;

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
$$;

revoke all on function public.role_templates() from public, anon, authenticated;

-- Backfill existing clinics: owner gets every key; manager both; receptionist and doctor-style
-- roles that can see patients keep working with alerts.view only when they were system roles.
update public.roles
set permissions = permissions || '{"patients.alerts.view": true, "patients.merge": true}'::jsonb
where key in ('owner', 'branch_manager');

update public.roles
set permissions = permissions || '{"patients.alerts.view": true}'::jsonb
where key in ('receptionist', 'doctor');
