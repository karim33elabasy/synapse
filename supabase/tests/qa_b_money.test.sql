-- QA fix B (money): doctor-earnings visibility, own review entries, pay-order rule, wrong-PIN note RPC,
-- "decided by the same person" in the log, payment destinations for new clinics.
-- Run after 20270601010000..0300.
begin;
select plan(22);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(k text) returns uuid language sql stable as $$ select v from fx where k = $1 $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('c0000000-0000-4000-8000-00000000000a', 'qab.owner@staff.synapse.invalid'),
  ('c1000000-0000-4000-8000-0000000000c1', 'qab.cash@staff.synapse.invalid'),
  ('c2000000-0000-4000-8000-0000000000c2', 'qab.acc@staff.synapse.invalid'),
  ('c3000000-0000-4000-8000-0000000000c3', 'qab.rec@staff.synapse.invalid'),
  ('c9000000-0000-4000-8000-0000000000c9', 'qab.other@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('QA B clinic', '[{"name":"Main","code":"QB"}]'::jsonb,
  'c0000000-0000-4000-8000-00000000000a', 'Owner', 'qab.owner');
insert into fx select 'orgX', public.create_clinic('QA B other', '[{"name":"Main","code":"QX"}]'::jsonb,
  'c9000000-0000-4000-8000-0000000000c9', 'Other owner', 'qab.other');
reset request.jwt.claims;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('org'), u.uid, (select r.id from public.roles r where r.org_id = pg_temp.f('org') and r.key = u.rk),
       u.dn, u.sn
from (values ('c1000000-0000-4000-8000-0000000000c1'::uuid, 'cashier', 'Cashier', 'qab.cash'),
             ('c2000000-0000-4000-8000-0000000000c2'::uuid, 'accountant', 'Accountant', 'qab.acc'),
             ('c3000000-0000-4000-8000-0000000000c3'::uuid, 'receptionist', 'Reception', 'qab.rec')) u(uid, rk, dn, sn);
insert into fx select 'branch', id from public.branches where org_id = pg_temp.f('org');
insert into fx select 'owner', id from public.members where sign_in_name = 'qab.owner';
insert into fx select 'cashier', id from public.members where sign_in_name = 'qab.cash';
insert into fx select 'acc', id from public.members where sign_in_name = 'qab.acc';
insert into fx select 'rec', id from public.members where sign_in_name = 'qab.rec';
insert into fx select k, gen_random_uuid() from unnest(array['device', 'drawer', 'dept', 'doc', 'day', 'm1', 'm2', 'm3',
  'e1', 'ev1', 'ev2']) k;

insert into public.devices (id, org_id, branch_id, name, code)
values (pg_temp.f('device'), pg_temp.f('org'), pg_temp.f('branch'), 'PC', 'QBA');
insert into public.cash_accounts (id, org_id, branch_id, kind, device_id)
values (pg_temp.f('drawer'), pg_temp.f('org'), pg_temp.f('branch'), 'drawer', pg_temp.f('device'));
insert into public.departments (id, org_id, name) values (pg_temp.f('dept'), pg_temp.f('org'), 'Dental');
insert into public.doctors (id, org_id, name, department_id)
values (pg_temp.f('doc'), pg_temp.f('org'), 'Dr QB', pg_temp.f('dept'));
-- An owner-account (non-drawer) payout and an earnings row exist before anyone looks.
insert into public.cash_accounts (id, org_id, branch_id, kind) values (gen_random_uuid(), pg_temp.f('org'),
  pg_temp.f('branch'), 'safe');
insert into public.doctor_earnings (id, org_id, doctor_id, branch_id, earned_on, source, source_id, role, base_minor,
  cost_minor, fee_minor, discount_minor, rule_source, rate_kind, rate_value, share_minor, created_by)
values (pg_temp.f('e1'), pg_temp.f('org'), pg_temp.f('doc'), pg_temp.f('branch'), current_date, 'shift',
        gen_random_uuid(), 'doctor', 0, 0, 0, 0, 'shift', 'amount', 30000, 30000, pg_temp.f('owner'));

create function pg_temp.dm(p_id uuid, p_amount bigint, p_by uuid) returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', pg_temp.f('org'), 'doctor_id', pg_temp.f('doc'),
    'branch_id', pg_temp.f('branch'), 'kind', 'payout', 'amount_minor', p_amount, 'withholding_minor', 0,
    'currency', 'EGP', 'account_id', pg_temp.f('drawer'), 'cash_day_id', pg_temp.f('day'),
    'device_id', pg_temp.f('device'), 'instalments', 1, 'paid_at', current_date, 'created_by', p_by,
    'created_at', now()) $$;
