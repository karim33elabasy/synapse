-- Review D item 21: one permissions matrix, five new keys, the presets made from it.
--
-- `supabase/tests/fixtures/permissions.json` is the single matrix (every key × every preset role). The two
-- functions below are printed by `tool/gen_permission_sql.py` from it; `supabase/tests/permission_matrix.test.sql`
-- fails when they drift, when a preset misses a decision, or when a `server_checked` key has no server check.
--
-- New keys (decisions in the matrix):
--   billing.price_edit   — a price other than the list price at checkout. owner, branch_manager. Checked in
--                          record_money: an `edited` invoice line without it is kept and flagged `no_permission`
--                          (money is append-only, constitution III). A typed price (no list price) needs nothing new.
--   expenses.categories  — the expense categories (split from expenses.manage). owner, accountant. merge_row.
--   roles.edit           — make, change, copy and remove roles (split from staff.manage). owner. _roles_caller;
--                          moving a person to another role (set_member_role) stays staff.manage.
--   devices.manage       — Settings › Devices (review D item 19; its server check comes with that migration). owner.
--   reports.export       — PDF / Excel files of a report. owner, accountant, branch_manager. Client only: the
--                          files are built on the PC from its synced rows.
-- Preset fix: room_assistant gets patients.alerts.view (allergies and alerts in the room: clinical safety).
-- doctors.manage is marked sensitive on the server too (it always was in the app).
--
-- Live clinics (adding keys only, never removing):
--   * owner and synapse_team roles: every catalogue key;
--   * a role that held the key the new one was split from keeps what it could do:
--     staff.manage → roles.edit, expenses.manage → expenses.categories, reports.view → reports.export;
--   * preset roles (by key) get the keys their preset now holds (branch_manager: billing.price_edit;
--     room_assistant: patients.alerts.view).
-- Safe to run again.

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
    ('patients.merge', 'patients', array['patients.edit'], true),
    ('appointments.manage', 'appointments', array['patients.view'], false),
    ('doctors.absence', 'appointments', array['appointments.manage'], false),
    ('queue.manage', 'appointments', array['patients.view'], false),
    ('visits.record', 'visits', array['patients.view'], false),
    ('appointments.overbook', 'appointments', array['appointments.manage'], true),
    ('booking.settings', 'appointments', array['appointments.manage'], false),
    ('room.use', 'visits', array['visits.record'], false),
    ('billing.collect', 'billing', array[]::text[], false),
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
    ('automation.manage', 'automation', array['automation.view'], true)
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
         '{"patients.view": true, "patients.create": true, "patients.edit": true, "patients.alerts.view": true, "appointments.manage": true, "doctors.absence": true, "queue.manage": true, "visits.record": true, "billing.collect": true, "billing.void": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true, "inbox.view": true, "inbox.reply": true}'::jsonb
  union all
  select 'accountant', 'accountant', true,
         '{"patients.view": true, "billing.review": true, "cash.manage": true, "cash.oversee": true, "expenses.record": true, "expenses.manage": true, "expenses.categories": true, "doctors.pay": true, "doctors.manage": true, "admin.view_audit_log": true, "reports.view": true, "reports.export": true}'::jsonb
  union all
  select 'branch_manager', 'branch_manager', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true, "patients.alerts.view": true, "patients.merge": true, "appointments.manage": true, "doctors.absence": true, "queue.manage": true, "visits.record": true, "booking.settings": true, "billing.collect": true, "billing.void": true, "billing.refund": true, "billing.review": true, "billing.price_edit": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true, "tasks.manage": true, "admin.approve_requests": true, "admin.view_audit_log": true, "reports.view": true, "reports.export": true, "inbox.view": true, "inbox.reply": true, "tags.manage": true, "automation.view": true}'::jsonb
  union all
  select 'doctor', 'doctor', true,
         '{"patients.view": true, "patients.alerts.view": true, "visits.record": true, "room.use": true}'::jsonb
  union all
  select 'room_assistant', 'room_assistant', false,
         '{"patients.view": true, "patients.create": true, "patients.alerts.view": true, "queue.manage": true, "visits.record": true}'::jsonb
  union all
  select 'cashier', 'cashier', false,
         '{"patients.view": true, "billing.collect": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true}'::jsonb
$$;

update public.roles r
   set permissions = r.permissions || (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c),
       updated_at = now()
 where r.key in ('owner', 'synapse_team')
   and exists (select 1 from public.permission_catalogue() c where not (r.permissions ? c.key));

