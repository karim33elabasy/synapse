-- merge_contact: field-level "made last wins" (contracts/server-contract.md, research R5),
-- the server-computed search text, and the rules around contacts and events (T054).
begin;
select plan(33);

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
insert into fx select 'branchB', id from public.branches where org_id = (select v from fx where k = 'orgB');
insert into public.devices (org_id, branch_id, name, code)
select b.org_id, b.id, 'PC', 'A' from public.branches b where b.code in ('AA', 'BB');
insert into fx select 'devA', id from public.devices where org_id = (select v from fx where k = 'orgA');
insert into fx select 'devB', id from public.devices where org_id = (select v from fx where k = 'orgB');
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'recepA', id from public.members where sign_in_name = 'recep.a';
insert into fx select 'ownerB', id from public.members where sign_in_name = 'pgtap.b';

-- The Owner of clinic A is the caller.
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';

-- 1. A new row: every column gets the incoming time.
select public.merge_contact(
  'c0000000-0000-4000-8000-000000000001', 'PUT',
  jsonb_build_object(
    'org_id', (select v from fx where k = 'orgA'), 'code', 'AA-A-000001',
    'full_name', 'أحمد إبراهيم', 'phone_e164', '+201012345678', 'area', 'Maadi',
    'birth_date_is_estimate', 1, 'source', 'walk_in', 'lifecycle', 'active',
    'first_branch_id', (select v from fx where k = 'branchA'),
    'created_at', '2026-01-01T10:00:00Z', 'updated_at', '2026-01-01T10:00:00Z',
    'created_by', (select v from fx where k = 'ownerA'), 'updated_by', (select v from fx where k = 'ownerA'),
    'device_id', (select v from fx where k = 'devA')),
  timestamptz '2026-01-01 10:00:00+00');
select is((select full_name from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), 'أحمد إبراهيم', '1: a new row is inserted');
select is((select field_times ->> 'area' from public.contacts where id = 'c0000000-0000-4000-8000-000000000001')::timestamptz, timestamptz '2026-01-01 10:00:00+00', '1: every column got the incoming time');
select is((select birth_date_is_estimate from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), true, '1: the device integer 1 reads as true');

-- 2. A newer value wins.
select public.merge_contact('c0000000-0000-4000-8000-000000000001', 'PATCH',
  jsonb_build_object('area', 'Nasr City', 'updated_by', (select v from fx where k = 'ownerA')),
  timestamptz '2026-01-01 10:05:00+00');
select is((select area from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), 'Nasr City', '2: a newer value is applied');
select is((select field_times ->> 'area' from public.contacts where id = 'c0000000-0000-4000-8000-000000000001')::timestamptz, timestamptz '2026-01-01 10:05:00+00', '2: and its time is stored');

-- 3. An older value that arrives later is ignored.
select public.merge_contact('c0000000-0000-4000-8000-000000000001', 'PATCH',
  jsonb_build_object('area', 'Old Value', 'updated_by', (select v from fx where k = 'ownerA')),
  timestamptz '2026-01-01 10:00:00+00');
select is((select area from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), 'Nasr City', '3: an older value that arrives later does not replace the current one');

-- 4. Equal time: the later arrival wins.
select public.merge_contact('c0000000-0000-4000-8000-000000000001', 'PATCH',
  jsonb_build_object('area', 'Tie Value', 'updated_by', (select v from fx where k = 'ownerA')),
  timestamptz '2026-01-01 10:05:00+00');
select is((select area from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), 'Tie Value', '4: at an equal time the later arrival wins');

-- 5. A clock ahead counts as the arrival time.
select public.merge_contact('c0000000-0000-4000-8000-000000000001', 'PATCH',
  jsonb_build_object('notes', 'from the future', 'updated_by', (select v from fx where k = 'ownerA')),
  timestamptz '2099-01-01 00:00:00+00');
