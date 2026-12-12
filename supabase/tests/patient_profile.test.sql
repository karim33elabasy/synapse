-- Slice 009 patient profile: helpers, columns, alerts, flags, consent, audit checks (T022).
-- Merge, merge_row and clinic-rules groups live in patient_merge.test.sql (T026).
begin;
select plan(37);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('a1000000-0000-4000-8000-0000000000a1', 'recep.a@staff.synapse.invalid'),
  ('a2000000-0000-4000-8000-0000000000a2', 'nurse.a@staff.synapse.invalid'),
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.b@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
insert into fx select 'orgB', public.create_clinic('Clinic B', '[{"name":"Main","code":"BB"}]'::jsonb,
  'b0000000-0000-4000-8000-00000000000b', 'Owner B', 'pgtap.b');
reset request.jwt.claims;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'a1000000-0000-4000-8000-0000000000a1',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'),
       'Recep A', 'recep.a'
from fx f where f.k = 'orgA';
-- A member whose role has patients.view but not patients.alerts.view.
insert into public.roles (id, org_id, key, name, is_system, permissions)
select gen_random_uuid(), f.v, null, 'viewer_only', false, '{"patients.view": true}'::jsonb
from fx f where f.k = 'orgA';
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'a2000000-0000-4000-8000-0000000000a2',
       (select r.id from public.roles r where r.org_id = f.v and r.name = 'viewer_only'),
       'Nurse A', 'nurse.a'
from fx f where f.k = 'orgA';
insert into fx select 'branchA', id from public.branches where org_id = (select v from fx where k = 'orgA');
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';

insert into public.contacts (id, org_id, code, full_name, phone_e164, gender, lifecycle, first_branch_id)
select 'c0000000-0000-4000-8000-000000000001', f.v, 'AA-A-000001', 'Mona', '+201001234567', 'female', 'active',
       (select v from fx where k = 'branchA')
from fx f where f.k = 'orgA';
insert into public.contacts (id, org_id, code, full_name, phone_e164, gender, lifecycle, first_branch_id)
select 'c0000000-0000-4000-8000-000000000002', f.v, 'AA-A-000002', 'Omar', '+201001234568', 'male', 'active',
       (select v from fx where k = 'branchA')
from fx f where f.k = 'orgA';

-- 1. Deterministic ids match the shared fixed pairs.
select is(public._uuid_v5($k$merge00000000-0000-4000-8000-00000000000100000000-0000-4000-8000-000000000002$k$)::text, '0592e17d-b20d-5c48-af39-c2d91952e48e', '1: _uuid_v5 pair 1');
select is(public._uuid_v5($k$merge11111111-1111-4111-8111-11111111111122222222-2222-4222-8222-222222222222$k$)::text, '8791760a-2660-5f89-b81f-44603d7f5d90', '1: _uuid_v5 pair 2');
select is(public._uuid_v5($k$00000000-0000-4000-8000-000000000001vip$k$)::text, 'bf40479a-f2a6-54d7-97a4-d733f8c2878f', '1: _uuid_v5 pair 3');
select is(public._uuid_v5($k$whatsapp+201001234567$k$)::text, '59840ebd-9c8d-52a8-8f9b-2702a0bfcb92', '1: _uuid_v5 pair 4');
select is(public._uuid_v5($k$email:mona@example.com$k$)::text, 'f0d80bd3-89c1-5a36-8175-e5b7e569172f', '1: _uuid_v5 pair 5');
select is(public._uuid_v5($k$a$k$)::text, '057f40ed-298d-563c-a19f-7fa21b702580', '1: _uuid_v5 pair 6');
select is(public._uuid_v5($k$مرحبا$k$)::text, '3be87356-9a8d-5424-96ba-a92434d0f848', '1: _uuid_v5 pair 7');

-- 2. Country profiles.
select is(public._country_profile('EG') ->> 'dial', '+20', '2: EG dial code');
select is((public._country_profile('EG') -> 'national_id' ->> 'length')::int, 14, '2: EG national id length');
select is(public._country_profile('ZZ') ->> 'code', 'XX', '2: an unknown code falls back to XX');
select is(public._country_profile('iq') ->> 'dial', '+964', '2: a known dial code is added to XX');
select is(public._contact_root('c0000000-0000-4000-8000-000000000001'), 'c0000000-0000-4000-8000-000000000001'::uuid, '2: a contact that was never merged is its own root');

