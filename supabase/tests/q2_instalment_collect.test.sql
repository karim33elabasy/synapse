-- QA2 F53: an instalment collection pays THAT instalment. A deposit linked to a plan-only agreement counts as paid
-- on it (once, even when spent on an invoice), an unlinked deposit does not, an instalment cannot be collected twice
-- (net of refunds), a retry of the same payment is not a second collection, and a link must name a real instalment
-- of the same person's live agreement.
begin;
select plan(18);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values ('d0000000-0000-4000-8000-00000000000d', 'q2c.owner@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Q2C A', '[{"name":"Main","code":"QC"}]'::jsonb,
  'd0000000-0000-4000-8000-00000000000d', 'Owner QC', 'q2c.owner');
reset request.jwt.claims;
insert into fx select 'branchA', id from public.branches where org_id = pg_temp.f('orgA');
insert into fx select 'ownerA', id from public.members where sign_in_name = 'q2c.owner';
insert into fx select 'cashM', id from public.payment_methods where org_id = pg_temp.f('orgA') and code = 'cash';
insert into fx values ('c1', gen_random_uuid()), ('c2', gen_random_uuid()), ('plan1', gen_random_uuid()),
  ('s1', gen_random_uuid()), ('s2', gen_random_uuid()), ('inv1', gen_random_uuid()), ('drA', gen_random_uuid()),
  ('deptA', gen_random_uuid()), ('p1', gen_random_uuid()), ('p2', gen_random_uuid()), ('p3', gen_random_uuid()),
  ('p4', gen_random_uuid()), ('p5', gen_random_uuid()), ('p6', gen_random_uuid()), ('p7', gen_random_uuid()),
  ('r1', gen_random_uuid()), ('p8', gen_random_uuid()), ('p9', gen_random_uuid()), ('cu1', gen_random_uuid()),
  ('cu2', gen_random_uuid()), ('p10', gen_random_uuid()), ('c3', gen_random_uuid()), ('plan3', gen_random_uuid()),
  ('s3', gen_random_uuid()), ('inv3', gen_random_uuid()), ('cu3', gen_random_uuid()), ('cu4', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.f('deptA'), pg_temp.f('orgA'), 'Dental');
insert into public.doctors (id, org_id, name, department_id) values
  (pg_temp.f('drA'), pg_temp.f('orgA'), 'Dr A', pg_temp.f('deptA'));
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by) values
  (pg_temp.f('c1'), pg_temp.f('orgA'), 'QC-1', 'Ortho patient', '+201000000191', pg_temp.f('ownerA'), pg_temp.f('ownerA')),
  (pg_temp.f('c2'), pg_temp.f('orgA'), 'QC-2', 'Other patient', '+201000000192', pg_temp.f('ownerA'), pg_temp.f('ownerA')),
  (pg_temp.f('c3'), pg_temp.f('orgA'), 'QC-3', 'Third patient', '+201000000193', pg_temp.f('ownerA'), pg_temp.f('ownerA'));
insert into public.treatment_plans (id, org_id, contact_id, doctor_id, title, status)
values (pg_temp.f('plan1'), pg_temp.f('orgA'), pg_temp.f('c1'), pg_temp.f('drA'), 'Braces', 'accepted'),
       (pg_temp.f('plan3'), pg_temp.f('orgA'), pg_temp.f('c3'), pg_temp.f('drA'), 'Implant', 'accepted');

create function pg_temp.as_user(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true)
$$;
grant execute on function pg_temp.as_user(uuid) to public;
create function pg_temp.st(p_id uuid, p_on date) returns text language sql stable as $$
  select string_agg(status || ':' || paid_minor, ',' order by due_on, seq) from public.payment_schedule_lines(p_id, p_on)
