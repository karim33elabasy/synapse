-- Slice 015 T066: doctor pay (contracts/server-contract.md "pgTAP"): the 9 cases.
-- A broken rule keeps the money row and flags it; only a malformed row is refused.
begin;
select plan(23);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create temp table nums (k text primary key, v bigint);
grant all on nums to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('a1000000-0000-4000-8000-0000000000a1', 'recep.a@staff.synapse.invalid'),
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.b@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
insert into fx select 'orgB', public.create_clinic('Clinic B', '[{"name":"Main","code":"BB"}]'::jsonb,
  'b0000000-0000-4000-8000-00000000000b', 'Owner B', 'pgtap.b');
reset request.jwt.claims;

create function pg_temp.f(k text) returns uuid language sql stable as $$ select v from fx where k = $1 $$;
grant execute on function pg_temp.f(text) to public;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('orgA'), 'a1000000-0000-4000-8000-0000000000a1',
       (select r.id from public.roles r where r.org_id = pg_temp.f('orgA') and r.key = 'receptionist'), 'Recep A', 'recep.a';
insert into fx select 'branchA', id from public.branches where org_id = pg_temp.f('orgA');
insert into fx select 'branchB', id from public.branches where org_id = pg_temp.f('orgB');
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'ownerB', id from public.members where sign_in_name = 'pgtap.b';
insert into fx select 'recepA', id from public.members where sign_in_name = 'recep.a';

-- The receptionist may hand over at most 1,000 per payout. Reception ships without doctors.pay (QA fix B);
-- this clinic's owner turned it on, and a pay order of 2,000 for Dr A is open (a member who cannot see doctors'
-- earnings pays against a pay order).
update public.roles set limits = limits || '{"max_doctor_payout_minor": 100000}'::jsonb,
                        permissions = permissions || '{"doctors.pay": true}'::jsonb
where org_id = pg_temp.f('orgA') and key = 'receptionist';

insert into fx select k, gen_random_uuid()
from unnest(array['deviceA', 'drawerA', 'deptA', 'docA', 'd1', 'd2', 'm1', 'm2', 'm3', 'm4', 'm5', 'm6', 'appr',
                  'pl1', 'pl2', 'ru1', 's1', 's2', 'e1', 'e2', 'e3', 'cB', 'invB', 'lineB']) k;

insert into public.devices (id, org_id, branch_id, name, code)
values (pg_temp.f('deviceA'), pg_temp.f('orgA'), pg_temp.f('branchA'), 'PC Test', 'PCA');
insert into public.cash_accounts (id, org_id, branch_id, kind, device_id)
values (pg_temp.f('drawerA'), pg_temp.f('orgA'), pg_temp.f('branchA'), 'drawer', pg_temp.f('deviceA'));
insert into public.departments (id, org_id, name) values (pg_temp.f('deptA'), pg_temp.f('orgA'), 'Dental A');
insert into public.doctors (id, org_id, name, department_id)
values (pg_temp.f('docA'), pg_temp.f('orgA'), 'Dr A', pg_temp.f('deptA'));
insert into public.doctor_pay_orders (id, org_id, branch_id, doctor_id, kind, period_from, period_to, amount_minor, assign_to)
values (gen_random_uuid(), pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('docA'), 'manual', current_date - 30,
        current_date, 200000, 'branch');

-- Dr A is absent all day today.
insert into public.doctor_day_status (id, org_id, branch_id, doctor_id, date, status, reason_code)
values (gen_random_uuid(), pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('docA'), current_date, 'absent', 'sick');

-- An approved doctor_advance approval of 500 for m3 (decided by the Owner).
insert into public.approvals (id, org_id, branch_id, kind, entity, entity_id, requested_by, amount_minor, reason,
                              status, decided_by, decided_at, expires_on)
values (pg_temp.f('appr'), pg_temp.f('orgA'), pg_temp.f('branchA'), 'doctor_advance', 'doctor_money', pg_temp.f('m3'),
        pg_temp.f('recepA'), 50000, 'advance for rent', 'approved', pg_temp.f('ownerA'), now(), current_date + 1);

