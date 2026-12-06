-- Readiness fix (owner decisions D2, D3, F-disc, F-disabled, 2026-12-06): held money rows, no self-decision,
-- a turned-off member's write, the cashier's billing.issue default, the discount cap failing closed; invoices need
-- billing.issue only (20270510010300): doctors and room assistants issue none unless the owner grants it.
begin;
select plan(48);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('a1000000-0000-4000-8000-0000000000a1', 'recep.a@staff.synapse.invalid'),
  ('a2000000-0000-4000-8000-0000000000a2', 'acct.a@staff.synapse.invalid'),
  ('a3000000-0000-4000-8000-0000000000a3', 'cash.a@staff.synapse.invalid'),
  ('a5000000-0000-4000-8000-0000000000a5', 'mgr.a@staff.synapse.invalid'),
  ('d1000000-0000-4000-8000-0000000000d1', 'doc.a@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
reset request.jwt.claims;

insert into fx select 'branchA', id from public.branches where org_id = pg_temp.f('orgA');
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'cashM', id from public.payment_methods where org_id = pg_temp.f('orgA') and code = 'cash';
insert into fx values ('deptA', gen_random_uuid()), ('drA', gen_random_uuid()), ('itemA', gen_random_uuid()),
  ('c1', gen_random_uuid()), ('inv1', gen_random_uuid()), ('pay1', gen_random_uuid()), ('ref1', gen_random_uuid()),
  ('pay7', gen_random_uuid()), ('inv2', gen_random_uuid()), ('line2', gen_random_uuid()), ('pay2', gen_random_uuid()),
  ('ref2', gen_random_uuid()), ('carry', gen_random_uuid()), ('ref3', gen_random_uuid()), ('inv3', gen_random_uuid()),
  ('visit3', gen_random_uuid()), ('inv4', gen_random_uuid()), ('inv5', gen_random_uuid()),
  ('inv6', gen_random_uuid()), ('line6', gen_random_uuid()), ('visit6', gen_random_uuid()),
  ('inv7', gen_random_uuid()), ('inv8', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.f('deptA'), pg_temp.f('orgA'), 'Dental A');
insert into public.doctors (id, org_id, name, department_id) values
  (pg_temp.f('drA'), pg_temp.f('orgA'), 'Dr A', pg_temp.f('deptA'));
insert into public.catalog_items (id, org_id, department_id, kind, name) values
  (pg_temp.f('itemA'), pg_temp.f('orgA'), pg_temp.f('deptA'), 'diagnosis', 'Consultation');
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name, doctor_id)
select pg_temp.f('orgA'), u.id::uuid, (select r.id from public.roles r where r.org_id = pg_temp.f('orgA') and r.key = u.k),
       u.n, u.n, case when u.k = 'doctor' then pg_temp.f('drA') end
from (values ('a1000000-0000-4000-8000-0000000000a1', 'receptionist', 'recep.a'),
             ('a2000000-0000-4000-8000-0000000000a2', 'accountant', 'acct.a'),
             ('a3000000-0000-4000-8000-0000000000a3', 'cashier', 'cash.a'),
             ('a5000000-0000-4000-8000-0000000000a5', 'branch_manager', 'mgr.a'),
             ('d1000000-0000-4000-8000-0000000000d1', 'doctor', 'doc.a')) as u(id, k, n);
insert into fx select replace(sign_in_name, '.a', 'A'), id from public.members
  where org_id = pg_temp.f('orgA') and sign_in_name in ('recep.a', 'acct.a', 'cash.a', 'mgr.a', 'doc.a');
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
values (pg_temp.f('c1'), pg_temp.f('orgA'), 'AA-1', 'Patient 1', '+201000000001', pg_temp.f('ownerA'), pg_temp.f('ownerA'));

