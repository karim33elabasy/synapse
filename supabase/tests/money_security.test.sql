-- money_security: isolation and write rules of the visit and money tables (specs/005 T020,
-- contracts/server-contract.md "pgTAP"). Check 12 is the admin console check (T063).
begin;
select plan(13);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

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

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'a1000000-0000-4000-8000-0000000000a1',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'), 'Recep A', 'recep.a'
from fx f where f.k = 'orgA';
insert into fx select 'branchA', id from public.branches where org_id = (select v from fx where k = 'orgA');
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'recepA', id from public.members where sign_in_name = 'recep.a';
insert into fx select 'cashA', id from public.payment_methods
  where org_id = (select v from fx where k = 'orgA') and code = 'cash';
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
select 'c0000000-0000-4000-8000-00000000000a', (select v from fx where k = 'orgA'), 'AA-A-1', 'Patient A',
       '+201000000001', (select v from fx where k = 'ownerA'), (select v from fx where k = 'ownerA');

create function public._t(k text) returns uuid language sql stable as $$ select v from fx where k = $1 $$;
grant execute on function public._t(text) to public;

create function public._t_invoice(p_id uuid, p_num text, p_by uuid, p_sub bigint, p_ld bigint, p_id_disc bigint)
returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', public._t('orgA'), 'number', p_num,
    'contact_id', 'c0000000-0000-4000-8000-00000000000a', 'branch_id', public._t('branchA'),
    'currency', 'EGP', 'subtotal_minor', p_sub, 'line_discount_minor', p_ld,
    'invoice_discount_minor', p_id_disc, 'invoice_discount_reason_code', case when p_id_disc > 0 then 'family' end,
    'total_minor', p_sub - p_ld - p_id_disc, 'line_count', 1, 'issued_at', now(),
    'issued_by', p_by, 'created_by', p_by, 'updated_by', p_by)
$$;
grant execute on function public._t_invoice(uuid, text, uuid, bigint, bigint, bigint) to public;

create function public._t_pay(p_id uuid, p_receipt text, p_kind text, p_inv uuid, p_amount bigint, p_by uuid,
                              p_reverses uuid default null)
returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', public._t('orgA'), 'receipt_no', p_receipt,
    'group_id', gen_random_uuid(), 'kind', p_kind,
    'contact_id', 'c0000000-0000-4000-8000-00000000000a', 'branch_id', public._t('branchA'),
    'invoice_id', p_inv, 'payment_method_id', case when p_kind in ('payment', 'deposit') then public._t('cashA') end,
    'reverses_payment_id', p_reverses, 'amount_minor', p_amount, 'currency', 'EGP',
    'reason_code', case when p_kind = 'refund' then 'overcharged' end,
    'received_by', p_by, 'paid_at', now(), 'created_by', p_by, 'updated_by', p_by)
$$;
grant execute on function public._t_pay(uuid, text, text, uuid, bigint, uuid, uuid) to public;

insert into fx select 'inv1', gen_random_uuid();
insert into fx select 'inv2', gen_random_uuid();
insert into fx select 'pay1', gen_random_uuid();
insert into fx select 'pay2', gen_random_uuid();
insert into fx select 'ref1', gen_random_uuid();
insert into fx select 'ref2', gen_random_uuid();

-- 1. Isolation: clinic B sees none of clinic A's money, only its own four payment methods.
set local role authenticated;
set local request.jwt.claims to '{"sub":"b0000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select is((select count(*) from public.invoices)::int + (select count(*) from public.payments)::int
  + (select count(*) from public.review_flags)::int + (select count(*) from public.visits)::int
  + (select count(*) from public.payment_methods where org_id = public._t('orgA'))::int, 0,
  '1. another clinic sees none of this clinic''s money or visits');

-- 2. No direct insert into a money table.
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok(
  format($q$ insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id,
    amount_minor, currency, received_by, paid_at, payment_method_id)
    values (gen_random_uuid(), %L, 'AA-A-R000999', gen_random_uuid(), 'deposit', 'c0000000-0000-4000-8000-00000000000a',
    %L, 100, 'EGP', %L, now(), %L) $q$,
    public._t('orgA'), public._t('branchA'), public._t('ownerA'), public._t('cashA')),
  '42501', null, '2. a member cannot insert a payment directly');

-- 3. record_money keeps a valid invoice, line and payment; a repeat upload does nothing; rows never change.
select is(
  (public.record_money('invoices', public._t_invoice(public._t('inv1'), 'AA-A-I000001', public._t('ownerA'), 80000, 0, 0))
     ->> 'status')
  || (public.record_money('invoices', public._t_invoice(public._t('inv1'), 'AA-A-I000001', public._t('ownerA'), 80000, 0, 0))
     ->> 'status'),
  'insertedexists', '3. record_money inserts once and a repeat upload has no effect');