-- Another clinic's invoice line (Clinic B).
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
values (pg_temp.f('cB'), pg_temp.f('orgB'), 'BB-1', 'Patient B', '+201000000009', pg_temp.f('ownerB'), pg_temp.f('ownerB'));
insert into public.invoices (id, org_id, number, contact_id, branch_id, currency, subtotal_minor, total_minor, line_count,
                             issued_at, issued_by)
values (pg_temp.f('invB'), pg_temp.f('orgB'), 'BB-B-I000001', pg_temp.f('cB'), pg_temp.f('branchB'), 'EGP', 10000, 10000,
        1, now(), pg_temp.f('ownerB'));
insert into public.invoice_lines (id, org_id, invoice_id, description, qty, unit_price_minor, price_source, total_minor, sort)
values (pg_temp.f('lineB'), pg_temp.f('orgB'), pg_temp.f('invB'), 'Consultation', 1, 10000, 'rule', 10000, 1);

-- One doctor_money row as the PC uploads it.
create function pg_temp.dm(p_id uuid, p_kind text, p_amount bigint, p_by uuid, p_day text default 'd1',
                           p_withholding bigint default 0, p_approval uuid default null)
returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', pg_temp.f('orgA'), 'doctor_id', pg_temp.f('docA'),
    'branch_id', pg_temp.f('branchA'), 'kind', p_kind, 'amount_minor', p_amount, 'withholding_minor', p_withholding,
    'currency', 'EGP', 'account_id', pg_temp.f('drawerA'), 'cash_day_id', pg_temp.f(p_day),
    'device_id', pg_temp.f('deviceA'), 'instalments', 1, 'paid_at', current_date, 'created_by', p_by,
    'created_at', now(), 'approval_id', p_approval)
$$;
grant execute on function pg_temp.dm(uuid, text, bigint, uuid, text, bigint, uuid) to public;
-- Reads the flags the server raised whatever the caller's role (readiness D1: review_flags are visible only to
-- reviewers since 2026-12-06).
create function pg_temp.flags(p_id uuid) returns text[] language sql stable security definer as $$
  select coalesce(array_agg(rule order by rule), '{}') from public.review_flags where entity_id = p_id $$;
grant execute on function pg_temp.flags(uuid) to public;
-- One earnings row for the shift mark s2 (yesterday).
create function pg_temp.earn(p_id uuid, p_role text, p_line uuid default null) returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', pg_temp.f('orgA'), 'doctor_id', pg_temp.f('docA'),
    'branch_id', pg_temp.f('branchA'), 'earned_on', current_date - 1, 'source', 'shift', 'source_id', pg_temp.f('s2'),
    'invoice_line_id', p_line, 'role', p_role, 'base_minor', 0, 'cost_minor', 0, 'fee_minor', 0, 'discount_minor', 0,
    'rule_source', 'shift', 'rate_kind', 'amount', 'rate_value', 30000, 'plan_id', pg_temp.f('pl2'),
    'share_minor', 30000, 'created_by', pg_temp.f('recepA'), 'created_at', now(), 'device_id', pg_temp.f('deviceA'))
$$;
grant execute on function pg_temp.earn(uuid, text, uuid) to public;

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
-- d1 stays open; d2 is opened and closed.
select public.record_money('cash_days', jsonb_build_object('id', pg_temp.f('d1'), 'org_id', pg_temp.f('orgA'),
  'branch_id', pg_temp.f('branchA'), 'cash_account_id', pg_temp.f('drawerA'), 'device_id', pg_temp.f('deviceA'),
  'business_date', current_date, 'opening_minor', 0, 'opened_by', pg_temp.f('ownerA'), 'opened_at', now(),
  'created_by', pg_temp.f('ownerA'), 'updated_by', pg_temp.f('ownerA')));
select public.record_money('cash_days', jsonb_build_object('id', pg_temp.f('d2'), 'org_id', pg_temp.f('orgA'),
  'branch_id', pg_temp.f('branchA'), 'cash_account_id', pg_temp.f('drawerA'), 'device_id', pg_temp.f('deviceA'),
  'business_date', current_date - 1, 'opening_minor', 0, 'opened_by', pg_temp.f('ownerA'), 'opened_at', now(),
  'created_by', pg_temp.f('ownerA'), 'updated_by', pg_temp.f('ownerA')));
