-- specs/032 §E: when the doctor earns on long treatments. Ortho on_collection over 12 instalments with a refund
-- (and the agreement overriding a production-basis pay plan), implant on_step (placement + crown, capped by the
-- agreed price, undo), an outside doctor with a fixed fee per step and a fee per case, a clinic-financed
-- on_invoice case the patient stops paying, a mode changed mid-plan (future only, audited), a held payment (earns
-- nothing until accepted), idempotent re-sync, "still to come" per mode, and who may set the terms.
begin;
select plan(33);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('e0000000-0000-4000-8000-00000000000e', 'earn.owner@staff.synapse.invalid'),
  ('e1000000-0000-4000-8000-0000000000e1', 'earn.recep@staff.synapse.invalid'),
  ('e3000000-0000-4000-8000-0000000000e3', 'earn.doc@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Earn A', '[{"name":"Main","code":"EA"}]'::jsonb,
  'e0000000-0000-4000-8000-00000000000e', 'Owner A', 'earn.owner');
reset request.jwt.claims;

insert into fx select 'branchA', id from public.branches where org_id = pg_temp.f('orgA');
insert into fx select 'ownerA', id from public.members where sign_in_name = 'earn.owner';
insert into fx select 'cashM', id from public.payment_methods where org_id = pg_temp.f('orgA') and code = 'cash';
insert into fx values ('c1', gen_random_uuid()), ('deptA', gen_random_uuid()), ('drA', gen_random_uuid()),
  ('drB', gen_random_uuid()), ('drX', gen_random_uuid()), ('pB', gen_random_uuid()), ('pC', gen_random_uuid()),
  ('stPlace', gen_random_uuid()), ('stCrown', gen_random_uuid()), ('stAbut', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.f('deptA'), pg_temp.f('orgA'), 'Dental');
insert into public.doctors (id, org_id, name, department_id) values
  (pg_temp.f('drA'), pg_temp.f('orgA'), 'Dr Ortho', pg_temp.f('deptA')),
  (pg_temp.f('drB'), pg_temp.f('orgA'), 'Dr Implant', pg_temp.f('deptA')),
  (pg_temp.f('drX'), pg_temp.f('orgA'), 'Dr Visiting', pg_temp.f('deptA'));
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name, doctor_id)
select pg_temp.f('orgA'), u.id::uuid, (select r.id from public.roles r where r.org_id = pg_temp.f('orgA') and r.key = u.k),
       u.n, u.n, u.d
from (values ('e1000000-0000-4000-8000-0000000000e1', 'receptionist', 'earn.recep', null::uuid),
             ('e3000000-0000-4000-8000-0000000000e3', 'doctor', 'earn.doc', pg_temp.f('drA'))) as u(id, k, n, d);
insert into fx select sign_in_name, id from public.members
  where org_id = pg_temp.f('orgA') and sign_in_name in ('earn.recep', 'earn.doc');
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
values (pg_temp.f('c1'), pg_temp.f('orgA'), 'EA-1', 'Long case', '+201000000071', pg_temp.f('ownerA'),
        pg_temp.f('ownerA'));
-- Dr Ortho: 40% after lab, paid when INVOICED (production basis). Dr Implant: 50%, collection basis.
insert into public.doctor_pay_plans (id, org_id, doctor_id, valid_from, preset, basis, share_kind, share_value,
                                     deduct_external)
values (gen_random_uuid(), pg_temp.f('orgA'), pg_temp.f('drA'), '2020-01-01', 'percent_after_lab', 'production',
        'percent', 4000, true),
       (gen_random_uuid(), pg_temp.f('orgA'), pg_temp.f('drB'), '2020-01-01', 'percent', 'collection', 'percent', 5000,
        false);