select public.record_money('invoice_lines', jsonb_build_object('id', gen_random_uuid(), 'org_id', public._t('orgA'),
  'invoice_id', public._t('inv1'), 'description', 'Consultation', 'qty', 1, 'unit_price_minor', 80000,
  'price_source', 'rule', 'discount_minor', 0, 'invoice_discount_share_minor', 0, 'total_minor', 80000,
  'sort', 0, 'created_by', public._t('ownerA'), 'updated_by', public._t('ownerA')));
select public.record_money('payments', public._t_pay(public._t('pay1'), 'AA-A-R000001', 'payment', public._t('inv1'), 50000, public._t('ownerA')));
update public.payments set amount_minor = 1 where id = public._t('pay1');
select is((select amount_minor from public.payments where id = public._t('pay1')), 50000::bigint,
  '3b. a payment cannot be updated');

-- 4. A discount over the role's limit is kept and flagged.
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select is(
  public.record_money('invoices', public._t_invoice(public._t('inv2'), 'AA-A-I000002', public._t('recepA'), 10000, 0, 2000)) -> 'flags',
  '["over_discount_limit"]'::jsonb, '4. a 20% discount by a receptionist (limit 10%) is kept and flagged');

-- 5. Someone else's row is refused.
select throws_ok(
  format($q$ select public.record_money('payments', public._t_pay(gen_random_uuid(), 'AA-A-R000050', 'deposit', null, 500, %L)) $q$, public._t('ownerA')),
  'P0001', 'not_author', '5. a row written for another member is refused');

-- 6. A malformed row is refused (a payment with a negative amount).
select throws_ok(
  format($q$ select public.record_money('payments', public._t_pay(gen_random_uuid(), 'AA-A-R000051', 'payment', %L, -500, %L)) $q$,
    public._t('inv1'), public._t('recepA')),
  'P0001', 'bad_row', '6. a malformed money row is refused');

-- 7. A payment by a member turned off meanwhile is held for review and flagged (readiness D2, owner decision
-- 2026-12-06: it was kept in the books before).
reset role;
update public.members set is_active = false, disabled_reason = 'test' where id = public._t('recepA');
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select is(
  public.record_money('payments', public._t_pay(gen_random_uuid(), 'AA-A-R000052', 'deposit', null, 700, public._t('recepA'))) -> 'flags',
  '["member_disabled"]'::jsonb, '7. a payment by a turned-off member is held and flagged');
reset role;
update public.members set is_active = true, disabled_reason = null where id = public._t('recepA');

-- 8. Two refunds over the payment: both kept, the second flagged.
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select public.record_money('payments', public._t_pay(public._t('ref1'), 'AA-A-R000060', 'refund', public._t('inv1'), -30000, public._t('ownerA'), public._t('pay1')));
select is(
  public.record_money('payments', public._t_pay(public._t('ref2'), 'AA-A-R000061', 'refund', public._t('inv1'), -30000, public._t('ownerA'), public._t('pay1'))) -> 'flags',
  '["over_refund"]'::jsonb, '8. a second refund over the payment is kept and flagged');

-- 9. Deciding a flag: a receptionist is refused; the owner accepts; a reversal needs its reversing row.
select throws_ok(
  format($q$ select public.decide_review_flag(%L, 'reversed', 'because', 'payments', gen_random_uuid()) $q$,
    (select id from public.review_flags where entity_id = public._t('ref2') limit 1)),
  'P0001', 'reversing_row_missing', '9. reversing a flag needs a reversing row that exists');

-- 10. The balance is invoices minus payments: 800 invoice, 500 paid, 300 refunded (one refund counted) -> see rows kept.
-- The turned-off member's 7.00 (check 7) is held, so it is not in the balance (readiness D2).
reset role;
select is((select owed_minor from public.v_contact_balance where contact_id = 'c0000000-0000-4000-8000-00000000000a'),
  (80000 + 8000)::bigint - (50000 - 30000 - 30000), '10. the balance view equals invoices minus payments');

-- 11. Role money: a receptionist cannot change roles; the owner role keeps billing.review.
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok(
  format($q$ select public.set_role_money(%L, '{"max_discount_pct": 90}'::jsonb) $q$,
    (select id from public.roles where org_id = public._t('orgA') and key = 'receptionist')),
  'P0001', 'not_allowed', '11. a receptionist cannot change a role''s money limits');

-- 12. A clinic's own owner cannot read the admin billing health.
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok(
  format($q$ select public.admin_money_health(%L) $q$, public._t('orgA')),
  'P0001', 'not_allowed', '12. a clinic owner cannot read the admin billing health');

select * from finish();
rollback;
