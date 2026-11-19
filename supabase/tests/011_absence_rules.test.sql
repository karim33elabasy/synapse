-- Slice 011 T012: recording a doctor absence through merge_row — the doctors.absence permission,
-- no start in the past, and branch scope (a receptionist of branch A cannot record for branch B).
begin;
select plan(9);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('a2000000-0000-4000-8000-0000000000a2', 'recep.a@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A',
  '[{"name":"Main","code":"AA"},{"name":"North","code":"AN"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
reset request.jwt.claims;

insert into fx select 'branchA', id from public.branches where org_id = pg_temp.f('orgA') and code = 'AA';
insert into fx select 'branchB', id from public.branches where org_id = pg_temp.f('orgA') and code = 'AN';
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'docA', gen_random_uuid();
insert into fx select 'deptA', gen_random_uuid();
insert into public.departments (id, org_id, name) values (pg_temp.f('deptA'), pg_temp.f('orgA'), 'Dermatology');
insert into public.doctors (id, org_id, name, department_id)
values (pg_temp.f('docA'), pg_temp.f('orgA'), 'Dr Hany', pg_temp.f('deptA'));
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('orgA'), 'a2000000-0000-4000-8000-0000000000a2',
       (select r.id from public.roles r where r.org_id = pg_temp.f('orgA') and r.key = 'receptionist'),
       'Recep A', 'recep.a';
-- The receptionist works in branch A only.
update public.roles set limits = limits || jsonb_build_object('branch_ids', jsonb_build_array(pg_temp.f('branchA')))
where org_id = pg_temp.f('orgA') and key = 'receptionist';
create function pg_temp.today() returns date language sql as $$
  select ((now() at time zone coalesce((select o.timezone from public.organizations o where o.id = pg_temp.f('orgA')), 'UTC'))
          - interval '4 hours')::date $$;
grant execute on function pg_temp.today() to public;
create function pg_temp.absence(p_branches jsonb, p_from int, p_to int) returns jsonb language sql as $$
  select jsonb_build_object('org_id', pg_temp.f('orgA'), 'doctor_id', pg_temp.f('docA'), 'branch_ids', p_branches,
    'from_date', (pg_temp.today() + p_from)::text, 'to_date', (pg_temp.today() + p_to)::text, 'reason_code', 'sick') $$;
grant execute on function pg_temp.absence(jsonb, int, int) to public;

select ok((select (permissions ->> 'doctors.absence') = 'true' from public.roles
           where org_id = pg_temp.f('orgA') and key = 'receptionist'), '1: the receptionist preset holds doctors.absence');
select ok(exists (select 1 from public.permission_catalogue() where key = 'doctors.absence'),
          '2: doctors.absence is in the catalogue');

set local role authenticated;
set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
select lives_ok($$select public.merge_row('doctor_absences', gen_random_uuid(), 'PUT',
  pg_temp.absence(jsonb_build_array(pg_temp.f('branchA')), 1, 1), now())$$, '3: tomorrow at branch A is recorded');
select throws_ok($$select public.merge_row('doctor_absences', gen_random_uuid(), 'PUT',
  pg_temp.absence(jsonb_build_array(pg_temp.f('branchA')), -1, 1), now())$$,
  'P0001', 'absence_in_past', '4: an absence starting yesterday is refused');
select throws_ok($$select public.merge_row('doctor_absences', gen_random_uuid(), 'PUT',
  pg_temp.absence(jsonb_build_array(pg_temp.f('branchB')), 1, 1), now())$$,
  'P0001', 'absence_branch_scope', '5: a receptionist of branch A cannot record for branch B only');
select throws_ok($$select public.merge_row('doctor_absences', gen_random_uuid(), 'PUT',
  pg_temp.absence('null'::jsonb, 1, 1), now())$$,
  'P0001', 'absence_branch_scope', '6: nor for all branches when one is out of reach');
select throws_ok($$select public.merge_row('doctor_absences', gen_random_uuid(), 'PUT',
  pg_temp.absence(jsonb_build_array(pg_temp.f('branchA')), 0, 90), now())$$,
  'P0001', 'absence_too_long', '7: more than 90 days is refused');
reset role;

update public.roles set permissions = permissions - 'doctors.absence'
where org_id = pg_temp.f('orgA') and key = 'receptionist';
set local role authenticated;
set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
select throws_ok($$select public.merge_row('doctor_absences', gen_random_uuid(), 'PUT',
  pg_temp.absence(jsonb_build_array(pg_temp.f('branchA')), 1, 1), now())$$,
  'P0001', 'not_allowed', '8: without doctors.absence an absence is refused');
select throws_ok($$select public.merge_row('doctor_day_status', gen_random_uuid(), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgA'), 'branch_id', pg_temp.f('branchA'), 'doctor_id', pg_temp.f('docA'),
  'date', (pg_temp.today() + 1)::text, 'status', 'absent', 'reason_code', 'sick'), now())$$,
  'P0001', 'not_allowed', '9: without doctors.absence an absent day row is refused');
reset role;

select * from finish();
rollback;
