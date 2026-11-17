-- Slice 010 / T020: appointments.overbook, booking.settings, room.use.
do $mig$
declare
  v_def text := pg_get_functiondef('public.permission_catalogue()'::regprocedure);
  v_anchor constant text := E'    (\'appointments.manage\',';
  v_new constant text := E'    (\'appointments.overbook\',   \'appointments\', array[\'appointments.manage\'],   true),\n'
                      || E'    (\'booking.settings\',        \'appointments\', array[\'appointments.manage\'],   false),\n'
                      || E'    (\'room.use\',                \'visits\',       array[\'visits.record\'],         false),\n'
                      || E'    (\'appointments.manage\',';
begin
  if v_def not like '%appointments.overbook%' then
    if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'permission_catalogue anchor not found exactly once';
    end if;
    execute replace(v_def, v_anchor, v_new);
  end if;
end;
$mig$;

-- Same body as T019 plus booking.settings for the branch manager.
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
           "cash.manage": true, "admin.approve_requests": true, "admin.view_audit_log": true,
           "booking.settings": true}'::jsonb
  union all
  select 'doctor', 'doctor', true,
         '{"room.use": true, "visits.record": true, "patients.view": true, "patients.alerts.view": true}'::jsonb
$$;

revoke all on function public.role_templates() from public, anon, authenticated;

-- Backfill existing clinics.
update public.roles
set permissions = permissions || '{"appointments.overbook": true, "booking.settings": true, "room.use": true}'::jsonb
where key = 'owner';

update public.roles
set permissions = permissions || '{"booking.settings": true}'::jsonb
where key = 'branch_manager';

insert into public.roles (org_id, key, name, is_system, permissions)
select o.id, 'doctor', 'doctor', true,
       '{"room.use": true, "visits.record": true, "patients.view": true, "patients.alerts.view": true}'::jsonb
from public.organizations o
on conflict (org_id, key) do nothing;
