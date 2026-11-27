-- devices_manage (review D item 19): Settings › Devices — list, rename, remove (stolen / replaced); a removed
-- PC's sessions reach nothing and its heartbeat tells it to erase the clinic's data. Needs 20270215100400.
begin;
select plan(17);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
insert into auth.users (id, email) values
  ('f0000000-0000-4000-8000-00000000000f', 'pgtap.dev@staff.synapse.invalid'),
  ('f1000000-0000-4000-8000-0000000000f1', 'pgtap.dev1@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Devices clinic', '[{"name":"Main","code":"DV"}]'::jsonb,
  'f0000000-0000-4000-8000-00000000000f', 'Owner DV', 'pgtap.dev');
reset request.jwt.claims;
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'f1000000-0000-4000-8000-0000000000f1',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'), 'Recep DV', 'pgtap.dev1'
from fx f where f.k = 'org';
insert into fx select 'branch', id from public.branches where org_id = (select v from fx where k = 'org');
insert into fx select 'recep', id from public.members where sign_in_name = 'pgtap.dev1';
insert into fx select 'owner', id from public.members where sign_in_name = 'pgtap.dev';
insert into fx values ('pc1', gen_random_uuid()), ('pc2', gen_random_uuid()), ('pc3', gen_random_uuid());
insert into public.devices (id, org_id, branch_id, name, code)
select (select v from fx where k = x.k), (select v from fx where k = 'org'), (select v from fx where k = 'branch'), x.n, x.c
from (values ('pc1', 'Reception', 'A'), ('pc2', 'Owner laptop', 'B'), ('pc3', 'Old PC', 'C')) x(k, n, c);
insert into public.member_devices (org_id, member_id, device_id)
values ((select v from fx where k = 'org'), (select v from fx where k = 'recep'), (select v from fx where k = 'pc1')),
       ((select v from fx where k = 'org'), (select v from fx where k = 'owner'), (select v from fx where k = 'pc2')),
       ((select v from fx where k = 'org'), (select v from fx where k = 'recep'), (select v from fx where k = 'pc3'));

set local role authenticated;
-- 1–3. The reception PC's heartbeat records its OS, member, session and clock.
set local request.jwt.claims to '{"sub":"f1000000-0000-4000-8000-0000000000f1","role":"authenticated","session_id":"5e550000-0000-4000-8000-000000000001"}';
select is(public.device_heartbeat((select v from fx where k = 'pc1'), '2.1.0', 'windows', '10.0.19045',
  now() - interval '10 minutes') ->> 'status', 'active', 'an enrolled PC is active');
select throws_ok($$ select public.list_devices((select v from fx where k = 'org')) $$, 'P0001', 'not_allowed',
  'reception cannot list the devices');
select throws_ok($$ select public.revoke_device((select v from fx where k = 'pc3'), 'stolen PC', 'stolen') $$,
  'P0001', 'not_allowed', 'reception cannot remove a PC');
set local request.jwt.claims to '{"sub":"f1000000-0000-4000-8000-0000000000f1","role":"authenticated","session_id":"5e550000-0000-4000-8000-000000000003"}';
select is(public.device_heartbeat((select v from fx where k = 'pc3'), '2.0.0', 'windows', '10', now()) ->> 'status',
  'active', 'the old PC reports in too');

-- 4–8. The owner lists, renames and removes.
set local request.jwt.claims to '{"sub":"f0000000-0000-4000-8000-00000000000f","role":"authenticated","session_id":"5e550000-0000-4000-8000-000000000002"}';
select is(public.device_heartbeat((select v from fx where k = 'pc2'), '2.1.0', 'macos', '15', now()) ->> 'status',
  'active', 'the owner laptop is active');
select is(jsonb_array_length(public.list_devices((select v from fx where k = 'org'))), 3, 'the owner sees three PCs');
select is((select e ->> 'os' from jsonb_array_elements(public.list_devices((select v from fx where k = 'org'))) e
           where e ->> 'code' = 'A'), 'windows', 'with the OS and its people');
select lives_ok($$ select public.rename_device((select v from fx where k = 'pc1'), 'Front desk') $$, 'rename');
select throws_ok($$ select public.revoke_device((select v from fx where k = 'pc2'), 'replaced it', 'replaced') $$,
  'P0001', 'this_device', 'the PC you are on cannot be removed from itself');
select is(public.revoke_device((select v from fx where k = 'pc1'), 'the PC was stolen', 'stolen') ->> 'status',
  'revoked', 'the owner removes a stolen PC');
select is(public.revoke_device((select v from fx where k = 'pc3'), 'being replaced', 'replaced') ->> 'status',
  'revoked', 'the owner removes a PC being replaced');

-- 9–13. The stolen PC: its session reaches nothing, its uploads are refused, it is told to wipe.
set local request.jwt.claims to '{"sub":"f1000000-0000-4000-8000-0000000000f1","role":"authenticated","session_id":"5e550000-0000-4000-8000-000000000001"}';
select is((select count(*) from public.my_org_ids()), 0::bigint, 'a revoked session gets no clinic');
select is(public.has_permission((select v from fx where k = 'org'), 'patients.view'), false, 'and no permission');
select throws_ok($$ insert into public.security_events (org_id, member_id, kind, created_by, updated_by, device_id)
  values ((select v from fx where k = 'org'), (select v from fx where k = 'recep'), 'pin_wrong',
          (select v from fx where k = 'recep'), (select v from fx where k = 'recep'), (select v from fx where k = 'pc1')) $$,
  null, null, 'an upload from the stolen PC is refused');
select is(public.device_heartbeat((select v from fx where k = 'pc1'), '2.1.0', 'windows', '10', now()) ->> 'status',
  'revoked', 'its heartbeat says revoked');
-- 14. The replaced PC may still send its waiting work for 24 hours.
set local request.jwt.claims to '{"sub":"f1000000-0000-4000-8000-0000000000f1","role":"authenticated","session_id":"5e550000-0000-4000-8000-000000000003"}';
select is(public.device_heartbeat((select v from fx where k = 'pc3'), '2.0.0', 'windows', '10', now()) ->> 'status',
  'leaving', 'a replaced PC is leaving, not cut yet');
reset role;
select is((select count(*) from public.device_audit where org_id = (select v from fx where k = 'org')), 4::bigint,
  'rename, two removals and the wipe are audited');

select * from finish();
rollback;
