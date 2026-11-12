-- register_device, enroll_member_device, server_now (specs/002 contracts/server-contract.md, T029)
begin;
select plan(22);

create temp table fx (k text primary key, v uuid);
create temp table res (k text primary key, did uuid, code text, org uuid, bcode text);
grant all on fx to public;
grant all on res to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('a1000000-0000-4000-8000-0000000000a1', 'recep.a@staff.synapse.invalid'),
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.b@staff.synapse.invalid'),
  ('f0000000-0000-4000-8000-00000000000f', 'admin@staff.synapse.invalid');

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
insert into public.platform_admins (user_id) values ('f0000000-0000-4000-8000-00000000000f');
insert into fx select 'branchA', id from public.branches where org_id = (select v from fx where k = 'orgA');

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';

insert into res select 'd1', * from public.register_device((select v from fx where k = 'branchA'), 'Reception 1', '0.2.0');
insert into res select 'd2', * from public.register_device((select v from fx where k = 'branchA'), 'Reception 2', '0.2.0');
select is((select code from res where k = 'd1'), 'A', 'first device is A');
select is((select code from res where k = 'd2'), 'B', 'second device is B');
select is((select bcode from res where k = 'd1'), 'AA', 'the branch code is returned');
select is((select org from res where k = 'd1'), (select v from fx where k = 'orgA'), 'the organization is returned');

-- The 27th device gets AA. Jump the counter to 25 (as postgres), then register two more.
reset role;
update public.branches set device_seq = 25 where id = (select v from fx where k = 'branchA');
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
insert into res select 'd26', * from public.register_device((select v from fx where k = 'branchA'), 'Reception 26', '0.2.0');
insert into res select 'd27', * from public.register_device((select v from fx where k = 'branchA'), 'Reception 27', '0.2.0');
select is((select code from res where k = 'd26'), 'Z', 'the 26th device is Z');
select is((select code from res where k = 'd27'), 'AA', 'the 27th device is AA');

-- A retired device's code is never reused.
reset role;
update public.devices set retired_at = now() where id = (select did from res where k = 'd1');
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
insert into res select 'd28', * from public.register_device((select v from fx where k = 'branchA'), 'Reception 28', '0.2.0');
select is((select code from res where k = 'd28'), 'AB', 'the next code goes on, a retired code is not reused');
select is((select count(distinct code) from public.devices where branch_id = (select v from fx where k = 'branchA'))::int, 5, 'every code in the branch is different');

select throws_ok($$ select * from public.register_device((select v from fx where k = 'branchA'), 'x', '0.2.0') $$, 'P0001', 'name_invalid', 'a one-letter name is refused');
select throws_ok($$ select * from public.register_device(gen_random_uuid(), 'Reception 9', '0.2.0') $$, 'P0001', 'branch_not_found', 'an unknown branch is refused');

-- A receptionist cannot register a PC; neither can another clinic's Owner.
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok($$ select * from public.register_device((select v from fx where k = 'branchA'), 'Reception 9', '0.2.0') $$, 'P0001', 'not_allowed', 'a receptionist cannot register a PC');
set local request.jwt.claims to '{"sub":"b0000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select throws_ok($$ select * from public.register_device((select v from fx where k = 'branchA'), 'Reception 9', '0.2.0') $$, 'P0001', 'not_allowed', 'another clinic''s Owner cannot register in this branch');

-- A platform admin can.
set local request.jwt.claims to '{"sub":"f0000000-0000-4000-8000-00000000000f","role":"authenticated"}';
insert into res select 'dp', * from public.register_device((select v from fx where k = 'branchA'), 'Support PC', '0.2.0');
select is((select code from res where k = 'dp'), 'AC', 'a platform admin can register a PC');

-- The audit trail.
reset role;
select is((select count(*) from public.audit_log where action = 'device_registered' and entity_id = (select did from res where k = 'd1'))::int, 1, 'device_registered is written');
select is((select actor_member_id from public.audit_log where entity_id = (select did from res where k = 'd1')), (select id from public.members where sign_in_name = 'pgtap.a'), 'the actor is the Owner, taken from the session');
select is((select count(*) from public.audit_log where action = 'device_registered' and org_id = (select v from fx where k = 'orgA'))::int, 6, 'one audit row per registered device');

-- enroll_member_device
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select lives_ok($$ select public.enroll_member_device((select did from res where k = 'd2')) $$, 'a receptionist enrolls on a PC of the clinic');
select lives_ok($$ select public.enroll_member_device((select did from res where k = 'd2')) $$, 'enrolling twice is fine');
set local request.jwt.claims to '{"sub":"b0000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select throws_ok($$ select public.enroll_member_device((select did from res where k = 'd2')) $$, 'P0001', 'not_allowed', 'another clinic cannot enroll on this PC');
reset role;
select is((select count(*) from public.member_devices where revoked_at is null and org_id = (select v from fx where k = 'orgA'))::int, 1, 'one open enrolment, no duplicate');

-- server_now
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select isnt(public.server_now((select did from res where k = 'd2'), '0.3.0'), null, 'server_now returns the time');
reset role;
select is((select app_version from public.devices where id = (select did from res where k = 'd2')), '0.3.0', 'server_now records the app version for a member of the clinic');

select * from finish();
rollback;
