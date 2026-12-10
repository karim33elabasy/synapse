-- catalog_security: isolation and the write rules of the catalog and doctor tables
-- (specs/003 T025, contracts/server-contract.md "pgTAP tests").
begin;
select plan(24);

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
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'),
       'Recep A', 'recep.a'
from fx f where f.k = 'orgA';
insert into fx select 'branchA', id from public.branches where org_id = (select v from fx where k = 'orgA');
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'recepA', id from public.members where sign_in_name = 'recep.a';
insert into fx select 'ownerB', id from public.members where sign_in_name = 'pgtap.b';

-- Clinic B has one department, created directly (the owner's own writes are checked below).
insert into fx select 'deptB', gen_random_uuid();
insert into public.departments (id, org_id, name)
select (select v from fx where k = 'deptB'), (select v from fx where k = 'orgB'), 'Dental B';

-- Clinic A's history row exists for the price-change checks.
insert into fx select 'deptA', gen_random_uuid();
insert into public.departments (id, org_id, name)
select (select v from fx where k = 'deptA'), (select v from fx where k = 'orgA'), 'Dental A';
insert into fx select 'itemA', gen_random_uuid();
insert into public.catalog_items (id, org_id, department_id, kind, service_type, name, duration_min, default_price_minor)
select (select v from fx where k = 'itemA'), (select v from fx where k = 'orgA'), (select v from fx where k = 'deptA'),
       'service', 'procedure', 'Scaling', 30, 25000;
insert into public.price_changes (id, org_id, item_id, scope, currency, changed_at, new_minor)
select gen_random_uuid(), (select v from fx where k = 'orgA'), (select v from fx where k = 'itemA'),
       'clinic', 'EGP', now(), 25000;

-- 1. Clinic B's owner reads none of clinic A's rows in the eight tables.
set local role authenticated;
set local request.jwt.claims to '{"sub":"b0000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select is((select count(*) from public.departments where org_id = (select v from fx where k = 'orgA'))::int, 0, '1: departments of A are invisible to B');
select is((select count(*) from public.catalog_items where org_id = (select v from fx where k = 'orgA'))::int, 0, '1: catalog items of A are invisible to B');
select is((select count(*) from public.item_prices where org_id = (select v from fx where k = 'orgA'))::int, 0, '1: item prices of A are invisible to B');
select is((select count(*) from public.price_changes where org_id = (select v from fx where k = 'orgA'))::int, 0, '1: price changes of A are invisible to B');
select is((select count(*) from public.doctors where org_id = (select v from fx where k = 'orgA'))::int, 0, '1: doctors of A are invisible to B');
select is((select count(*) from public.doctor_services where org_id = (select v from fx where k = 'orgA'))::int, 0, '1: doctor services of A are invisible to B');
select is((select count(*) from public.doctor_schedules where org_id = (select v from fx where k = 'orgA'))::int, 0, '1: doctor schedules of A are invisible to B');
select is((select count(*) from public.doctor_periods where org_id = (select v from fx where k = 'orgA'))::int, 0, '1: doctor periods of A are invisible to B');

-- 2. A receptionist cannot write departments or doctors.
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok($$ select public.merge_row('departments', gen_random_uuid(), 'PUT',
  jsonb_build_object('org_id', (select v from fx where k = 'orgA'), 'name', 'Nope'), now()) $$,
  'P0001', 'not_allowed', '2: a receptionist cannot add a department');
select throws_ok($$ select public.merge_row('doctors', gen_random_uuid(), 'PUT',
  jsonb_build_object('org_id', (select v from fx where k = 'orgA'), 'name', 'Dr Nope',
    'department_id', (select v from fx where k = 'deptA')), now()) $$,
  'P0001', 'not_allowed', '2: a receptionist cannot add a doctor');

-- 3. A receptionist cannot insert a price change.
select throws_ok($$ insert into public.price_changes (id, org_id, item_id, scope, currency, changed_at,
  updated_by, new_minor) values (gen_random_uuid(), (select v from fx where k = 'orgA'),
  (select v from fx where k = 'itemA'), 'clinic', 'EGP', now(), (select v from fx where k = 'recepA'), 1) $$,
  '42501', null, '3: a receptionist cannot write a price change');

-- 4. The Owner creates a department.
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
insert into fx select 'deptNew', gen_random_uuid();
select lives_ok($$ select public.merge_row('departments', (select v from fx where k = 'deptNew'), 'PUT',
  jsonb_build_object('org_id', (select v from fx where k = 'orgA'), 'name', 'Orthodontics',
    'color_index', 3, 'is_active', true, 'updated_by', (select v from fx where k = 'ownerA')),
  timestamptz '2026-01-01 10:00:00+00') $$, '4: the Owner creates a department');
select is((select name from public.departments where id = (select v from fx where k = 'deptNew')), 'Orthodontics', '4: the department is stored');

-- 5. Made last wins on one column: the later name is kept, the earlier one is ignored.
select public.merge_row('departments', (select v from fx where k = 'deptNew'), 'PATCH',
  jsonb_build_object('name', 'Orthodontic clinic', 'updated_by', (select v from fx where k = 'ownerA')),
  timestamptz '2026-01-01 10:05:00+00');
select public.merge_row('departments', (select v from fx where k = 'deptNew'), 'PATCH',
  jsonb_build_object('name', 'Earlier name', 'updated_by', (select v from fx where k = 'ownerA')),
  timestamptz '2026-01-01 10:01:00+00');
select is((select name from public.departments where id = (select v from fx where k = 'deptNew')), 'Orthodontic clinic', '5: the later name wins');

-- 6. A row may not point at another clinic's department.
select throws_ok($$ select public.merge_row('catalog_items', gen_random_uuid(), 'PUT',
  jsonb_build_object('org_id', (select v from fx where k = 'orgA'), 'name', 'Cross clinic',
    'kind', 'service', 'service_type', 'other', 'duration_min', 15,
    'department_id', (select v from fx where k = 'deptB')), now()) $$,
  'P0001', 'not_allowed', '6: a foreign department id is refused');

-- 7. The same id sent twice gives one row.
insert into fx select 'itemTwice', gen_random_uuid();
select public.merge_row('catalog_items', (select v from fx where k = 'itemTwice'), 'PUT',
  jsonb_build_object('org_id', (select v from fx where k = 'orgA'), 'name', 'Twice',
    'kind', 'service', 'service_type', 'other', 'duration_min', 15,
    'department_id', (select v from fx where k = 'deptA'), 'updated_by', (select v from fx where k = 'ownerA')),
  now());
select public.merge_row('catalog_items', (select v from fx where k = 'itemTwice'), 'PUT',
  jsonb_build_object('org_id', (select v from fx where k = 'orgA'), 'name', 'Twice',
    'kind', 'service', 'service_type', 'other', 'duration_min', 15,
    'department_id', (select v from fx where k = 'deptA'), 'updated_by', (select v from fx where k = 'ownerA')),
  now());
select is((select count(*) from public.catalog_items where id = (select v from fx where k = 'itemTwice'))::int, 1, '7: one row for a repeated id');

-- 8. Price history cannot be changed.
-- The signed-in role holds no UPDATE privilege on the table at all (grants are select and insert only), so the
-- statement is refused outright; with no update policy and the insert-only trigger it could not change a row anyway.
select throws_ok($$update public.price_changes set new_minor = 1 where item_id = (select v from fx where k = 'itemA')$$,
  '42501', null, '8: a price change row cannot be updated (no UPDATE privilege)');
select is((select new_minor from public.price_changes where item_id = (select v from fx where k = 'itemA'))::int, 25000, '8: a price change row cannot be updated');

-- 9. The Arabic search text matches with and without the hamza.
reset role;
select is(public.catalog_search_text('أحمد', '{}'::jsonb, null), public.catalog_search_text('احمد', '{}'::jsonb, null), '9: the search text ignores the hamza');

-- 10. Checks of the two extra rules: search text includes the code and other languages.
select is(public.catalog_search_text('أحمد فاطمة', '{"en":"Scaling"}'::jsonb, 'ab1'), 'احمد فاطمه scaling ab1', '10: the search text joins name, other language and code');

-- 11-14. The effective price follows doctor, then branch, then clinic, then none (specs/003 T115).
insert into fx select 'docX', gen_random_uuid();
insert into public.doctors (id, org_id, name, department_id)
values ((select v from fx where k = 'docX'), (select v from fx where k = 'orgA'), 'Dr Price', (select v from fx where k = 'deptA'));
update public.catalog_items set default_price_minor = 10000 where id = (select v from fx where k = 'itemA');
insert into public.item_prices (id, org_id, item_id, branch_id, price_minor)
values (gen_random_uuid(), (select v from fx where k = 'orgA'), (select v from fx where k = 'itemA'),
        (select v from fx where k = 'branchA'), 20000);
insert into public.item_prices (id, org_id, item_id, doctor_id, price_minor)
values (gen_random_uuid(), (select v from fx where k = 'orgA'), (select v from fx where k = 'itemA'),
        (select v from fx where k = 'docX'), 30000);

select is(public.effective_price((select v from fx where k = 'itemA'), (select v from fx where k = 'branchA'), (select v from fx where k = 'docX')), 30000::bigint, '11: a doctor price wins in every branch');
select is(public.effective_price((select v from fx where k = 'itemA'), (select v from fx where k = 'branchA'), null), 20000::bigint, '12: a branch price applies when no doctor is chosen');
select is(public.effective_price((select v from fx where k = 'itemA'), gen_random_uuid(), null), 10000::bigint, '13: the clinic price applies without a branch or doctor price');
update public.catalog_items set default_price_minor = null where id = (select v from fx where k = 'itemA');
select is(public.effective_price((select v from fx where k = 'itemA'), gen_random_uuid(), null), null::bigint, '14: no price anywhere gives null');

select * from finish();
rollback;
