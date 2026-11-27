-- Review D item 9: a member's PIN hash is readable only by that member (my_pin_hash), never by the
-- rest of the clinic; set_my_pin caps the PBKDF2 rounds; pin_set_at follows every change.
begin;
select plan(12);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.pa@staff.synapse.invalid'),
  ('c0000000-0000-4000-8000-00000000000c', 'pgtap.pc@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic P', '[{"name":"Main","code":"PP"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner P', 'pgtap.pa');
reset request.jwt.claims;

-- A second member of the same clinic (receptionist).
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select (select v from fx where k = 'org'), 'c0000000-0000-4000-8000-00000000000c',
  (select id from public.roles where org_id = (select v from fx where k = 'org') and key = 'receptionist' limit 1),
  'Recep P', 'pgtap.pc';

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok($$ select public.set_my_pin('pbkdf2-sha256$210000$c2FsdHNhbHRzYWx0c2FsdA==$aGFzaGhhc2hoYXNoaGFzaGhhc2hoYXNoaGFzaGhhc2g=') $$,
  'the owner sets a PIN with 210 000 rounds');
select throws_ok($$ select public.set_my_pin('pbkdf2-sha256$1$c2FsdHNhbHRzYWx0c2FsdA==$aGFzaGhhc2hoYXNoaGFzaGhhc2hoYXNoaGFzaGhhc2g=') $$,
  'P0001', 'pin_hash_invalid', 'one round is refused');
select throws_ok($$ select public.set_my_pin('pbkdf2-sha256$900000000$c2FsdHNhbHRzYWx0c2FsdA==$aGFzaGhhc2hoYXNoaGFzaGhhc2hoYXNoaGFzaGhhc2g=') $$,
  'P0001', 'pin_hash_invalid', 'a huge round count is refused');
select throws_ok($$ select public.set_my_pin('pbkdf2-sha256$210000$c2FsdA==$aGFzaGhhc2hoYXNoaGFzaGhhc2hoYXNoaGFzaGhhc2g=') $$,
  'P0001', 'pin_hash_invalid', 'a short salt is refused');
select is((select pin_hash from public.my_pin_hash()),
  'pbkdf2-sha256$210000$c2FsdHNhbHRzYWx0c2FsdA==$aGFzaGhhc2hoYXNoaGFzaGhhc2hoYXNoaGFzaGhhc2g=',
  'my_pin_hash returns the caller''s own hash');
select isnt((select pin_set_at from public.my_pin_hash()), null, 'pin_set_at is stamped');

-- The receptionist of the same clinic.
set local request.jwt.claims to '{"sub":"c0000000-0000-4000-8000-00000000000c","role":"authenticated"}';
select throws_ok($$ select pin_hash from public.members $$, '42501', null,
  'a colleague cannot read pin_hash');
select isnt_empty($$ select id, display_name, pin_set_at from public.members where sign_in_name = 'pgtap.pa' $$,
  'a colleague still reads the other columns, pin_set_at included');
select throws_ok($$ select id from public.members where pin_hash like 'pbkdf2%' $$, '42501', null,
  'a colleague cannot filter on pin_hash either');
select is((select pin_hash from public.my_pin_hash()), null, 'my_pin_hash never returns another member''s hash');

reset role;
update public.members set pin_set_at = '2000-01-01' where sign_in_name = 'pgtap.pa';
select isnt((select pin_set_at from public.members where sign_in_name = 'pgtap.pa'), '2000-01-01'::timestamptz,
  'pin_set_at cannot be moved without changing the PIN');
update public.members set pin_hash = null where sign_in_name = 'pgtap.pa';
select is((select pin_set_at from public.members where sign_in_name = 'pgtap.pa'), null,
  'a PIN reset clears pin_set_at');

select * from finish();
rollback;
