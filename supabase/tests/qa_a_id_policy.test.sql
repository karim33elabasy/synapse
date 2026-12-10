-- QA round F14: the ID policy "required" is accepted by set_clinic_rules, an unknown value is not.
begin;
select plan(3);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
insert into auth.users (id, email) values ('af300000-0000-4000-8000-00000000000a', 'idp.a@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Idp A', '[{"name":"Main","code":"IA"}]'::jsonb,
  'af300000-0000-4000-8000-00000000000a', 'Owner I', 'idp.a');
reset request.jwt.claims;
set local role authenticated;
set local request.jwt.claims to '{"sub":"af300000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok(format($$ select public.set_clinic_rules(%L, '{"patients":{"national_id_check":"required"}}'::jsonb) $$,
  (select v from fx where k = 'org')), '1: required is a valid ID policy');
select is((select settings -> 'patients' ->> 'national_id_check' from public.organizations
            where id = (select v from fx where k = 'org')), 'required', '2: and it is stored');
select throws_ok(format($$ select public.set_clinic_rules(%L, '{"patients":{"national_id_check":"always"}}'::jsonb) $$,
  (select v from fx where k = 'org')), '22023', null, '3: an unknown policy is refused');
select * from finish();
rollback;