-- 3. Columns accept good values and refuse bad ones.
select lives_ok($$update public.contacts set national_id = '29001010112357', email = 'mona@example.com',
  family_role = 'mother', guardian_name = 'Hoda', guardian_relation = 'legal_guardian'
  where id = 'c0000000-0000-4000-8000-000000000001'$$, '3: good values are accepted');
select throws_ok($$update public.contacts set national_id = 'ab' where id = 'c0000000-0000-4000-8000-000000000001'$$,
  '23514', null, '3: a national id with the wrong shape is refused');
select throws_ok($$update public.contacts set email = 'Not An Email' where id = 'c0000000-0000-4000-8000-000000000001'$$,
  '23514', null, '3: a bad email is refused');
select throws_ok($$update public.contacts set guardian_contact_id = id where id = 'c0000000-0000-4000-8000-000000000001'$$,
  '23514', null, '3: a contact cannot be its own guardian');
select throws_ok($$update public.contacts set family_role = 'cousin' where id = 'c0000000-0000-4000-8000-000000000001'$$,
  '23514', null, '3: an unknown family role is refused');

-- 5. Alerts: visibility by permission, alert_kinds upkeep.
insert into public.contact_alerts (id, org_id, contact_id, kind, text, recorded_at, recheck_on)
select 'd0000000-0000-4000-8000-000000000001', f.v, 'c0000000-0000-4000-8000-000000000001', 'allergy', 'Penicillin', date '2026-01-01', null
from fx f where f.k = 'orgA';
insert into public.contact_alerts (id, org_id, contact_id, kind, text, recorded_at, recheck_on)
select 'd0000000-0000-4000-8000-000000000002', f.v, 'c0000000-0000-4000-8000-000000000001', 'pregnancy', 'Week 12', date '2026-01-01', date '2026-09-01'
from fx f where f.k = 'orgA';
select is((select alert_kinds from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'),
  array['allergy','pregnancy'], '5: alert_kinds is filled on insert');
update public.contact_alerts set kind = 'chronic', text = 'Asthma' where id = 'd0000000-0000-4000-8000-000000000001';
select is((select alert_kinds from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'),
  array['chronic','pregnancy'], '5: alert_kinds follows an update');
update public.contact_alerts set deleted_at = now() where id = 'd0000000-0000-4000-8000-000000000002';
select is((select alert_kinds from public.contacts where id = 'c0000000-0000-4000-8000-000000000001'),
  array['chronic'], '5: alert_kinds drops a soft-deleted alert');
select throws_ok($$insert into public.contact_alerts (id, org_id, contact_id, kind, text, recorded_at)
  select 'd0000000-0000-4000-8000-000000000003', org_id, id, 'pregnancy', 'x', date '2026-01-01' from public.contacts
  where id = 'c0000000-0000-4000-8000-000000000001'$$, '23514', null, '5: a pregnancy alert needs a recheck date');

set local role authenticated;
set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
select is((select count(*)::int from public.contact_alerts), 0, '5: a member without patients.alerts.view sees no alerts');
select is((select count(*)::int from public.contacts), 2, '5: but still sees the patients');
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select is((select count(*)::int from public.contact_alerts), 2, '5: a receptionist sees the alerts');
set local request.jwt.claims to '{"sub":"b0000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select is((select count(*)::int from public.contact_alerts), 0, '5: another clinic sees none');
reset role;
reset request.jwt.claims;

-- 6. Flags: one row per contact and flag; the flag must belong to the same clinic.
select is((select count(*)::int from public.patient_flags where org_id = (select v from fx where k = 'orgA')), 3,
  '6: a new clinic gets its three starter flags (VIP, Often late, and the built-in Check phone from the call-items round)');
insert into public.contact_flags (id, org_id, contact_id, flag_id)
select 'e0000000-0000-4000-8000-000000000001', f.v, 'c0000000-0000-4000-8000-000000000001',
       (select id from public.patient_flags where org_id = f.v order by sort limit 1)
from fx f where f.k = 'orgA';
select throws_ok($$insert into public.contact_flags (id, org_id, contact_id, flag_id)
  select 'e0000000-0000-4000-8000-000000000002', org_id, contact_id, flag_id from public.contact_flags$$,
  '23505', null, '6: the same flag twice on one patient is refused');
select throws_ok($$insert into public.contact_flags (id, org_id, contact_id, flag_id)
  select 'e0000000-0000-4000-8000-000000000003', (select v from fx where k = 'orgA'), 'c0000000-0000-4000-8000-000000000002',
         (select id from public.patient_flags where org_id = (select v from fx where k = 'orgB') limit 1)$$,
  '23503', null, '6: a flag from another clinic is refused');

-- 7. Consent: a change log nobody can edit.
insert into public.channel_consents (id, org_id, channel, address, status, source, changed_at)
select 'f0000000-0000-4000-8000-000000000001', f.v, 'whatsapp', '+201001234567', 'agreed', 'desk', now()
from fx f where f.k = 'orgA';
insert into public.consent_changes (id, org_id, consent_id, contact_id, from_status, to_status, source)
select 'f1000000-0000-4000-8000-000000000001', f.v, 'f0000000-0000-4000-8000-000000000001',
       'c0000000-0000-4000-8000-000000000001', 'unknown', 'agreed', 'desk'
from fx f where f.k = 'orgA';
select throws_ok($$insert into public.channel_consents (id, org_id, channel, address, status, source, changed_at)
  select 'f0000000-0000-4000-8000-000000000002', org_id, channel, address, 'refused', 'desk', now() from public.channel_consents$$,
  '23505', null, '7: one consent row per clinic, channel and address');
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok($$update public.consent_changes set to_status = 'refused'$$, '42501', null, '7: consent_changes cannot be updated');
select throws_ok($$delete from public.consent_changes$$, '42501', null, '7: consent_changes cannot be deleted');
select is((select count(*)::int from public.consent_changes), 1, '7: the change is still there');
reset role;
reset request.jwt.claims;

-- 11. Audit checks accept every new action and entity.
select lives_ok($$insert into public.audit_log (org_id, entity, action, diff)
  select (select v from fx where k = 'orgA'), e.entity, e.action, '{}'::jsonb
  from (values
   ('contacts','patient_family_changed'),('contacts','patient_guardian_changed'),('contact_alerts','alert_added'),
   ('contact_alerts','alert_changed'),('contact_alerts','alert_removed'),('payers','payer_changed'),
   ('payers','payer_catalogue_changed'),('contacts','flag_changed'),('patient_flags','flag_catalogue_changed'),
   ('channel_consents','consent_changed'),('contact_merges','patient_merged'),('organizations','patient_rules_changed')
  ) e(entity, action)$$, '11: every new action and entity is accepted');
select throws_ok($$insert into public.audit_log (org_id, entity, action) values ((select v from fx where k = 'orgA'), 'contacts', 'made_up')$$,
  '23514', null, '11: an unknown action is still refused');

-- group 10: sync publication and search text (T027)
select results_eq($$select count(*)::int from pg_publication_tables where pubname = 'powersync' and schemaname = 'public'
  and tablename in ('payers','patient_flags','contact_flags','contact_alerts','channel_consents','consent_changes','contact_merges')$$,
  $$values (7)$$, '10: all seven profile tables are in the powersync publication');
select is(public.contact_search_text('Ali', 'P-1', '+201001234567', '+966512345678', '29801011234567', 'A@X.com'),
  'ali 201001234567 01001234567 1001234567 966512345678 0512345678 512345678 p-1 29801011234567 a@x.com',
  '10: search text holds the local phone forms, national id and email');
select is((select count(*)::int from public.contacts c
  where c.search_text is distinct from public.contact_search_text(c.full_name, c.code, c.phone_e164, c.phone2, c.national_id, c.email)),
  0, '10: the backfill left no stale search_text');

select * from finish();
rollback;
