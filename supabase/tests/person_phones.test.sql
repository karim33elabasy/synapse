-- person_phones: migration 20270560011000 (specs/031 Person API, shared numbers). A number has one primary owner and
-- any number of people reached through it; same number is not same person. All names and numbers are made up.
begin;
select plan(20);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a3200000-0000-4000-8000-0000000000a3', 'pgtap.phones.owner@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Phones Clinic', '[{"name":"Main","code":"PH"}]'::jsonb,
  'a3200000-0000-4000-8000-0000000000a3', 'Owner Ph', 'pgtap.phones');
-- The rest runs as the service role (Edge Functions and webhooks call these functions so).

create function public._t_touch(p jsonb) returns jsonb language sql as $$
  select public.person_touch((select v from fx where k = 'org'), p)
$$;
create function public._t_owner(p text) returns uuid language sql as $$
  select public.phone_owner_of((select v from fx where k = 'org'), p)
$$;

-- 1. A mother and two children on one number
insert into fx select 'mona', (public._t_touch('{"channel":"call","phone":"010 0777 0001","name":"Mona Ali"}')
  ->> 'person_id')::uuid;
select is(public._t_owner('+201007770001'), (select v from fx where k = 'mona'),
  'a new number: the first person on it is its primary owner');
insert into fx select 'youssef', (public._t_touch('{"channel":"online_booking","phone":"01007770001","name":"Mona Ali",
  "for_other":true,"person_name":"Youssef Karim","relation":"son"}') ->> 'person_id')::uuid;
insert into fx select 'malak', (public._t_touch('{"channel":"call","phone":"01007770001","name":"Mona",
  "for_other":true,"person_name":"Malak Karim","relation":"daughter"}') ->> 'person_id')::uuid;
select isnt((select v from fx where k = 'youssef'), (select v from fx where k = 'mona'), 'the son is his own person');
select isnt((select v from fx where k = 'malak'), (select v from fx where k = 'youssef'), 'the daughter too');
select is((select phone_relation || '/' || phone_e164 from public.contacts where id = (select v from fx where k = 'youssef')),
  'son/+201007770001', 'the son is reached through his mother''s number');
select is(public._t_owner('+201007770001'), (select v from fx where k = 'mona'), 'the mother stays the owner');
select is((public._t_touch('{"channel":"online_booking","phone":"01007770001","name":"Mona Ali","for_other":true,
  "person_name":"Youssef","relation":"son"}') ->> 'person_id')::uuid, (select v from fx where k = 'youssef'),
  'booking for the son again finds the same son');
select is((public._t_touch('{"channel":"whatsapp","phone":"01007770001","platform_user_id":"+201007770001",
  "name":"Mimo"}') ->> 'person_id')::uuid, (select v from fx where k = 'mona'),
  'a WhatsApp message with a nickname opens the primary owner');
select is((select contact_id from public.channel_identities where org_id = (select v from fx where k = 'org')
  and address = '+201007770001'), (select v from fx where k = 'mona'), 'the WhatsApp identity is the owner''s');
select is((select array_agg(person_id order by is_owner desc, name)
             from public.phone_people((select v from fx where k = 'org'), '01007770001'))[1],
  (select v from fx where k = 'mona'), 'everyone on the number, the owner first');
select is((select count(*)::int from public.phone_people((select v from fx where k = 'org'), '01007770001')), 3,
  'three people on one number');
select is(public.person_reach((select v from fx where k = 'malak')) ->> 'owner_name', 'Mona Ali',
  'a reminder about the daughter goes to her mother, named');

-- 2. Another name from a form on a known number is a new person, and reception is asked
select is(public._t_touch('{"channel":"form","phone":"01007770001","name":"Samira Fathy"}') ->> 'ask_reception',
  'true', 'an unexplained different name on a known number waits for reception''s answer');

-- 3. A wife books for her husband, who also has his own number
insert into fx select 'sara', (public._t_touch('{"channel":"form","phone":"01007770002","name":"Sara Nabil"}')
  ->> 'person_id')::uuid;
insert into fx select 'ahmed', (public._t_touch('{"channel":"online_booking","phone":"01007770002","name":"Sara Nabil",
  "for_other":true,"person_name":"Ahmed Samy","relation":"husband"}') ->> 'person_id')::uuid;
update public.contacts set phone2 = '+201007770003', phone_preferred = 'phone2'
 where id = (select v from fx where k = 'ahmed');
select is(public._t_owner('+201007770003'), (select v from fx where k = 'ahmed'), 'his own second number is his');
select is(public._t_owner('+201007770002'), (select v from fx where k = 'sara'), 'the wife still owns hers');
select is((public._t_touch('{"channel":"whatsapp","phone":"01007770003","platform_user_id":"+201007770003",
  "name":"Abu Omar"}') ->> 'person_id')::uuid, (select v from fx where k = 'ahmed'),
  'a message from his second number converges on him');
select is(public.person_reach((select v from fx where k = 'ahmed')) ->> 'phone', '+201007770003',
  'he is reached on his preferred number');

-- 4. Same person, two numbers, messaging from the second one
insert into fx select 'hany', (public._t_touch('{"channel":"call","phone":"01007770004","name":"Hany Adel"}')
  ->> 'person_id')::uuid;
update public.contacts set phone2 = '+201007770005' where id = (select v from fx where k = 'hany');
select is((public._t_touch('{"channel":"whatsapp","phone":"01007770005","name":"H."}') ->> 'person_id')::uuid,
  (select v from fx where k = 'hany'), 'a WhatsApp from the second number is the same person');

-- 5. The number changes hands
insert into fx select 'newp', (public._t_touch('{"channel":"call","phone":"01007770009","name":"Old Holder"}')
  ->> 'person_id')::uuid;
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle)
select 'c3200000-0000-4000-8000-0000000000c3', (select v from fx where k = 'org'), 'PH-A-9', 'New Holder', '',
       'active';
select is(public.phone_set_owner('c3200000-0000-4000-8000-0000000000c3', '01007770009', 'changed_hands')
  ->> 'previous_owner_id', (select v from fx where k = 'newp')::text, 'the number moves to the new holder');
select is(public._t_owner('+201007770009'), 'c3200000-0000-4000-8000-0000000000c3'::uuid, 'who owns it now');
select is((select phone_e164 from public.contacts where id = (select v from fx where k = 'newp')), '',
  'the old holder no longer has it');

select * from finish();
rollback;