-- An invoice of one line (the doctor's), issued ten days ago.
create function pg_temp.inv(p_key text, p_total bigint, p_doctor uuid, p_lab bigint) returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid(); l uuid := gen_random_uuid();
begin
  insert into fx values (p_key, v), (p_key || '.l', l);
  insert into public.invoices (id, org_id, number, contact_id, branch_id, currency, subtotal_minor, total_minor,
                               line_count, issued_at, issued_by)
  values (v, pg_temp.f('orgA'), 'EA-A-I' || lpad((select count(*) + 1 from fx)::text, 6, '0'), pg_temp.f('c1'),
          pg_temp.f('branchA'), 'EGP', p_total, p_total, 1, now() - interval '10 days', pg_temp.f('ownerA'));
  insert into public.invoice_lines (id, org_id, invoice_id, description, qty, unit_price_minor, price_source,
                                    total_minor, sort, doctor_id, external_cost_minor)
  values (l, pg_temp.f('orgA'), v, 'Treatment', 1, p_total, 'rule', p_total, 1, p_doctor, p_lab);
  return v;
end $$;
create function pg_temp.pay(p_inv text, p_amount bigint, p_at timestamptz default null) returns uuid
language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id, invoice_id,
                               payment_method_id, amount_minor, currency, received_by, paid_at, created_by)
  values (v, pg_temp.f('orgA'), 'EA-A-R' || lpad((floor(random() * 900000) + 100000)::text, 6, '0'),
          gen_random_uuid(), 'payment', pg_temp.f('c1'), pg_temp.f('branchA'), pg_temp.f(p_inv), pg_temp.f('cashM'),
          p_amount, 'EGP', pg_temp.f('ownerA'), coalesce(p_at, now() - interval '5 days'), pg_temp.f('ownerA'));
  return v;
end $$;
-- An agreement of [n] equal instalments.
create function pg_temp.sched(p_key text, p_inv text, p_plan text, p_total bigint, p_n int, p_mode text) returns uuid
language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into fx values (p_key, v);
  insert into public.payment_schedules (id, org_id, branch_id, contact_id, invoice_id, treatment_plan_id, total_minor,
                                        currency, instalments, earning_mode, created_by)
  values (v, pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('c1'), pg_temp.f(p_inv), pg_temp.f(p_plan), p_total,
          'EGP', (select jsonb_agg(jsonb_build_object('seq', g - 1, 'due_on', (date '2027-01-01' + (g - 1) * 30),
                                                      'amount_minor', p_total / p_n)) from generate_series(1, p_n) g),
          p_mode, pg_temp.f('ownerA'));
  return v;
end $$;
create function pg_temp.earned(p_key text) returns bigint language sql as $$
  select coalesce(sum(share_minor), 0)::bigint from public.doctor_earnings
   where invoice_line_id = pg_temp.f(p_key || '.l') and source <> 'cost_link'
$$;
create function pg_temp.step(p_key text, p_acc text) returns bigint language sql as $$
  select coalesce(sum(share_minor), 0)::bigint from public.doctor_earnings
   where source_id = pg_temp.f(p_key) and accrual = p_acc
$$;
create function pg_temp.as_user(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true)
$$;
grant execute on function pg_temp.as_user(uuid) to public;

-- A. Ortho, 12 instalments of 1,000.00 on an invoice of 12,000.00 with a 1,000.00 lab.
select pg_temp.inv('invA', 1200000, pg_temp.f('drA'), 100000);
-- The PC booked the production share at the invoice (as it does for this doctor today).
insert into public.doctor_earnings (id, org_id, doctor_id, branch_id, earned_on, source, source_id, invoice_line_id,
                                    role, base_minor, share_minor, created_by)
values (gen_random_uuid(), pg_temp.f('orgA'), pg_temp.f('drA'), pg_temp.f('branchA'), current_date - 10, 'invoice',
        pg_temp.f('invA'), pg_temp.f('invA.l'), 'doctor', 1200000, 440000, pg_temp.f('ownerA'));