create function pg_temp.inv(p_id uuid, p_num text, p_by uuid, p_sub bigint, p_disc bigint) returns jsonb
language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', pg_temp.f('orgA'), 'number', p_num, 'contact_id', pg_temp.f('c1'),
    'branch_id', pg_temp.f('branchA'), 'currency', 'EGP', 'subtotal_minor', p_sub, 'line_discount_minor', 0,
    'invoice_discount_minor', p_disc, 'invoice_discount_reason_code', case when p_disc > 0 then 'family' end,
    'total_minor', p_sub - p_disc, 'line_count', 1, 'issued_at', now(), 'issued_by', p_by, 'created_by', p_by,
    'updated_by', p_by)
$$;
grant execute on function pg_temp.inv(uuid, text, uuid, bigint, bigint) to public;
create function pg_temp.pay(p_id uuid, p_receipt text, p_kind text, p_inv uuid, p_amount bigint, p_by uuid,
                            p_reverses uuid default null) returns jsonb
language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', pg_temp.f('orgA'), 'receipt_no', p_receipt,
    'group_id', gen_random_uuid(), 'kind', p_kind, 'contact_id', pg_temp.f('c1'), 'branch_id', pg_temp.f('branchA'),
    'invoice_id', p_inv, 'payment_method_id', case when p_kind in ('payment', 'deposit') then pg_temp.f('cashM') end,
    'reverses_payment_id', p_reverses, 'amount_minor', p_amount, 'currency', 'EGP',
    'reason_code', case when p_kind = 'refund' then 'overcharged' end,
    'received_by', p_by, 'paid_at', now(), 'created_by', p_by, 'updated_by', p_by)
$$;
grant execute on function pg_temp.pay(uuid, text, text, uuid, bigint, uuid, uuid) to public;
create function pg_temp.flag(p_entity uuid, p_rule text default 'no_permission') returns uuid
language sql stable security definer as $$
  select id from public.review_flags where entity_id = p_entity and rule = p_rule
$$;
grant execute on function pg_temp.flag(uuid, text) to public;
create function pg_temp.hold(p_entity uuid) returns public.money_holds
language sql stable security definer as $$ select * from public.money_holds where entity_id = p_entity $$;
grant execute on function pg_temp.hold(uuid) to public;
create function pg_temp.as_user(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true)
$$;
grant execute on function pg_temp.as_user(uuid) to public;

-- The owner bills 100.00 and takes 50.00.
set local role authenticated;
select pg_temp.as_user('a0000000-0000-4000-8000-00000000000a');
select public.record_money('invoices', pg_temp.inv(pg_temp.f('inv1'), 'AA-A-I000001', pg_temp.f('ownerA'), 10000, 0));
select public.record_money('payments', pg_temp.pay(pg_temp.f('pay1'), 'AA-A-R000001', 'payment', pg_temp.f('inv1'), 5000, pg_temp.f('ownerA')));

-- D2. A doctor (no billing.refund) refunds: the row is held, not refused, not booked.
select pg_temp.as_user('d1000000-0000-4000-8000-0000000000d1');
select is(public.record_money('payments', pg_temp.pay(pg_temp.f('ref1'), 'AA-A-R000002', 'refund', pg_temp.f('inv1'), -5000, pg_temp.f('docA'), pg_temp.f('pay1'))) ->> 'status',
  'held', '1. a refund by a role without billing.refund is held (not refused)');
reset role;
select is((select count(*)::int from public.payments where id = pg_temp.f('ref1')), 0, '2. the held refund is not in payments');
select is((select reasons::text || ' ' || need from public.money_holds where entity_id = pg_temp.f('ref1')),
  '{no_permission} billing.refund', '3. the hold says why and which permission it needed');
select ok((select (details ->> 'held')::boolean from public.review_flags where entity_id = pg_temp.f('ref1') and rule = 'no_permission'),
  '4. the review queue shows it as a held no_permission flag');
select is((select owed_minor from public.v_contact_balance where contact_id = pg_temp.f('c1')), 5000::bigint,
  '5. the patient balance ignores the held refund');
select is((select paid_minor::text || '/' || refunded_minor from public.v_invoice_state where invoice_id = pg_temp.f('inv1')),
  '5000/0', '6. the invoice state ignores the held refund');

