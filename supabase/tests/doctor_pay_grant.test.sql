-- The owner can open "pay doctors" (doctors.pay) and "view doctor earnings" (doctors.earnings) to the Reception role
-- (save_role) and to a single person (set_member_permissions); both are refused to nobody but the missing requirement.
begin;
select plan(6);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('d0000000-0000-4000-8000-00000000000d', 'pgtap.dg@staff.synapse.invalid'),
  ('d1000000-0000-4000-8000-0000000000d1', 'recep.dg@staff.synapse.invalid'),
  ('d2000000-0000-4000-8000-0000000000d2', 'recep2.dg@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic DG', '[{"name":"Main","code":"DG"}]'::jsonb,
  'd0000000-0000-4000-8000-00000000000d', 'Owner DG', 'pgtap.dg');
reset request.jwt.claims;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('org'), u.id, (select r.id from public.roles r where r.org_id = pg_temp.f('org') and r.key = 'receptionist'), u.n, u.s
from (values ('d1000000-0000-4000-8000-0000000000d1'::uuid, 'Recep', 'recep.dg'),
             ('d2000000-0000-4000-8000-0000000000d2'::uuid, 'Recep2', 'recep2.dg')) u(id, n, s);
insert into fx select 'recep', id from public.members where sign_in_name = 'recep.dg';
insert into fx select 'recep2', id from public.members where sign_in_name = 'recep2.dg';
insert into fx select 'role', id from public.roles where org_id = pg_temp.f('org') and key = 'receptionist';

create function pg_temp.as_user(p uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true);
end $$;
grant execute on function pg_temp.as_user(uuid) to public;

set local role authenticated;
select pg_temp.as_user('d0000000-0000-4000-8000-00000000000d');

-- One person first (override), before the role changes.
select lives_ok($$ select public.set_member_permissions(pg_temp.f('recep'),
  '{"doctors.pay": "allow", "doctors.earnings": "allow"}'::jsonb) $$,
  '1: the owner opens pay doctors and doctor earnings for one person');
select is((select effective_permissions ->> 'doctors.pay' from public.members where id = pg_temp.f('recep')), 'true',
  '2: that person can pay doctors (cash.manage already comes with the role)');
select is((select effective_permissions ->> 'doctors.earnings' from public.members where id = pg_temp.f('recep')), 'true',
  '3: and sees doctor earnings');
select is((select effective_permissions ->> 'doctors.pay' from public.members where id = pg_temp.f('recep2')), null,
  '4: another receptionist is untouched');

-- The whole role.
select lives_ok($$ select public.save_role(pg_temp.f('role'), 'Receptionist',
  (select array_agg(k) || array['doctors.pay', 'doctors.earnings']
     from (select k from public.roles r, jsonb_each_text(r.permissions) e(k, v)
            where r.id = pg_temp.f('role') and e.v = 'true') s),
  '{}'::jsonb) $$,
  '5: the owner opens both to the whole Reception role');
select is((select effective_permissions ->> 'doctors.earnings' from public.members where id = pg_temp.f('recep2')), 'true',
  '6: every receptionist now sees doctor earnings');

select * from finish();
rollback;
