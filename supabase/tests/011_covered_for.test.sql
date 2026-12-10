-- Slice 011 T031: a substitute covers in place (covered_for_doctor_id), conflict detection keys on
-- the covered doctor, and a decision is refused outside the member's branches.
begin;
select plan(8);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.b@staff.synapse.invalid'),
  ('b2000000-0000-4000-8000-0000000000b2', 'recep.b@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic B',
  '[{"name":"Main","code":"BA"},{"name":"North","code":"BN"}]'::jsonb,
  'b0000000-0000-4000-8000-00000000000b', 'Owner B', 'pgtap.b');
reset request.jwt.claims;

insert into fx select 'brA', id from public.branches where org_id = pg_temp.f('org') and code = 'BA';
insert into fx select 'brB', id from public.branches where org_id = pg_temp.f('org') and code = 'BN';
insert into fx select 'owner', id from public.members where sign_in_name = 'pgtap.b';
insert into fx values ('dept', gen_random_uuid()), ('hany', gen_random_uuid()), ('mona', gen_random_uuid()),
  ('sch', gen_random_uuid()), ('per', gen_random_uuid()), ('pat', gen_random_uuid()), ('pat2', gen_random_uuid()),
  ('ap1', gen_random_uuid()), ('ap2', gen_random_uuid()), ('apB', gen_random_uuid()), ('abs', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.f('dept'), pg_temp.f('org'), 'Dermatology');
insert into public.doctors (id, org_id, name, department_id) values
  (pg_temp.f('hany'), pg_temp.f('org'), 'Dr Hany', pg_temp.f('dept')),
  (pg_temp.f('mona'), pg_temp.f('org'), 'Dr Mona', pg_temp.f('dept'));
insert into public.doctor_schedules (id, org_id, doctor_id, kind) values (pg_temp.f('sch'), pg_temp.f('org'), pg_temp.f('hany'), 'regular');
insert into public.doctor_periods (id, org_id, schedule_id, doctor_id, branch_id, weekday, starts, ends)
values (pg_temp.f('per'), pg_temp.f('org'), pg_temp.f('sch'), pg_temp.f('hany'), pg_temp.f('brA'), 1, '10:00', '14:00');
insert into public.contacts (id, org_id, code, full_name, phone_e164) values
  (pg_temp.f('pat'), pg_temp.f('org'), 'BA-A-000001', 'Patient One', '+201001234567'),
  (pg_temp.f('pat2'), pg_temp.f('org'), 'BA-A-000002', 'Patient Two', '+201001234568');
-- Two booking-order bookings of Hany next week, numbers 3 and 4, and one at branch B.
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, status,
  booking_mode, period_id, booking_no, starts, ends) values
  (pg_temp.f('ap1'), pg_temp.f('org'), pg_temp.f('brA'), pg_temp.f('hany'), pg_temp.f('pat'), 'new', 'desk',
   current_date + 7, 'booked', 'booking_order', pg_temp.f('per'), 3, null, null),
  (pg_temp.f('ap2'), pg_temp.f('org'), pg_temp.f('brA'), pg_temp.f('hany'), pg_temp.f('pat2'), 'new', 'desk',
   current_date + 7, 'booked', 'booking_order', pg_temp.f('per'), 4, null, null),
  (pg_temp.f('apB'), pg_temp.f('org'), pg_temp.f('brB'), pg_temp.f('hany'), pg_temp.f('pat2'), 'new', 'desk',
   current_date + 8, 'booked', 'fixed_time', null, null, '10:00', '10:15');  -- appointments_times: a fixed-time booking carries its times
insert into public.doctor_absences (id, org_id, doctor_id, from_date, to_date, reason_code)
values (pg_temp.f('abs'), pg_temp.f('org'), pg_temp.f('hany'), current_date + 7, current_date + 8, 'sick');

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('org'), 'b2000000-0000-4000-8000-0000000000b2',
       (select r.id from public.roles r where r.org_id = pg_temp.f('org') and r.key = 'receptionist'),
       'Recep B', 'recep.b';
insert into fx select 'recep', id from public.members where sign_in_name = 'recep.b';
update public.roles set limits = limits || jsonb_build_object('branch_ids', jsonb_build_array(pg_temp.f('brA')))
where org_id = pg_temp.f('org') and key = 'receptionist';

set local role authenticated;
set local request.jwt.claims to '{"sub":"b2000000-0000-4000-8000-0000000000b2","role":"authenticated"}';
select throws_ok($$select public.merge_row('appointments', pg_temp.f('ap1'), 'PATCH',
  jsonb_build_object('doctor_id', pg_temp.f('mona')), now())$$,
  'P0001', 'covered_for_mismatch', '1: a doctor change in place without covered_for is refused');
select throws_ok($$select public.merge_row('appointments', pg_temp.f('ap1'), 'PATCH',
  jsonb_build_object('doctor_id', pg_temp.f('mona'), 'covered_for_doctor_id', pg_temp.f('mona')), now())$$,
  'P0001', 'covered_for_mismatch', '2: a cover must name the doctor the booking belongs to');
select lives_ok($$select public.merge_row('appointments', pg_temp.f('ap1'), 'PATCH',
  jsonb_build_object('doctor_id', pg_temp.f('mona'), 'covered_for_doctor_id', pg_temp.f('hany')), now())$$,
  '3: Dr Mona covers the booking for Dr Hany');
reset role;

select ok((select doctor_id = pg_temp.f('mona') and covered_for_doctor_id = pg_temp.f('hany') and booking_no = 3
             and period_id = pg_temp.f('per')
           from public.appointments where id = pg_temp.f('ap1')),
          '4: the covered booking keeps its period and number');
select is_empty($$select * from public._booking_conflicts_found(pg_temp.f('org'), pg_temp.f('mona'),
  pg_temp.f('brA'), current_date + 7)$$, '5: nothing clashes with the substitute''s own numbers');
-- Give Hany's other booking the covered booking's number: the clash is found under Hany.
update public.appointments set booking_no = 3 where id = pg_temp.f('ap2');
select ok(exists (select 1 from public._booking_conflicts_found(pg_temp.f('org'), pg_temp.f('hany'),
  pg_temp.f('brA'), current_date + 7) f where f.kind = 'same_number'),
  '6: numbers are checked in the covered doctor''s period');

set local role authenticated;
set local request.jwt.claims to '{"sub":"b2000000-0000-4000-8000-0000000000b2","role":"authenticated"}';
select lives_ok($$insert into public.absence_decisions (id, org_id, absence_id, branch_id, appointment_id,
  contact_id, kind, substitute_doctor_id, round, decided_by, decided_at)
  values (gen_random_uuid(), pg_temp.f('org'), pg_temp.f('abs'), pg_temp.f('brA'), pg_temp.f('ap1'),
          pg_temp.f('pat'), 'substitute', pg_temp.f('mona'), 0, pg_temp.f('recep'), now())$$,
  '7: a decision in the member''s branch is saved');
select throws_ok($$insert into public.absence_decisions (id, org_id, absence_id, branch_id, appointment_id,
  contact_id, kind, round, decided_by, decided_at)
  values (gen_random_uuid(), pg_temp.f('org'), pg_temp.f('abs'), pg_temp.f('brB'), pg_temp.f('apB'),
          pg_temp.f('pat2'), 'cancel', 0, pg_temp.f('recep'), now())$$,
  'P0001', 'decision_branch_scope', '8: a decision for another branch is refused');
reset role;

select * from finish();
rollback;