-- D2 / F-disabled. A turned-off receptionist's payment (an offline PC) is held at once; other writes are refused.
update public.members set is_active = false, disabled_reason = 'test' where id = pg_temp.f('recepA');
set local role authenticated;
select pg_temp.as_user('a1000000-0000-4000-8000-0000000000a1');
select is(public.record_money('payments', pg_temp.pay(pg_temp.f('pay7'), 'AA-A-R000007', 'payment', pg_temp.f('inv1'), 1000, pg_temp.f('recepA'))),
  '{"status": "held", "flags": ["member_disabled"]}'::jsonb, '7. a payment by a turned-off member is held at once');
select throws_ok(format($q$select public.merge_row('contacts', %L, 'PATCH', jsonb_build_object('org_id', %L, 'notes', 'x'), now())$q$,
  pg_temp.f('c1'), pg_temp.f('orgA')), 'P0001', 'not_allowed', '8. a turned-off member''s token can write nothing else');
reset role;
update public.members set is_active = true, disabled_reason = null where id = pg_temp.f('recepA');

-- Rows that point at a held row are held with it.
set local role authenticated;
select pg_temp.as_user('a2000000-0000-4000-8000-0000000000a2');
select is(public.record_money('invoices', pg_temp.inv(pg_temp.f('inv2'), 'AA-A-I000002', pg_temp.f('acctA'), 20000, 0)) ->> 'status',
  'held', '9. an invoice by a role that may not issue (accountant) is held');
select public.record_money('invoice_lines', jsonb_build_object('id', pg_temp.f('line2'), 'org_id', pg_temp.f('orgA'),
  'invoice_id', pg_temp.f('inv2'), 'description', 'Consultation', 'qty', 1, 'unit_price_minor', 20000, 'price_source', 'rule',
  'discount_minor', 0, 'invoice_discount_share_minor', 0, 'total_minor', 20000, 'sort', 0,
  'created_by', pg_temp.f('acctA'), 'updated_by', pg_temp.f('acctA')));
select is((pg_temp.hold(pg_temp.f('line2'))).depends_on, array[pg_temp.f('inv2')], '10. its line is held with it');
select pg_temp.as_user('a1000000-0000-4000-8000-0000000000a1');
select is(public.record_money('payments', pg_temp.pay(pg_temp.f('pay2'), 'AA-A-R000003', 'payment', pg_temp.f('inv2'), 20000, pg_temp.f('recepA'))) ->> 'status',
  'held', '11. a payment on a held invoice is held with it (not refused for the missing invoice)');

-- No self-decision; the decider needs the permission the row needed.
select pg_temp.as_user('a2000000-0000-4000-8000-0000000000a2');
select is(public.record_money('payments', pg_temp.pay(pg_temp.f('ref2'), 'AA-A-R000004', 'refund', pg_temp.f('inv1'), -1000, pg_temp.f('acctA'), pg_temp.f('pay1'))) ->> 'status',
  'held', '12. the accountant''s own refund is held');
select throws_ok(format($q$select public.decide_review_flag(%L, 'accepted')$q$, pg_temp.flag(pg_temp.f('ref2'))),
  'P0001', 'own_operation', '13. nobody accepts a flag on their own operation');
select throws_ok(format($q$select public.decide_review_flag(%L, 'accepted')$q$, pg_temp.flag(pg_temp.f('ref1'))),
  'P0001', 'not_allowed', '14. a reviewer without billing.refund cannot let a refund through');
select pg_temp.as_user('a5000000-0000-4000-8000-0000000000a5');
select is(public.decide_review_flag(pg_temp.flag(pg_temp.f('ref1')), 'accepted') ->> 'status', 'accepted',
  '15. a manager with billing.review and billing.refund accepts it');
reset role;
select is((select count(*)::int from public.payments where id = pg_temp.f('ref1')), 1, '16. the accepted refund is booked now');
select is((select owed_minor from public.v_contact_balance where contact_id = pg_temp.f('c1')), 10000::bigint,
  '17. and counts in the balance from then on');

