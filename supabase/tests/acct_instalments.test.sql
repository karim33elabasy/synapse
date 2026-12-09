-- specs/032 §D: instalment plans. Totals invariant (server), allocation oldest due first, overdue, a refund and a
-- void re-open / stop instalments, who may write and read; and the round-2 guard: an expense paying a vendor's
-- bills never names a doctor or a patient's service.
begin;
select plan(24);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('b0000000-0000-4000-8000-00000000000b', 'inst.owner@staff.synapse.invalid'),
  ('b1000000-0000-4000-8000-0000000000b1', 'inst.recep@staff.synapse.invalid'),
  ('b2000000-0000-4000-8000-0000000000b2', 'inst.acct@staff.synapse.invalid'),
  ('b3000000-0000-4000-8000-0000000000b3', 'inst.doc@staff.synapse.invalid'),
  ('c0000000-0000-4000-8000-00000000000c', 'inst.other@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Inst A', '[{"name":"Main","code":"IA"}]'::jsonb,
  'b0000000-0000-4000-8000-00000000000b', 'Owner A', 'inst.owner');
insert into fx select 'orgB', public.create_clinic('Inst B', '[{"name":"Main","code":"IB"}]'::jsonb,
  'c0000000-0000-4000-8000-00000000000c', 'Owner B', 'inst.other');
reset request.jwt.claims;

insert into fx select 'branchA', id from public.branches where org_id = pg_temp.f('orgA');
insert into fx select 'ownerA', id from public.members where sign_in_name = 'inst.owner';
insert into fx select 'cashM', id from public.payment_methods where org_id = pg_temp.f('orgA') and code = 'cash';
insert into fx values ('c1', gen_random_uuid()), ('inv1', gen_random_uuid()), ('pay1', gen_random_uuid()),
  ('ref1', gen_random_uuid()), ('s1', gen_random_uuid()), ('s2', gen_random_uuid()), ('plan1', gen_random_uuid()),
  ('s3', gen_random_uuid()), ('drA', gen_random_uuid()), ('deptA', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.f('deptA'), pg_temp.f('orgA'), 'Dental');
insert into public.doctors (id, org_id, name, department_id) values
  (pg_temp.f('drA'), pg_temp.f('orgA'), 'Dr A', pg_temp.f('deptA'));
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('orgA'), u.id::uuid, (select r.id from public.roles r where r.org_id = pg_temp.f('orgA') and r.key = u.k),
       u.n, u.n
from (values ('b1000000-0000-4000-8000-0000000000b1', 'receptionist', 'inst.recep'),
             ('b2000000-0000-4000-8000-0000000000b2', 'accountant', 'inst.acct'),
             ('b3000000-0000-4000-8000-0000000000b3', 'doctor', 'inst.doc')) as u(id, k, n);
insert into fx select sign_in_name, id from public.members
  where org_id = pg_temp.f('orgA') and sign_in_name in ('inst.recep', 'inst.acct', 'inst.doc');
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
values (pg_temp.f('c1'), pg_temp.f('orgA'), 'IA-1', 'Ortho patient', '+201000000091', pg_temp.f('ownerA'),
        pg_temp.f('ownerA'));
insert into public.treatment_plans (id, org_id, contact_id, doctor_id, title, status)
values (pg_temp.f('plan1'), pg_temp.f('orgA'), pg_temp.f('c1'), pg_temp.f('drA'), 'Braces', 'accepted');

create function pg_temp.as_user(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true)
$$;
grant execute on function pg_temp.as_user(uuid) to public;
-- An agreement of 120.00: 30.00 down on 2027-01-01, then 3 x 30.00 monthly.
create function pg_temp.sched(p_id uuid, p_by uuid, p_inv uuid, p_plan uuid, p_total bigint, p_last bigint)
returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', pg_temp.f('orgA'), 'contact_id', pg_temp.f('c1'),
    'invoice_id', p_inv, 'treatment_plan_id', p_plan, 'total_minor', p_total, 'created_by', p_by, 'updated_by', p_by,
    'instalments', jsonb_build_array(
      jsonb_build_object('seq', 0, 'due_on', '2027-01-01', 'amount_minor', 3000),
      jsonb_build_object('seq', 1, 'due_on', '2027-02-01', 'amount_minor', 3000),
      jsonb_build_object('seq', 2, 'due_on', '2027-03-01', 'amount_minor', 3000),
      jsonb_build_object('seq', 3, 'due_on', '2027-04-01', 'amount_minor', p_last)))
$$;
grant execute on function pg_temp.sched(uuid, uuid, uuid, uuid, bigint, bigint) to public;
create function pg_temp.st(p_id uuid, p_on date) returns text language sql stable as $$
  select string_agg(status || ':' || paid_minor, ',' order by due_on, seq) from public.payment_schedule_lines(p_id, p_on)
$$;
grant execute on function pg_temp.st(uuid, date) to public;

