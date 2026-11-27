-- sign_in_security (review D item 9): per-account sign-in throttle, owner unlock, PIN events and the
-- clinic-wide PIN clear. Needs 20270215100300_sign_in_security.
begin;
select plan(18);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
insert into auth.users (id, email) values
  ('e0000000-0000-4000-8000-00000000000e', 'pgtap.sec@staff.synapse.invalid'),
  ('e1000000-0000-4000-8000-0000000000e1', 'pgtap.sec1@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Security clinic', '[{"name":"Main","code":"SC"}]'::jsonb,
  'e0000000-0000-4000-8000-00000000000e', 'Owner SC', 'pgtap.sec');
reset request.jwt.claims;
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'e1000000-0000-4000-8000-0000000000e1',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'), 'Recep SC', 'pgtap.sec1'
from fx f where f.k = 'org';
insert into fx select 'owner', id from public.members where sign_in_name = 'pgtap.sec';
insert into fx select 'recep', id from public.members where sign_in_name = 'pgtap.sec1';
update public.members set pin_hash = 'pbkdf2-sha256$210000$c2FsdHNhbHRzYWx0c2FsdA==$aGFzaGhhc2hoYXNoaGFzaGhhc2hoYXNoaGFzaGhhc2g='
 where id = (select v from fx where k = 'recep');

-- 1–2. Unknown names answer like known ones; three failures are free, the fourth waits 30 s.
select is((public.sign_in_lookup('nobody.here') ->> 'found')::boolean, false, 'an unknown name is not found');
select is((select max((public.sign_in_record('pgtap.sec1', false, '1.2.3.4') ->> 'wait_s')::int) from generate_series(1, 3)),
  0, 'the first three failures do not wait');
select is((public.sign_in_record('pgtap.sec1', false, '1.2.3.4') ->> 'wait_s')::int, 30, 'the fourth failure waits 30 seconds');
select is((public.sign_in_lookup('pgtap.sec1') ->> 'wait_s')::int between 29 and 30, true, 'the lookup reports the wait');
select is((public.sign_in_record('nobody.here', false, '1.2.3.4') ->> 'failures')::int, 1, 'an unknown name is counted too');

-- 3. Ten failures: a 30-minute soft lock, an event and one owner task.
select is((select bool_or((public.sign_in_record('pgtap.sec1', false, '1.2.3.4') ->> 'locked')::boolean)
           from generate_series(5, 10)), true, 'the tenth failure locks the account');
select is((public.sign_in_lookup('pgtap.sec1') ->> 'locked')::boolean, true, 'the lookup says locked');
select is((select count(*) from public.security_events where member_id = (select v from fx where k = 'recep')
           and kind = 'password_locked'), 1::bigint, 'the lock is recorded');
select is((select count(*) from public.staff_tasks where org_id = (select v from fx where k = 'org') and urgent
           and title like 'تنبيه أمان%'), 1::bigint, 'the owner gets one task');

-- 4. The owner lifts it (staff.manage, with a reason); reception may not.
set local role authenticated;
set local request.jwt.claims to '{"sub":"e1000000-0000-4000-8000-0000000000e1","role":"authenticated"}';
select throws_ok($$ select public.unlock_member_sign_in((select v from fx where k = 'recep'), 'me') $$,
  'P0001', 'not_allowed', 'reception cannot lift a lock');
select throws_ok($$ select public.sign_in_lookup('pgtap.sec') $$, '42501', null, 'the lookup is for the server only');
select lives_ok($$ insert into public.security_events (org_id, member_id, kind, created_by, updated_by)
  values ((select v from fx where k = 'org'), (select v from fx where k = 'owner'), 'approver_pin_wrong',
          (select v from fx where k = 'recep'), (select v from fx where k = 'recep')) $$,
  'a PC sends its PIN events');
select throws_ok($$ insert into public.security_events (org_id, member_id, kind, created_by, updated_by)
  values ((select v from fx where k = 'org'), null, 'password_unlocked',
          (select v from fx where k = 'recep'), (select v from fx where k = 'recep')) $$,
  '42501', null, 'a PC cannot fake a server event');
select is((select count(*) from public.security_events), 0::bigint, 'reception cannot read security events');
set local request.jwt.claims to '{"sub":"e0000000-0000-4000-8000-00000000000e","role":"authenticated"}';
select is((select count(*) from public.member_sign_in_locks((select v from fx where k = 'org'))), 1::bigint,
  'the owner sees the locked account');
select lives_ok($$ select public.unlock_member_sign_in((select v from fx where k = 'recep'), 'I checked it was her') $$,
  'the owner lifts the lock');
reset role;
select is((public.sign_in_lookup('pgtap.sec1') ->> 'wait_s')::int, 0, 'no wait after the owner lifted it');

-- 5. Ten wrong PINs across the PCs within a day clear the PIN.
insert into public.security_events (org_id, member_id, kind, created_by, updated_by)
select (select v from fx where k = 'org'), (select v from fx where k = 'recep'), 'pin_wrong',
       (select v from fx where k = 'recep'), (select v from fx where k = 'recep')
from generate_series(1, 10);
select is((select pin_hash from public.members where id = (select v from fx where k = 'recep')), null,
  'ten wrong PINs clear the PIN');

select * from finish();
rollback;
