-- Readiness fix (owner decision D1, 2026-12-06): who reads the clinic's money through the API follows the role's
-- permissions, which the owner sets in role settings (a role change applies at once to every member holding it:
-- members carry no permissions, every check reads roles at call time). Each money table is readable by the
-- permissions that open its screens in the app; a doctor reads only their OWN pay rows (members.doctor_id).
-- Patient and clinical tables are not changed. powersync/sync-config.yaml applies the same map to what each PC
-- downloads.
--
--   invoices, invoice_lines, invoice_voids   billing.collect, billing.issue, visits.record, billing.review, reports.view
--   payments, money_tasks                    billing.collect, billing.review, reports.view, cash.manage (payments)
--   cash_days, cash_accounts                 cash.manage, billing.collect, expenses.record, doctors.pay, reports.view
--                                            (+ settings.clinic for cash_accounts: payment method destinations)
--   cash_day_closings, cash_transfers,
--   cash_ins, cash_in_confirms               cash.manage, reports.view
--   expenses, expense_attachments            expenses.record, expenses.manage, cash.oversee, cash.manage, reports.view
--   expense_templates                        expenses.record, expenses.manage
--   doctor_money, doctor_earnings            doctors.pay, doctors.manage, reports.view (+ cash.manage for
--                                            doctor_money: drawer payouts), or the doctor's own rows
--   doctor_pay_plans, doctor_pay_rules       doctors.pay, doctors.manage, or the doctor's own plan
--   doctor_pay_orders                        doctors.pay, doctors.manage, doctors.pay_orders
--   review_flags                             billing.review; expense flags also expenses.manage; doctor money flags
--                                            also doctors.manage
--   money_holds                              billing.review (20270510010000)
-- Non-destructive: two helper functions and `alter policy` on the existing SELECT policies.

-- The clinics where the caller (active member, live session) holds any of the keys. Read once per statement.
create or replace function public.my_orgs_with_any(p_keys text[])
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.org_id
  from public.members m
  join public.roles r on r.id = m.role_id and r.org_id = m.org_id
  where m.user_id = (select auth.uid())
    and m.is_active and (select public._session_ok())
    and exists (select 1 from unnest(p_keys) k where r.permissions ->> k = 'true')
$$;
revoke execute on function public.my_orgs_with_any(text[]) from public, anon;
grant execute on function public.my_orgs_with_any(text[]) to authenticated;

-- The doctor rows the caller is (members.doctor_id), in clinics where they are an active member.
create or replace function public.my_doctor_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.doctor_id
  from public.members m
  where m.user_id = (select auth.uid())
    and m.is_active and m.doctor_id is not null and (select public._session_ok())
$$;
revoke execute on function public.my_doctor_ids() from public, anon;
grant execute on function public.my_doctor_ids() to authenticated;

alter policy invoices_select on public.invoices
  using (org_id in (select public.my_orgs_with_any(array['billing.collect', 'billing.issue', 'visits.record',
                                                         'billing.review', 'reports.view'])));
alter policy invoice_lines_select on public.invoice_lines
  using (org_id in (select public.my_orgs_with_any(array['billing.collect', 'billing.issue', 'visits.record',
                                                         'billing.review', 'reports.view'])));
alter policy invoice_voids_select on public.invoice_voids
  using (org_id in (select public.my_orgs_with_any(array['billing.collect', 'billing.issue', 'visits.record',
                                                         'billing.review', 'reports.view'])));
alter policy payments_select on public.payments
  using (org_id in (select public.my_orgs_with_any(array['billing.collect', 'billing.review', 'reports.view',
                                                         'cash.manage'])));
alter policy money_tasks_select on public.money_tasks
  using (org_id in (select public.my_orgs_with_any(array['billing.collect', 'billing.review', 'reports.view'])));
alter policy cash_days_select on public.cash_days
  using (org_id in (select public.my_orgs_with_any(array['cash.manage', 'billing.collect', 'expenses.record',
                                                         'doctors.pay', 'reports.view'])));
alter policy cash_accounts_select on public.cash_accounts
  using (org_id in (select public.my_orgs_with_any(array['cash.manage', 'billing.collect', 'expenses.record',
                                                         'doctors.pay', 'reports.view', 'settings.clinic'])));
alter policy cash_day_closings_select on public.cash_day_closings
  using (org_id in (select public.my_orgs_with_any(array['cash.manage', 'reports.view'])));
alter policy cash_transfers_select on public.cash_transfers
  using (org_id in (select public.my_orgs_with_any(array['cash.manage', 'reports.view'])));
alter policy cash_ins_select on public.cash_ins
  using (org_id in (select public.my_orgs_with_any(array['cash.manage', 'reports.view'])));
alter policy cash_in_confirms_select on public.cash_in_confirms
  using (org_id in (select public.my_orgs_with_any(array['cash.manage', 'reports.view'])));
alter policy expenses_select on public.expenses
  using (org_id in (select public.my_orgs_with_any(array['expenses.record', 'expenses.manage', 'cash.oversee',
                                                         'cash.manage', 'reports.view'])));
alter policy expense_attachments_select on public.expense_attachments
  using (org_id in (select public.my_orgs_with_any(array['expenses.record', 'expenses.manage', 'cash.oversee',
                                                         'cash.manage', 'reports.view'])));
alter policy expense_templates_select on public.expense_templates
  using (org_id in (select public.my_orgs_with_any(array['expenses.record', 'expenses.manage'])));
alter policy doctor_money_select on public.doctor_money
  using (org_id in (select public.my_orgs_with_any(array['doctors.pay', 'doctors.manage', 'reports.view',
                                                         'cash.manage']))
         or (org_id in (select public.my_org_ids()) and doctor_id in (select public.my_doctor_ids())));
alter policy doctor_earnings_select on public.doctor_earnings
  using (org_id in (select public.my_orgs_with_any(array['doctors.pay', 'doctors.manage', 'reports.view']))
         or (org_id in (select public.my_org_ids()) and doctor_id in (select public.my_doctor_ids())));
alter policy doctor_pay_plans_select on public.doctor_pay_plans
  using (org_id in (select public.my_orgs_with_any(array['doctors.pay', 'doctors.manage']))
         or (org_id in (select public.my_org_ids()) and doctor_id in (select public.my_doctor_ids())));
alter policy doctor_pay_rules_select on public.doctor_pay_rules
  using (org_id in (select public.my_orgs_with_any(array['doctors.pay', 'doctors.manage']))
         or (org_id in (select public.my_org_ids())
             and plan_id in (select p.id from public.doctor_pay_plans p
                             where p.doctor_id in (select public.my_doctor_ids()))));
alter policy doctor_pay_orders_select on public.doctor_pay_orders
  using (org_id in (select public.my_orgs_with_any(array['doctors.pay', 'doctors.manage', 'doctors.pay_orders'])));
alter policy review_flags_select on public.review_flags
  using (org_id in (select public.my_orgs_with_any(array['billing.review']))
         or (entity = 'expenses' and org_id in (select public.my_orgs_with_any(array['expenses.manage'])))
         or (entity = 'doctor_money' and org_id in (select public.my_orgs_with_any(array['doctors.manage']))));