$$;
grant execute on function pg_temp.st(uuid, date) to public;
-- A collection row: kind payment (on an invoice) or deposit, optionally linked to instalment p_seq of agreement p_sched.
create function pg_temp.pay(p_id uuid, p_no text, p_kind text, p_contact uuid, p_inv uuid, p_amount bigint,
                            p_sched uuid, p_seq int) returns jsonb language sql stable as $$
  select jsonb_strip_nulls(jsonb_build_object('id', p_id, 'org_id', pg_temp.f('orgA'), 'receipt_no', p_no,
    'group_id', gen_random_uuid(), 'kind', p_kind, 'contact_id', p_contact, 'branch_id', pg_temp.f('branchA'),
    'invoice_id', p_inv, 'payment_method_id', pg_temp.f('cashM'), 'amount_minor', p_amount, 'currency', 'EGP',
    'received_by', pg_temp.f('ownerA'), 'paid_at', now(), 'created_by', pg_temp.f('ownerA'),
    'updated_by', pg_temp.f('ownerA'), 'schedule_id', p_sched, 'schedule_seq', p_seq))
$$;
grant execute on function pg_temp.pay(uuid, text, text, uuid, uuid, bigint, uuid, int) to public;

set local role authenticated;
select pg_temp.as_user('d0000000-0000-4000-8000-00000000000d');
-- A plan-only agreement (no invoice) of 120.00: 4 x 30.00.
select public.save_payment_schedule(jsonb_build_object('id', pg_temp.f('s1'), 'org_id', pg_temp.f('orgA'),
  'contact_id', pg_temp.f('c1'), 'treatment_plan_id', pg_temp.f('plan1'), 'total_minor', 12000,
  'created_by', pg_temp.f('ownerA'), 'updated_by', pg_temp.f('ownerA'),
  'instalments', jsonb_build_array(
    jsonb_build_object('seq', 0, 'due_on', '2027-01-01', 'amount_minor', 3000),
    jsonb_build_object('seq', 1, 'due_on', '2027-02-01', 'amount_minor', 3000),
    jsonb_build_object('seq', 2, 'due_on', '2027-03-01', 'amount_minor', 3000),
    jsonb_build_object('seq', 3, 'due_on', '2027-04-01', 'amount_minor', 3000))));

select public.record_money('payments', pg_temp.pay(pg_temp.f('p1'), 'QC-A-R000001', 'deposit', pg_temp.f('c1'), null, 3000, null, null));
select is(pg_temp.st(pg_temp.f('s1'), '2027-01-02'), 'overdue:0,due:0,due:0,due:0',
  '1. a plain deposit (no link) does not advance a plan-only agreement');
select public.record_money('payments', pg_temp.pay(pg_temp.f('p2'), 'QC-A-R000002', 'deposit', pg_temp.f('c1'), null, 3000, pg_temp.f('s1'), 0));
select is(pg_temp.st(pg_temp.f('s1'), '2027-01-02'), 'paid:3000,due:0,due:0,due:0',
  '2. a deposit linked to instalment 0 pays it and the schedule advances');
select lives_ok(format('select public.record_money(%L, %L::jsonb)', 'payments',
  pg_temp.pay(pg_temp.f('p3'), 'QC-A-R000003', 'deposit', pg_temp.f('c1'), null, 3000, pg_temp.f('s1'), 0)),
  '3. the same instalment collected a second time (two PCs offline) is accepted, not lost');
select is(pg_temp.st(pg_temp.f('s1'), '2027-01-02'), 'paid:3000,due:0,due:0,due:0',
  '3b. ... but it is not applied to the paid instalment: the schedule is not over-paid');
select is((select count(*)::int from public.payments where id = pg_temp.f('p3') and kind = 'deposit'
           and schedule_id is null and amount_minor = 3000), 1, '3c. it is kept as the patient''s deposit credit');
select is((select count(*)::int from public.review_flags where entity_id = pg_temp.f('p3') and rule = 'instalment_double'
           and details ->> 'other_receipts' = 'QC-A-R000002'), 1,
  '3d. and an "Instalment collected twice" entry waits in To review with both receipts');
select is((select public.record_money('payments',
  pg_temp.pay(pg_temp.f('p2'), 'QC-A-R000002', 'deposit', pg_temp.f('c1'), null, 3000, pg_temp.f('s1'), 0)) ->> 'status'),
  'exists', '4. the same payment sent again (a retry) is not a second collection');