set local role authenticated;
select pg_temp.as_user('b0000000-0000-4000-8000-00000000000b');
select public.record_money('invoices', jsonb_build_object('id', pg_temp.f('inv1'), 'org_id', pg_temp.f('orgA'),
  'number', 'IA-A-I000001', 'contact_id', pg_temp.f('c1'), 'branch_id', pg_temp.f('branchA'), 'currency', 'EGP',
  'subtotal_minor', 12000, 'line_discount_minor', 0, 'invoice_discount_minor', 0, 'total_minor', 12000,
  'line_count', 1, 'issued_at', now(), 'issued_by', pg_temp.f('ownerA'), 'created_by', pg_temp.f('ownerA'),
  'updated_by', pg_temp.f('ownerA')));

-- Totals invariant.
select throws_ok(format('select public.save_payment_schedule(%L::jsonb)',
  pg_temp.sched(pg_temp.f('s1'), pg_temp.f('ownerA'), pg_temp.f('inv1'), null, 12000, 2000)),
  'P0001', 'bad_schedule', '1. instalments that do not add up to the total are refused');
select throws_ok(format('select public.save_payment_schedule(%L::jsonb)',
  pg_temp.sched(pg_temp.f('s1'), pg_temp.f('ownerA'), pg_temp.f('inv1'), null, 11000, 2000)),
  'P0001', 'bad_schedule', '2. an agreement on an invoice must have the invoice''s total');
select throws_ok(format('select public.save_payment_schedule(%L::jsonb)',
  pg_temp.sched(pg_temp.f('s1'), pg_temp.f('ownerA'), null, null, 12000, 3000)),
  'P0001', 'bad_schedule', '3. an agreement names an invoice or a treatment plan');
select throws_ok(format('select public.save_payment_schedule(%L::jsonb)',
  jsonb_set(pg_temp.sched(pg_temp.f('s1'), pg_temp.f('ownerA'), pg_temp.f('inv1'), null, 12000, 3000),
            '{instalments,1,amount_minor}', '30.5')),
  'P0001', 'bad_schedule', '4. amounts are whole piastres');

-- Who may write.
select pg_temp.as_user('b3000000-0000-4000-8000-0000000000b3');
select throws_ok(format('select public.save_payment_schedule(%L::jsonb)',
  pg_temp.sched(pg_temp.f('s1'), pg_temp.f('inst.doc'), pg_temp.f('inv1'), null, 12000, 3000)),
  'P0001', 'not_allowed', '5. a doctor (no billing.collect / billing.issue) cannot make an agreement');
select pg_temp.as_user('b2000000-0000-4000-8000-0000000000b2');
select throws_ok(format('select public.save_payment_schedule(%L::jsonb)',
  pg_temp.sched(pg_temp.f('s1'), pg_temp.f('inst.acct'), pg_temp.f('inv1'), null, 12000, 3000)),
  'P0001', 'not_allowed', '6. the accountant (reports only) cannot either');
select throws_ok(format('select public.save_payment_schedule(%L::jsonb)',
  pg_temp.sched(pg_temp.f('s1'), pg_temp.f('ownerA'), pg_temp.f('inv1'), null, 12000, 3000)),
  'P0001', 'not_author', '7. nobody writes in another member''s name');
select pg_temp.as_user('b1000000-0000-4000-8000-0000000000b1');
select lives_ok(format('select public.save_payment_schedule(%L::jsonb)',
  pg_temp.sched(pg_temp.f('s1'), pg_temp.f('inst.recep'), pg_temp.f('inv1'), pg_temp.f('plan1'), 12000, 3000)),
  '8. reception makes the agreement on the invoice and the plan');
select is((select currency from public.payment_schedules where id = pg_temp.f('s1')), 'EGP',
  '9. the clinic currency is set by the server');
select throws_ok(format('select public.save_payment_schedule(%L::jsonb)',
  pg_temp.sched(pg_temp.f('s2'), pg_temp.f('inst.recep'), pg_temp.f('inv1'), null, 12000, 3000)),
  'P0001', 'bad_schedule', '10. one live agreement per invoice');

-- Allocation, oldest due first.
select is(pg_temp.st(pg_temp.f('s1'), '2026-12-31'), 'due:0,due:0,due:0,due:0', '11. nothing paid, nothing due yet');
select is(pg_temp.st(pg_temp.f('s1'), '2027-01-02'), 'overdue:0,due:0,due:0,due:0', '12. the down payment is overdue');
select public.record_money('payments', jsonb_build_object('id', pg_temp.f('pay1'), 'org_id', pg_temp.f('orgA'),
  'receipt_no', 'IA-A-R000001', 'group_id', gen_random_uuid(), 'kind', 'payment', 'contact_id', pg_temp.f('c1'),
  'branch_id', pg_temp.f('branchA'), 'invoice_id', pg_temp.f('inv1'), 'payment_method_id', pg_temp.f('cashM'),
  'amount_minor', 4500, 'currency', 'EGP', 'received_by', pg_temp.f('inst.recep'), 'paid_at', now(),
  'created_by', pg_temp.f('inst.recep'), 'updated_by', pg_temp.f('inst.recep')));