select is((select notes from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), 'from the future', '5: a value from a fast clock is still applied');
select cmp_ok((select field_times ->> 'notes' from public.contacts where id = 'c0000000-0000-4000-8000-000000000001')::timestamptz, '<=', now(), '5: but counted as made at arrival, not in 2099');

-- 6. Different columns are independent.
select public.merge_contact('c0000000-0000-4000-8000-000000000001', 'PATCH',
  jsonb_build_object('area', 'Stale A', 'updated_by', (select v from fx where k = 'ownerA')),
  timestamptz '2026-01-01 10:00:00+00');
select public.merge_contact('c0000000-0000-4000-8000-000000000001', 'PATCH',
  jsonb_build_object('phone2', '+201112223334', 'updated_by', (select v from fx where k = 'ownerA')),
  timestamptz '2026-01-01 10:03:00+00');
select is((select area from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), 'Tie Value', '6: the older column is ignored');
select is((select phone2 from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), '+201112223334', '6: the other column is applied');

-- 7. A second PUT of the same id behaves as a patch of all its columns.
select public.merge_contact(
  'c0000000-0000-4000-8000-000000000001', 'PUT',
  jsonb_build_object(
    'org_id', (select v from fx where k = 'orgA'), 'code', 'AA-A-000001',
    'full_name', 'Renamed Later', 'phone_e164', '+201012345678', 'area', 'Zamalek',
    'updated_by', (select v from fx where k = 'ownerA')),
  timestamptz '2026-01-01 11:00:00+00');
select is((select full_name from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), 'Renamed Later', '7: a repeated PUT updates the row');
select is((select count(*) from public.contacts where id = 'c0000000-0000-4000-8000-000000000001')::int, 1, '7: and never duplicates it');

-- 8. The patient number never changes.
select public.merge_contact('c0000000-0000-4000-8000-000000000001', 'PATCH',
  jsonb_build_object('code', 'AA-A-999999', 'updated_by', (select v from fx where k = 'ownerA')),
  timestamptz '2026-01-01 12:00:00+00');
select is((select code from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), 'AA-A-000001', '8: a different code in a patch is ignored');

-- The server writes who and when (from the session), not the app.
select is((select updated_by from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), (select v from fx where k = 'ownerA'), 'updated_by is the caller');
select cmp_ok((select server_received_at from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), '>', timestamptz '2026-11-01 00:00:00+00', 'the server arrival time is stamped');

-- 9. A stated author who is not the sender is refused.
select throws_ok(
  format($$ select public.merge_contact('c0000000-0000-4000-8000-000000000001', 'PATCH', jsonb_build_object('area', 'x', 'updated_by', %L), now()) $$, (select v from fx where k = 'recepA')),
  'P0001', 'actor_mismatch', '9: a change that names another member is refused');

-- 12. Unknown operation.
select throws_ok($$ select public.merge_contact('c0000000-0000-4000-8000-000000000001', 'DELETE', '{}'::jsonb, now()) $$, 'P0001', 'invalid_op', 'an unknown operation is refused');

