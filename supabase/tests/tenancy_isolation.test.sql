-- Two clinics cannot see or change each other's tenancy rows (constitution IV, FR-032, FR-033).
begin;
select plan(26);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.b@staff.synapse.invalid'),
  ('d0000000-0000-4000-8000-00000000000d', 'gone.a@staff.synapse.invalid'),
  ('f0000000-0000-4000-8000-00000000000f', 'admin@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
insert into fx select 'orgB', public.create_clinic('Clinic B', '[{"name":"Main","code":"BB"}]'::jsonb,
  'b0000000-0000-4000-8000-00000000000b', 'Owner B', 'pgtap.b');
reset request.jwt.claims;

-- A disabled member of clinic A, a device per branch, one row in each server-only table.
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name, is_active, disabled_reason)
select f.v, 'd0000000-0000-4000-8000-00000000000d',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'),
       'Gone A', 'gone.a', false, 'left the clinic'
from fx f where f.k = 'orgA';
insert into public.devices (org_id, branch_id, name, code)
select b.org_id, b.id, 'PC ' || b.code, 'TESTPC' from public.branches b;
insert into public.member_devices (org_id, member_id, device_id)
select m.org_id, m.id, d.id from public.members m join public.devices d on d.org_id = m.org_id
where m.sign_in_name in ('pgtap.a', 'pgtap.b');
insert into public.audit_log (org_id, actor_member_id, entity, action, updated_by)
select m.org_id, m.id, 'devices', 'device_registered', m.id from public.members m
where m.sign_in_name in ('pgtap.a', 'pgtap.b');
insert into public.platform_admins (user_id) values ('f0000000-0000-4000-8000-00000000000f');

-- Act as the Owner of clinic A.
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';

select is((select count(*) from public.organizations)::int, 1, 'A sees one organization');
select is((select count(*) from public.branches)::int, 1, 'A sees its branch only');
select is((select count(*) from public.roles)::int, 7, 'A sees its seven roles only');
select is((select count(*) from public.members)::int, 2, 'A sees its own two members only');
select is((select count(*) from public.devices)::int, 1, 'A sees its device only');

select is_empty($$ select 1 from public.organizations where id = (select v from fx where k = 'orgB') $$, 'A cannot see organization B');
select is_empty($$ select 1 from public.branches where org_id = (select v from fx where k = 'orgB') $$, 'A cannot see branches of B');
select is_empty($$ select 1 from public.roles where org_id = (select v from fx where k = 'orgB') $$, 'A cannot see roles of B');
select is_empty($$ select 1 from public.members where org_id = (select v from fx where k = 'orgB') $$, 'A cannot see members of B');
select is_empty($$ select 1 from public.devices where org_id = (select v from fx where k = 'orgB') $$, 'A cannot see devices of B');

select throws_ok($$ insert into public.organizations (name) values ('Hacked') $$, '42501', null, 'A cannot insert an organization');
select throws_ok($$ insert into public.branches (org_id, name, code) select v, 'Extra', 'XX' from fx where k = 'orgA' $$, '42501', null, 'A cannot insert a branch');
select throws_ok($$ insert into public.roles (org_id, key, name) select v, 'owner', 'x' from fx where k = 'orgA' $$, '42501', null, 'A cannot insert a role');
select throws_ok($$ insert into public.members (org_id, user_id, role_id, display_name, sign_in_name) select v, 'b0000000-0000-4000-8000-00000000000b', gen_random_uuid(), 'Mallory', 'mallory' from fx where k = 'orgA' $$, '42501', null, 'A cannot insert a member');
select throws_ok($$ insert into public.devices (org_id, branch_id, name, code) select org_id, id, 'Rogue', 'Z' from public.branches $$, '42501', null, 'A cannot insert a device');

select is_empty($$ update public.organizations set name = 'Hacked' returning 1 $$, 'A cannot update organizations');
select is_empty($$ update public.members set display_name = 'Hacked' returning 1 $$, 'A cannot update members');
select is_empty($$ delete from public.branches returning 1 $$, 'A cannot delete branches');

select is_empty($$ select 1 from public.member_devices $$, 'member_devices is not readable');
select is_empty($$ select 1 from public.platform_admins $$, 'platform_admins is not readable');
select is_empty($$ select 1 from public.audit_log $$, 'audit_log is not readable');

select is(public.is_platform_admin(), false, 'a clinic Owner is not a platform admin');
select is(public.has_permission((select v from fx where k = 'orgA'), 'devices.register'), true, 'Owner A may register devices in A');
select is(public.has_permission((select v from fx where k = 'orgB'), 'devices.register'), false, 'Owner A has no permission in B');

-- A disabled member reads nothing.
set local request.jwt.claims to '{"sub":"d0000000-0000-4000-8000-00000000000d","role":"authenticated"}';
select is_empty($$ select 1 from public.organizations $$, 'a disabled member sees no organization');
select is_empty($$ select 1 from public.members $$, 'a disabled member sees no members');

select * from finish();
rollback;