select is(pg_temp.st(pg_temp.f('s1'), '2027-01-15'), 'paid:3000,partly_paid:1500,due:0,due:0',
  '13. an ordinary payment of 45.00 pays the down payment and half the next');
select is(pg_temp.st(pg_temp.f('s1'), '2027-02-02'), 'paid:3000,overdue:1500,due:0,due:0',
  '14. past its date, the half-paid instalment is overdue');

-- A refund re-opens; edits keep the invariant.
select pg_temp.as_user('b0000000-0000-4000-8000-00000000000b');
select public.record_money('payments', jsonb_build_object('id', pg_temp.f('ref1'), 'org_id', pg_temp.f('orgA'),
  'receipt_no', 'IA-A-R000002', 'group_id', gen_random_uuid(), 'kind', 'refund', 'contact_id', pg_temp.f('c1'),
  'branch_id', pg_temp.f('branchA'), 'invoice_id', pg_temp.f('inv1'), 'reverses_payment_id', pg_temp.f('pay1'),
  'payment_method_id', pg_temp.f('cashM'), 'amount_minor', -2000, 'currency', 'EGP', 'reason_code', 'overcharged',
  'received_by', pg_temp.f('ownerA'), 'paid_at', now(), 'created_by', pg_temp.f('ownerA'),
  'updated_by', pg_temp.f('ownerA')));
select is(pg_temp.st(pg_temp.f('s1'), '2027-01-15'), 'overdue:2500,due:0,due:0,due:0',
  '15. a refund of 20.00 re-opens the instalments from the latest back');
select throws_ok(format('select public.save_payment_schedule(%L::jsonb)', jsonb_build_object('id', pg_temp.f('s1'),
  'updated_by', pg_temp.f('ownerA'), 'instalments', '[{"seq":0,"due_on":"2027-01-01","amount_minor":12001}]'::jsonb)),
  'P0001', 'bad_schedule', '16. an edit that breaks the total is refused (the PATCH is laid over the held row)');
select lives_ok(format('select public.save_payment_schedule(%L::jsonb)', jsonb_build_object('id', pg_temp.f('s1'),
  'updated_by', pg_temp.f('ownerA'),
  'instalments', '[{"seq":0,"due_on":"2027-01-01","amount_minor":6000},{"seq":1,"due_on":"2027-06-01","amount_minor":6000}]'::jsonb)),
  '17. re-splitting into two halves is accepted');
select is(pg_temp.st(pg_temp.f('s1'), '2027-01-15'), 'overdue:2500,due:0', '18. allocation follows the new rows');

-- Visibility.
select pg_temp.as_user('b3000000-0000-4000-8000-0000000000b3');
select is((select count(*)::int from public.payment_schedules), 1, '19. a doctor reads agreements like invoices');
select pg_temp.as_user('c0000000-0000-4000-8000-00000000000c');
select is((select count(*)::int from public.payment_schedules), 0, '20. another clinic sees nothing');
select is((select count(*)::int from public.payment_schedule_lines(pg_temp.f('s1'))), 0,
  '21. nor its instalments');

-- A void stops the agreement and refuses a new one.
select pg_temp.as_user('b0000000-0000-4000-8000-00000000000b');
select public.record_money('invoice_voids', jsonb_build_object('id', gen_random_uuid(), 'org_id', pg_temp.f('orgA'),
  'invoice_id', pg_temp.f('inv1'), 'reason_code', 'mistake', 'voided_by', pg_temp.f('ownerA'), 'voided_at', now(),
  'created_by', pg_temp.f('ownerA'), 'updated_by', pg_temp.f('ownerA')));
select is(pg_temp.st(pg_temp.f('s1'), '2027-01-15'), 'stopped:0,stopped:0', '22. a voided invoice stops its agreement');
select throws_ok(format('select public.save_payment_schedule(%L::jsonb)',
  pg_temp.sched(pg_temp.f('s3'), pg_temp.f('ownerA'), pg_temp.f('inv1'), null, 12000, 3000)),
  'P0001', 'bad_schedule', '23. no new agreement on a voided invoice');

-- Round 2 Low: paying a vendor's bills never names a doctor (BEFORE triggers run before the column checks).
reset role;
select throws_ok(format($q$insert into public.expenses (id, org_id, pays_vendor, doctor_id) values (gen_random_uuid(), %L, true, %L)$q$,
  pg_temp.f('orgA'), pg_temp.f('drA')),
  'P0001', 'bad_row', '24. an expense paying a vendor''s bills cannot also charge a doctor');

select * from finish();
rollback;
