-- specs/031 owner decision B: patient files (X-rays, photos, consent forms, lab slips) have their own permission,
-- `patients.files` (needs patients.view). Default ON for owner, branch manager, doctor, room assistant and
-- receptionist; OFF for accountant and cashier. Read = can_read_patient_files(org) = patients.view + patients.files.
-- Add / remove = can_write_patient_files(org) = patients.files + (patients.edit or visits.record).
-- These two helpers are the contract with the storage side (agent files-r2 checks the caller with
-- `select public.can_read_patient_files(<org>)` run as the caller, before signing a download URL).
-- Live clinics: owner / synapse_team roles and the preset roles that hold it by default get it; a custom role gets
-- it when it records visits or uses the room (clinical). The accountant and cashier presets do not.
-- Generated catalogue + presets: python3 tool/gen_permission_sql.py (from supabase/tests/fixtures/permissions.json).

create or replace function public.permission_catalogue()
returns table (key text, group_key text, requires text[], is_sensitive boolean)
language sql
immutable
set search_path = ''
as $$
  select * from (values
    ('patients.view', 'patients', array[]::text[], false),
    ('patients.create', 'patients', array['patients.view'], false),
    ('patients.edit', 'patients', array['patients.view'], false),
    ('patients.alerts.view', 'patients', array['patients.view'], false),
    ('patients.files', 'patients', array['patients.view'], true),
    ('patients.merge', 'patients', array['patients.edit'], true),
    ('appointments.manage', 'appointments', array['patients.view'], false),
    ('doctors.absence', 'appointments', array['appointments.manage'], false),
    ('queue.manage', 'appointments', array['patients.view'], false),
    ('tts.words', 'appointments', array[]::text[], false),
    ('visits.record', 'visits', array['patients.view'], false),
    ('visits.record_past', 'visits', array['visits.record', 'appointments.manage'], true),
    ('appointments.overbook', 'appointments', array['appointments.manage'], true),
    ('booking.settings', 'appointments', array['appointments.manage'], false),
    ('booking.online_settings', 'appointments', array['booking.settings'], true),
    ('room.use', 'visits', array['visits.record'], false),
    ('billing.collect', 'billing', array[]::text[], false),
    ('billing.issue', 'billing', array['patients.view'], false),
    ('billing.void', 'billing', array['billing.collect'], true),
    ('billing.refund', 'billing', array['billing.collect'], true),
    ('billing.review', 'billing', array[]::text[], true),
    ('billing.price_edit', 'billing', array['billing.collect'], true),
    ('cash.manage', 'cash', array[]::text[], false),
    ('cash.oversee', 'cash', array['cash.manage'], true),
    ('expenses.record', 'cash', array[]::text[], false),
    ('expenses.manage', 'cash', array['expenses.record'], true),
    ('expenses.categories', 'cash', array['expenses.record'], true),
    ('doctors.pay', 'cash', array['cash.manage'], false),
    ('settings.clinic', 'setup', array[]::text[], true),
    ('catalog.manage', 'setup', array[]::text[], false),
    ('doctors.manage', 'setup', array[]::text[], true),
    ('staff.manage', 'staff', array[]::text[], true),
    ('roles.edit', 'staff', array[]::text[], true),
    ('tasks.manage', 'staff', array[]::text[], false),
    ('devices.register', 'staff', array[]::text[], true),
    ('devices.manage', 'staff', array[]::text[], true),
    ('sync.discard', 'staff', array[]::text[], true),
    ('admin.approve_requests', 'approvals', array['billing.collect'], true),
    ('admin.view_audit_log', 'approvals', array[]::text[], true),
    ('reports.view', 'reports', array[]::text[], true),
    ('reports.export', 'reports', array['reports.view'], true),
    ('reports.money_ads', 'reports', array[]::text[], true),
    ('reports.growth', 'reports', array['inbox.view', 'automation.view'], true),
    ('inbox.view', 'messages', array[]::text[], false),
    ('inbox.reply', 'messages', array['inbox.view'], false),
    ('tags.manage', 'messages', array['patients.view'], true),
    ('automation.view', 'automation', array[]::text[], false),
    ('automation.manage', 'automation', array['automation.view'], true),
    ('doctors.pay_orders', 'cash', array['doctors.pay'], true),
    ('cash.cash_in', 'cash', array['cash.manage'], true),
    ('sites.view', 'sites', array[]::text[], true),
    ('sites.edit', 'sites', array['sites.view'], true),
    ('sites.publish', 'sites', array['sites.edit'], true),
    ('sites.custom_code', 'sites', array['sites.edit'], true)
  ) as t(key, group_key, requires, is_sensitive)
