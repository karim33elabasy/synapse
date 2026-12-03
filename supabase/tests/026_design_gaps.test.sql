-- Spec 026 design gaps (20270502010000_design_gaps_profiles, …010100_design_gaps_catalog): the doctors' website
-- profiles and the clinic's proof data. The owner (sites.edit) saves a profile with a starter photo and reads it back;
-- a foreign host in the photo, a focal point out of range and another clinic's doctor are refused; another clinic's
-- owner cannot touch it; proof keeps only real parts (and the ways to pay / instalments) and refuses a rating above 5; _site_data carries both; the table
-- is not writable directly by a member without sites.edit; the catalogue knows `steps`. Run with tool/pgtap_wrap.py
-- through the Supabase MCP (the run ends with an exception: nothing is kept). Accounts and phones are fake.
begin;
select plan(17);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.v(p_k text) returns uuid language sql as $$ select v from fx where k = p_k $$;
grant execute on function pg_temp.v(text) to public;
create function pg_temp.as_user(p_uid text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function pg_temp.as_user(text) to public;

insert into auth.users (id, email) values
  ('a2600000-0000-4000-8000-00000000000a', 'e26.a@staff.synapse.invalid'),
  ('a2600000-0000-4000-8000-0000000000a1', 'e26.recep@staff.synapse.invalid'),
  ('a2600000-0000-4000-8000-00000000000b', 'e26.b@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Gaps A', '[{"name":"Main","code":"GA"}]'::jsonb,
  'a2600000-0000-4000-8000-00000000000a', 'Owner A', 'e26.a');
insert into fx select 'orgB', public.create_clinic('Gaps B', '[{"name":"Main","code":"GB"}]'::jsonb,
  'a2600000-0000-4000-8000-00000000000b', 'Owner B', 'e26.b');
reset request.jwt.claims;
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.v('orgA'), 'a2600000-0000-4000-8000-0000000000a1',
       (select r.id from public.roles r where r.org_id = pg_temp.v('orgA') and r.key = 'receptionist'), 'Reception', 'e26.recep';
insert into fx values ('deptA', gen_random_uuid()), ('docA', gen_random_uuid()), ('deptB', gen_random_uuid()), ('docB', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.v('deptA'), pg_temp.v('orgA'), 'Dental A'),
                                                         (pg_temp.v('deptB'), pg_temp.v('orgB'), 'Dental B');
insert into public.doctors (id, org_id, name, department_id, shown_online) values
  (pg_temp.v('docA'), pg_temp.v('orgA'), 'Doctor A', pg_temp.v('deptA'), true),
  (pg_temp.v('docB'), pg_temp.v('orgB'), 'Doctor B', pg_temp.v('deptB'), true);

set local role authenticated;
select pg_temp.as_user('a2600000-0000-4000-8000-00000000000a');
insert into fx select 'siteA', public.site_create(pg_temp.v('orgA'), 'e26-gaps-a', 'clinical_home');

-- (1) Profiles.
select lives_ok($$select public.site_doctor_profile_save(pg_temp.v('orgA'), pg_temp.v('docA'), '{
  "stock": {"provider": "unsplash", "id": "AZDVF4fEcY4", "url": "https://images.unsplash.com/photo-1645066928295-2506defde470",
            "author": "Muhammad Hicham", "author_url": "https://unsplash.com/@drfox_",
            "source_url": "https://unsplash.com/photos/a-male-doctor-AZDVF4fEcY4", "w": 4215, "h": 6454, "people": true},
  "fx": 50, "fy": 28, "title": {"ar": "استشاري زراعة الأسنان"}, "creds": [{"ar": "دكتوراه جراحة الفم"}],
  "langs": ["العربية", "English"], "featured": true, "since": 2006}'::jsonb)$$, '1.1 the owner saves a profile with a starter photo');
select is((public.site_doctor_profiles_list(pg_temp.v('orgA')) -> 'doctors' -> 0 -> 'profile' ->> 'since')::int, 2006,
  '1.2 the list reads it back');
select throws_ok($$select public.site_doctor_profile_save(pg_temp.v('orgA'), pg_temp.v('docA'), '{"stock": {"provider": "unsplash",
  "id": "AZDVF4fEcY4", "url": "https://evil.example/photo-1", "author": "X", "author_url": "https://unsplash.com/@x",
  "source_url": "https://unsplash.com/photos/x-AZDVF4fEcY4"}}'::jsonb)$$, 'P0001', 'invalid_value', '1.3 a photo from another host is refused');
select throws_ok($$select public.site_doctor_profile_save(pg_temp.v('orgA'), pg_temp.v('docA'), '{"fx": 140}'::jsonb)$$,
  'P0001', 'invalid_value', '1.4 a focal point out of 0–100 is refused');
select throws_ok($$select public.site_doctor_profile_save(pg_temp.v('orgA'), pg_temp.v('docB'), '{}'::jsonb)$$,
  'P0001', 'not_found', '1.5 another clinic''s doctor is not found');

-- (2) Proof.
select lives_ok($$select public.site_proof_save(pg_temp.v('orgA'), '{"rating": {"value": 4.9, "count": 312, "source": "Google", "url": "https://maps.google.com/?cid=123"},
  "founded": 2009, "cases": {"value": 12000}, "insurers": [], "accreditations": []}'::jsonb)$$, '2.1 the owner saves the trust data');
select is(public.site_proof_get(pg_temp.v('orgA')) -> 'proof' ?| array['insurers', 'accreditations'], false,
  '2.2 empty parts are not kept');
select throws_ok($$select public.site_proof_save(pg_temp.v('orgA'), '{"rating": {"value": 6, "source": "Google"}}'::jsonb)$$,
  'P0001', 'invalid_value', '2.3 a rating above 5 is refused');
select lives_ok($$select public.site_proof_save(pg_temp.v('orgA'), '{"rating": {"value": 4.9, "count": 312, "source": "Google"},
  "founded": 2009, "cases": {"value": 12000}, "payments": ["كاش", "فيزا", "valU"], "instalments": true}'::jsonb)$$, '2.4 the ways to pay and instalments are saved');
select is(public.site_proof_get(pg_temp.v('orgA')) -> 'proof' -> 'payments' ->> 2, 'valU', '2.5 the payment labels read back');
select throws_ok($$select public.site_proof_save(pg_temp.v('orgA'), '{"payments": ["<b>x</b>"], "instalments": "yes"}'::jsonb)$$,
  'P0001', 'invalid_value', '2.6 markup in a payment label or a non-boolean instalments is refused');

-- (3) The snapshot the renderer reads.
reset role;
select is(public._site_data(pg_temp.v('orgA')) -> 'doctors' -> 0 -> 'stock' ->> 'id', 'AZDVF4fEcY4', '3.1 _site_data carries the profile');
select is((public._site_data(pg_temp.v('orgA')) -> 'proof' -> 'rating' ->> 'value')::numeric, 4.9, '3.2 _site_data carries the proof');

-- (4) Other people.
set local role authenticated;
select pg_temp.as_user('a2600000-0000-4000-8000-00000000000b');
select throws_ok($$select public.site_doctor_profile_save(pg_temp.v('orgA'), pg_temp.v('docA'), '{}'::jsonb)$$,
  'P0001', 'not_allowed', '4.1 another clinic''s owner cannot save a profile here');
select throws_ok($$select public.site_proof_get(pg_temp.v('orgA'))$$, 'P0001', 'not_allowed', '4.2 nor read its trust data');
select pg_temp.as_user('a2600000-0000-4000-8000-0000000000a1');
select throws_ok($$insert into public.site_doctor_profiles (org_id, doctor_id, since) values (pg_temp.v('orgA'), pg_temp.v('docA'), 1990)$$, '42501', null,
  '4.3 a receptionist (no sites.edit) cannot write profile rows directly');

reset role;
select ok('steps' = any(public._site_node_types()), '5.1 the catalogue knows the steps element');
select * from finish();
rollback;
