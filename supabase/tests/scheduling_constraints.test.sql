-- scheduling_constraints (phase 2): a specialty or doctor booking value for one branch, and the new keys, once
-- 20270220100100_scheduling_constraints is applied (main session). Run after it.
begin;
select plan(7);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;
insert into auth.users (id, email) values ('5d000000-0000-4000-8000-00000000005d', 'pgtap.scc@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Constraints clinic',
  '[{"name":"Main","code":"CA"},{"name":"North","code":"CB"}]'::jsonb,
  '5d000000-0000-4000-8000-00000000005d', 'Owner CC', 'pgtap.scc');
reset request.jwt.claims;
insert into fx select 'b1', id from public.branches where org_id = pg_temp.f('org') and code = 'CA';
insert into fx select 'b2', id from public.branches where org_id = pg_temp.f('org') and code = 'CB';
insert into fx values ('dept', gen_random_uuid()), ('doc', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.f('dept'), pg_temp.f('org'), 'Internal');
insert into public.doctors (id, org_id, name, department_id)
values (pg_temp.f('doc'), pg_temp.f('org'), 'Dr C', pg_temp.f('dept'));

set local role authenticated;
set local request.jwt.claims to '{"sub":"5d000000-0000-4000-8000-00000000005d","role":"authenticated"}';
select lives_ok($$ select public.set_booking_policy(pg_temp.f('org'), 'doctor', null, null, pg_temp.f('doc'), 'policy',
  '"fixed_time"'::jsonb) $$, 'the doctor books by time in every branch');
select lives_ok($$ select public.set_booking_policy(pg_temp.f('org'), 'doctor', pg_temp.f('b2'), null, pg_temp.f('doc'),
  'policy', '"period"'::jsonb) $$, 'and by period in the North branch');
select lives_ok($$ select public.set_booking_policy(pg_temp.f('org'), 'department', pg_temp.f('b2'), pg_temp.f('dept'), null,
  'slot_minutes', '15'::jsonb) $$, 'a specialty value for one branch');
select lives_ok($$ select public.set_booking_policy(pg_temp.f('org'), 'doctor', null, null, pg_temp.f('doc'),
  'attendance_check', 'true'::jsonb) $$, 'a new key is accepted');
select is(public.resolve_booking_policy(pg_temp.f('org'), pg_temp.f('b1'), pg_temp.f('doc')) -> 'policy' ->> 'v',
  'fixed_time', 'the main branch follows the doctor');
select is(public.resolve_booking_policy(pg_temp.f('org'), pg_temp.f('b2'), pg_temp.f('doc')) -> 'policy' ->> 'v',
  'period', 'the North branch takes its own value');
select is(public.resolve_booking_policy(pg_temp.f('org'), pg_temp.f('b2'), pg_temp.f('doc')) -> 'slot_minutes' ->> 'v',
  '15', 'the specialty value for the North branch applies there');

select * from finish();
rollback;
