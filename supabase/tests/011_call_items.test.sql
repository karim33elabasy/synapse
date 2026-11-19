-- Slice 011 US3 (M6): the call list. A member who runs the queue (no appointments.manage, no
-- patients.edit) works the calls of their own branch only; a told call stays told; "Wrong number"
-- sets the built-in "Check phone" flag; the clinic's WhatsApp number is checked.
begin;
select plan(10);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('c0000000-0000-4000-8000-00000000000c', 'pgtap.c@staff.synapse.invalid'),
  ('c2000000-0000-4000-8000-0000000000c2', 'calls.c@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic C',
  '[{"name":"Main","code":"CA"},{"name":"North","code":"CN"}]'::jsonb,
  'c0000000-0000-4000-8000-00000000000c', 'Owner C', 'pgtap.c');
reset request.jwt.claims;

insert into fx select 'brA', id from public.branches where org_id = pg_temp.f('org') and code = 'CA';
insert into fx select 'brB', id from public.branches where org_id = pg_temp.f('org') and code = 'CN';
insert into fx values ('dept', gen_random_uuid()), ('hany', gen_random_uuid()), ('pat', gen_random_uuid()), ('apA', gen_random_uuid()),
  ('apB', gen_random_uuid()), ('abs', gen_random_uuid()), ('ciA', gen_random_uuid()), ('ciB', gen_random_uuid());
insert into fx select 'check', public._uuid_v5(pg_temp.f('org')::text || 'flag' || 'check_phone');
insert into fx select 'vip', public._uuid_v5(pg_temp.f('org')::text || 'flag' || 'vip');
insert into public.departments (id, org_id, name) values (pg_temp.f('dept'), pg_temp.f('org'), 'Dermatology');
insert into public.doctors (id, org_id, name, department_id)
values (pg_temp.f('hany'), pg_temp.f('org'), 'Dr Hany', pg_temp.f('dept'));
insert into public.contacts (id, org_id, code, full_name, phone_e164) values
  (pg_temp.f('pat'), pg_temp.f('org'), 'CA-A-000001', 'Patient One', '+201001234567');
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, status, starts, ends)
values
  (pg_temp.f('apA'), pg_temp.f('org'), pg_temp.f('brA'), pg_temp.f('hany'), pg_temp.f('pat'), 'new', 'desk',
   current_date + 7, 'cancelled', '10:00', '10:15'),
  (pg_temp.f('apB'), pg_temp.f('org'), pg_temp.f('brB'), pg_temp.f('hany'), pg_temp.f('pat'), 'new', 'desk',
   current_date + 7, 'cancelled', '11:00', '11:15');
insert into public.doctor_absences (id, org_id, doctor_id, from_date, to_date, reason_code)
values (pg_temp.f('abs'), pg_temp.f('org'), pg_temp.f('hany'), current_date + 7, current_date + 7, 'sick');

-- A "Calls" member: runs the queue at branch A only, cannot manage bookings or edit patients.
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('org'), 'c2000000-0000-4000-8000-0000000000c2',
       (select r.id from public.roles r where r.org_id = pg_temp.f('org') and r.key = 'receptionist'),
       'Calls C', 'calls.c';
update public.roles set permissions = '{"queue.manage": true, "patients.view": true}'::jsonb,
  limits = limits || jsonb_build_object('branch_ids', jsonb_build_array(pg_temp.f('brA')))
where org_id = pg_temp.f('org') and key = 'receptionist';

select ok(exists (select 1 from public.patient_flags where id = pg_temp.f('check')),
  '1: every clinic has the built-in "Check phone" flag');

set local role authenticated;
set local request.jwt.claims to '{"sub":"c2000000-0000-4000-8000-0000000000c2","role":"authenticated"}';
select lives_ok($$select public.merge_row('call_items', pg_temp.f('ciA'), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('org'), 'branch_id', pg_temp.f('brA'), 'appointment_id', pg_temp.f('apA'),
  'contact_id', pg_temp.f('pat'), 'date', current_date + 7, 'change', 'substitute', 'status', 'open',
  'absence_id', pg_temp.f('abs'), 'group_key', pg_temp.f('abs')::text || '|' || pg_temp.f('pat')::text,
  'old_price_minor', 30000, 'new_price_minor', 35000), now())$$,
  '2: the queue member writes a call of their branch (lowered from appointments.manage)');
select throws_ok($$select public.merge_row('call_items', pg_temp.f('ciB'), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('org'), 'branch_id', pg_temp.f('brB'), 'appointment_id', pg_temp.f('apB'),
  'contact_id', pg_temp.f('pat'), 'date', current_date + 7, 'change', 'cancelled', 'status', 'open'), now())$$,
  'P0001', 'call_branch_scope', '3: a call of another branch is refused');
select lives_ok($$select public.merge_row('reminder_calls', gen_random_uuid(), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('org'), 'branch_id', pg_temp.f('brA'), 'appointment_id', pg_temp.f('apA'),
  'contact_id', pg_temp.f('pat'), 'rule_key', 'doctor_absent', 'call_item_id', pg_temp.f('ciA'),
  'outcome', 'no_answer', 'called_at', now()), now())$$,
  '4: the attempt of a call is kept');
select lives_ok($$select public.merge_row('call_items', pg_temp.f('ciA'), 'PATCH',
  jsonb_build_object('outcome', 'told', 'status', 'closed'), now())$$, '5: Told closes the call');
select lives_ok($$select public.merge_row('call_items', pg_temp.f('ciA'), 'PATCH',
  jsonb_build_object('outcome', 'no_answer', 'status', 'open'), now() + interval '1 second')$$,
  '6: a late "no answer" from another PC is accepted silently');
select lives_ok($$select public.merge_row('contact_flags', gen_random_uuid(), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('org'), 'contact_id', pg_temp.f('pat'), 'flag_id', pg_temp.f('check')), now())$$,
  '7: "Wrong number" sets "Check phone" without patients.edit');
select throws_ok($$select public.merge_row('contact_flags', gen_random_uuid(), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('org'), 'contact_id', pg_temp.f('pat'), 'flag_id', pg_temp.f('vip')), now())$$,
  'P0001', 'not_allowed', '8: any other flag still needs patients.edit');
reset role;

select ok((select outcome = 'told' and status = 'closed' from public.call_items where id = pg_temp.f('ciA')),
  '9: told beats the late no answer');

set local role authenticated;
set local request.jwt.claims to '{"sub":"c0000000-0000-4000-8000-00000000000c","role":"authenticated"}';
select throws_ok($$select public.set_clinic_rules(pg_temp.f('org'), '{"patient_whatsapp":"01001234567"}'::jsonb)$$,
  'P0001', 'invalid_value', '10: the clinic WhatsApp number must be E.164');
reset role;

select * from finish();
rollback;