-- Rejecting keeps it out for good, with the reason, and the rows held with it.
set local role authenticated;
select pg_temp.as_user('a0000000-0000-4000-8000-00000000000a');
select throws_ok(format($q$select public.decide_review_flag(%L, 'rejected')$q$, pg_temp.flag(pg_temp.f('inv2'))),
  'P0001', 'reason_required', '18. rejecting needs a reason');
select is(public.decide_review_flag(pg_temp.flag(pg_temp.f('inv2')), 'rejected', 'not a real visit') ->> 'status',
  'reversed', '19. the owner rejects the held invoice');
reset role;
select is((select string_agg(status || ':' || coalesce(reason, ''), ',' order by entity) from public.money_holds
           where entity_id in (pg_temp.f('inv2'), pg_temp.f('line2'), pg_temp.f('pay2'))),
  'rejected:parent_rejected,rejected:not a real visit,rejected:parent_rejected',
  '20. the invoice, its line and its payment stay out');
select is((select count(*)::int from public.invoices where id = pg_temp.f('inv2'))
          + (select count(*)::int from public.payments where id = pg_temp.f('pay2')), 0, '21. none of them is booked');
select is((select status || ':' || reason from public.review_flags where entity_id = pg_temp.f('inv2') and rule = 'no_permission'),
  'reversed:not a real visit', '22. the flag keeps the reason');

-- The owner decides the turned-off member's payment; owner rows are never held.
set local role authenticated;
select pg_temp.as_user('a0000000-0000-4000-8000-00000000000a');
select is(public.decide_review_flag(pg_temp.flag(pg_temp.f('pay7'), 'member_disabled'), 'accepted') ->> 'status',
  'accepted', '23. the owner accepts the turned-off member''s payment');
select is(public.record_money('payments', pg_temp.pay(pg_temp.f('ref3'), 'AA-A-R000005', 'refund', pg_temp.f('inv1'), -500, pg_temp.f('ownerA'), pg_temp.f('pay1'))) ->> 'status',
  'inserted', '24. the owner''s own refund is booked, never held');

-- A PC of a turned-off member hands its waiting row over to another member: held, never booked.
select throws_ok(format($q$select public.carry_money_row('payments', %L::jsonb)$q$,
  pg_temp.pay(pg_temp.f('carry'), 'AA-A-R000006', 'payment', pg_temp.f('inv1'), 300, pg_temp.f('recepA'))),
  'P0001', 'author_active', '25. only a turned-off author''s row can be handed over');
reset role;
update public.members set is_active = false, disabled_reason = 'test' where id = pg_temp.f('recepA');
set local role authenticated;
select pg_temp.as_user('a0000000-0000-4000-8000-00000000000a');
select is(public.carry_money_row('payments', pg_temp.pay(pg_temp.f('carry'), 'AA-A-R000006', 'payment', pg_temp.f('inv1'), 300, pg_temp.f('recepA'))) ->> 'status',
  'held', '26. the turned-off member''s waiting row is handed over and held');
reset role;
update public.members set is_active = true, disabled_reason = null where id = pg_temp.f('recepA');

-- D3. The cashier issues invoices by default (billing.issue), without clinical writes.
select ok((select (permissions ->> 'billing.issue')::boolean from public.roles where org_id = pg_temp.f('orgA') and key = 'cashier'),
  '27. a new clinic''s cashier may issue invoices');
select ok((select bool_and(permissions ? 'billing.issue') from public.roles where key = 'cashier' and deleted_at is null
           and permissions ?& array['patients.view', 'billing.collect', 'cash.manage', 'expenses.record', 'doctors.pay']
           and (select count(*) from jsonb_object_keys(permissions)) = 6),
  '28. existing never-customised cashier roles got it too');
set local role authenticated;
select pg_temp.as_user('a3000000-0000-4000-8000-0000000000a3');
select is(public.record_money('invoices', pg_temp.inv(pg_temp.f('inv3'), 'AA-A-I000003', pg_temp.f('cashA'), 10000, 0)),
  '{"status": "inserted", "flags": []}'::jsonb, '29. a cashier''s invoice is booked with no flag');
