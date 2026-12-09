-- specs/031 decisions A + B: a person's own permissions on top of the role (allow adds, deny removes, deny beats the
-- role, a denied requirement takes its dependants), escalation refused, the owner protected, never your own, the
-- role change starts clean, a role edit reaches its members; RLS, an RPC (merge_row) and a money read honour them;
-- patient files need patients.files (accountant off by default); no function reads r.permissions for a member.
begin;
select plan(24);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.ov@staff.synapse.invalid'),
  ('b1000000-0000-4000-8000-0000000000b1', 'recep.ov@staff.synapse.invalid'),
  ('b2000000-0000-4000-8000-0000000000b2', 'mgr.ov@staff.synapse.invalid'),
  ('b3000000-0000-4000-8000-0000000000b3', 'doc.ov@staff.synapse.invalid'),
  ('b4000000-0000-4000-8000-0000000000b4', 'acct.ov@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic OV', '[{"name":"Main","code":"OV"}]'::jsonb,
  'b0000000-0000-4000-8000-00000000000b', 'Owner OV', 'pgtap.ov');
reset request.jwt.claims;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('org'), u.id, (select r.id from public.roles r where r.org_id = pg_temp.f('org') and r.key = u.rk), u.n, u.s
from (values ('b1000000-0000-4000-8000-0000000000b1'::uuid, 'receptionist', 'Recep', 'recep.ov'),
             ('b2000000-0000-4000-8000-0000000000b2'::uuid, 'branch_manager', 'Mgr', 'mgr.ov'),
             ('b3000000-0000-4000-8000-0000000000b3'::uuid, 'doctor', 'Doc', 'doc.ov'),
             ('b4000000-0000-4000-8000-0000000000b4'::uuid, 'accountant', 'Acct', 'acct.ov')) u(id, rk, n, s);
insert into fx select 'owner', id from public.members where sign_in_name = 'pgtap.ov';
insert into fx select 'recep', id from public.members where sign_in_name = 'recep.ov';
insert into fx select 'mgr', id from public.members where sign_in_name = 'mgr.ov';
insert into fx select 'doc', id from public.members where sign_in_name = 'doc.ov';
insert into fx select 'acct', id from public.members where sign_in_name = 'acct.ov';
insert into fx values ('c1', 'c0000000-0000-4000-8000-0000000000c1'), ('f1', 'f0000000-0000-4000-8000-0000000000f1'),
                      ('f2', 'f0000000-0000-4000-8000-0000000000f2');
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
values (pg_temp.f('c1'), pg_temp.f('org'), 'P-1', 'Patient One', '+201000000099', pg_temp.f('owner'), pg_temp.f('owner'));

create function pg_temp.as_user(p uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true);
end $$;
grant execute on function pg_temp.as_user(uuid) to public;
create function pg_temp.file_json(p_id uuid) returns jsonb language sql as $$
  select jsonb_build_object('org_id', pg_temp.f('org'), 'contact_id', pg_temp.f('c1'), 'kind', 'xray',
    'title', 'Panoramic', 'size_bytes', 1234, 'mime', 'image/jpeg',
    'storage_key', pg_temp.f('org') || '/patients/' || pg_temp.f('c1') || '/' || p_id || '.jpg') $$;
grant execute on function pg_temp.file_json(uuid) to public;

-- B: presets
select is((select array_agg(r.key order by r.key) from public.roles r
           where r.org_id = pg_temp.f('org') and r.permissions ->> 'patients.files' = 'true'),
  array['branch_manager', 'doctor', 'owner', 'receptionist', 'room_assistant'],
  '1: patients.files is on for owner, manager, doctor, assistant, reception; off for accountant and cashier');

set local role authenticated;
select pg_temp.as_user('b0000000-0000-4000-8000-00000000000b');
-- A: owner gives the receptionist reports.view and takes away billing.collect
select lives_ok($$select public.set_member_permissions(pg_temp.f('recep'),
  '{"reports.view":"allow","billing.collect":"deny","billing.void":"inherit"}'::jsonb)$$, '2: the owner sets own permissions');
select is((select permission_overrides from public.members where id = pg_temp.f('recep')),
  '{"reports.view":"allow","billing.collect":"deny"}'::jsonb, '3: only what differs from the role is kept');
