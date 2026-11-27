-- Review C item 18: bill photos (storage clinic-files/<org>/expenses/) and expense rows over the API are
-- readable only with expenses.record / expenses.manage / cash.oversee. Run after
-- 20270210100400_bill_photos_private.
begin;
select plan(6);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
insert into auth.users (id, email) values
  ('ab000000-0000-4000-8000-00000000000a', 'bp.owner@staff.synapse.invalid'),
  ('ab000000-0000-4000-8000-0000000000a1', 'bp.recep@staff.synapse.invalid'),
  ('ab000000-0000-4000-8000-0000000000a2', 'bp.doctor@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Bills', '[{"name":"Main","code":"BP"}]'::jsonb,
  'ab000000-0000-4000-8000-00000000000a', 'Owner', 'bp.owner');
reset request.jwt.claims;
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select (select v from fx where k = 'org'), u.uid::uuid,
       (select r.id from public.roles r where r.org_id = (select v from fx where k = 'org') and r.key = u.rk),
       'Staff ' || u.rk, 'bp.' || u.rk
from (values ('ab000000-0000-4000-8000-0000000000a1', 'receptionist'),
             ('ab000000-0000-4000-8000-0000000000a2', 'doctor')) as u(uid, rk);
insert into storage.objects (bucket_id, name)
select 'clinic-files', v::text || '/expenses/e1.jpg' from fx where k = 'org';
insert into storage.objects (bucket_id, name)
select 'clinic-files', v::text || '/other/f1.jpg' from fx where k = 'org';

set local role authenticated;
set local request.jwt.claims to '{"sub":"ab000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
select is((select count(*)::int from storage.objects where bucket_id = 'clinic-files' and name like '%/expenses/%'), 0,
  '1: a doctor cannot read a bill photo');
select is((select count(*)::int from storage.objects where bucket_id = 'clinic-files' and name like '%/other/%'), 1,
  '2: other clinic files stay readable to members');
select is((select count(*)::int from public.expenses), 0, '3: a doctor reads no expense rows over the API');
select throws_ok(format($$ insert into storage.objects (bucket_id, name) values ('clinic-files', '%s/expenses/e2.jpg') $$,
  (select v from fx where k = 'org')), '42501', null, '4: a doctor cannot add a bill photo');

set local request.jwt.claims to '{"sub":"ab000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select is((select count(*)::int from storage.objects where bucket_id = 'clinic-files' and name like '%/expenses/%'), 1,
  '5: reception (expenses.record) reads it');
set local request.jwt.claims to '{"sub":"ab000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select is((select count(*)::int from storage.objects where bucket_id = 'clinic-files' and name like '%/expenses/%'), 1,
  '6: the owner reads it');

select * from finish();
rollback;