grant execute on function pg_temp.dm(uuid, bigint, uuid) to public;
create function pg_temp.flags(p_id uuid) returns text[] language sql stable security definer as $$
  select coalesce(array_agg(rule order by rule), '{}') from public.review_flags where entity_id = p_id $$;
grant execute on function pg_temp.flags(uuid) to public;

set local role authenticated;
set local request.jwt.claims to '{"sub":"c0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select public.record_money('cash_days', jsonb_build_object('id', pg_temp.f('day'), 'org_id', pg_temp.f('org'),
  'branch_id', pg_temp.f('branch'), 'cash_account_id', pg_temp.f('drawer'), 'device_id', pg_temp.f('device'),
  'business_date', current_date, 'opening_minor', 0, 'opened_by', pg_temp.f('owner'), 'opened_at', now(),
  'created_by', pg_temp.f('owner'), 'updated_by', pg_temp.f('owner')));
-- A non-drawer payout by the owner (not on a cash day), and a drawer payout against no pay order by the cashier.
reset role;
insert into public.doctor_money (id, org_id, doctor_id, branch_id, kind, amount_minor, currency, account_id, paid_at,
                                 created_by)
select pg_temp.f('m3'), pg_temp.f('org'), pg_temp.f('doc'), pg_temp.f('branch'), 'payout', 5000, 'EGP', a.id,
       current_date, pg_temp.f('owner')
from public.cash_accounts a where a.org_id = pg_temp.f('org') and a.kind = 'safe';
set local role authenticated;

-- 1. A cashier payout with no open pay order is kept and flagged no_pay_order.
set local request.jwt.claims to '{"sub":"c1000000-0000-4000-8000-0000000000c1","role":"authenticated"}';
select public.record_doctor_money(pg_temp.dm(pg_temp.f('m1'), 10000, pg_temp.f('cashier')));
select is(pg_temp.flags(pg_temp.f('m1')), array['no_pay_order'], '1: a cashier payout with no pay order is flagged no_pay_order');

-- 2. With an open pay order for that doctor (amount covers it) the same payout has no flag.
reset role;
set local request.jwt.claims to '{"role":"service_role"}';
insert into public.doctor_pay_orders (id, org_id, branch_id, doctor_id, kind, period_from, period_to, amount_minor,
                                      assign_to)
values (gen_random_uuid(), pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('doc'), 'manual', current_date - 5,
        current_date, 50000, 'branch');
set local role authenticated;
set local request.jwt.claims to '{"sub":"c1000000-0000-4000-8000-0000000000c1","role":"authenticated"}';
select is(public.record_doctor_money(pg_temp.dm(pg_temp.f('m2'), 20000, pg_temp.f('cashier'))) -> 'flags', '[]'::jsonb,
  '2: against an open pay order there is no flag');
-- A payout above the order is flagged again.
select public.record_doctor_money(pg_temp.dm(gen_random_uuid(), 60000, pg_temp.f('cashier')));
select is(pg_temp.flags((select id from public.doctor_money where amount_minor = 60000)), array['no_pay_order'],
  '3: a payout above the order is flagged again');

-- 4. The cashier reads the drawer payouts but no earnings rows and no non-drawer payout.
select is((select count(*)::int from public.doctor_earnings), 0, '4: a cashier does not read doctors'' earnings');
select is((select count(*)::int from public.doctor_money where id = pg_temp.f('m3')), 0,
  '5: a cashier does not read a payout from a safe/bank account');
select is((select count(*)::int from public.doctor_money where cash_day_id is not null), 3,
  '5: the drawer payouts of the cash day stay readable (needed for the drawer count)');

-- 6. The cashier reads the review entries of their own operations only (read only).
select is((select count(*)::int from public.review_flags where rule = 'no_pay_order'), 1 + 1,
  '6: the cashier sees their own flags (the first payout and the one above the order)');
select is((select count(*)::int from public.review_flags where details ->> 'member_id' <> pg_temp.f('cashier')::text), 0,
  '6: and nobody else''s');
select throws_ok($$ select public.decide_review_flag((select id from public.review_flags limit 1), 'accepted') $$,
  'P0001', 'not_allowed', '7: but cannot decide');

-- 8. Reception (no doctors.pay by default) reads no earnings and no doctor money.
set local request.jwt.claims to '{"sub":"c3000000-0000-4000-8000-0000000000c3","role":"authenticated"}';
select is((select count(*)::int from public.doctor_earnings)
          + (select count(*)::int from public.doctor_money where cash_day_id is null), 0,
  '8: reception reads no doctor earnings and no money row outside the drawer');