select is((select count(*)::int from public.payments where schedule_id = pg_temp.f('s1') and schedule_seq = 0), 1,
  '5. one collection row for the instalment');
-- Partial then rest, never more than the instalment.
select public.record_money('payments', pg_temp.pay(pg_temp.f('p4'), 'QC-A-R000004', 'deposit', pg_temp.f('c1'), null, 1000, pg_temp.f('s1'), 1));
select is(pg_temp.st(pg_temp.f('s1'), '2027-01-15'), 'paid:3000,partly_paid:1000,due:0,due:0',
  '6. part of the next instalment shows part paid');
select lives_ok(format('select public.record_money(%L, %L::jsonb)', 'payments',
  pg_temp.pay(pg_temp.f('p5'), 'QC-A-R000005', 'deposit', pg_temp.f('c1'), null, 2001, pg_temp.f('s1'), 1)),
  '7. a collection above what is left of the instalment is accepted as credit (and flagged), never over-paying it');
select lives_ok(format('select public.record_money(%L, %L::jsonb)', 'payments',
  pg_temp.pay(pg_temp.f('p6'), 'QC-A-R000006', 'deposit', pg_temp.f('c1'), null, 2000, pg_temp.f('s1'), 1)),
  '8. the rest of the instalment is accepted');
-- A link must name a real instalment of the same person's live agreement.
select throws_ok(format('select public.record_money(%L, %L::jsonb)', 'payments',
  pg_temp.pay(pg_temp.f('p7'), 'QC-A-R000007', 'deposit', pg_temp.f('c1'), null, 100, pg_temp.f('s1'), 9)),
  'P0001', 'bad_row', '9. an instalment that does not exist cannot be collected');
select throws_ok(format('select public.record_money(%L, %L::jsonb)', 'payments',
  pg_temp.pay(pg_temp.f('p7'), 'QC-A-R000007', 'deposit', pg_temp.f('c2'), null, 100, pg_temp.f('s1'), 2)),
  'P0001', 'bad_row', '10. nor one of another person''s agreement');
-- A refund of the collected instalment re-opens it, and it can be collected again.
select public.record_money('payments', jsonb_build_object('id', pg_temp.f('r1'), 'org_id', pg_temp.f('orgA'),
  'receipt_no', 'QC-A-R000008', 'group_id', gen_random_uuid(), 'kind', 'refund', 'contact_id', pg_temp.f('c1'),
  'branch_id', pg_temp.f('branchA'), 'reverses_payment_id', pg_temp.f('p2'), 'payment_method_id', pg_temp.f('cashM'),
  'amount_minor', -3000, 'currency', 'EGP', 'reason_code', 'overcharged', 'received_by', pg_temp.f('ownerA'),
  'paid_at', now(), 'created_by', pg_temp.f('ownerA'), 'updated_by', pg_temp.f('ownerA')));
select is(pg_temp.st(pg_temp.f('s1'), '2027-01-15'), 'paid:3000,due:0,due:0,due:0',
  '11. a refund of 30.00 lowers what is paid; the instalments re-open from the latest back');
select lives_ok(format('select public.record_money(%L, %L::jsonb)', 'payments',
  pg_temp.pay(pg_temp.f('p8'), 'QC-A-R000009', 'deposit', pg_temp.f('c1'), null, 3000, pg_temp.f('s1'), 0)),
  '12. a refunded instalment can be collected again (its net collected is back to 0)');
-- With an invoice: a deposit linked to the agreement that is then spent on the invoice counts once.
select public.record_money('invoices', jsonb_build_object('id', pg_temp.f('inv1'), 'org_id', pg_temp.f('orgA'),
  'number', 'QC-A-I000001', 'contact_id', pg_temp.f('c2'), 'branch_id', pg_temp.f('branchA'), 'currency', 'EGP',
  'subtotal_minor', 6000, 'line_discount_minor', 0, 'invoice_discount_minor', 0, 'total_minor', 6000,
  'line_count', 1, 'issued_at', now(), 'issued_by', pg_temp.f('ownerA'), 'created_by', pg_temp.f('ownerA'),
  'updated_by', pg_temp.f('ownerA')));
