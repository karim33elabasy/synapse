-- revoke_member_device closes only the caller's own enrolment (T071, server side)
begin;
select plan(5);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('a1000000-0000-4000-8000-0000000000a1', 'recep.a@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
reset request.jwt.claims;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'a1000000-0000-4000-8000-0000000000a1',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'),
       'Recep A', 'recep.a'
from fx f where f.k = 'orgA';
insert into public.devices (org_id, branch_id, name, code)
select b.org_id, b.id, 'PC', 'A' from public.branches b where b.org_id = (select v from fx where k = 'orgA');
insert into fx select 'dev', id from public.devices where org_id = (select v from fx where k = 'orgA');

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select public.enroll_member_device((select v from fx where k = 'dev'));
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select public.enroll_member_device((select v from fx where k = 'dev'));

reset role;
select is((select count(*) from public.member_devices where revoked_at is null and org_id = (select v from fx where k = 'orgA'))::int, 2, 'two members are enrolled on the PC');

set local role authenticated;
select lives_ok($$ select public.revoke_member_device((select v from fx where k = 'dev')) $$, 'the receptionist signs out of this PC');
select lives_ok($$ select public.revoke_member_device((select v from fx where k = 'dev')) $$, 'signing out twice is fine');
reset role;
select is((select count(*) from public.member_devices where revoked_at is null and org_id = (select v from fx where k = 'orgA'))::int, 1, 'only the caller''s enrolment is closed');
select is((select m.sign_in_name from public.member_devices md join public.members m on m.id = md.member_id where md.revoked_at is null and md.org_id = (select v from fx where k = 'orgA')), 'pgtap.a', 'the Owner is still enrolled');

select * from finish();
rollback;