select public.record_money('cash_day_closings', jsonb_build_object('id', gen_random_uuid(), 'org_id', pg_temp.f('orgA'),
  'cash_day_id', pg_temp.f('d2'), 'counted_minor', 0, 'expected_minor', 0, 'difference_minor', 0,
  'closed_by', pg_temp.f('ownerA'), 'closed_at', now(), 'created_by', pg_temp.f('ownerA'), 'updated_by', pg_temp.f('ownerA')));

-- 1. A receptionist's drawer payout is kept with no flags; the same id again does nothing.
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select is(public.record_doctor_money(pg_temp.dm(pg_temp.f('m1'), 'payout', 20000, pg_temp.f('recepA'))) -> 'flags',
  '[]'::jsonb, '1: a receptionist''s drawer payout has no flags');
select is((public.record_doctor_money(pg_temp.dm(pg_temp.f('m1'), 'payout', 20000, pg_temp.f('recepA'))) ->> 'duplicate')::boolean,
  true, '1: the second upload of the same id is a duplicate');
select is((select count(*) from public.doctor_money where id = pg_temp.f('m1'))::int, 1, '1: one row');

-- 2. An advance without doctors.manage: kept and flagged; with an approved doctor_advance approval: no flags.
select public.record_doctor_money(pg_temp.dm(pg_temp.f('m2'), 'advance', 30000, pg_temp.f('recepA')));
select is(pg_temp.flags(pg_temp.f('m2')), array['no_permission'], '2: an advance with no approval is flagged no_permission');
select is(public.record_doctor_money(pg_temp.dm(pg_temp.f('m3'), 'advance', 30000, pg_temp.f('recepA'),
                                                p_approval => pg_temp.f('appr'))) -> 'flags',
  '[]'::jsonb, '2: an advance with an approved doctor_advance approval has no flags');

-- 3. A payout above max_doctor_payout_minor (1,000).
select public.record_doctor_money(pg_temp.dm(pg_temp.f('m4'), 'payout', 150000, pg_temp.f('recepA')));
select is(pg_temp.flags(pg_temp.f('m4')), array['over_payout_limit'], '3: a payout above the limit is flagged over_payout_limit');

-- 4. A payout on a closed cash day.
select public.record_doctor_money(pg_temp.dm(pg_temp.f('m5'), 'payout', 10000, pg_temp.f('recepA'), 'd2'));
select is(pg_temp.flags(pg_temp.f('m5')), array['late_entry'], '4: a payout on a closed day is flagged late_entry');

-- 5. Expected cash drops by the payout minus its withholding (1,000 paid, 50 withheld: 950 left the drawer).
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
insert into nums select 'before', expected_minor from public.v_cash_day where cash_day_id = pg_temp.f('d1');
select public.record_doctor_money(pg_temp.dm(pg_temp.f('m6'), 'payout', 100000, pg_temp.f('ownerA'), 'd1', 5000));
select is((select v from nums where k = 'before')
          - (select expected_minor from public.v_cash_day where cash_day_id = pg_temp.f('d1')),
  95000::bigint, '5: expected cash drops by the payout minus its withholding');

-- 6. A plan version dated on or before the last payout (today) is refused; a later one is kept.
select throws_ok($$ select public.merge_row('doctor_pay_plans', pg_temp.f('pl1'), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgA'), 'doctor_id', pg_temp.f('docA'), 'valid_from', current_date, 'preset', 'percent',
  'share_kind', 'percent', 'share_value', 4000), now()) $$,
  'P0001', 'plan_period_paid', '6: a plan dated on the last payout day is refused');
select lives_ok($$ select public.merge_row('doctor_pay_plans', pg_temp.f('pl2'), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgA'), 'doctor_id', pg_temp.f('docA'), 'valid_from', current_date + 1, 'preset', 'percent',
  'share_kind', 'percent', 'share_value', 4000), now()) $$,
  '6: a plan dated after the last payout is kept');