update public.roles r
   set permissions = r.permissions
         || case when r.permissions ->> 'staff.manage' = 'true' then '{"roles.edit": true}'::jsonb else '{}'::jsonb end
         || case when r.permissions ->> 'expenses.manage' = 'true' then '{"expenses.categories": true}'::jsonb else '{}'::jsonb end
         || case when r.permissions ->> 'reports.view' = 'true' then '{"reports.export": true}'::jsonb else '{}'::jsonb end,
       updated_at = now()
 where true
   and coalesce(r.key, '') not in ('owner', 'synapse_team')
   and ((r.permissions ->> 'staff.manage' = 'true' and not r.permissions ? 'roles.edit')
     or (r.permissions ->> 'expenses.manage' = 'true' and not r.permissions ? 'expenses.categories')
     or (r.permissions ->> 'reports.view' = 'true' and not r.permissions ? 'reports.export'));

update public.roles r
   set permissions = r.permissions || '{"billing.price_edit": true}'::jsonb, updated_at = now()
 where r.key = 'branch_manager'
   and r.permissions ->> 'billing.collect' = 'true' and not r.permissions ? 'billing.price_edit';

update public.roles r
   set permissions = r.permissions || '{"patients.alerts.view": true}'::jsonb, updated_at = now()
 where r.key = 'room_assistant'
   and r.permissions ->> 'patients.view' = 'true' and not r.permissions ? 'patients.alerts.view';

-- Server checks of the split keys (anchor patches of the live functions; each stops when its anchor moved).
do $mig$
declare
  v_def text;
  v_old text;
  v_new text;
begin
  -- roles.edit: save_role, copy_role and the role removal call _roles_caller.
  v_def := pg_get_functiondef('public._roles_caller(uuid)'::regprocedure);
  v_old := $a$public.has_permission(p_org, 'staff.manage')$a$;
  v_new := $a$public.has_permission(p_org, 'roles.edit')$a$;
  if position(v_new in v_def) = 0 then
    if position(v_old in v_def) = 0 then
      raise exception '_roles_caller: anchor not found (review D item 21)';
    end if;
    execute replace(v_def, v_old, v_new);
  end if;

  -- set_member_role keeps staff.manage (choosing a person's role is staff work, not role editing).
  v_def := pg_get_functiondef('public.set_member_role(uuid, uuid)'::regprocedure);
  v_old := $a$  v_actor := public._roles_caller(v_target.org_id);$a$;
  v_new := $a$  v_actor := public.my_member_id(v_target.org_id);
  if v_actor is null or not public.has_permission(v_target.org_id, 'staff.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;$a$;
  if position($a$has_permission(v_target.org_id, 'staff.manage')$a$ in v_def) = 0 then
    if position(v_old in v_def) = 0 then
      raise exception 'set_member_role: anchor not found (review D item 21)';
    end if;
    execute replace(v_def, v_old, v_new);
  end if;

  -- expenses.categories: uploads of expense_categories rows.
  v_def := pg_get_functiondef('public.merge_row(text, uuid, text, jsonb, timestamptz)'::regprocedure);
  v_old := $a$    when p_table in ('expense_categories', 'expense_templates') then 'expenses.manage'$a$;
  v_new := $a$    when p_table = 'expense_categories' then 'expenses.categories'
    when p_table = 'expense_templates' then 'expenses.manage'$a$;
  if position($a$then 'expenses.categories'$a$ in v_def) = 0 then
    if position(v_old in v_def) = 0 then
      raise exception 'merge_row: anchor not found (review D item 21)';
    end if;
    execute replace(v_def, v_old, v_new);
  end if;

  -- billing.price_edit: an invoice line charged at another price than the list price.
  v_def := pg_get_functiondef('public.record_money(text, jsonb)'::regprocedure);
  v_old := $a$    when p_table = 'invoice_voids' then 'billing.void'$a$;
  v_new := $a$    when p_table = 'invoice_lines' and p_row ->> 'price_source' = 'edited' then 'billing.price_edit'
    when p_table = 'invoice_voids' then 'billing.void'$a$;
  if position($a$'billing.price_edit'$a$ in v_def) = 0 then
    if position(v_old in v_def) = 0 then
      raise exception 'record_money: anchor not found (review D item 21)';
    end if;
    execute replace(v_def, v_old, v_new);
  end if;
end;
$mig$;
