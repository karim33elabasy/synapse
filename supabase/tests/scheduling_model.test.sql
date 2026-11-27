-- scheduling_model (phase 2, review B items 2–5, A item 16): the new policy keys, a service's slots, a period's own
-- policy, the attendance columns, visit charge rules and a visit recorded for a past day. Needs
-- 20270220100000_scheduling_model. The branch-scoped specialty / doctor values need 20270220100100 too
-- (scheduling_constraints.test.sql).
begin;
select plan(20);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('5c000000-0000-4000-8000-00000000005c', 'pgtap.sch@staff.synapse.invalid'),
  ('5c100000-0000-4000-8000-0000000005c1', 'pgtap.sch1@staff.synapse.invalid'),
  ('5c200000-0000-4000-8000-0000000005c2', 'pgtap.sch2@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Scheduling clinic', '[{"name":"Main","code":"SC"}]'::jsonb,
  '5c000000-0000-4000-8000-00000000005c', 'Owner SC', 'pgtap.sch');
insert into fx select 'org2', public.create_clinic('Other clinic', '[{"name":"Main","code":"SD"}]'::jsonb,
  '5c200000-0000-4000-8000-0000000005c2', 'Owner SD', 'pgtap.sch2');
reset request.jwt.claims;
insert into fx select 'branch', id from public.branches where org_id = pg_temp.f('org');
insert into fx select 'owner', id from public.members where sign_in_name = 'pgtap.sch';
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('org'), '5c100000-0000-4000-8000-0000000005c1',
       (select r.id from public.roles r where r.org_id = pg_temp.f('org') and r.key = 'receptionist'), 'Recep SC',
       'pgtap.sch1';
insert into fx select 'recep', id from public.members where sign_in_name = 'pgtap.sch1';
insert into fx values ('dept', gen_random_uuid()), ('doc', gen_random_uuid()), ('item', gen_random_uuid()),
  ('file', gen_random_uuid()), ('sched', gen_random_uuid()), ('p1', gen_random_uuid()), ('rule', gen_random_uuid()),
  ('contact', gen_random_uuid()), ('walk', gen_random_uuid()), ('past', gen_random_uuid()),
  ('booked', gen_random_uuid()), ('day', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.f('dept'), pg_temp.f('org'), 'Dermatology');
insert into public.doctors (id, org_id, name, department_id)
values (pg_temp.f('doc'), pg_temp.f('org'), 'Dr S', pg_temp.f('dept'));
insert into public.catalog_items (id, org_id, department_id, kind, service_type, name, default_price_minor, duration_min)
values (pg_temp.f('item'), pg_temp.f('org'), pg_temp.f('dept'), 'service', 'consultation', 'Consultation', 30000, 30),
       (pg_temp.f('file'), pg_temp.f('org'), pg_temp.f('dept'), 'service', 'procedure', 'Open a file', 5000, 5);
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
values (pg_temp.f('contact'), pg_temp.f('org'), 'SC-1', 'Patient S', '+201000000777', pg_temp.f('owner'),
        pg_temp.f('owner'));
insert into public.doctor_schedules (id, org_id, doctor_id, kind)
values (pg_temp.f('sched'), pg_temp.f('org'), pg_temp.f('doc'), 'regular');

-- 1–4. The values of the new keys.
select ok(public._booking_policy_value_ok('estimate_times', '{"v": true}'), 'estimate_times is a yes/no');
select ok(public._booking_policy_value_ok('walk_in_cutoff_min', '{"v": 30}')
          and not public._booking_policy_value_ok('walk_in_cutoff_min', '{"v": 33}'), 'cut-off in steps of 5');
select ok(public._booking_policy_value_ok('confirm_bookings', '{"v": "same_day"}')
          and not public._booking_policy_value_ok('confirm_bookings', '{"v": "always"}'), 'confirm_bookings values');
select is(public._resolve_booking_policy(pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('doc')) -> 'confirm_bookings',
          '{"v": "day_before", "from": "default"}'::jsonb, 'confirming the day before is the default');

set local role authenticated;
set local request.jwt.claims to '{"sub":"5c000000-0000-4000-8000-00000000005c","role":"authenticated"}';

-- 5–6. A service takes 1–4 slots (merge_row carries the column).
select lives_ok($$ select public.merge_row('catalog_items', pg_temp.f('item'), 'PATCH',
  jsonb_build_object('slots', 2, 'updated_by', pg_temp.f('owner')), now()) $$, 'the owner sets a service to 2 slots');
select is((select slots from public.catalog_items where id = pg_temp.f('item')), 2::smallint, 'two slots are stored');

-- 7–8. A period may book differently from the doctor.
select lives_ok($$ select public.merge_row('doctor_periods', pg_temp.f('p1'), 'PUT',
  jsonb_build_object('org_id', pg_temp.f('org'), 'schedule_id', pg_temp.f('sched'), 'doctor_id', pg_temp.f('doc'),
    'branch_id', pg_temp.f('branch'), 'weekday', extract(isodow from current_date + 7)::int, 'starts', '17:00',
    'ends', '21:00', 'policy', 'fixed_time', 'updated_by', pg_temp.f('owner')), now()) $$,
  'a period with its own policy is saved');