-- Search text is computed on the server from the merged state (same rules as the app).
select is((select search_text from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'), 'renamed later 201012345678 01012345678 1012345678 201112223334 01112223334 1112223334 aa-a-000001', 'search text follows the merged name and phones');
select is(public.search_normalize('أَحْمَد إبراهيم ٠١٢ ۰۱۲ ة ى ؤ ئ'), 'احمد ابراهيم 012 012 ه ي و ي', 'search_normalize: diacritics, letters and digits');
select is(public.search_normalize('  Mona   ALI '), 'mona ali', 'search_normalize: lower case and single spaces');

-- 10. Another clinic cannot read, change or create into this one.
set local request.jwt.claims to '{"sub":"b0000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select throws_ok($$ select public.merge_contact('c0000000-0000-4000-8000-000000000001', 'PATCH', '{"area":"hack"}'::jsonb, now()) $$, 'P0001', 'not_allowed', 'another clinic cannot change this patient');
select throws_ok(
  format($$ select public.merge_contact('c0000000-0000-4000-8000-0000000000bb', 'PUT', jsonb_build_object('org_id', %L, 'code', 'AA-X-1', 'full_name', 'Intruder', 'phone_e164', '+201000000000'), now()) $$, (select v from fx where k = 'orgA')),
  'P0001', 'not_allowed', 'another clinic cannot create a patient in this one');
select is_empty($$ select 1 from public.contacts $$, 'another clinic reads no patients of this one');

-- A receptionist can register patients (patients.create).
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select lives_ok(
  format($$ select public.merge_contact('c0000000-0000-4000-8000-000000000002', 'PUT', jsonb_build_object('org_id', %L, 'code', 'AA-A-000002', 'full_name', 'Second Patient', 'phone_e164', '+201099999999', 'source', 'walk_in', 'lifecycle', 'active', 'first_branch_id', %L, 'device_id', %L, 'updated_by', %L), now()) $$,
    (select v from fx where k = 'orgA'), (select v from fx where k = 'branchA'), (select v from fx where k = 'devA'), (select v from fx where k = 'recepA')),
  'a receptionist can register a patient');
select is((select created_by from public.contacts where id = 'c0000000-0000-4000-8000-000000000002'), (select v from fx where k = 'recepA'), 'created_by is the receptionist, from the session');

-- 14. The tables cannot be written directly.
select throws_ok($$ insert into public.contacts (id, org_id, code, full_name, phone_e164) select gen_random_uuid(), org_id, 'AA-Z-1', 'Direct', '+2010' from public.branches limit 1 $$, '42501', null, 'no direct insert into contacts');
select is_empty($$ update public.contacts set full_name = 'Hacked' returning 1 $$, 'no direct update of contacts');

-- 15. Events: insert-only, by the author, idempotent.
select lives_ok(
  format($$ insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, branch_id, actor_member_id, data, source, updated_by, created_by) values ('e0000000-0000-4000-8000-000000000001', %L, 'c0000000-0000-4000-8000-000000000002', 'contact_created', now(), %L, %L, '{}'::jsonb, 'manual', %L, %L) on conflict (id) do nothing $$,
    (select v from fx where k = 'orgA'), (select v from fx where k = 'branchA'), (select v from fx where k = 'recepA'), (select v from fx where k = 'recepA'), (select v from fx where k = 'recepA')),
  'a member writes an event under their own name');
select lives_ok(
  format($$ insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, branch_id, actor_member_id, data, source, updated_by, created_by) values ('e0000000-0000-4000-8000-000000000001', %L, 'c0000000-0000-4000-8000-000000000002', 'contact_created', now(), %L, %L, '{}'::jsonb, 'manual', %L, %L) on conflict (id) do nothing $$,
    (select v from fx where k = 'orgA'), (select v from fx where k = 'branchA'), (select v from fx where k = 'recepA'), (select v from fx where k = 'recepA'), (select v from fx where k = 'recepA')),
  'sending the same event twice has no effect');
select throws_ok(
  format($$ insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, branch_id, actor_member_id, data, source, updated_by, created_by) values (gen_random_uuid(), %L, 'c0000000-0000-4000-8000-000000000002', 'contact_created', now(), %L, %L, '{}'::jsonb, 'manual', %L, %L) $$,
    (select v from fx where k = 'orgA'), (select v from fx where k = 'branchA'), (select v from fx where k = 'ownerA'), (select v from fx where k = 'ownerA'), (select v from fx where k = 'ownerA')),
  '42501', null, 'an event that names another member is refused');

reset role;
select is((select count(*) from public.events where id = 'e0000000-0000-4000-8000-000000000001')::int, 1, 'the event exists once');
select throws_ok($$ update public.events set source = 'x' where id = 'e0000000-0000-4000-8000-000000000001' $$, 'P0001', null, 'events are insert-only');

select * from finish();
rollback;
