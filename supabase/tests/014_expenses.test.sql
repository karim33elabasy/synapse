-- Slice 014 T061: clinic expenses (contracts/server-contract.md "pgTAP"): the 8 cases.
-- A broken rule keeps the row and flags it; only a malformed row is refused.
begin;
select plan(14);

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
insert into fx select 'catA', id from public.expense_categories
  where org_id = (select v from fx where k = 'orgA') order by sort limit 1;
insert into fx select 'acctB', id from public.cash_accounts
  where org_id = (select v from fx where k = 'orgB') and kind = 'owner';
insert into fx select 'deviceA', gen_random_uuid();
insert into public.devices (id, org_id, branch_id, name, code)
select (select v from fx where k = 'deviceA'), (select v from fx where k = 'orgA'),
       (select v from fx where k = 'branchA'), 'PC Test', 'PCA';
insert into fx select 'drawerA', gen_random_uuid();
insert into public.cash_accounts (id, org_id, branch_id, kind, device_id)
select (select v from fx where k = 'drawerA'), (select v from fx where k = 'orgA'),
       (select v from fx where k = 'branchA'), 'drawer', (select v from fx where k = 'deviceA');
insert into fx select 'bankA', gen_random_uuid();
insert into public.cash_accounts (id, org_id, branch_id, kind)
select (select v from fx where k = 'bankA'), (select v from fx where k = 'orgA'),
       (select v from fx where k = 'branchA'), 'bank';

create function pg_temp.f(k text) returns uuid language sql stable as $$ select v from fx where k = $1 $$;
grant execute on function pg_temp.f(text) to public;

-- One expense row as the PC uploads it.
create function pg_temp.exp(p_id uuid, p_amount bigint, p_by uuid, p_account text default 'drawerA',
                            p_day text default 'd1', p_reverses uuid default null, p_approval uuid default null)
returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', pg_temp.f('orgA'), 'branch_id', pg_temp.f('branchA'),
    'category_id', pg_temp.f('catA'), 'amount_minor', p_amount, 'currency', 'EGP',
    'account_id', pg_temp.f(p_account), 'cash_day_id', pg_temp.f(p_day), 'device_id', pg_temp.f('deviceA'),
    'spent_at', current_date, 'recorded_by', p_by, 'created_by', p_by, 'created_at', now(),
    'reverses_expense_id', p_reverses, 'reason', case when p_reverses is not null then 'wrong amount' end,
    'approval_id', p_approval)
$$;
grant execute on function pg_temp.exp(uuid, bigint, uuid, text, text, uuid, uuid) to public;
-- Reads the flags the server raised whatever the caller's role (readiness D1: review_flags are visible only to
-- reviewers since 2026-12-06).
create function pg_temp.flags(p_id uuid) returns text[] language sql stable security definer as $$
  select coalesce(array_agg(rule order by rule), '{}') from public.review_flags where entity_id = p_id $$;
grant execute on function pg_temp.flags(uuid) to public;

insert into fx select k, gen_random_uuid()
from unnest(array['d1', 'd2', 'e1', 'e2', 'e3', 'e4', 'e5', 'e6', 'r1', 'r2', 'appr']) k;

-- An approved expense approval of 700 for e3 (decided by the Owner).
insert into public.approvals (id, org_id, branch_id, kind, entity, entity_id, requested_by, amount_minor, reason,
                              status, decided_by, decided_at, expires_on)
values (pg_temp.f('appr'), pg_temp.f('orgA'), pg_temp.f('branchA'), 'expense', 'expenses', pg_temp.f('e3'),
        pg_temp.f('recepA'), 70000, 'monthly gas bill', 'approved', pg_temp.f('ownerA'), now(), current_date + 1);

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

-- 1. A drawer expense is kept; the same id again does nothing.
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select is(public.record_expense(pg_temp.exp(pg_temp.f('e1'), 15000, pg_temp.f('recepA'))) -> 'flags', '[]'::jsonb,
  '1: a drawer expense within the limit has no flags');
select is((public.record_expense(pg_temp.exp(pg_temp.f('e1'), 15000, pg_temp.f('recepA'))) ->> 'duplicate')::boolean,
  true, '1: the second upload of the same id does nothing');
select is((select count(*) from public.expenses where id = pg_temp.f('e1'))::int, 1, '1: one row');

-- 2. Over the receptionist's limit (500) without approval: kept and flagged.
select lives_ok($$ select public.record_expense(pg_temp.exp(pg_temp.f('e2'), 60000, pg_temp.f('recepA'))) $$,
  '2: an expense over the limit is kept');
select is(pg_temp.flags(pg_temp.f('e2')), array['over_expense_limit'], '2: and flagged over_expense_limit');

-- 3. The same amount with an approved approval of at least that amount: not flagged.
select is(public.record_expense(pg_temp.exp(pg_temp.f('e3'), 60000, pg_temp.f('recepA'), p_approval => pg_temp.f('appr')))
  -> 'flags', '[]'::jsonb, '3: an approved expense over the limit has no flags');

-- 4. A bank expense by a receptionist: kept and flagged.
select public.record_expense(pg_temp.exp(pg_temp.f('e4'), 10000, pg_temp.f('recepA'), 'bankA', null));
select is(pg_temp.flags(pg_temp.f('e4')), array['account_not_allowed'], '4: a bank expense by a receptionist is flagged');

-- 5. On a closed day: kept and flagged.
select public.record_expense(pg_temp.exp(pg_temp.f('e5'), 10000, pg_temp.f('recepA'), 'drawerA', 'd2'));
select is(pg_temp.flags(pg_temp.f('e5')), array['late_entry'], '5: an expense on a closed day is flagged late_entry');

-- 6. A reversal makes −amount; a second reversal is kept and flagged.
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select public.record_expense(pg_temp.exp(pg_temp.f('r1'), -15000, pg_temp.f('ownerA'), p_reverses => pg_temp.f('e1')));
select is((select amount_minor from public.expenses where reverses_expense_id = pg_temp.f('e1')), -15000::bigint,
  '6: the reversal is the negative amount');
select public.record_expense(pg_temp.exp(pg_temp.f('r2'), -15000, pg_temp.f('ownerA'), p_reverses => pg_temp.f('e1')));
select is(pg_temp.flags(pg_temp.f('r2')), array['bad_reversal'], '6: a second reversal is kept and flagged bad_reversal');

-- 7. An account from another clinic is refused; another clinic cannot read the expense.
select throws_ok($$ select public.record_expense(pg_temp.exp(pg_temp.f('e6'), 10000, pg_temp.f('ownerA'), 'acctB', null)) $$,
  'P0001', 'bad_row', '7: an account of another clinic is refused');
set local request.jwt.claims to '{"sub":"b0000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select is((select count(*) from public.expenses)::int, 0, '7: a member of another clinic reads no expenses');

-- 8. merge_row on categories without expenses.manage.
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok($$ select public.merge_row('expense_categories', gen_random_uuid(), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgA'), 'name_i18n', jsonb_build_object('ar', 'شاي', 'en', 'Tea'), 'sort', 99), now()) $$,
  'P0001', 'not_allowed', '8: a receptionist cannot add a category');
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok($$ select public.merge_row('expense_categories', gen_random_uuid(), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgA'), 'name_i18n', jsonb_build_object('ar', 'شاي', 'en', 'Tea'), 'sort', 99), now()) $$,
  '8: the Owner adds a category');

select * from finish();
rollback;