$$;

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
         '{"patients.view": true, "patients.create": true, "patients.edit": true, "patients.alerts.view": true, "patients.files": true, "appointments.manage": true, "doctors.absence": true, "queue.manage": true, "tts.words": true, "visits.record": true, "billing.collect": true, "billing.issue": true, "billing.void": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true, "inbox.view": true, "inbox.reply": true}'::jsonb
  union all
  select 'accountant', 'accountant', true,
         '{"patients.view": true, "billing.review": true, "cash.manage": true, "cash.oversee": true, "expenses.record": true, "expenses.manage": true, "expenses.categories": true, "doctors.pay": true, "doctors.manage": true, "admin.view_audit_log": true, "reports.view": true, "reports.export": true, "doctors.pay_orders": true, "cash.cash_in": true}'::jsonb
  union all
  select 'branch_manager', 'branch_manager', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true, "patients.alerts.view": true, "patients.files": true, "patients.merge": true, "appointments.manage": true, "doctors.absence": true, "queue.manage": true, "tts.words": true, "visits.record": true, "visits.record_past": true, "booking.settings": true, "billing.collect": true, "billing.issue": true, "billing.void": true, "billing.refund": true, "billing.review": true, "billing.price_edit": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true, "tasks.manage": true, "admin.approve_requests": true, "admin.view_audit_log": true, "reports.view": true, "reports.export": true, "inbox.view": true, "inbox.reply": true, "tags.manage": true, "automation.view": true, "doctors.pay_orders": true, "cash.cash_in": true}'::jsonb
  union all
  select 'doctor', 'doctor', true,
         '{"patients.view": true, "patients.alerts.view": true, "patients.files": true, "visits.record": true, "room.use": true}'::jsonb
  union all
  select 'room_assistant', 'room_assistant', false,
         '{"patients.view": true, "patients.create": true, "patients.alerts.view": true, "patients.files": true, "queue.manage": true, "tts.words": true, "visits.record": true}'::jsonb
  union all
  select 'cashier', 'cashier', false,
         '{"patients.view": true, "billing.collect": true, "billing.issue": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true}'::jsonb
$$;

update public.roles r
   set permissions = r.permissions || '{"patients.files": true}'::jsonb
 where r.deleted_at is null
   and coalesce(r.permissions ->> 'patients.files', '') <> 'true'
   and (r.key in ('owner', 'synapse_team')
        or (r.key in ('branch_manager', 'doctor', 'room_assistant', 'receptionist')
            and r.permissions ->> 'patients.view' = 'true')
        or (r.key is null and r.permissions ->> 'patients.view' = 'true'
            and (r.permissions ->> 'visits.record' = 'true' or r.permissions ->> 'room.use' = 'true')));

create or replace function public.can_read_patient_files(p_org uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.has_permission(p_org, 'patients.view') and public.has_permission(p_org, 'patients.files')
$$;
revoke all on function public.can_read_patient_files(uuid) from public, anon;
grant execute on function public.can_read_patient_files(uuid) to authenticated;

create or replace function public.can_write_patient_files(p_org uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.has_permission(p_org, 'patients.files')
     and (public.has_permission(p_org, 'patients.edit') or public.has_permission(p_org, 'visits.record'))
$$;
revoke all on function public.can_write_patient_files(uuid) from public, anon;
grant execute on function public.can_write_patient_files(uuid) to authenticated;

alter policy patient_files_select on public.patient_files
  using (org_id in (select public.my_org_ids()) and public.can_read_patient_files(org_id));

-- merge_row: a file row needs can_write_patient_files; otherwise it falls to a key nobody holds (refused).
do $mig$
declare
  v_def text;
  v_new text;
begin
  v_def := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamp with time zone)'::regprocedure);
  if v_def like '%can_write_patient_files%' then
    return;
  end if;
  v_new := replace(v_def,
    $a$elsif p_table = 'patient_files' and (public.has_permission(v_org, 'patients.edit')
        or public.has_permission(v_org, 'visits.record')) then$a$,
    $a$elsif p_table = 'patient_files' and public.can_write_patient_files(v_org) then$a$);
  v_new := replace(v_new, $a$when p_table = 'patient_files' then 'patients.edit'$a$,
                          $a$when p_table = 'patient_files' then 'patient_files.write'$a$);
  if v_new = v_def or v_new not like '%can_write_patient_files%' or v_new not like '%patient_files.write%' then
    raise exception 'merge_row anchors for patient_files not found';
  end if;
  execute v_new;
end
$mig$;

alter policy clinic_files_select on storage.objects
  using (
    bucket_id = 'clinic-files'
    and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o)
    and (
      coalesce((storage.foldername(name))[2], '') not in ('expenses', 'patients')
      or (coalesce((storage.foldername(name))[2], '') = 'expenses' and (
            public.has_permission(((storage.foldername(name))[1])::uuid, 'expenses.record')
            or public.has_permission(((storage.foldername(name))[1])::uuid, 'expenses.manage')
            or public.has_permission(((storage.foldername(name))[1])::uuid, 'cash.oversee')))
      or (coalesce((storage.foldername(name))[2], '') = 'patients'
          and public.can_read_patient_files(((storage.foldername(name))[1])::uuid))
    )
  );

alter policy clinic_files_insert on storage.objects
  with check (
    bucket_id = 'clinic-files'
    and (storage.foldername(name))[1] in (select o::text from public.my_org_ids() o)
    and (
      coalesce((storage.foldername(name))[2], '') not in ('expenses', 'patients')
      or (coalesce((storage.foldername(name))[2], '') = 'expenses' and (
            public.has_permission(((storage.foldername(name))[1])::uuid, 'expenses.record')
            or public.has_permission(((storage.foldername(name))[1])::uuid, 'expenses.manage')))
      or (coalesce((storage.foldername(name))[2], '') = 'patients'
          and public.can_write_patient_files(((storage.foldername(name))[1])::uuid))
    )
  );
