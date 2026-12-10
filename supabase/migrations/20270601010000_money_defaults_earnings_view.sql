-- QA fix round B (money): payout limits, doctor-earnings visibility, own review items, pay-order rule.
--
-- 1. Payout limits are part of the preset definition. The old live-clinic backfill (20270210100500) filtered on
--    `is_system`, but the cashier preset is not a system role, so a live cashier (Elmagd's) kept "no limit". The
--    preset limits live in role_template_limits() (a new clinic or a new role from a preset gets them through
--    the roles_fill_limits trigger); the default for any other role is now 2,000 as well, so a custom role that is
--    given `doctors.pay` later is never "unlimited" by accident. Live roles are fixed by KEY, not by is_system.
-- 2. New permission `doctors.earnings` ("view doctor earnings"): doctors' shares, total earnings and balances.
--    ON for owner, accountant, branch manager; OFF for reception and cashier. Reception no longer ships with
--    `doctors.pay` (the owner can turn it on); the cashier keeps it, limited. Without the key a PC does not get
--    other doctors' earnings rows or their money rows (sync rules + RLS): only the drawer payouts of the
--    cash day (cash.manage / doctors.pay, needed for the drawer count) and the member's own doctor rows.
-- 3. A cashier or receptionist reads their own "To review" entries (read only): review_flags whose
--    details.member_id is the caller.
-- 4. A payout by a member who may neither manage nor view doctor earnings must match an open pay order of that
--    doctor (amount up to the order); otherwise it is kept and flagged `no_pay_order` (never refused).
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
    ('doctors.earnings', 'cash', array[]::text[], true),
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
         '{"patients.view": true, "patients.create": true, "patients.edit": true, "patients.alerts.view": true, "patients.files": true, "appointments.manage": true, "doctors.absence": true, "queue.manage": true, "tts.words": true, "visits.record": true, "billing.collect": true, "billing.issue": true, "billing.void": true, "cash.manage": true, "expenses.record": true, "inbox.view": true, "inbox.reply": true}'::jsonb
  union all
  select 'accountant', 'accountant', true,
         '{"patients.view": true, "billing.review": true, "cash.manage": true, "cash.oversee": true, "expenses.record": true, "expenses.manage": true, "expenses.categories": true, "doctors.pay": true, "doctors.manage": true, "admin.view_audit_log": true, "reports.view": true, "reports.export": true, "doctors.pay_orders": true, "doctors.earnings": true, "cash.cash_in": true}'::jsonb
  union all
  select 'branch_manager', 'branch_manager', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true, "patients.alerts.view": true, "patients.files": true, "patients.merge": true, "appointments.manage": true, "doctors.absence": true, "queue.manage": true, "tts.words": true, "visits.record": true, "visits.record_past": true, "booking.settings": true, "billing.collect": true, "billing.issue": true, "billing.void": true, "billing.refund": true, "billing.review": true, "billing.price_edit": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true, "tasks.manage": true, "admin.approve_requests": true, "admin.view_audit_log": true, "reports.view": true, "reports.export": true, "inbox.view": true, "inbox.reply": true, "tags.manage": true, "automation.view": true, "doctors.pay_orders": true, "doctors.earnings": true, "cash.cash_in": true}'::jsonb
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

-- 1. Limits.
do $mig$
declare
  v_def text;
  v_old text := $a$    else '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb$a$;
  v_new text := $a$    else '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0,"max_doctor_payout_minor":200000}'::jsonb$a$;
begin
  select pg_get_functiondef('public.role_template_limits(text)'::regprocedure) into v_def;
  if position(v_new in v_def) > 0 then
    return;
  end if;
  if position(v_old in v_def) = 0 then
    raise exception 'role_template_limits: default branch anchor not found';
  end if;
  execute replace(v_def, v_old, v_new);
end;
$mig$;
revoke all on function public.role_template_limits(text) from public, anon, authenticated;

-- Live roles by key (system or not): a preset still on "no limit" gets the default; a limit the owner set stays.
update public.roles r
   set limits = coalesce(r.limits, '{}'::jsonb) || '{"max_doctor_payout_minor":200000}'::jsonb,
       updated_at = now()
 where r.key in ('receptionist', 'cashier')
   and r.deleted_at is null
   and coalesce(nullif(r.limits ->> 'max_doctor_payout_minor', '')::bigint, 0) = 0;
-- A custom role that holds doctors.pay and has no payout limit key at all (never decided) gets the default too.
update public.roles r
   set limits = coalesce(r.limits, '{}'::jsonb) || '{"max_doctor_payout_minor":200000}'::jsonb,
       updated_at = now()
 where r.key is null
   and r.deleted_at is null
   and r.permissions ->> 'doctors.pay' = 'true'
   and not (coalesce(r.limits, '{}'::jsonb) ? 'max_doctor_payout_minor');

-- 2. Permission: the new key reaches every live owner and the presets that hold it; reception stops paying doctors
--    by default (only the system preset: a role the owner built keeps what it has).
update public.roles r
   set permissions = r.permissions || '{"doctors.earnings": true}'::jsonb, updated_at = now()
 where r.deleted_at is null
   and coalesce(r.permissions ->> 'doctors.earnings', '') <> 'true'
   and r.key in ('owner', 'accountant', 'branch_manager');
