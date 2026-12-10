-- person_api: migration 20270560010000 (specs/031 Person API). One person per phone + name whatever the source and
-- the order; the phone normaliser; the stage follows real events; a family phone keeps different names apart; a
-- lead folds into the patient registered on its phone. All names and numbers are made up.
begin;
select plan(24);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a3100000-0000-4000-8000-0000000000a3', 'pgtap.person.owner@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Person Clinic', '[{"name":"Main","code":"PR"}]'::jsonb,
  'a3100000-0000-4000-8000-0000000000a3', 'Owner P', 'pgtap.person');
reset request.jwt.claims;
insert into fx select 'owner', id from public.members where sign_in_name = 'pgtap.person';
insert into fx select 'branch', id from public.branches where org_id = (select v from fx where k = 'org');
insert into fx values ('dept', gen_random_uuid()), ('doc', gen_random_uuid());
insert into public.departments (id, org_id, name)
select (select v from fx where k = 'dept'), (select v from fx where k = 'org'), 'Dental';
insert into public.doctors (id, org_id, name, department_id)
select (select v from fx where k = 'doc'), (select v from fx where k = 'org'), 'Dr P', (select v from fx where k = 'dept');

create function public._t_touch(p jsonb) returns jsonb language sql as $$
  select public.person_touch((select v from fx where k = 'org'), p)
$$;

-- 1. the phone normaliser
select is(public.phone_e164('010 0123 4567'), '+201001234567', 'Egyptian mobile with spaces');
select is(public.phone_e164('+20 100 123 4567'), '+201001234567', '+20 with spaces');
select is(public.phone_e164('0020-100-123-4567'), '+201001234567', '0020 with dashes');
select is(public.phone_e164('+20 010 0123 4567'), '+201001234567', '+20 with the trunk 0 kept');
select is(public.phone_e164(U&'\0660\0661\0660\0660\0661\0662\0663\0664\0665\0666\0667'), '+201001234567', 'Arabic digits');
select is(public.phone_e164('0512345678', 'SA'), '+966512345678', 'Saudi mobile');
select is(public.phone_e164('050 123 4567', 'AE'), '+971501234567', 'UAE mobile');
select is(public.phone_e164('5012 3456', 'KW'), '+96550123456', 'Kuwait, 8 digits');
select is(public.phone_e164('12345'), null, 'too short is refused');

-- 2. one person whatever the source
insert into fx select 'p1', (public._t_touch('{"channel":"form","phone":"010 0555 0001","name":"Mona Adel",
  "idempotency_key":"s1","source":{"utm_source":"fb","utm_campaign":"implants","ad_id":"777"},
  "consent":{"channel":"whatsapp","status":"agreed"}}') ->> 'person_id')::uuid;
select is((select lifecycle || '/' || stage from public.contacts where id = (select v from fx where k = 'p1')),
  'lead/new', 'a website form makes a new lead');
select is(public._t_touch('{"channel":"form","phone":"010 0555 0001","name":"Mona Adel","idempotency_key":"s1"}')
  ->> 'matched_by', 'seen', 'the same touch twice changes nothing');
select is((public._t_touch('{"channel":"lead_form","phone":"+20 100 555 0001","name":"Mona"}') ->> 'person_id')::uuid,
  (select v from fx where k = 'p1'), 'a Meta lead form on the same phone is the same person');
select is((public._t_touch('{"channel":"whatsapp","phone":"00201005550001","platform_user_id":"+201005550001"}')
  ->> 'person_id')::uuid, (select v from fx where k = 'p1'), 'a WhatsApp message without a name is the same person');
select is((public._t_touch('{"channel":"whatsapp","platform_user_id":"+201005550001","name":"Someone Else"}')
  ->> 'matched_by'), 'identity', 'the platform identity now finds them; a profile name is a nickname, not another person');
select is((select count(*)::int from public.contacts where org_id = (select v from fx where k = 'org')
  and phone_e164 = '+201005550001'), 1, 'still one record');
select isnt((select first_touch_id from public.contacts where id = (select v from fx where k = 'p1')), null,
  'the first touch is kept');
select is((select status from public.channel_consents where org_id = (select v from fx where k = 'org')
  and channel = 'whatsapp' and address = '+201005550001'), 'agreed', 'the consent is recorded');

-- 3. a family phone: a different name is a different person, and is told so
select is(jsonb_array_length(public._t_touch('{"channel":"call","phone":"01005550001","name":"Karim Hassan"}')
  -> 'same_phone'), 1, 'a different name on the phone is a new person, with the other one listed');

-- 4. the stage follows real events, in any order
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, date, starts, ends, status)
select gen_random_uuid(), (select v from fx where k = 'org'), (select v from fx where k = 'branch'),
       (select v from fx where k = 'doc'), (select v from fx where k = 'p1'), 'new', current_date + 3, '10:00',
       '10:30', 'booked';
select is((select lifecycle || '/' || stage from public.contacts where id = (select v from fx where k = 'p1')),
  'active/booked', 'a booking makes the lead a booked person (no "convert" step)');
insert into public.visits (id, org_id, contact_id, branch_id, doctor_id, visited_at)
select gen_random_uuid(), (select v from fx where k = 'org'), (select v from fx where k = 'p1'),
       (select v from fx where k = 'branch'), (select v from fx where k = 'doc'), now();
select is((select stage from public.contacts where id = (select v from fx where k = 'p1')), 'patient',
  'a visit makes them a patient');

-- 5. lost by hand, then a new touch reopens
insert into fx select 'p2', (public._t_touch('{"channel":"form","phone":"01005550002","name":"Lost Person"}') ->> 'person_id')::uuid;
update public.contacts set stage_manual = 'lost', stage_reason = 'price' where id = (select v from fx where k = 'p2');
select is((select stage from public.contacts where phone_e164 = '+201005550002'
  and org_id = (select v from fx where k = 'org')), 'lost', 'lost by hand');
select is(public._t_touch('{"channel":"whatsapp","phone":"01005550002"}') ->> 'stage', 'new',
  'a new inbound touch reopens them');

-- 6. a lead folds into the patient registered on its phone
insert into fx select 'lead3', (public._t_touch('{"channel":"form","phone":"01005550003","name":"Hany"}') ->> 'person_id')::uuid;
-- (a patient made by the system, not typed at the desk: the desk asks first, see qa_a_lead_unlink.test.sql)
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle, updated_by)
select 'c3100000-0000-4000-8000-0000000000c3', (select v from fx where k = 'org'), 'PR-A-9', 'Hany Mahmoud',
       '+201005550003', 'active', (select v from fx where k = 'owner');
select is((select merged_into_id from public.contacts where id = (select v from fx where k = 'lead3')),
  'c3100000-0000-4000-8000-0000000000c3'::uuid, 'the lead on the phone with a compatible name is folded in');
select is((public._t_touch('{"channel":"form","phone":"01005550003","name":"Hany"}') ->> 'person_id')::uuid,
  'c3100000-0000-4000-8000-0000000000c3'::uuid, 'and the next touch lands on the patient');

select * from finish();
rollback;