select lives_ok(format($q$select public.merge_row('visits', %L, 'PUT', jsonb_build_object('org_id', %L, 'contact_id', %L,
  'branch_id', %L, 'doctor_id', %L, 'visited_at', now(), 'notes', null), now())$q$,
  pg_temp.f('visit3'), pg_temp.f('orgA'), pg_temp.f('c1'), pg_temp.f('branchA'), pg_temp.f('drA')),
  '30. the cashier records the visit of an invoice');
select lives_ok(format($q$select public.merge_row('visit_items', gen_random_uuid(), 'PUT', jsonb_build_object('org_id', %L,
  'visit_id', %L, 'item_id', %L, 'kind', 'service', 'qty', 1), now())$q$,
  pg_temp.f('orgA'), pg_temp.f('visit3'), pg_temp.f('itemA')), '31. and its charged service');
select throws_ok(format($q$select public.merge_row('visit_items', gen_random_uuid(), 'PUT', jsonb_build_object('org_id', %L,
  'visit_id', %L, 'item_id', %L, 'kind', 'diagnosis', 'qty', 1), now())$q$,
  pg_temp.f('orgA'), pg_temp.f('visit3'), pg_temp.f('itemA')), 'P0001', 'not_allowed', '32. but never a diagnosis');
select throws_ok(format($q$select public.merge_row('visits', %L, 'PATCH', jsonb_build_object('org_id', %L, 'notes', 'x'), now())$q$,
  pg_temp.f('visit3'), pg_temp.f('orgA')), 'P0001', 'not_allowed', '33. nor the visit notes');

-- F-disc. A missing cap fails closed (0 %); a malformed or empty one cannot be stored; the owner has no cap.
reset role;
update public.roles set limits = limits - 'max_discount_pct' where org_id = pg_temp.f('orgA') and key = 'receptionist';
set local role authenticated;
select pg_temp.as_user('a1000000-0000-4000-8000-0000000000a1');
select is(public.record_money('invoices', pg_temp.inv(pg_temp.f('inv4'), 'AA-A-I000004', pg_temp.f('recepA'), 10000, 500)) -> 'flags',
  '["over_discount_limit"]'::jsonb, '34. with no cap set, a 5% discount is over the limit (fail closed)');
reset role;
select throws_ok($q$update public.roles set limits = limits || '{"max_discount_pct": "ten"}'::jsonb where org_id = pg_temp.f('orgA') and key = 'receptionist'$q$,
  '23514', null, '35. a malformed cap cannot be stored');
set local role authenticated;
select pg_temp.as_user('a0000000-0000-4000-8000-00000000000a');
select is(public.record_money('invoices', pg_temp.inv(pg_temp.f('inv5'), 'AA-A-I000005', pg_temp.f('ownerA'), 10000, 9000)) -> 'flags',
  '[]'::jsonb, '36. the owner has no discount cap');

-- Invoices need billing.issue only (20270510010300): not doctors or room assistants unless the owner grants it.
reset role;
select is((select string_agg(key || ':' || coalesce(permissions ->> 'billing.issue', '-'), ',' order by key)
           from public.roles where org_id = pg_temp.f('orgA') and key in ('branch_manager', 'cashier', 'doctor',
           'receptionist', 'room_assistant', 'accountant')),
  'accountant:-,branch_manager:true,cashier:true,doctor:-,receptionist:true,room_assistant:-',
  '37. a new clinic: reception, managers and cashiers issue invoices; doctors, room assistants, accountants do not');
select is((select count(*)::int from public.roles where deleted_at is null and permissions ->> 'visits.record' = 'true'
           and coalesce(permissions ->> 'billing.issue', 'false') <> 'true'
           and key is distinct from 'doctor' and key is distinct from 'room_assistant'), 0,
  '38. every existing role that records visits (other than doctor and room assistant) kept invoicing');
