-- booking_security: isolation and write rules of the booking and queue tables
-- (specs/004 T014, contracts/server-contract.md "pgTAP tests"). Check 9 (set_clinic_rules) is
-- in check 9 below.
begin;
select plan(16);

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

-- A receptionist whose role holds only queue.manage.
update public.roles set permissions = '{"patients.view": true, "queue.manage": true}'::jsonb
where org_id = (select v from fx where k = 'orgA') and key = 'receptionist';
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'a1000000-0000-4000-8000-0000000000a1',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'), 'Recep A', 'recep.a'
from fx f where f.k = 'orgA';
insert into fx select 'branchA', id from public.branches where org_id = (select v from fx where k = 'orgA');
insert into fx select 'branchB', id from public.branches where org_id = (select v from fx where k = 'orgB');
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'recepA', id from public.members where sign_in_name = 'recep.a';
insert into fx select 'ownerB', id from public.members where sign_in_name = 'pgtap.b';

insert into fx select 'deptA', gen_random_uuid();
insert into public.departments (id, org_id, name) select (select v from fx where k = 'deptA'), (select v from fx where k = 'orgA'), 'Dental A';
insert into fx select 'deptB', gen_random_uuid();
insert into public.departments (id, org_id, name) select (select v from fx where k = 'deptB'), (select v from fx where k = 'orgB'), 'Dental B';
insert into fx select 'docA', gen_random_uuid();
insert into public.doctors (id, org_id, name, department_id)
select (select v from fx where k = 'docA'), (select v from fx where k = 'orgA'), 'Dr A', (select v from fx where k = 'deptA');
insert into fx select 'docB', gen_random_uuid();
insert into public.doctors (id, org_id, name, department_id)
select (select v from fx where k = 'docB'), (select v from fx where k = 'orgB'), 'Dr B', (select v from fx where k = 'deptB');
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
select 'c0000000-0000-4000-8000-00000000000a', (select v from fx where k = 'orgA'), 'AA-A-1', 'Patient A', '+201000000001',
       (select v from fx where k = 'ownerA'), (select v from fx where k = 'ownerA');
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
select 'c0000000-0000-4000-8000-00000000000b', (select v from fx where k = 'orgB'), 'BB-A-1', 'Patient B', '+201000000002',
       (select v from fx where k = 'ownerB'), (select v from fx where k = 'ownerB');

-- One booked appointment, one ticket and one move in clinic A (table owner writes).
insert into fx select 'apptA', gen_random_uuid();
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, date, starts, ends, status)
select (select v from fx where k = 'apptA'), (select v from fx where k = 'orgA'), (select v from fx where k = 'branchA'),
       (select v from fx where k = 'docA'), 'c0000000-0000-4000-8000-00000000000a', 'new', current_date, '10:00', '10:30', 'booked';
insert into fx select 'tickA', gen_random_uuid();
insert into public.queue_tickets (id, org_id, appointment_id, branch_id, doctor_id, contact_id, date, ticket_no, due_key, status)
select (select v from fx where k = 'tickA'), (select v from fx where k = 'orgA'), (select v from fx where k = 'apptA'),
       (select v from fx where k = 'branchA'), (select v from fx where k = 'docA'), 'c0000000-0000-4000-8000-00000000000a',
       current_date, 'A-1', 600, 'waiting';
insert into public.queue_moves (id, org_id, ticket_id, appointment_id, action, from_key, to_key, reason_code, moved_by, at)
select gen_random_uuid(), (select v from fx where k = 'orgA'), (select v from fx where k = 'tickA'), (select v from fx where k = 'apptA'),
       'move', 600, 700, 'r1', (select v from fx where k = 'recepA'), now();

-- 1. Isolation.
set local role authenticated;
set local request.jwt.claims to '{"sub":"b0000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select is((select count(*) from public.appointments)::int + (select count(*) from public.queue_tickets)::int
  + (select count(*) from public.queue_moves)::int + (select count(*) from public.booking_policy_settings)::int, 0,
  '1: clinic B sees none of clinic A booking rows');

-- 2. queue.manage alone cannot book.
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok($$ select public.merge_row('appointments', gen_random_uuid(), 'PUT',
  jsonb_build_object('org_id', (select v from fx where k = 'orgA'), 'branch_id', (select v from fx where k = 'branchA'),
    'doctor_id', (select v from fx where k = 'docA'), 'contact_id', 'c0000000-0000-4000-8000-00000000000a',
    'kind', 'new', 'date', current_date, 'starts', '11:00', 'ends', '11:30', 'status', 'booked'), now()) $$,
  'P0001', 'not_allowed', '2: no appointments.manage, no booking');

-- 3. queue.manage may mark arrived, cannot change the time.
select lives_ok($$ select public.merge_row('appointments', (select v from fx where k = 'apptA'), 'PATCH',
  jsonb_build_object('org_id', (select v from fx where k = 'orgA'), 'status', 'arrived'), now()) $$,
  '3: queue.manage marks arrived');
