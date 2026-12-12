-- clinic_files_r2: migration 20270570010000. The Worker's checks for clinic files on R2, run as the caller:
-- permission per area, the clinic read from the key, the per-clinic quota counted at once, removal frees it,
-- per-person upload rate, and the usage figure by area. All people and clinics are made up.
begin;
select plan(18);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a2000000-0000-4000-8000-0000000000a2', 'pgtap.files.owner@staff.synapse.invalid'),
  ('a3000000-0000-4000-8000-0000000000a3', 'pgtap.files.owner2@staff.synapse.invalid'),
  ('b2000000-0000-4000-8000-0000000000b2', 'pgtap.files.accountant@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Files Clinic', '[{"name":"Main","code":"FL"}]'::jsonb,
  'a2000000-0000-4000-8000-0000000000a2', 'Owner F', 'pgtap.files');
insert into fx select 'org2', public.create_clinic('Other Clinic', '[{"name":"Main","code":"FO"}]'::jsonb,
  'a3000000-0000-4000-8000-0000000000a3', 'Owner O', 'pgtap.files2');
reset request.jwt.claims;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select o.v, 'b2000000-0000-4000-8000-0000000000b2',
       (select r.id from public.roles r where r.org_id = o.v and r.key = 'accountant'), 'Accountant F', 'pgtap.files.acc'
  from fx o where o.k = 'org';
insert into public.org_storage_limits (org_id, limit_bytes, reason)
select v, 2000000, 'pgtap' from fx where k = 'org';

-- Keys used below.
insert into fx values ('c', 'c2000000-0000-4000-8000-0000000000c2'), ('f1', 'f2000000-0000-4000-8000-0000000000f1'),
  ('f2', 'f2000000-0000-4000-8000-0000000000f2'), ('f3', 'f2000000-0000-4000-8000-0000000000f3');
create function pg_temp.key(area text, f text) returns text language sql as $$
  select case area
    when 'exp' then (select v::text from fx where k = 'org') || '/expenses/' || (select v::text from fx where k = f) || '.jpg'
    when 'vb' then (select v::text from fx where k = 'org') || '/expenses/vb-' || (select v::text from fx where k = f) || '.pdf'
    when 'pat' then (select v::text from fx where k = 'org') || '/patients/' || (select v::text from fx where k = 'c') || '/'
                    || (select v::text from fx where k = f) || '.png'
    when 'other' then (select v::text from fx where k = 'org2') || '/expenses/' || (select v::text from fx where k = f) || '.jpg'
  end $$;

set local role authenticated;
set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
select is(public.clinic_file_begin(pg_temp.key('exp', 'f1'), 1200000, 'image/jpeg') ->> 'exists', 'false',
  '1. the owner starts a bill photo upload');
select is(public.clinic_file_begin(pg_temp.key('exp', 'f1'), 1200000, 'image/jpeg') ->> 'exists', 'true',
  '2. the same file again is already there (nothing written, nothing counted twice)');
select is((public.org_storage_usage((select v from fx where k = 'org')) ->> 'bill_photos')::bigint, 1200000::bigint,
  '3. the usage figure counts it under bill photos at once');
select throws_ok(format('select public.clinic_file_begin(%L, 1000000, %L)', pg_temp.key('pat', 'f2'), 'image/png'),
  'P0001', 'quota', '4. over the clinic limit is refused');
select throws_ok(format('select public.clinic_file_begin(%L, 1000, %L)', pg_temp.key('other', 'f2'), 'image/jpeg'),
  'P0001', 'not_allowed', '5. another clinic''s folder is refused');
select throws_ok($$ select public.clinic_file_begin('../../etc/passwd', 1000, 'image/jpeg') $$,
  'P0001', 'bad_key', '6. a key outside the known shapes is refused');
select throws_ok(format('select public.clinic_file_begin(%L, 1000, %L)', pg_temp.key('pat', 'f2'), 'text/html'),
  'P0001', 'invalid_value', '7. a type that is not an image or PDF is refused');
select throws_ok(format('select public.clinic_file_begin(%L, 6000000, %L)', pg_temp.key('pat', 'f2'), 'image/png'),
  'P0001', 'invalid_value', '8. over 5 MB is refused');
select is(public.clinic_file_remove(pg_temp.key('exp', 'f1')) ->> 'removed', 'true', '9. the owner removes the photo');
select is((public.org_storage_usage((select v from fx where k = 'org')) ->> 'bill_photos')::bigint, 0::bigint,
  '10. removing frees the quota');
select is(public.clinic_file_begin(pg_temp.key('pat', 'f2'), 1000000, 'image/png') ->> 'area', 'patients',
  '11. now the patient file fits');
select is(public.clinic_file_begin(pg_temp.key('vb', 'f3'), 1000, 'application/pdf') ->> 'area', 'vendor_bills',
  '12. a vendor bill is its own area');
select throws_ok(format('select public.clinic_file_open(%L)', pg_temp.key('exp', 'f1')), 'P0001', 'not_found',
  '13. a removed file cannot be opened');
select is(public.clinic_file_open(pg_temp.key('pat', 'f2')) ->> 'mime', 'image/png', '14. the owner opens the patient file');

-- The accountant: sees bills, not patient files (owner decision), cannot add patient files.
set local request.jwt.claims to '{"sub":"b2000000-0000-4000-8000-0000000000b2","role":"authenticated"}';
select is(public.clinic_file_open(pg_temp.key('vb', 'f3')) ->> 'area', 'vendor_bills', '15. the accountant opens a vendor bill');
select throws_ok(format('select public.clinic_file_open(%L)', pg_temp.key('pat', 'f2')), 'P0001', 'not_allowed',
  '16. the accountant does not open patient files');

-- No sign-in at all.
set local request.jwt.claims to '{"role":"authenticated"}';
select throws_ok(format('select public.clinic_file_open(%L)', pg_temp.key('vb', 'f3')), 'P0001', 'not_allowed',
  '17. without a person nothing opens');

-- 30 uploads in the last minute by one person: the next is refused.
reset role;
insert into public.clinic_objects (key, org_id, area, bytes, mime, created_by)
select (select v::text from fx where k = 'org') || '/expenses/' || gen_random_uuid()::text || '.jpg',
       (select v from fx where k = 'org'), 'expenses', 1, 'image/jpeg', 'a2000000-0000-4000-8000-0000000000a2'
  from generate_series(1, 30);
set local role authenticated;
set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
select throws_ok(format('select public.clinic_file_begin(%L, 1000, %L)', pg_temp.key('exp', 'f1'), 'image/jpeg'),
  'P0001', 'rate_limited', '18. more than 30 uploads a minute by one person are refused');

select * from finish();
rollback;
