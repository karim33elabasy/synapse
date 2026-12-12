-- create_clinic (specs/002-signin-clinic-sync/contracts/server-contract.md, T012)
begin;
select plan(12);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('f0000000-0000-4000-8000-00000000000f', 'admin@staff.synapse.invalid'),
  ('a0000000-0000-4000-8000-00000000000a', 'someone@staff.synapse.invalid'),
  ('c0000000-0000-4000-8000-00000000000c', 'owner.c@staff.synapse.invalid');
insert into public.platform_admins (user_id) values ('f0000000-0000-4000-8000-00000000000f');

-- A platform admin creates a clinic with two branches.
set local role authenticated;
set local request.jwt.claims to '{"sub":"f0000000-0000-4000-8000-00000000000f","role":"authenticated"}';
insert into fx select 'org', public.create_clinic('Clinic C',
  '[{"name":"Main","code":"mn"},{"name":"North","code":"NRT"}]'::jsonb,
  'c0000000-0000-4000-8000-00000000000c', 'Owner C', 'owner.c');
reset role;

select is((select count(*) from public.branches where org_id = (select v from fx where k = 'org'))::int, 2, 'two branches created');
select is((select string_agg(code, ',' order by code) from public.branches where org_id = (select v from fx where k = 'org')), 'MN,NRT', 'codes are upper-cased');
select is((select count(*) from public.roles where org_id = (select v from fx where k = 'org'))::int, 7, 'the seven preset roles are created (owner, receptionist, accountant, branch manager, doctor, room assistant, cashier)');
select is((select permissions ->> 'staff.manage' from public.roles where org_id = (select v from fx where k = 'org') and key = 'owner'), 'true', 'Owner can manage staff');
select is((select permissions ->> 'patients.create' from public.roles where org_id = (select v from fx where k = 'org') and key = 'receptionist'), 'true', 'Receptionist can create patients');
select isnt((select permissions ->> 'staff.manage' from public.roles where org_id = (select v from fx where k = 'org') and key = 'receptionist'), 'true', 'Receptionist cannot manage staff');
select is((select r.key from public.members m join public.roles r on r.id = m.role_id where m.sign_in_name = 'owner.c'), 'owner', 'first member is an Owner');
select is((select settings ->> 'idle_lock_minutes' from public.organizations where id = (select v from fx where k = 'org')), '15', 'idle lock default is 15 minutes for every clinic (owner decision; was 5, then 10)');
select is((select settings ->> 'country' from public.organizations where id = (select v from fx where k = 'org')), 'EG', 'a new clinic starts in Egypt');

-- A non-admin call is refused; so is a clinic without branches.
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok($$ select public.create_clinic('Nope', '[{"name":"Main","code":"MM"}]'::jsonb, 'a0000000-0000-4000-8000-00000000000a', 'X Person', 'x.person') $$, 'P0001', 'not_allowed', 'non-admin is refused');
set local request.jwt.claims to '{"sub":"f0000000-0000-4000-8000-00000000000f","role":"authenticated"}';
select throws_ok($$ select public.create_clinic('Nope', '[]'::jsonb, 'a0000000-0000-4000-8000-00000000000a', 'X Person', 'x.person') $$, 'P0001', 'branches_required', 'a clinic needs a branch');
reset role;
select is((select count(*) from public.organizations where name = 'Nope')::int, 0, 'refused calls leave nothing behind');

select * from finish();
rollback;