select throws_ok($$ select public.merge_row('appointments', (select v from fx where k = 'apptA'), 'PATCH',
  jsonb_build_object('org_id', (select v from fx where k = 'orgA'), 'starts', '12:00', 'ends', '12:30'), now()) $$,
  'P0001', 'not_allowed', '3: queue.manage cannot change the time');

-- 4. A receptionist cannot change booking settings.
select throws_ok($$ select public.merge_row('booking_policy_settings', gen_random_uuid(), 'PUT',
  jsonb_build_object('org_id', (select v from fx where k = 'orgA'), 'level', 'institution',
    'key', 'policy', 'value', '{"v":"fixed_time"}'::jsonb), now()) $$,
  'P0001', 'invalid_op', '4: booking settings never sync through merge_row');
select throws_ok($$ select public.set_booking_policy((select v from fx where k = 'orgA'), 'institution', null, null, null,
  'allow_over', 'true'::jsonb) $$,
  'P0001', 'forbidden', '4: no booking.settings, no policy change');

-- 5. queue_moves: no update or delete; another member's moved_by refused.
select throws_ok($$ update public.queue_moves set reason_code = 'x' $$, '42501', null, '5: moves cannot be updated');
select throws_ok($$ delete from public.queue_moves $$, '42501', null, '5: moves cannot be deleted');
select throws_ok($$ insert into public.queue_moves (id, org_id, ticket_id, appointment_id, action, from_key, to_key, reason_code, moved_by, at)
  select gen_random_uuid(), (select v from fx where k = 'orgA'), (select v from fx where k = 'tickA'), (select v from fx where k = 'apptA'),
         'move', 1, 2, 'r1', (select v from fx where k = 'ownerA'), now() $$,
  '42501', null, '5: a move for another member is refused');

-- 6. Same-clinic FKs (owner A pointing at clinic B's patient).
reset role;
select throws_ok($$ insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, date, starts, ends, status)
  select gen_random_uuid(), (select v from fx where k = 'orgA'), (select v from fx where k = 'branchA'), (select v from fx where k = 'docA'),
         'c0000000-0000-4000-8000-00000000000b', 'new', current_date, '13:00', '13:30', 'booked' $$,
  '23503', null, '6: an appointment cannot point at another clinic patient');

-- 7. Ticket key unique among live tickets.
select throws_ok($$ insert into public.queue_tickets (id, org_id, appointment_id, branch_id, doctor_id, contact_id, date, ticket_no, due_key, status)
  select gen_random_uuid(), (select v from fx where k = 'orgA'), (select v from fx where k = 'apptA'),
         (select v from fx where k = 'branchA'), (select v from fx where k = 'docA'), 'c0000000-0000-4000-8000-00000000000a',
         current_date, 'A-1', 700, 'waiting' $$, '23505', null, '7: a second live ticket with the same number is refused');

-- 10. Walk-in must have no times; fixed-time must have them.
select throws_ok($$ insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, date, starts, ends, status)
  select gen_random_uuid(), (select v from fx where k = 'orgA'), (select v from fx where k = 'branchA'), (select v from fx where k = 'docA'),
         'c0000000-0000-4000-8000-00000000000a', 'walk_in', current_date, '09:00', '09:30', 'booked' $$,
  '23514', null, '10: a walk-in with times is refused');

-- 9. set_clinic_rules: the owner saves, an unknown key is refused, the currency is locked once a
-- price exists, a member without settings.clinic is refused.
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok($$ select public.set_clinic_rules((select v from fx where k = 'orgA'),
  '{"clock":"24h","country":"SA","booking":{"queue_rule":"booked_when_due"}}'::jsonb) $$,
  '9: the owner sets the clock, the country and a booking default');
select throws_ok($$ select public.set_clinic_rules((select v from fx where k = 'orgA'), '{"nope":1}'::jsonb) $$,
  'P0001', 'invalid_value', '9: an unknown key is refused');
reset role;
insert into public.catalog_items (id, org_id, department_id, kind, service_type, name, duration_min, default_price_minor)
select gen_random_uuid(), (select v from fx where k = 'orgA'), (select v from fx where k = 'deptA'),
       'service', 'procedure', 'Scaling', 30, 25000;
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok($$ select public.set_clinic_rules((select v from fx where k = 'orgA'), '{"currency":"USD"}'::jsonb) $$,
  'P0001', 'currency_locked', '9: the currency cannot change once a price exists');
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok($$ select public.set_clinic_rules((select v from fx where k = 'orgA'), '{"clock":"12h"}'::jsonb) $$,
  'P0001', 'not_allowed', '9: a member without settings.clinic is refused');
reset role;

select * from finish();
rollback;