select is(pg_temp.earned('invA'), 440000::bigint, '1. without an agreement the pay plan''s basis stands (full share at invoice)');
select pg_temp.sched('sA', 'invA', null, 1200000, 12, null);
select is(pg_temp.earned('invA'), 0::bigint,
  '2. an instalment agreement defaults to on_collection: nothing is earned before the patient pays');
select pg_temp.pay('invA', 100000);
select pg_temp.pay('invA', 100000);
insert into fx select 'payA3', pg_temp.pay('invA', 100000);
select is(pg_temp.earned('invA'), 80000::bigint, '3. three instalments paid: 40% of (3,000 - the 1,000 lab up-front)');
insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id, invoice_id,
                             reverses_payment_id, payment_method_id, amount_minor, currency, reason_code, received_by,
                             paid_at, created_by)
values (gen_random_uuid(), pg_temp.f('orgA'), 'EA-A-R900001', gen_random_uuid(), 'refund', pg_temp.f('c1'),
        pg_temp.f('branchA'), pg_temp.f('invA'), pg_temp.f('payA3'), pg_temp.f('cashM'), -100000, 'EGP', 'overcharged',
        pg_temp.f('ownerA'), now() - interval '4 days', pg_temp.f('ownerA'));
select is(pg_temp.earned('invA'), 40000::bigint, '4. a refund of one instalment takes its share back proportionally');
select pg_temp.as_user('e0000000-0000-4000-8000-00000000000e');
select is((select (x -> 'cases' -> 0 ->> 'to_come_minor')::bigint
             from public.doctor_case_dues(pg_temp.f('orgA'), pg_temp.f('drA')) x), 400000::bigint,
  '5. still to come from the unpaid instalments: 4,400 - 400');
select is((select count(*)::int from jsonb_array_elements(public.doctor_owed_lines(pg_temp.f('orgA'), pg_temp.f('drA'))) e
            where e ->> 'invoice_id' = pg_temp.f('invA')::text), 0,
  '6. the ordinary "still to come" leaves the case out (no double count)');
reset request.jwt.claims;
select pg_temp.pay('invA', 1000000, now() - interval '3 days');
select is(pg_temp.earned('invA'), 440000::bigint, '7. paid in full: exactly the full share, to the piastre');
select is(public._case_sync_invoice(pg_temp.f('invA')), 0, '8. a re-sync books nothing (idempotent)');
select is(pg_temp.earned('invA'), 440000::bigint, '9. and the total is unchanged');

-- B. Implant on_step: placement 8,000 + crown 4,000 estimated, agreed at 10,000; Dr Implant 50%.
insert into public.treatment_plans (id, org_id, branch_id, contact_id, doctor_id, title, status, earning_mode)
values (pg_temp.f('pB'), pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('c1'), pg_temp.f('drB'), 'Implant',
        'accepted', 'on_step');
insert into public.treatment_plan_items (id, org_id, plan_id, label, price_minor, status) values
  (pg_temp.f('stPlace'), pg_temp.f('orgA'), pg_temp.f('pB'), 'Implant placement', 800000, 'planned'),
  (pg_temp.f('stCrown'), pg_temp.f('orgA'), pg_temp.f('pB'), 'Crown delivery', 400000, 'planned');
select pg_temp.inv('invB', 1000000, pg_temp.f('drB'), 0);
select pg_temp.sched('sB', 'invB', 'pB', 1000000, 2, null);
select pg_temp.pay('invB', 500000);
select is(pg_temp.earned('invB'), 0::bigint, '10. on_step: payments earn the doctor nothing on the line');
update public.treatment_plan_items set status = 'done', done_at = now() where id = pg_temp.f('stPlace');
select is(pg_temp.step('stPlace', 'step'), 333333::bigint,
  '11. placement done: 50% of its part of the agreed price (8,000 x 10,000 / 12,000)');
