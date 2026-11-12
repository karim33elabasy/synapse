-- Staff rules (T085): permission, last Owner, reason, device revocation, audit, idle lock range
begin;
select plan(24);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('a1000000-0000-4000-8000-0000000000a1', 'recep.a@staff.synapse.invalid'),
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.b@staff.synapse.invalid'),
  ('a2000000-0000-4000-8000-0000000000a2', 'newbie.a@staff.synapse.invalid');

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

insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'recepA', id from public.members where sign_in_name = 'recep.a';
insert into fx select 'ownerB', id from public.members where sign_in_name = 'pgtap.b';

insert into public.devices (org_id, branch_id, name, code)
select b.org_id, b.id, 'PC', 'A' from public.branches b where b.org_id = (select v from fx where k = 'orgA');
insert into fx select 'dev', id from public.devices where org_id = (select v from fx where k = 'orgA');
insert into public.member_devices (org_id, member_id, device_id)
select (select v from fx where k = 'orgA'), (select v from fx where k = 'recepA'), (select v from fx where k = 'dev');

-- Permission
select throws_ok($$ select public.staff_create_member((select v from fx where k = 'orgA'), (select v from fx where k = 'recepA'),
  'a2000000-0000-4000-8000-0000000000a2', 'New Person', 'newbie.a', 'receptionist') $$,
  'P0001', 'not_allowed', 'a receptionist cannot add staff');
select throws_ok($$ select public.staff_create_member((select v from fx where k = 'orgA'), (select v from fx where k = 'ownerB'),
  'a2000000-0000-4000-8000-0000000000a2', 'New Person', 'newbie.a', 'receptionist') $$,
  'P0001', 'not_allowed', 'an Owner of another clinic cannot add staff here');

-- Create
select lives_ok($$ select public.staff_create_member((select v from fx where k = 'orgA'), (select v from fx where k = 'ownerA'),
  'a2000000-0000-4000-8000-0000000000a2', 'New Person', 'newbie.a', 'receptionist') $$, 'the Owner adds a member');
select is((select must_change_password from public.members where sign_in_name = 'newbie.a'), true, 'a new member must change the password');
select is((select count(*) from public.audit_log where action = 'member_created' and org_id = (select v from fx where k = 'orgA'))::int, 1, 'adding is audited');
select throws_ok($$ select public.staff_create_member((select v from fx where k = 'orgA'), (select v from fx where k = 'ownerA'),
  'a2000000-0000-4000-8000-0000000000a2', 'Other', 'newbie.a', 'receptionist') $$,
  'P0001', 'sign_in_name_taken', 'the sign-in name is unique');
select throws_ok($$ select public.staff_create_member((select v from fx where k = 'orgA'), (select v from fx where k = 'ownerA'),
  'a2000000-0000-4000-8000-0000000000a2', 'Other', 'other.a', 'dentist') $$,
  'P0001', 'role_not_found', 'an unknown role is refused');

-- Disable
select throws_ok($$ select public.staff_set_active((select v from fx where k = 'orgA'), (select v from fx where k = 'ownerA'),
  (select v from fx where k = 'recepA'), false, '   ') $$, 'P0001', 'reason_required', 'disabling needs a reason');
select throws_ok($$ select public.staff_set_active((select v from fx where k = 'orgA'), (select v from fx where k = 'ownerA'),
  (select v from fx where k = 'ownerA'), false, 'leaving') $$, 'P0001', 'last_owner', 'the last Owner cannot be disabled');
select throws_ok($$ select public.staff_set_role((select v from fx where k = 'orgA'), (select v from fx where k = 'ownerA'),
  (select v from fx where k = 'ownerA'), 'receptionist') $$, 'P0001', 'last_owner', 'the last Owner cannot be demoted');
select lives_ok($$ select public.staff_set_active((select v from fx where k = 'orgA'), (select v from fx where k = 'ownerA'),
  (select v from fx where k = 'recepA'), false, 'Left the clinic') $$, 'a receptionist is disabled with a reason');
select is((select is_active from public.members where id = (select v from fx where k = 'recepA')), false, 'they are inactive');
select is((select disabled_reason from public.members where id = (select v from fx where k = 'recepA')), 'Left the clinic', 'the reason is kept');
select is((select count(*) from public.member_devices where member_id = (select v from fx where k = 'recepA') and revoked_at is null)::int, 0, 'their enrolments are closed');
select is((select reason from public.audit_log where action = 'member_disabled' and org_id = (select v from fx where k = 'orgA')), 'Left the clinic', 'disabling is audited with the reason');
select lives_ok($$ select public.staff_set_active((select v from fx where k = 'orgA'), (select v from fx where k = 'ownerA'),
  (select v from fx where k = 'recepA'), true, null) $$, 'enabling again works');
select is((select disabled_reason from public.members where id = (select v from fx where k = 'recepA')), null, 'the reason is cleared');

-- Reset and role
update public.members set pin_hash = 'x' where id = (select v from fx where k = 'recepA');
select lives_ok($$ select public.staff_reset_password_flags((select v from fx where k = 'orgA'), (select v from fx where k = 'ownerA'),
  (select v from fx where k = 'recepA')) $$, 'a reset sets the flags');
select is((select pin_hash is null and must_change_password from public.members where id = (select v from fx where k = 'recepA')), true, 'the PIN is cleared and a new password is required');
select lives_ok($$ select public.staff_set_role((select v from fx where k = 'orgA'), (select v from fx where k = 'ownerA'),
  (select v from fx where k = 'recepA'), 'owner') $$, 'a receptionist becomes an Owner');

-- Idle lock, as a signed-in member
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok($$ select public.set_idle_lock_minutes((select v from fx where k = 'orgA'), 12) $$, 'the Owner sets 12 minutes');
select throws_ok($$ select public.set_idle_lock_minutes((select v from fx where k = 'orgA'), 0) $$, 'P0001', 'idle_minutes_range', '0 is refused');
select throws_ok($$ select public.set_idle_lock_minutes((select v from fx where k = 'orgA'), 31) $$, 'P0001', 'idle_minutes_range', '31 is refused');
reset role;
select is((select settings ->> 'idle_lock_minutes' from public.organizations where id = (select v from fx where k = 'orgA')), '12', 'the setting changed');

select * from finish();
rollback;