update public.roles r
   set permissions = r.permissions - 'doctors.pay' - 'doctors.pay_orders', updated_at = now()
 where r.deleted_at is null and r.key = 'receptionist' and r.is_system
   and r.permissions ->> 'doctors.pay' = 'true';

-- Who may read doctors' earnings and money.
create or replace function public.can_see_doctor_earnings(p_org uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_org in (select public.my_orgs_with_any(array['doctors.earnings', 'doctors.manage', 'reports.view']))
$$;
revoke all on function public.can_see_doctor_earnings(uuid) from public, anon;
grant execute on function public.can_see_doctor_earnings(uuid) to authenticated;

alter policy doctor_earnings_select on public.doctor_earnings
  using (public.can_see_doctor_earnings(org_id)
         or (org_id in (select public.my_org_ids()) and doctor_id in (select public.my_doctor_ids())));
-- Money rows: the drawer's payouts (a cash day is on them) stay readable for the people who count the drawer.
alter policy doctor_money_select on public.doctor_money
  using (public.can_see_doctor_earnings(org_id)
         or (cash_day_id is not null
             and org_id in (select public.my_orgs_with_any(array['cash.manage', 'doctors.pay'])))
         or (org_id in (select public.my_org_ids()) and doctor_id in (select public.my_doctor_ids())));
-- The plans stay with whoever collects or pays: the PC that collects works out the doctor's share from them.
alter policy doctor_pay_plans_select on public.doctor_pay_plans
  using (org_id in (select public.my_orgs_with_any(array['doctors.pay', 'doctors.manage', 'doctors.earnings',
                                                         'billing.collect', 'billing.issue']))
         or (org_id in (select public.my_org_ids()) and doctor_id in (select public.my_doctor_ids())));
alter policy doctor_pay_rules_select on public.doctor_pay_rules
  using (org_id in (select public.my_orgs_with_any(array['doctors.pay', 'doctors.manage', 'doctors.earnings',
                                                         'billing.collect', 'billing.issue']))
         or (org_id in (select public.my_org_ids())
             and plan_id in (select p.id from public.doctor_pay_plans p
                             where p.doctor_id in (select public.my_doctor_ids()))));

-- 3. Own review entries (read only).
create or replace function public.my_member_text(p_org uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select public.my_member_id(p_org)::text
$$;
revoke all on function public.my_member_text(uuid) from public, anon;
grant execute on function public.my_member_text(uuid) to authenticated;

alter policy review_flags_select on public.review_flags
  using (org_id in (select public.my_orgs_with_any(array['billing.review']))
         or (entity = 'expenses' and org_id in (select public.my_orgs_with_any(array['expenses.manage'])))
         or (entity = 'doctor_money' and org_id in (select public.my_orgs_with_any(array['doctors.manage'])))
         or (org_id in (select public.my_orgs_with_any(array['billing.collect', 'cash.manage', 'expenses.record',
                                                              'doctors.pay']))
             and details ->> 'member_id' = public.my_member_text(org_id)));

-- 4. The pay-order rule.
alter table public.review_flags drop constraint if exists review_flags_rule_check;
alter table public.review_flags add constraint review_flags_rule_check check (rule = any (array[
  'over_discount_limit', 'no_permission', 'member_disabled', 'over_refund', 'void_with_payments',
  'licence_expired', 'totals_mismatch', 'late_entry', 'cash_difference', 'expected_mismatch',
  'approval_invalid', 'payment_account_mismatch', 'over_expense_limit', 'account_not_allowed',
  'bad_reversal', 'over_payout_limit', 'clock_backdated', 'clock_future', 'no_pay_order']::text[]));

do $mig$
declare
  v_def text;
  v_old text := $a$        v_details := v_details || jsonb_build_object('limit_minor', v_limit);
      end if;
    end if;
  end if;$a$;
  v_new text := $a$        v_details := v_details || jsonb_build_object('limit_minor', v_limit);
      end if;
    end if;
    -- A member who neither manages nor views doctor earnings pays against an open pay order of that doctor.
    if v_kind = 'payout' and v_amount > 0 and not v_is_reversal
       and coalesce(v_perms ->> 'doctors.manage', '') <> 'true'
       and coalesce(v_perms ->> 'doctors.earnings', '') <> 'true'
       and not exists (select 1 from public.doctor_pay_orders o
                       where o.org_id = v_org and o.doctor_id = v_doctor and o.status = 'open'
                         and o.deleted_at is null and o.amount_minor >= v_amount) then
      v_flags := array_append(v_flags, 'no_pay_order');
    end if;
  end if;$a$;
begin
  select pg_get_functiondef('public.record_doctor_money(jsonb)'::regprocedure) into v_def;
  if position('no_pay_order' in v_def) > 0 then
    return;
  end if;
  if position(v_old in v_def) = 0 then
    raise exception 'record_doctor_money: payout-limit anchor not found';
  end if;
  execute replace(v_def, v_old, v_new);
end;
$mig$;