set local role authenticated;
select pg_temp.as_user('d1000000-0000-4000-8000-0000000000d1');
select is(public.record_money('invoices', pg_temp.inv(pg_temp.f('inv6'), 'AA-A-I000006', pg_temp.f('docA'), 10000, 0)),
  '{"status": "held", "flags": ["no_permission"]}'::jsonb,
  '39. a doctor without billing.issue who issues an invoice (offline, older app): held, not refused');
select public.record_money('invoice_lines', jsonb_build_object('id', pg_temp.f('line6'), 'org_id', pg_temp.f('orgA'),
  'invoice_id', pg_temp.f('inv6'), 'description', 'Consultation', 'qty', 1, 'unit_price_minor', 10000, 'price_source', 'rule',
  'discount_minor', 0, 'invoice_discount_share_minor', 0, 'total_minor', 10000, 'sort', 0,
  'created_by', pg_temp.f('docA'), 'updated_by', pg_temp.f('docA')));
reset role;
select is((select h.need || ' ' || h.status || ' ' || (select count(*) from public.invoices i where i.id = h.entity_id)
           from public.money_holds h where h.entity_id = pg_temp.f('inv6')),
  'billing.issue held 0', '40. the hold names billing.issue and the invoice is not booked');
select is((pg_temp.hold(pg_temp.f('line6'))).depends_on, array[pg_temp.f('inv6')], '41. its line is held with it');
set local role authenticated;
select pg_temp.as_user('d1000000-0000-4000-8000-0000000000d1');
select lives_ok(format($q$select public.merge_row('visits', %L, 'PUT', jsonb_build_object('org_id', %L, 'contact_id', %L,
  'branch_id', %L, 'doctor_id', %L, 'visited_at', now(), 'notes', 'clinical note'), now())$q$,
  pg_temp.f('visit6'), pg_temp.f('orgA'), pg_temp.f('c1'), pg_temp.f('branchA'), pg_temp.f('drA')),
  '42. the doctor still records the visit with its clinical notes');
select lives_ok(format($q$select public.merge_row('visit_items', gen_random_uuid(), 'PUT', jsonb_build_object('org_id', %L,
  'visit_id', %L, 'item_id', %L, 'kind', 'diagnosis', 'qty', 1), now())$q$,
  pg_temp.f('orgA'), pg_temp.f('visit6'), pg_temp.f('itemA')), '43. and its diagnosis');
select is((select count(*)::int from public.visit_items where visit_id = pg_temp.f('visit3'))::text || '/'
          || (select count(*) from public.invoices) || '/' || (select count(*) from public.invoice_lines),
  '1/0/0', '44. the doctor reads the services charged on a visit, but no invoice or invoice line');
select pg_temp.as_user('a1000000-0000-4000-8000-0000000000a1');
select is(public.record_money('invoices', pg_temp.inv(pg_temp.f('inv7'), 'AA-A-I000007', pg_temp.f('recepA'), 10000, 0)),
  '{"status": "inserted", "flags": []}'::jsonb, '45. reception keeps issuing invoices');
select pg_temp.as_user('a0000000-0000-4000-8000-00000000000a');
select lives_ok(format($q$select public.set_role_money(%L, '{"billing.issue": true}'::jsonb)$q$,
  (select id from public.roles where org_id = pg_temp.f('orgA') and key = 'doctor')),
  '46. the owner grants the doctor role billing.issue in role settings');
reset role;
select ok((select (permissions ->> 'billing.issue')::boolean and (permissions ->> 'visits.record')::boolean
           from public.roles where org_id = pg_temp.f('orgA') and key = 'doctor'),
  '47. the doctor role holds billing.issue and keeps visits.record');
set local role authenticated;
select pg_temp.as_user('d1000000-0000-4000-8000-0000000000d1');
select is(public.record_money('invoices', pg_temp.inv(pg_temp.f('inv8'), 'AA-A-I000008', pg_temp.f('docA'), 10000, 0)),
  '{"status": "inserted", "flags": []}'::jsonb, '48. with billing.issue granted the doctor''s invoice is booked');
reset role;

select * from finish();
rollback;