update public.treatment_plan_items set status = 'done', done_at = now() where id = pg_temp.f('stCrown');
select is(pg_temp.step('stCrown', 'step'), 166667::bigint, '12. crown delivered: its part');
select is(pg_temp.step('stPlace', 'step') + pg_temp.step('stCrown', 'step'), 500000::bigint,
  '13. the steps never exceed the doctor''s share of the agreed price');
update public.treatment_plan_items set status = 'planned', done_at = null where id = pg_temp.f('stCrown');
select is(pg_temp.step('stCrown', 'step'), 0::bigint, '14. a step marked not done is taken back');
select pg_temp.as_user('e0000000-0000-4000-8000-00000000000e');
select is((public.doctor_case_dues(pg_temp.f('orgA'), pg_temp.f('drB')) ->> 'steps_to_come_minor')::bigint,
  166667::bigint, '15. per-step dues still to come: the crown');
reset request.jwt.claims;

-- C. An outside doctor (a doctor record with no login) paid a fixed fee for one step; a fee per case.
insert into public.treatment_plans (id, org_id, branch_id, contact_id, doctor_id, title, status, doctor_fee_minor)
values (pg_temp.f('pC'), pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('c1'), pg_temp.f('drA'), 'Sinus lift',
        'accepted', 50000);
insert into public.treatment_plan_items (id, org_id, plan_id, label, price_minor, status, doctor_id, doctor_fee_minor)
values (pg_temp.f('stAbut'), pg_temp.f('orgA'), pg_temp.f('pC'), 'Sinus lift (visiting surgeon)', 600000, 'planned',
        pg_temp.f('drX'), 150000);
update public.treatment_plan_items set status = 'done', done_at = now() where id = pg_temp.f('stAbut');
select is((select sum(share_minor) from public.doctor_earnings where doctor_id = pg_temp.f('drX'))::bigint,
  150000::bigint, '16. the visiting surgeon earns his fixed fee for the step, no percentage');
select is((select count(*)::int from public.members where doctor_id = pg_temp.f('drX')), 0,
  '17. the outside doctor needs no login');
update public.treatment_plans set status = 'done' where id = pg_temp.f('pC');
select is(pg_temp.step('pC', 'case_fee'), 50000::bigint, '18. the fixed fee per case is earned when the plan is done');

-- D. Clinic-financed (on_invoice): the patient pays 1,000 of 6,000, then stops.
select pg_temp.inv('invD', 600000, pg_temp.f('drA'), 0);
select pg_temp.sched('sD', 'invD', null, 600000, 6, 'on_invoice');
select is(pg_temp.earned('invD'), 240000::bigint, '19. on_invoice: the whole 40% at once, before any payment');
select pg_temp.pay('invD', 100000);
update public.payment_schedules set status = 'cancelled' where id = pg_temp.f('sD');
select is(pg_temp.earned('invD'), 240000::bigint, '20. the patient stops paying: the doctor keeps it (the clinic financed)');
select pg_temp.as_user('e0000000-0000-4000-8000-00000000000e');
select is((select coalesce(sum((c ->> 'to_come_minor')::bigint), 0)::bigint from jsonb_array_elements(
             public.doctor_case_dues(pg_temp.f('orgA'), pg_temp.f('drA')) -> 'cases') c
            where c ->> 'invoice_id' = pg_temp.f('invD')::text), 0::bigint, '21. nothing still to come on it');
reset request.jwt.claims;

-- E. A mode changed mid-plan applies to later payments only, and is audited.
select pg_temp.inv('invE', 1000000, pg_temp.f('drA'), 0);
select pg_temp.sched('sE', 'invE', null, 1000000, 2, 'on_collection');
select pg_temp.pay('invE', 500000);
select is(pg_temp.earned('invE'), 200000::bigint, '22. half paid on_collection: half the share');
update public.payment_schedules set earning_mode = 'on_step' where id = pg_temp.f('sE');
select is(pg_temp.earned('invE'), 200000::bigint, '23. switched to on_step: what was earned stays');
select pg_temp.pay('invE', 500000, clock_timestamp() + interval '1 hour');
select is(pg_temp.earned('invE'), 200000::bigint, '24. a payment after the switch earns nothing on the line');
update public.payment_schedules set earning_mode = 'on_invoice' where id = pg_temp.f('sE');
select is(pg_temp.earned('invE'), 400000::bigint, '25. switched to on_invoice: the rest is booked at once');
select is((select count(*)::int from public.earning_mode_changes where target_id = pg_temp.f('sE')), 3,
  '26. every change is in the audit (made with the agreement, then twice)');