select lives_ok($$ select public.merge_row('doctor_pay_rules', pg_temp.f('ru1'), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgA'), 'plan_id', pg_temp.f('pl2'), 'scope', 'category', 'target_id', pg_temp.f('deptA'),
  'share_kind', 'percent', 'share_value', 5000), now()) $$,
  '6: a category rule on that plan is kept');

-- 7. A shift mark on an absent day is refused; the same mark twice (same id) is one row.
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok($$ select public.merge_row('doctor_shifts_worked', pg_temp.f('s1'), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgA'), 'doctor_id', pg_temp.f('docA'), 'branch_id', pg_temp.f('branchA'),
  'date', current_date, 'how', 'manual'), now()) $$,
  'P0001', 'invalid_value', '7: a shift mark on an absent day is refused');
select lives_ok($$ select public.merge_row('doctor_shifts_worked', pg_temp.f('s2'), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgA'), 'doctor_id', pg_temp.f('docA'), 'branch_id', pg_temp.f('branchA'),
  'date', current_date - 1, 'how', 'manual'), now()) $$,
  '7: a shift mark on a working day is kept');
select lives_ok($$ select public.merge_row('doctor_shifts_worked', pg_temp.f('s2'), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgA'), 'doctor_id', pg_temp.f('docA'), 'branch_id', pg_temp.f('branchA'),
  'date', current_date - 1, 'how', 'first_patient'), now()) $$,
  '7: the same mark again is accepted');
select is((select count(*) from public.doctor_shifts_worked where doctor_id = pg_temp.f('docA'))::int, 1,
  '7: the same shift marked twice is one row');

-- 8. Earnings: the same batch twice makes one set of rows; another clinic's line is bad_row.
select is(jsonb_array_length(public.record_doctor_earnings(jsonb_build_array(
  pg_temp.earn(pg_temp.f('e1'), 'doctor'), pg_temp.earn(pg_temp.f('e2'), 'assistant'))) -> 'ids'), 2,
  '8: the first batch inserts both rows');
select is(jsonb_array_length(public.record_doctor_earnings(jsonb_build_array(
  pg_temp.earn(pg_temp.f('e1'), 'doctor'), pg_temp.earn(pg_temp.f('e2'), 'assistant'))) -> 'duplicates'), 2,
  '8: the same batch again is two duplicates');
-- QA fix B (F17): the receptionist (doctors.pay, no doctors.earnings) does not read doctors' earnings rows.
select is((select count(*) from public.doctor_earnings where source_id = pg_temp.f('s2'))::int, 0,
  '8: a member without doctors.earnings does not see earnings rows');
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select is((select count(*) from public.doctor_earnings where source_id = pg_temp.f('s2'))::int, 2,
  '8: one set of rows (the owner reads them)');
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok($$ select public.record_doctor_earnings(jsonb_build_array(
  pg_temp.earn(pg_temp.f('e3'), 'doctor', pg_temp.f('lineB')))) $$,
  'P0001', 'bad_row', '8: a row naming another clinic''s invoice line is bad_row');

-- 9. Another clinic reads none of the five tables; merge_row on a plan without doctors.manage is not_allowed.
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select ok((select count(*) from public.doctor_pay_plans) > 0 and (select count(*) from public.doctor_pay_rules) > 0
          and (select count(*) from public.doctor_shifts_worked) > 0 and (select count(*) from public.doctor_earnings) > 0
          and (select count(*) from public.doctor_money) > 0, '9: Clinic A reads its rows in all five tables');
set local request.jwt.claims to '{"sub":"b0000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select is(((select count(*) from public.doctor_pay_plans) + (select count(*) from public.doctor_pay_rules)
           + (select count(*) from public.doctor_shifts_worked) + (select count(*) from public.doctor_earnings)
           + (select count(*) from public.doctor_money))::int, 0,
  '9: a member of another clinic reads none of the five tables');
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok($$ select public.merge_row('doctor_pay_plans', gen_random_uuid(), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgA'), 'doctor_id', pg_temp.f('docA'), 'valid_from', current_date + 30,
  'preset', 'none'), now()) $$,
  'P0001', 'not_allowed', '9: a receptionist cannot write a pay plan');

select * from finish();
rollback;
