-- cash_security: isolation and write rules of the cash day tables (specs/006 T014,
-- contracts/server-contract.md "pgTAP"): six checks.
begin;
select plan(6);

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
insert into fx select 'ownerAcct', id from public.cash_accounts
  where org_id = (select v from fx where k = 'orgA') and kind = 'owner';
insert into fx select 'deviceA', gen_random_uuid();
insert into public.devices (id, org_id, branch_id, name, code)
select (select v from fx where k = 'deviceA'), (select v from fx where k = 'orgA'),
       (select v from fx where k = 'branchA'), 'PC Test', 'PCA';
insert into fx select 'drawerA', gen_random_uuid();
insert into public.cash_accounts (id, org_id, branch_id, kind, device_id)
select (select v from fx where k = 'drawerA'), (select v from fx where k = 'orgA'),
       (select v from fx where k = 'branchA'), 'drawer', (select v from fx where k = 'deviceA');
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
select 'c0000000-0000-4000-8000-00000000000a', (select v from fx where k = 'orgA'), 'AA-A-1', 'Patient A',
       '+201000000001', (select v from fx where k = 'ownerA'), (select v from fx where k = 'ownerA');

create function public._t(k text) returns uuid language sql stable as $$ select v from fx where k = $1 $$;
grant execute on function public._t(text) to public;

create function public._t_day(p_id uuid, p_date date, p_opening bigint, p_by uuid)
returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', public._t('orgA'), 'branch_id', public._t('branchA'),
    'cash_account_id', public._t('drawerA'), 'device_id', public._t('deviceA'), 'business_date', p_date,
    'opening_minor', p_opening, 'opened_by', p_by, 'opened_at', now(), 'created_by', p_by, 'updated_by', p_by)
$$;
grant execute on function public._t_day(uuid, date, bigint, uuid) to public;

create function public._t_close(p_day uuid, p_counted bigint, p_expected bigint, p_by uuid)
returns jsonb language sql stable as $$
  select jsonb_build_object('id', gen_random_uuid(), 'org_id', public._t('orgA'), 'cash_day_id', p_day,
    'counted_minor', p_counted, 'expected_minor', p_expected, 'difference_minor', p_counted - p_expected,
    'difference_reason', case when p_counted <> p_expected then 'counting' end,
    'closed_by', p_by, 'closed_at', now(), 'created_by', p_by, 'updated_by', p_by)
$$;
grant execute on function public._t_close(uuid, bigint, bigint, uuid) to public;

create function public._t_dep(p_id uuid, p_receipt text, p_amount bigint, p_by uuid, p_day uuid)
returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', public._t('orgA'), 'receipt_no', p_receipt,
    'group_id', gen_random_uuid(), 'kind', 'deposit',
    'contact_id', 'c0000000-0000-4000-8000-00000000000a', 'branch_id', public._t('branchA'),
    'payment_method_id', public._t('cashA'), 'amount_minor', p_amount, 'currency', 'EGP',
    'received_by', p_by, 'paid_at', now(), 'cash_day_id', p_day, 'created_by', p_by, 'updated_by', p_by)
$$;
grant execute on function public._t_dep(uuid, text, bigint, uuid, uuid) to public;

create function public._t_xfer(p_id uuid, p_day uuid, p_amount bigint, p_by uuid, p_reverses uuid default null)
returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', public._t('orgA'), 'cash_day_id', p_day,
    'from_account_id', public._t('drawerA'), 'to_account_id', public._t('ownerAcct'),
    'amount_minor', p_amount, 'reverses_transfer_id', p_reverses,
    'reason', case when p_reverses is not null then 'mistake' end,
    'moved_by', p_by, 'moved_at', now(), 'created_by', p_by, 'updated_by', p_by)
$$;
grant execute on function public._t_xfer(uuid, uuid, bigint, uuid, uuid) to public;

insert into fx select 'd1', gen_random_uuid();
insert into fx select 'd2', gen_random_uuid();
insert into fx select 'd3', gen_random_uuid();
insert into fx select 'd4', gen_random_uuid();
insert into fx select 'x1', gen_random_uuid();

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select public.record_money('cash_days', public._t_day(public._t('d1'), date '2026-01-01', 10000, public._t('ownerA')));
select public.record_money('payments', public._t_dep(gen_random_uuid(), 'AA-A-R000101', 20000, public._t('ownerA'), public._t('d1')));
select public.record_money('cash_day_closings', public._t_close(public._t('d1'), 30000, 30000, public._t('ownerA')));

-- 1. Isolation: clinic B sees none of clinic A's cash rows.
set local request.jwt.claims to '{"sub":"b0000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select is((select count(*) from public.cash_days)::int + (select count(*) from public.cash_day_closings)::int
  + (select count(*) from public.cash_transfers)::int
  + (select count(*) from public.cash_accounts where org_id = public._t('orgA'))::int, 0,
  '1. another clinic sees none of this clinic''s cash days, closings, transfers or accounts');

-- 2. No direct insert into a cash table.
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok(
  format($q$ insert into public.cash_days (id, org_id, branch_id, cash_account_id, device_id, business_date,
    opening_minor, opened_by, opened_at) values (gen_random_uuid(), %L, %L, %L, %L, date '2026-02-02', 0, %L, now()) $q$,
    public._t('orgA'), public._t('branchA'), public._t('drawerA'), public._t('deviceA'), public._t('ownerA')),
  '42501', null, '2. a member cannot insert a cash day directly');

-- 3. A payment that reaches the server after its day was closed is kept and flagged late_entry.
select is(
  public.record_money('payments', public._t_dep(gen_random_uuid(), 'AA-A-R000102', 500, public._t('ownerA'), public._t('d1'))) -> 'flags',
  '["late_entry"]'::jsonb, '3. a payment arriving after its day was closed is kept and flagged late_entry');

-- 4. A closing difference above the threshold (default 50.00) is kept and flagged.
select public.record_money('cash_days', public._t_day(public._t('d2'), date '2026-01-02', 0, public._t('ownerA')));
select is(
  public.record_money('cash_day_closings', public._t_close(public._t('d2'), 10000, 0, public._t('ownerA'))) -> 'flags',
  '["cash_difference"]'::jsonb, '4. a closing difference above the threshold is kept and flagged');

-- 5. A closing whose expected amount differs from the rows the server holds is flagged.
select public.record_money('cash_days', public._t_day(public._t('d3'), date '2026-01-03', 0, public._t('ownerA')));
select is(
  public.record_money('cash_day_closings', public._t_close(public._t('d3'), 777, 777, public._t('ownerA'))) -> 'flags',
  '["expected_mismatch"]'::jsonb, '5. a closing with a wrong expected amount is kept and flagged expected_mismatch');

-- 6. A receptionist reversing a transfer (owner-only) is flagged no_permission; since readiness D2 (owner decision
-- 2026-12-06) it is held for review instead of kept in the books.
select public.record_money('cash_days', public._t_day(public._t('d4'), date '2026-01-04', 1000, public._t('ownerA')));
select public.record_money('cash_transfers', public._t_xfer(public._t('x1'), public._t('d4'), 500, public._t('ownerA')));
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select is(
  public.record_money('cash_transfers', public._t_xfer(gen_random_uuid(), public._t('d4'), -500, public._t('recepA'), public._t('x1'))) -> 'flags',
  '["no_permission"]'::jsonb, '6. a receptionist reversing a transfer is held and flagged no_permission');

select * from finish();
rollback;