select public.save_payment_schedule(jsonb_build_object('id', pg_temp.f('s2'), 'org_id', pg_temp.f('orgA'),
  'contact_id', pg_temp.f('c2'), 'invoice_id', pg_temp.f('inv1'), 'total_minor', 6000,
  'created_by', pg_temp.f('ownerA'), 'updated_by', pg_temp.f('ownerA'),
  'instalments', jsonb_build_array(
    jsonb_build_object('seq', 0, 'due_on', '2027-01-01', 'amount_minor', 3000),
    jsonb_build_object('seq', 1, 'due_on', '2027-02-01', 'amount_minor', 3000))));
select public.record_money('payments', pg_temp.pay(pg_temp.f('p9'), 'QC-A-R000010', 'deposit', pg_temp.f('c2'), null, 3000, pg_temp.f('s2'), 0));
select is(pg_temp.st(pg_temp.f('s2'), '2027-01-15'), 'paid:3000,due:0', '13. the linked deposit counts on the agreement');
select public.record_money('payments', pg_temp.pay(pg_temp.f('cu1'), 'QC-A-R000011', 'credit_use', pg_temp.f('c2'), null, -3000, null, null) - 'payment_method_id');
select public.record_money('payments', pg_temp.pay(pg_temp.f('cu2'), 'QC-A-R000011', 'credit_use', pg_temp.f('c2'), pg_temp.f('inv1'), 3000, null, null) - 'payment_method_id');
select is(pg_temp.st(pg_temp.f('s2'), '2027-01-15'), 'paid:3000,due:0',
  '14. spent on the agreement''s invoice, the same money counts once, not twice');
-- A deposit linked to a plan-only agreement that is spent as credit on an UNRELATED invoice no longer counts.
select public.save_payment_schedule(jsonb_build_object('id', pg_temp.f('s3'), 'org_id', pg_temp.f('orgA'),
  'contact_id', pg_temp.f('c3'), 'treatment_plan_id', pg_temp.f('plan3'), 'total_minor', 6000,
  'created_by', pg_temp.f('ownerA'), 'updated_by', pg_temp.f('ownerA'),
  'instalments', jsonb_build_array(
    jsonb_build_object('seq', 0, 'due_on', '2027-01-01', 'amount_minor', 3000),
    jsonb_build_object('seq', 1, 'due_on', '2027-02-01', 'amount_minor', 3000))));
select public.record_money('payments', pg_temp.pay(pg_temp.f('p10'), 'QC-A-R000012', 'deposit', pg_temp.f('c3'), null, 3000, pg_temp.f('s3'), 0));
select public.record_money('invoices', jsonb_build_object('id', pg_temp.f('inv3'), 'org_id', pg_temp.f('orgA'),
  'number', 'QC-A-I000002', 'contact_id', pg_temp.f('c3'), 'branch_id', pg_temp.f('branchA'), 'currency', 'EGP',
  'subtotal_minor', 3000, 'line_discount_minor', 0, 'invoice_discount_minor', 0, 'total_minor', 3000,
  'line_count', 1, 'issued_at', now(), 'issued_by', pg_temp.f('ownerA'), 'created_by', pg_temp.f('ownerA'),
  'updated_by', pg_temp.f('ownerA')));
select public.record_money('payments', pg_temp.pay(pg_temp.f('cu3'), 'QC-A-R000013', 'credit_use', pg_temp.f('c3'), null, -3000, null, null) - 'payment_method_id');
select public.record_money('payments', pg_temp.pay(pg_temp.f('cu4'), 'QC-A-R000013', 'credit_use', pg_temp.f('c3'), pg_temp.f('inv3'), 3000, null, null) - 'payment_method_id');
select is(pg_temp.st(pg_temp.f('s3'), '2027-01-15'), 'overdue:0,due:0',
  '15. the linked deposit spent on another invoice is no longer paid on the agreement');

select * from finish();
rollback;
