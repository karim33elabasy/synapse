-- specs/031 W-06: staff_set_assists_doctor: needs staff.manage, doctor of the same clinic, several assistants per doctor;
-- merge_row's room guard lets a room-use member (the 'doctor' preset stands in for a room-only assistant) work in the
-- room of the doctor they assist and no other.
begin;
select plan(9);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.b@staff.synapse.invalid'),
  ('a1000000-0000-4000-8000-0000000000a1', 'recep.a@staff.synapse.invalid'),
  ('a2000000-0000-4000-8000-0000000000a2', 'asst1.a@staff.synapse.invalid'),
  ('a3000000-0000-4000-8000-0000000000a3', 'asst2.a@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
insert into fx select 'orgB', public.create_clinic('Clinic B', '[{"name":"Main","code":"BB"}]'::jsonb,
  'b0000000-0000-4000-8000-00000000000b', 'Owner B', 'pgtap.b');
reset request.jwt.claims;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('orgA'), u.id, (select r.id from public.roles r where r.org_id = pg_temp.f('orgA') and r.key = u.rk),
       u.n, u.s
from (values ('a1000000-0000-4000-8000-0000000000a1'::uuid, 'receptionist', 'Recep', 'recep.a'),
             ('a2000000-0000-4000-8000-0000000000a2'::uuid, 'doctor', 'Asst 1', 'asst1.a'),
             ('a3000000-0000-4000-8000-0000000000a3'::uuid, 'doctor', 'Asst 2', 'asst2.a')) u(id, rk, n, s);
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'recepA', id from public.members where sign_in_name = 'recep.a';
insert into fx select 'asst1', id from public.members where sign_in_name = 'asst1.a';
insert into fx select 'asst2', id from public.members where sign_in_name = 'asst2.a';

insert into public.departments (id, org_id, name) values ('d0000000-0000-4000-8000-0000000000d0', pg_temp.f('orgA'), 'Dental');
insert into public.departments (id, org_id, name) values ('d0000000-0000-4000-8000-0000000000e0', pg_temp.f('orgB'), 'Dental B');
insert into fx values ('docA', 'd1000000-0000-4000-8000-0000000000d1'), ('docB', 'd2000000-0000-4000-8000-0000000000d2'),
  ('docA2', 'd3000000-0000-4000-8000-0000000000d3');
insert into fx select 'branchA', id from public.branches where org_id = pg_temp.f('orgA');
insert into public.doctors (id, org_id, name, department_id) values
  (pg_temp.f('docA'), pg_temp.f('orgA'), 'Dr A', 'd0000000-0000-4000-8000-0000000000d0'),
  (pg_temp.f('docB'), pg_temp.f('orgB'), 'Dr B', 'd0000000-0000-4000-8000-0000000000e0'),
  (pg_temp.f('docA2'), pg_temp.f('orgA'), 'Dr A2', 'd0000000-0000-4000-8000-0000000000d0');

select throws_ok($$ select public.staff_set_assists_doctor(pg_temp.f('orgA'), pg_temp.f('recepA'), pg_temp.f('asst1'), pg_temp.f('docA')) $$,
  'P0001', 'not_allowed', 'a receptionist cannot set who an assistant assists');

select lives_ok($$ select public.staff_set_assists_doctor(pg_temp.f('orgA'), pg_temp.f('ownerA'), pg_temp.f('asst1'), pg_temp.f('docA')) $$,
  'the owner sets it');
select lives_ok($$ select public.staff_set_assists_doctor(pg_temp.f('orgA'), pg_temp.f('ownerA'), pg_temp.f('asst2'), pg_temp.f('docA')) $$,
  'a second assistant of the same doctor is allowed');
select is((select count(*)::int from public.members where assists_doctor_id = pg_temp.f('docA')), 2, 'two assistants assist the doctor');
set local role authenticated;
set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
select lives_ok($$select public.merge_row('room_signals', gen_random_uuid(), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgA'), 'branch_id', pg_temp.f('branchA'), 'doctor_id', pg_temp.f('docA'),
  'date', current_date::text, 'ready_at', now()::text), now())$$, 'the assistant works in the room of the doctor they assist');
select throws_ok($$select public.merge_row('room_signals', gen_random_uuid(), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgA'), 'branch_id', pg_temp.f('branchA'), 'doctor_id', pg_temp.f('docA2'),
  'date', current_date::text, 'ready_at', now()::text), now())$$, 'P0001', 'not_your_room', 'but not in another doctor''s room');
reset role;
select throws_ok($$ select public.staff_set_assists_doctor(pg_temp.f('orgA'), pg_temp.f('ownerA'), pg_temp.f('asst1'), pg_temp.f('docB')) $$,
  'P0001', 'invalid_input', 'a doctor of another clinic is refused');
select lives_ok($$ select public.staff_set_assists_doctor(pg_temp.f('orgA'), pg_temp.f('ownerA'), pg_temp.f('asst1'), null) $$,
  'null clears it (assists nobody in particular)');
select is((select assists_doctor_id from public.members where id = pg_temp.f('asst1')), null, 'cleared');

select * from finish();
rollback;
