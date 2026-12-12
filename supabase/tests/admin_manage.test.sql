-- Admin console: manage and delete clinics, manage platform admins
-- (supabase/migrations/20261114120000_extend_admin_console_manage.sql)
begin;
select plan(23);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('f0000000-0000-4000-8000-00000000000f', 'admin@example.com'),
  ('e0000000-0000-4000-8000-00000000000e', 'second@example.com'),
  ('a0000000-0000-4000-8000-00000000000a', 'someone@staff.synapse.invalid'),
  ('c0000000-0000-4000-8000-00000000000c', 'owner.c@staff.synapse.invalid'),
  ('d0000000-0000-4000-8000-00000000000d', 'owner.d@staff.synapse.invalid');
insert into public.platform_admins (user_id) values ('f0000000-0000-4000-8000-00000000000f');

set local role authenticated;
set local request.jwt.claims to '{"sub":"f0000000-0000-4000-8000-00000000000f","role":"authenticated"}';
insert into fx select 'c', public.create_clinic('Clinic C', '[{"name":"Main","code":"MN"}]'::jsonb,
  'c0000000-0000-4000-8000-00000000000c', 'Owner C', 'owner.c');
insert into fx select 'd', public.create_clinic('Clinic D', '[{"name":"Main","code":"MN"}]'::jsonb,
  'd0000000-0000-4000-8000-00000000000d', 'Owner D', 'owner.d');

-- Non-admins are refused.
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok($$ select public.admin_delete_clinic((select v from fx where k = 'c'), 'Clinic C', 'test') $$,
  'P0001', 'not_allowed', 'non-admin cannot delete a clinic');
select throws_ok($$ select public.admin_add_platform_admin('someone@example.com') $$,
  'P0001', 'not_allowed', 'non-admin cannot add admins');

set local request.jwt.claims to '{"sub":"f0000000-0000-4000-8000-00000000000f","role":"authenticated"}';

-- Edit details and branches.
select lives_ok($$ select public.admin_update_clinic((select v from fx where k = 'c'), '{"name":"Clinic C2","timezone":"Africa/Cairo"}'::jsonb) $$, 'clinic details can be changed');
select throws_ok($$ select public.admin_update_clinic((select v from fx where k = 'c'), '{"timezone":"Mars/Base"}'::jsonb) $$,
  'P0001', 'invalid_timezone', 'unknown time zone is refused');
insert into fx select 'b2', public.admin_add_branch((select v from fx where k = 'c'), 'North', 'nrt');
select throws_ok($$ select public.admin_add_branch((select v from fx where k = 'c'), 'Again', 'NRT') $$,
  'P0001', 'branch_code_taken', 'branch codes are unique in a clinic');
select lives_ok($$ select public.admin_set_branch_active((select v from fx where k = 'b2'), false) $$, 'a branch can be turned off');
-- (a platform admin holds no branch read of its own, so the branch is looked up with the table owner's rights)
reset role;
insert into fx select 'bMN', id from public.branches where org_id = (select v from fx where k = 'c') and code = 'MN';
set local role authenticated;
set local request.jwt.claims to '{"sub":"f0000000-0000-4000-8000-00000000000f","role":"authenticated"}';
select throws_ok($$ select public.admin_set_branch_active((select v from fx where k = 'bMN'), false) $$,
  'P0001', 'last_branch', 'the last branch on stays on');

-- Delete: the exact name and a reason are required.
select throws_ok($$ select public.admin_delete_clinic((select v from fx where k = 'c'), 'clinic c2', 'test') $$,
  'P0001', 'name_mismatch', 'the name must match exactly');
select throws_ok($$ select public.admin_delete_clinic((select v from fx where k = 'c'), 'Clinic C2', '') $$,
  'P0001', 'reason_required', 'a reason is required');
select is((select (public.admin_delete_clinic((select v from fx where k = 'c'), 'Clinic C2', 'test clinic') -> 'user_ids') ->> 0),
  'c0000000-0000-4000-8000-00000000000c', 'the staff accounts to remove are returned');
reset role;

select is((select count(*) from public.organizations where id = (select v from fx where k = 'c'))::int, 0, 'the clinic is gone');
select is((select count(*) from public.members where org_id = (select v from fx where k = 'c'))::int, 0, 'its staff are gone');
select is((select count(*) from public.branches where org_id = (select v from fx where k = 'c'))::int, 0, 'its branches are gone');
select is((select count(*) from public.organizations where id = (select v from fx where k = 'd'))::int, 1, 'other clinics are untouched');
select is((select count(*) from public.members where org_id = (select v from fx where k = 'd'))::int, 1, 'other clinics keep their staff');
select is((select count(*) from public.platform_audit where action = 'clinic_deleted' and detail ->> 'clinic' = 'Clinic C2')::int, 1, 'the deletion is logged with the clinic name');
select is((select count(*) from public.platform_purges)::int, 0, 'no purge marker is left behind');

-- A deleted clinic's PCs can tell, without a session (its accounts are gone).
set local role anon;
select is(public.clinic_exists((select v from fx where k = 'c')), false, 'a PC learns its clinic was deleted');
select is(public.clinic_exists((select v from fx where k = 'd')), true, 'other clinics still exist');
reset role;
select is(has_function_privilege('anon', 'public.clinic_exists(uuid)', 'execute'), true, 'anyone may ask');

-- Platform admins.
set local role authenticated;
set local request.jwt.claims to '{"sub":"f0000000-0000-4000-8000-00000000000f","role":"authenticated"}';
select throws_ok($$ select public.admin_add_platform_admin('owner.d@staff.synapse.invalid') $$,
  'P0001', 'staff_account', 'staff accounts cannot be admins');
select throws_ok($$ select public.admin_remove_platform_admin('f0000000-0000-4000-8000-00000000000f') $$,
  'P0001', 'cannot_remove_self', 'an admin cannot remove themselves');
select is(public.admin_add_platform_admin('Second@Example.com'), 'e0000000-0000-4000-8000-00000000000e'::uuid, 'an existing account can be made admin');
reset role;

select * from finish();
rollback;
