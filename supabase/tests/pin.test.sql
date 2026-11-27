-- set_my_pin and clear_must_change_password touch only the caller's own row (T044)
begin;
select plan(9);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.b@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
insert into fx select 'orgB', public.create_clinic('Clinic B', '[{"name":"Main","code":"BB"}]'::jsonb,
  'b0000000-0000-4000-8000-00000000000b', 'Owner B', 'pgtap.b');
reset request.jwt.claims;
update public.members set must_change_password = true where sign_in_name like 'pgtap.%';

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';

select lives_ok($$ select public.set_my_pin('pbkdf2-sha256$210000$c2FsdHNhbHRzYWx0c2FsdA==$aGFzaGhhc2hoYXNoaGFzaGhhc2hoYXNoaGFzaGhhc2g=') $$, 'a member sets their own PIN');
select throws_ok($$ select public.set_my_pin('1234') $$, 'P0001', 'pin_hash_invalid', 'a plain PIN is refused');
select throws_ok($$ select public.set_my_pin('md5$1$a$b') $$, 'P0001', 'pin_hash_invalid', 'another algorithm is refused');
select throws_ok($$ select public.set_my_pin(null) $$, 'P0001', 'pin_hash_invalid', 'null is refused');
select lives_ok($$ select public.clear_must_change_password() $$, 'a member clears their own flag');

reset role;
select is((select pin_hash from public.members where sign_in_name = 'pgtap.a'), 'pbkdf2-sha256$210000$c2FsdHNhbHRzYWx0c2FsdA==$aGFzaGhhc2hoYXNoaGFzaGhhc2hoYXNoaGFzaGhhc2g=', 'the hash is stored for the caller');
select is((select pin_hash from public.members where sign_in_name = 'pgtap.b'), null, 'the other clinic''s member is untouched');
select is((select must_change_password from public.members where sign_in_name = 'pgtap.a'), false, 'the caller''s flag is cleared');
select is((select must_change_password from public.members where sign_in_name = 'pgtap.b'), true, 'the other member''s flag is untouched');

select * from finish();
rollback;