select is((select policy from public.doctor_periods where id = pg_temp.f('p1')), 'fixed_time', 'the period books by time');

-- 9. A walk-in-only doctor is still booked ahead in that period.
select lives_ok($$ select public.set_booking_policy(pg_temp.f('org'), 'doctor', null, null, pg_temp.f('doc'), 'policy',
  '"walk_in"'::jsonb) $$, 'the doctor takes walk-ins only');
select lives_ok($$ select public.merge_row('appointments', pg_temp.f('booked'), 'PUT',
  jsonb_build_object('org_id', pg_temp.f('org'), 'branch_id', pg_temp.f('branch'), 'doctor_id', pg_temp.f('doc'),
    'contact_id', pg_temp.f('contact'), 'kind', 'new', 'source', 'phone', 'date', current_date + 7,
    'starts', '17:00', 'ends', '17:30', 'status', 'booked', 'booking_mode', 'fixed_time', 'confirm_state', 'none',
    'updated_by', pg_temp.f('owner')), now()) $$, 'a booking in the evening period that books by time is kept');

-- 11–14. Visit charge rules: the owner ticks "open a file on the first visit"; reception may not; other clinics see nothing.
select lives_ok($$ select public.merge_row('visit_charge_rules', pg_temp.f('rule'), 'PUT',
  jsonb_build_object('org_id', pg_temp.f('org'), 'department_id', pg_temp.f('dept'), 'item_id', pg_temp.f('file'),
    'applies_on', 'first_visit', 'is_active', true, 'updated_by', pg_temp.f('owner')), now()) $$,
  'the owner adds a charge rule');
select is((select applies_on from public.visit_charge_rules where id = pg_temp.f('rule')), 'first_visit',
  'the rule is stored');
set local request.jwt.claims to '{"sub":"5c100000-0000-4000-8000-0000000005c1","role":"authenticated"}';
select throws_ok($$ select public.merge_row('visit_charge_rules', gen_random_uuid(), 'PUT',
  jsonb_build_object('org_id', pg_temp.f('org'), 'department_id', pg_temp.f('dept'), 'item_id', pg_temp.f('item'),
    'applies_on', 'every_visit', 'updated_by', pg_temp.f('recep')), now()) $$, 'P0001', 'not_allowed',
  'reception cannot change charge rules');
set local request.jwt.claims to '{"sub":"5c200000-0000-4000-8000-0000000005c2","role":"authenticated"}';
select is((select count(*) from public.visit_charge_rules), 0::bigint, 'another clinic sees no rule');

-- 15–16. The desk marks the doctor arrived.
set local request.jwt.claims to '{"sub":"5c100000-0000-4000-8000-0000000005c1","role":"authenticated"}';
select lives_ok($$ select public.merge_row('doctor_day_status', pg_temp.f('day'), 'PUT',
  jsonb_build_object('org_id', pg_temp.f('org'), 'branch_id', pg_temp.f('branch'), 'doctor_id', pg_temp.f('doc'),
    'date', current_date, 'status', 'available', 'arrived_at', now(), 'arrived_by', pg_temp.f('recep'),
    'updated_by', pg_temp.f('recep')), now()) $$, 'reception marks the doctor arrived');
select isnt((select arrived_at from public.doctor_day_status where id = pg_temp.f('day')), null, 'the arrival is stored');

-- 17–18. A visit recorded for a past day is kept (its invoice is money); the server notes it once its action exists.
select lives_ok($$ select public.merge_row('appointments', pg_temp.f('past'), 'PUT',
  jsonb_build_object('org_id', pg_temp.f('org'), 'branch_id', pg_temp.f('branch'), 'doctor_id', pg_temp.f('doc'),
    'contact_id', pg_temp.f('contact'), 'kind', 'walk_in', 'source', 'desk', 'date', current_date - 1,
    'status', 'arrived', 'booking_mode', 'walk_in', 'confirm_state', 'none', 'notes', 'the system was down',
    'updated_by', pg_temp.f('recep')), now()) $$, 'a visit of yesterday recorded today is kept');
reset role;
select is((select count(*) from public.audit_log where entity_id = pg_temp.f('past') and action = 'visit_recorded_late'),
  case when exists (select 1 from pg_constraint where conname = 'audit_log_action_check'
                      and pg_get_constraintdef(oid) like '%visit_recorded_late%') then 1::bigint else 0::bigint end,
  'the server writes visit_recorded_late (after 20270220100100)');

-- 19–20. The permission.
select ok(exists (select 1 from public.permission_catalogue() where key = 'visits.record_past'),
  'visits.record_past is in the catalogue');
select is((select permissions ->> 'visits.record_past' from public.roles
           where org_id = pg_temp.f('org') and key = 'receptionist'), null, 'reception does not hold it');

select * from finish();
rollback;
