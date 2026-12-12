-- QA round D: removing a member cuts their sessions and their own PCs; web access per clinic; anon allowlist.
begin;
select plan(15);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-0000000000d1', 'owner.d@staff.synapse.invalid'),
  ('a1000000-0000-4000-8000-0000000000d1', 'recep.d@staff.synapse.invalid'),
  ('a2000000-0000-4000-8000-0000000000d1', 'nurse.d@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic D', '[{"name":"Main","code":"DD"}]'::jsonb,
  'a0000000-0000-4000-8000-0000000000d1', 'Owner D', 'owner.d');
reset request.jwt.claims;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('org'), 'a1000000-0000-4000-8000-0000000000d1',
       (select r.id from public.roles r where r.org_id = pg_temp.f('org') and r.key = 'receptionist'), 'Recep D', 'recep.d';
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('org'), 'a2000000-0000-4000-8000-0000000000d1',
       (select r.id from public.roles r where r.org_id = pg_temp.f('org') and r.key = 'receptionist'), 'Nurse D', 'nurse.d';
insert into fx select 'owner', id from public.members where org_id = pg_temp.f('org') and user_id = 'a0000000-0000-4000-8000-0000000000d1';
insert into fx select 'recep', id from public.members where org_id = pg_temp.f('org') and user_id = 'a1000000-0000-4000-8000-0000000000d1';
insert into fx select 'nurse', id from public.members where org_id = pg_temp.f('org') and user_id = 'a2000000-0000-4000-8000-0000000000d1';

insert into public.devices (org_id, branch_id, name, code)
select b.org_id, b.id, 'Own PC', 'A' from public.branches b where b.org_id = pg_temp.f('org');
insert into public.devices (org_id, branch_id, name, code)
select b.org_id, b.id, 'Shared PC', 'B' from public.branches b where b.org_id = pg_temp.f('org');
insert into fx select 'own', id from public.devices where org_id = pg_temp.f('org') and code = 'A';
insert into fx select 'shared', id from public.devices where org_id = pg_temp.f('org') and code = 'B';

-- a patient so there is something to see
insert into public.contacts (id, org_id, code, full_name, phone_e164) values (gen_random_uuid(), pg_temp.f('org'), 'P-D1', 'Patient D', '+201000000001');

-- Auth sessions and enrolments: the receptionist works on their own PC and on the shared one, the nurse on the shared one.
insert into auth.sessions (id, user_id) values
  ('c1000000-0000-4000-8000-0000000000d1', 'a1000000-0000-4000-8000-0000000000d1'),
  ('c1000000-0000-4000-8000-0000000000d2', 'a1000000-0000-4000-8000-0000000000d1'),
  ('c2000000-0000-4000-8000-0000000000d1', 'a2000000-0000-4000-8000-0000000000d1');
insert into public.member_devices (org_id, member_id, device_id, auth_session_id) values
  (pg_temp.f('org'), pg_temp.f('recep'), pg_temp.f('own'), 'c1000000-0000-4000-8000-0000000000d1'),
  (pg_temp.f('org'), pg_temp.f('recep'), pg_temp.f('shared'), 'c1000000-0000-4000-8000-0000000000d2'),
  (pg_temp.f('org'), pg_temp.f('nurse'), pg_temp.f('shared'), 'c2000000-0000-4000-8000-0000000000d1');

-- before removal the receptionist reads the clinic
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000d1","role":"authenticated","session_id":"c1000000-0000-4000-8000-0000000000d1"}';
select is((select count(*) from public.contacts)::int, 1, 'before removal: the receptionist reads the patient');
reset role;
reset request.jwt.claims;

-- the owner removes the receptionist (what the staff-admin function calls)
set local request.jwt.claims to '{"role":"service_role"}';
select lives_ok($$ select public.staff_set_active(pg_temp.f('org'), pg_temp.f('owner'), pg_temp.f('recep'), false, 'left the clinic') $$,
  'the owner removes the receptionist');
reset request.jwt.claims;

select is((select count(*) from public.revoked_sessions where org_id = pg_temp.f('org'))::int, 2,
  'both sessions of the removed member are listed as revoked');
select is((select count(*) from public.revoked_sessions where session_id = 'c2000000-0000-4000-8000-0000000000d1')::int, 0,
  'the nurse''s session is not touched');
select is((select count(*) from auth.sessions where user_id = 'a1000000-0000-4000-8000-0000000000d1')::int, 0,
  'the removed member has no Auth session left (refresh tokens end with them)');
select is((select count(*) from auth.sessions where user_id = 'a2000000-0000-4000-8000-0000000000d1')::int, 1,
  'the other member keeps their session');
select isnt((select retired_at from public.devices where id = pg_temp.f('own')), null,
  'the PC only the removed member used is retired (wipes on its next heartbeat)');
select is((select revoke_mode from public.devices where id = pg_temp.f('own')), 'stolen', 'and it is cut at once');
select is((select retired_at from public.devices where id = pg_temp.f('shared')), null,
  'the shared PC stays in service for the others');
select is((select count(*) from public.member_devices where member_id = pg_temp.f('recep') and revoked_at is null)::int, 0,
  'their enrolments are closed');

-- removed member: nothing through RLS, even with the old token
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000d1","role":"authenticated","session_id":"c1000000-0000-4000-8000-0000000000d1"}';
select is((select count(*) from public.contacts)::int, 0, 'removed member: no patient rows via RLS');
select is((select count(*) from public.my_org_ids())::int, 0, 'removed member: no clinic');
select is(public.device_heartbeat(pg_temp.f('own'), '1.0.0', 'windows', '11', now()) ->> 'status', 'revoked',
  'removed member: their old token is told the PC is revoked (wipe)');
reset role;
reset request.jwt.claims;

-- web access per clinic
set local role authenticated;
set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000d1","role":"authenticated"}';
select throws_ok($$ select public.set_web_access(pg_temp.f('org'), false) $$, 'P0001', 'not_allowed',
  'a receptionist cannot switch web access off');
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-0000000000d1","role":"authenticated"}';
select public.set_web_access(pg_temp.f('org'), false);
select is(public.device_heartbeat(pg_temp.f('shared'), '1.0.0', 'web', '', now()) ->> 'status', 'web_off',
  'with web access off a browser is told web_off');
reset role;
reset request.jwt.claims;

select * from finish();
rollback;