select pg_temp.as_user('b1000000-0000-4000-8000-0000000000b1');
select is(public.has_permission(pg_temp.f('org'), 'reports.view'), true, '4: allow adds');
select is(public.has_permission(pg_temp.f('org'), 'billing.collect'), false, '5: deny removes a role permission');
select is(public.has_permission(pg_temp.f('org'), 'billing.void'), false, '6: a denied requirement takes its dependants');
select is((select count(*) from public.my_orgs_with_any(array['reports.view'])), 1::bigint,
  '7: a money read (my_orgs_with_any, used by the money policies) honours the allow');
select throws_ok($$select public.set_member_permissions(pg_temp.f('doc'), '{}'::jsonb)$$, 'P0001', 'not_allowed',
  '8: without roles.edit nobody edits own permissions');

select pg_temp.as_user('b0000000-0000-4000-8000-00000000000b');
select lives_ok($$select public.set_member_permissions(pg_temp.f('mgr'), '{"roles.edit":"allow"}'::jsonb)$$,
  '9: the owner lets the manager edit permissions');
select pg_temp.as_user('b2000000-0000-4000-8000-0000000000b2');
select throws_ok($$select public.set_member_permissions(pg_temp.f('doc'), '{"settings.clinic":"allow"}'::jsonb)$$,
  'P0001', 'not_allowed_escalation', '10: nobody grants what they do not hold');
select throws_ok($$select public.set_member_permissions(pg_temp.f('owner'), '{"settings.clinic":"deny"}'::jsonb)$$,
  'P0001', 'owner_protected', '11: the owner cannot be reduced');
select throws_ok($$select public.set_member_permissions(pg_temp.f('mgr'), '{"reports.view":"deny"}'::jsonb)$$,
  'P0001', 'own_permissions', '12: never your own');
select throws_ok($$select public.set_member_permissions(pg_temp.f('doc'), '{"patients.merge":"allow"}'::jsonb)$$,
  'P0001', 'missing_dependency', '13: an allow must bring what it needs');
select throws_ok($$select public.set_member_permissions(pg_temp.f('acct'), '{"reports.money_ads":"allow"}'::jsonb)$$,
  'P0001', 'owner_only_permission', '14: ad money stays owner-only');
-- manager closes files for the doctor; the owner opens them for the accountant
select lives_ok($$select public.set_member_permissions(pg_temp.f('doc'), '{"patients.files":"deny"}'::jsonb)$$,
  '15: the manager closes patient files for one doctor');
select pg_temp.as_user('b0000000-0000-4000-8000-00000000000b');
select lives_ok($$select public.set_member_permissions(pg_temp.f('acct'), '{"patients.files":"allow"}'::jsonb)$$,
  '16: the owner opens patient files for one accountant');

-- B + A: RLS and merge_row
select lives_ok($$select public.merge_row('patient_files', pg_temp.f('f1'), 'PUT', pg_temp.file_json(pg_temp.f('f1')), now())$$,
  '17: the owner adds a file');
select pg_temp.as_user('b3000000-0000-4000-8000-0000000000b3');
select is((select count(*) from public.patient_files), 0::bigint, '18: RLS: the doctor with files denied reads none');
select throws_ok($$select public.merge_row('patient_files', pg_temp.f('f2'), 'PUT', pg_temp.file_json(pg_temp.f('f2')), now())$$,
  'P0001', 'not_allowed', '19: merge_row: the doctor with files denied cannot add one');
select pg_temp.as_user('b4000000-0000-4000-8000-0000000000b4');
select is((select count(*) from public.patient_files), 1::bigint, '20: RLS: the accountant opened by the owner reads it');
select is(public.can_read_patient_files(pg_temp.f('org')), true, '21: can_read_patient_files follows the allow');
reset role;

-- A: a role edit reaches its members; a role change starts clean; audited
update public.roles set permissions = permissions || '{"reports.export": true, "reports.view": true}'::jsonb
 where org_id = pg_temp.f('org') and key = 'receptionist';
select is((select effective_permissions ->> 'reports.export' from public.members where id = pg_temp.f('recep')), 'true',
  '22: a role edit reaches its members at once');
update public.members set role_id = (select id from public.roles where org_id = pg_temp.f('org') and key = 'cashier')
 where id = pg_temp.f('recep');
select is((select permission_overrides from public.members where id = pg_temp.f('recep')), '{}'::jsonb,
  '23: moving to another role starts clean');
select is((select array_agg(p.proname::text order by p.proname) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prokind = 'f' and pg_get_functiondef(p.oid) ~ '\mr\.permissions\M'),
  array['_members_effective', 'set_clinic_rules'],
  '24: no other function reads a role''s permissions for a member (all use members.effective_permissions)');

select * from finish();
rollback;
