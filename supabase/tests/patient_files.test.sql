-- specs/031 W-12: patient files: who may add (patients.edit or visits.record), who may read (patients.view), the
-- storage key must sit under the patient's own folder, a file's object is immutable, removal is a soft delete.
begin;
select plan(9);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('a1000000-0000-4000-8000-0000000000a1', 'recep.a@staff.synapse.invalid'),
  ('a4000000-0000-4000-8000-0000000000a4', 'acct.a@staff.synapse.invalid'),
  ('a5000000-0000-4000-8000-0000000000a5', 'asst.a@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
reset request.jwt.claims;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('orgA'), u.id, (select r.id from public.roles r where r.org_id = pg_temp.f('orgA') and r.key = u.rk), u.n, u.s
from (values ('a1000000-0000-4000-8000-0000000000a1'::uuid, 'receptionist', 'Recep', 'recep.a'),
             ('a4000000-0000-4000-8000-0000000000a4'::uuid, 'accountant', 'Acct', 'acct.a'),
             ('a5000000-0000-4000-8000-0000000000a5'::uuid, 'room_assistant', 'Asst', 'asst.a')) u(id, rk, n, s);
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'branchA', id from public.branches where org_id = pg_temp.f('orgA');
insert into fx values ('c1', 'c0000000-0000-4000-8000-000000000001'), ('f1', 'f0000000-0000-4000-8000-000000000001'),
                      ('f2', 'f0000000-0000-4000-8000-000000000002');
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
values (pg_temp.f('c1'), pg_temp.f('orgA'), 'P-1', 'Patient One', '+201000000001', pg_temp.f('ownerA'), pg_temp.f('ownerA'));

create function pg_temp.file_json(p_key text) returns jsonb language sql as $$
  select jsonb_build_object('org_id', pg_temp.f('orgA'), 'contact_id', pg_temp.f('c1'), 'kind', 'xray',
    'title', 'Panoramic', 'size_bytes', 123456, 'mime', 'image/jpeg', 'storage_key', p_key) $$;
grant execute on function pg_temp.file_json(text) to public;

set local role authenticated;
set local request.jwt.claims to '{"sub":"a4000000-0000-4000-8000-0000000000a4","role":"authenticated"}';
select throws_ok($$select public.merge_row('patient_files', pg_temp.f('f1'), 'PUT',
  pg_temp.file_json(pg_temp.f('orgA') || '/patients/' || pg_temp.f('c1') || '/' || pg_temp.f('f1') || '.jpg'), now())$$,
  'P0001', 'not_allowed', '1: an accountant cannot add a patient file');

set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select lives_ok($$select public.merge_row('patient_files', pg_temp.f('f1'), 'PUT',
  pg_temp.file_json(pg_temp.f('orgA') || '/patients/' || pg_temp.f('c1') || '/' || pg_temp.f('f1') || '.jpg'), now())$$,
  '2: reception adds one');
select throws_ok($$select public.merge_row('patient_files', pg_temp.f('f2'), 'PUT',
  pg_temp.file_json(pg_temp.f('orgA') || '/expenses/' || pg_temp.f('f2') || '.jpg-xxxxxxxxxxxxxxxxxxxxxxxxxxxx'), now())$$,
  'P0001', 'invalid_value', '3: the file must sit in the patient''s own folder');
select is((select count(*) from public.patient_files), 1::bigint, '4: reception reads it');
select throws_ok($$select public.merge_row('patient_files', pg_temp.f('f1'), 'PATCH',
  jsonb_build_object('org_id', pg_temp.f('orgA'), 'storage_key',
    pg_temp.f('orgA') || '/patients/' || pg_temp.f('c1') || '/other-file-zzzzzzzzzzzzzzzzzzzz.jpg'), now())$$,
  'P0001', 'immutable_field', '5: the stored object cannot be swapped');
select lives_ok($$select public.merge_row('patient_files', pg_temp.f('f1'), 'PATCH',
  jsonb_build_object('org_id', pg_temp.f('orgA'), 'title', 'Panoramic 2026', 'deleted_at', now()::text), now())$$,
  '6: removing is a soft delete');

set local request.jwt.claims to '{"sub":"a5000000-0000-4000-8000-0000000000a5","role":"authenticated"}';
select lives_ok($$select public.merge_row('patient_files', pg_temp.f('f2'), 'PUT',
  pg_temp.file_json(pg_temp.f('orgA') || '/patients/' || pg_temp.f('c1') || '/' || pg_temp.f('f2') || '.jpg'), now())$$,
  '7: a room assistant (visits.record, no patients.edit) adds one');
reset role;
select is((select deleted_at is not null from public.patient_files where id = pg_temp.f('f1')), true, '8: the row is kept, marked removed');
select is((select title from public.patient_files where id = pg_temp.f('f1')), 'Panoramic 2026', '9: the edit was kept');

select * from finish();
rollback;
