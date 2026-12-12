-- person_names: migration 20270560011300 (specs/031). Same first word is not the same person; one definition of
-- "attended". All names and numbers are made up.
begin;
select plan(13);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a3300000-0000-4000-8000-0000000000a3', 'pgtap.names.owner@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Names Clinic', '[{"name":"Main","code":"NM"}]'::jsonb,
  'a3300000-0000-4000-8000-0000000000a3', 'Owner N', 'pgtap.names');
insert into fx select 'branch', id from public.branches where org_id = (select v from fx where k = 'org');
insert into fx values ('dept', gen_random_uuid()), ('doc', gen_random_uuid());
insert into public.departments (id, org_id, name)
select (select v from fx where k = 'dept'), (select v from fx where k = 'org'), 'Dental';
insert into public.doctors (id, org_id, name, department_id)
select (select v from fx where k = 'doc'), (select v from fx where k = 'org'), 'Dr N', (select v from fx where k = 'dept');

create function public._t_touch(p jsonb) returns jsonb language sql as $$
  select public.person_touch((select v from fx where k = 'org'), p)
$$;

-- 1. the name rule
select is(public.person_same_name('محمد علي', 'محمد حسن'), false, 'two brothers: same first name, different father');
select is(public.person_same_name('احمد', 'أحمد محمود'), true, 'a first name alone fits the full name');
select is(public.person_same_name('عبدالله سعيد', 'عبد الله سعيد'), true, 'عبد الله written two ways');
select is(public.person_same_name('منى', 'مني'), true, 'ya and alif maqsura');
select is(public.person_same_name('د. منى علي', 'منى علي حسن'), true, 'a title in front is dropped');
select is(public.person_same_name('Mona', 'منى'), false, 'Latin and Arabic stay different');

-- 2. two brothers on the father's number
insert into fx select 'father', (public._t_touch('{"channel":"call","phone":"01007880001","name":"علي حسن"}')
  ->> 'person_id')::uuid;
insert into fx select 'b1', (public._t_touch('{"channel":"online_booking","phone":"01007880001","name":"علي حسن",
  "for_other":true,"person_name":"محمد علي","relation":"son"}') ->> 'person_id')::uuid;
insert into fx select 'b2', (public._t_touch('{"channel":"form","phone":"01007880001","name":"محمد حسن"}')
  ->> 'person_id')::uuid;
select isnt((select v from fx where k = 'b2'), (select v from fx where k = 'b1'), 'the brothers stay two people');
select is((select count(*)::int from public.contacts where org_id = (select v from fx where k = 'org')
  and phone_e164 = '+201007880001'), 3, 'three people on the number');
select is(public._t_touch('{"channel":"form","phone":"01007880001","name":"محمد"}') ->> 'ask_reception', 'true',
  'just "محمد" fits both brothers: reception confirms');
select is((public._t_touch('{"channel":"whatsapp","phone":"01007880001","name":"محمد علي"}') ->> 'person_id')::uuid,
  (select v from fx where k = 'father'), 'a WhatsApp profile name is a nickname: the owner of the number');
select is((public._t_touch('{"channel":"call","phone":"01007880001","name":"أحمد"}') ->> 'matched_by'),
  'new_on_shared_phone', 'another first name is a new person on the number');

-- 3. attended: an appointment marked arrived is enough
insert into fx select 'p', (public._t_touch('{"channel":"call","phone":"01007880002","name":"Sara Came"}')
  ->> 'person_id')::uuid;
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, date, starts, ends, status)
select gen_random_uuid(), (select v from fx where k = 'org'), (select v from fx where k = 'branch'),
       (select v from fx where k = 'doc'), (select v from fx where k = 'p'), 'new', current_date, '10:00', '10:30',
       'arrived';
select is((select stage from public.contacts where id = (select v from fx where k = 'p')), 'patient',
  'arrived (no ticket, no visit yet) counts as came');
select isnt(public.person_attended_at((select v from fx where k = 'p'), 'first'), null,
  'reports read the same definition');

select * from finish();
rollback;