-- 9. The accountant (doctors.earnings) reads everything.
set local request.jwt.claims to '{"sub":"c2000000-0000-4000-8000-0000000000c2","role":"authenticated"}';
select is((select count(*)::int from public.doctor_earnings), 1, '9: the accountant reads earnings');
select cmp_ok((select count(*)::int from public.doctor_money), '>=', 4, '9: and every money row');

-- 10. A wrong-PIN note about another member is recorded as the session member.
set local request.jwt.claims to '{"sub":"c1000000-0000-4000-8000-0000000000c1","role":"authenticated"}';
select lives_ok(format($$ select public.record_security_event(jsonb_build_object('id', %L, 'org_id', %L,
  'member_id', %L, 'device_id', %L, 'kind', 'pin_wrong', 'details', jsonb_build_object('n', 1),
  'device_time', now())) $$, pg_temp.f('ev1'), pg_temp.f('org'), pg_temp.f('owner'), pg_temp.f('device')),
  '10: a note about another member is accepted');
reset role;
select is((select created_by from public.security_events where id = pg_temp.f('ev1')), pg_temp.f('cashier'),
  '11: the actor is the session member');
select is((select member_id from public.security_events where id = pg_temp.f('ev1')), pg_temp.f('owner'),
  '11: the subject is the PIN''s owner');
set local role authenticated;
set local request.jwt.claims to '{"sub":"c1000000-0000-4000-8000-0000000000c1","role":"authenticated"}';
select throws_ok(format($$ select public.record_security_event(jsonb_build_object('id', %L, 'org_id', %L,
  'member_id', %L, 'kind', 'password_unlocked')) $$, pg_temp.f('ev2'), pg_temp.f('org'), pg_temp.f('owner')),
  'P0001', 'bad_row', '12: a kind the app does not write is refused');
set local request.jwt.claims to '{"sub":"c9000000-0000-4000-8000-0000000000c9","role":"authenticated"}';
select throws_ok(format($$ select public.record_security_event(jsonb_build_object('id', %L, 'org_id', %L,
  'member_id', %L, 'kind', 'pin_wrong')) $$, pg_temp.f('ev2'), pg_temp.f('org'), pg_temp.f('owner')),
  'P0001', 'not_allowed', '13: another clinic cannot write into this one');
reset role;

-- 14. The owner deciding their own entry is logged as the same person.
insert into public.review_flags (org_id, entity, entity_id, rule, details)
values (pg_temp.f('org'), 'doctor_money', pg_temp.f('m3'), 'over_payout_limit',
        jsonb_build_object('member_id', pg_temp.f('owner')));
set local role authenticated;
set local request.jwt.claims to '{"sub":"c0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select is((public.decide_review_flag((select id from public.review_flags where entity_id = pg_temp.f('m3')
                                      and rule = 'over_payout_limit'), 'accepted') ->> 'same_person')::boolean, true,
  '14: the owner''s own decision says same_person');
reset role;
select is((select (a.diff ->> 'same_person')::boolean from public.audit_log a
           where a.entity = 'review_flags' and a.action = 'review_accepted' and a.org_id = pg_temp.f('org')
           order by a.created_at desc limit 1), true, '15: and the audit row keeps it');

-- 16. A new clinic's non-cash methods all have a destination.
select is((select count(*)::int from public.payment_methods m where m.org_id = pg_temp.f('org') and m.kind <> 'cash'
           and m.dest_account_id is null), 0, '16: every non-cash method of a new clinic has a destination');
-- 17. Seeding again changes nothing; a method the owner already pointed somewhere keeps its account.
update public.payment_methods m set dest_account_id = null
 where m.org_id = pg_temp.f('org') and m.code = 'card';
select public.seed_payment_destinations(pg_temp.f('org'));
select public.seed_payment_destinations(pg_temp.f('org'));
select is((select count(*)::int from public.cash_accounts a where a.org_id = pg_temp.f('org')
           and a.name_i18n ->> 'en' = 'Card machine (bank)'), 1, '17: running the seed again makes no second account');
select is((select (a.name_i18n ->> 'en') from public.payment_methods m
           join public.cash_accounts a on a.id = m.dest_account_id
           where m.org_id = pg_temp.f('org') and m.code = 'card'), 'Card machine (bank)',
  '18: a method with no destination gets its account');
select * from finish();
rollback;