-- F. A held payment earns nothing until accepted.
select pg_temp.inv('invF', 500000, pg_temp.f('drA'), 0);
select pg_temp.sched('sF', 'invF', null, 500000, 2, null);
set local role authenticated;
select pg_temp.as_user('e3000000-0000-4000-8000-0000000000e3');
select public.record_money('payments', jsonb_build_object('id', gen_random_uuid(), 'org_id', pg_temp.f('orgA'),
  'receipt_no', 'EA-A-R800001', 'group_id', gen_random_uuid(), 'kind', 'payment', 'contact_id', pg_temp.f('c1'),
  'branch_id', pg_temp.f('branchA'), 'invoice_id', pg_temp.f('invF'), 'payment_method_id', pg_temp.f('cashM'),
  'amount_minor', 250000, 'currency', 'EGP', 'received_by', pg_temp.f('earn.doc'), 'paid_at', now(),
  'created_by', pg_temp.f('earn.doc'), 'updated_by', pg_temp.f('earn.doc')));
reset role;
reset request.jwt.claims;
select is(pg_temp.earned('invF'), 0::bigint, '27. a payment held for review earns the doctor nothing');
select public._money_hold_release(h.id, pg_temp.f('ownerA')) from public.money_holds h
 where h.entity = 'payments' and (h.row_data ->> 'invoice_id')::uuid = pg_temp.f('invF');
select is(pg_temp.earned('invF'), 100000::bigint, '28. accepted: its share is booked (40% of 2,500)');

-- H. A doctor-level switch to on_invoice books the rest at once (round 5).
select pg_temp.inv('invI', 600000, pg_temp.f('drB'), 0);
select pg_temp.sched('sI', 'invI', null, 600000, 6, null);
select pg_temp.pay('invI', 100000);
select is(pg_temp.earned('invI'), 50000::bigint, '31. on_collection: 50% of the 1,000 paid');
update public.doctor_pay_plans set long_mode = 'on_invoice' where doctor_id = pg_temp.f('drB');
select is(pg_temp.earned('invI'), 300000::bigint, '32. the doctor''s default switched to on_invoice: the whole 50% at once');

-- I. A clinic-wide switch does the same.
select pg_temp.inv('invH', 600000, pg_temp.f('drA'), 0);
select pg_temp.sched('sH', 'invH', null, 600000, 6, null);
select pg_temp.pay('invH', 100000);
select pg_temp.as_user('e0000000-0000-4000-8000-00000000000e');
set local role authenticated;
select public.set_doctor_long_mode(pg_temp.f('orgA'), 'on_invoice');
reset role;
reset request.jwt.claims;
select is(pg_temp.earned('invH'), 240000::bigint, '33. the clinic default switched to on_invoice: booked at once');

-- G. Who sets the terms.
set local role authenticated;
select pg_temp.as_user('e1000000-0000-4000-8000-0000000000e1');
select throws_ok(format('select public.set_doctor_long_mode(%L, %L)', pg_temp.f('orgA'), 'on_invoice'),
  'P0001', 'not_allowed', '29. reception cannot set how doctors earn');
select pg_temp.as_user('e0000000-0000-4000-8000-00000000000e');
select lives_ok(format('select public.set_doctor_long_mode(%L, %L)', pg_temp.f('orgA'), 'on_invoice'),
  '30. the owner sets the clinic default');

select * from finish();
rollback;
