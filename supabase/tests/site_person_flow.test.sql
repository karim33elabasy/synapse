-- Spec 030 (builder round): site -> person logic, as scenarios. A website visitor, a lead and a clinic patient are ONE
-- person record (spec 031 `person_touch`): the form and the online booking go through it. QA / fake data only.
-- Run: python3 tool/pgtap_wrap.py supabase/tests/site_person_flow.test.sql (one rolled-back transaction).
begin;
select plan(54);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values ('a0000000-0000-4000-8000-0000000000f1', 'spf.owner@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic SPF', '[{"name":"Main","code":"SPF"}]'::jsonb,
  'a0000000-0000-4000-8000-0000000000f1', 'Owner SPF', 'spf.owner');
reset request.jwt.claims;
insert into fx select 'branch', id from public.branches where org_id = pg_temp.f('org');
insert into fx values ('dept', gen_random_uuid()), ('docI', gen_random_uuid()), ('docR', gen_random_uuid()), ('site', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.f('dept'), pg_temp.f('org'), 'General SPF');
insert into public.doctors (id, org_id, name, department_id, shown_online) values
  (pg_temp.f('docI'), pg_temp.f('org'), 'Dr Instant', pg_temp.f('dept'), true),
  (pg_temp.f('docR'), pg_temp.f('org'), 'Dr Request', pg_temp.f('dept'), true);
create function pg_temp.week(p_doc uuid, p_from text, p_to text) returns void language plpgsql as $$
declare v_s uuid := gen_random_uuid(); i int;
begin
  insert into public.doctor_schedules (id, org_id, doctor_id, kind) values (v_s, pg_temp.f('org'), p_doc, 'regular');
  for i in 1..7 loop
    insert into public.doctor_periods (id, org_id, schedule_id, doctor_id, branch_id, weekday, starts, ends)
    values (gen_random_uuid(), pg_temp.f('org'), v_s, p_doc, pg_temp.f('branch'), i, p_from, p_to);
  end loop;
end $$;
select pg_temp.week(pg_temp.f('docI'), '10:00', '14:00');
select pg_temp.week(pg_temp.f('docR'), '16:00', '20:00');
create function pg_temp.set(p_doc uuid, p_key text, p_v jsonb) returns void language sql as $$
  insert into public.booking_policy_settings (id, org_id, level, doctor_id, key, value)
  values (gen_random_uuid(), pg_temp.f('org'), 'doctor', p_doc, p_key, jsonb_build_object('v', p_v))
$$;
select pg_temp.set(pg_temp.f('docI'), 'online_mode', '"instant"'), pg_temp.set(pg_temp.f('docI'), 'online_pick', '"exact_time"'),
       pg_temp.set(pg_temp.f('docI'), 'online_confirm', '"instant"'), pg_temp.set(pg_temp.f('docI'), 'online_share_pct', '100');
select pg_temp.set(pg_temp.f('docR'), 'policy', '"period"'), pg_temp.set(pg_temp.f('docR'), 'online_pick', '"day_period"'),
       pg_temp.set(pg_temp.f('docR'), 'online_hold_max', '9');
insert into public.sites (id, org_id, subdomain, state, live_version) values (pg_temp.f('site'), pg_temp.f('org'), 'spf-test', 'live', 1);
insert into public.site_versions (org_id, site_id, number, pages, data)
values (pg_temp.f('org'), pg_temp.f('site'), 1, '[{"slug": ""}]', '{}');
-- Several visitors on one test phone must not meet the abuse limits.
update public.platform_settings set value = value || '{"rate_phone_per_day": 200, "rate_ip_per_min": 200, "rate_ip_per_day": 2000, "rate_site_per_hour": 2000}'::jsonb where key = 'sites';

create function pg_temp.day() returns date language sql as $$ select (now() at time zone 'Africa/Cairo')::date + 3 $$;
create function pg_temp.form(p_phone text, p_name text, p_extra jsonb default '{}') returns jsonb language sql as $$
  select public.site_form_submit('spf-test.bondxtech.com',
    jsonb_build_object('page', '', 'name', p_name, 'phone', p_phone, 'consent', 'consent.v1') || p_extra,
    md5(random()::text), 'test')
$$;
create function pg_temp.book(p_doc text, p_phone text, p_name text, p_extra jsonb default '{}') returns jsonb language sql as $$
  select public.site_book('spf-test.bondxtech.com',
    jsonb_build_object('page', '', 'name', p_name, 'phone', p_phone, 'consent', 'consent.v1',
                       'idem', md5(random()::text), 'doctor_id', pg_temp.f(p_doc), 'day', pg_temp.day()::text) || p_extra,
    md5(random()::text), 'test')
$$;
create function pg_temp.people(p_phone text) returns bigint language sql as $$
  select count(*) from public.contacts where org_id = pg_temp.f('org') and phone_e164 = p_phone and merged_into_id is null and deleted_at is null
$$;
create function pg_temp.pid(p_phone text, p_name text) returns uuid language sql as $$
  select id from public.contacts where org_id = pg_temp.f('org') and phone_e164 = p_phone and full_name = p_name and merged_into_id is null limit 1
$$;
create function pg_temp.lines(p_contact uuid) returns bigint language sql as $$
  select count(*) from public.flow_tasks where org_id = pg_temp.f('org') and contact_id = p_contact and kind = 'web_request' and status = 'open' and deleted_at is null
$$;

-- 1 new visitor fills the form: one lead, one Desk line, the page and campaign kept, consent recorded
select is(pg_temp.form('010 0123 4567', 'Hana Adel', '{"utm_campaign": "spring", "utm_source": "facebook"}') ->> 'ok', 'true', '1: the form is accepted');
select is(pg_temp.people('+201001234567'), 1::bigint, '2: one person on the phone');
select is((select lifecycle from public.contacts where id = pg_temp.pid('+201001234567', 'Hana Adel')), 'lead', '3: a new visitor is a lead');
select is(pg_temp.lines(pg_temp.pid('+201001234567', 'Hana Adel')), 1::bigint, '4: one line for reception');
select is((select string_agg(data ->> 'person', ',') from public.flow_tasks where contact_id = pg_temp.pid('+201001234567', 'Hana Adel') and kind = 'web_request'),
  'new', '5: the line says "new"');
select is((select t.headline from public.contacts c join public.ad_touches t on t.id = c.first_touch_id where c.id = pg_temp.pid('+201001234567', 'Hana Adel')),
  'spring', '6: the campaign is the first touch of the person');
select is((select string_agg(channel || ':' || status, ',' order by channel) from public.channel_consents
            where org_id = pg_temp.f('org') and address = '+201001234567'), 'call:agreed,whatsapp:agreed', '7: consent is recorded for the phone');
select ok(exists (select 1 from public.events where contact_id = pg_temp.pid('+201001234567', 'Hana Adel') and event_type_key = 'form_filled'),
  '8: the form is on the timeline of the person');

-- 2 the same visitor again (other typing of the same number): still one person, one line
select is(pg_temp.form('+20 100 123 4567', 'Hana Adel', '{"note": "again"}') ->> 'ok', 'true', '9: the second submission is accepted');
select is(pg_temp.people('+201001234567'), 1::bigint, '10: still one person');
select is(pg_temp.lines(pg_temp.pid('+201001234567', 'Hana Adel')), 1::bigint, '11: still one line');
select is((select string_agg(data ->> 'repeat', ',') from public.flow_tasks where contact_id = pg_temp.pid('+201001234567', 'Hana Adel') and kind = 'web_request'),
  '2', '12: the line counts the asks');
select is((select count(*) from public.site_submissions where contact_id = pg_temp.pid('+201001234567', 'Hana Adel')), 2::bigint,
  '13: both submissions are kept');
select ok((select first_touch_id is distinct from last_touch_id from public.contacts where id = pg_temp.pid('+201001234567', 'Hana Adel')),
  '14: the first touch stays, the last one moves');

-- 3 the phone typed any way: the same person
select pg_temp.form('0020 100 123 4567', 'Hana Adel');
select pg_temp.form('٠١٠٠١٢٣٤٥٦٧', 'Hana Adel');
select pg_temp.form('01001234567', 'Hana Adel');
select pg_temp.form('+2001001234567', 'Hana Adel');
select is(pg_temp.people('+201001234567'), 1::bigint, '15: 0020, Arabic digits, 010, +20 0 10: one person');
select is((select count(*) from public.contacts where org_id = pg_temp.f('org') and lifecycle = 'lead'), 1::bigint, '16: one lead in the clinic');

-- 4 books online, then reception registers the person by phone: the same person, the stage advances
select is(pg_temp.book('docI', '01112345678', 'Sara Magdy', '{"time": "10:00"}') ->> 'kind', 'booked', '17: the online booking is booked');
select is((select string_agg(stage || '/' || lifecycle, ',') from public.contacts where id = pg_temp.pid('+201112345678', 'Sara Magdy')), 'booked/active', '18: the person is at "booked"');
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle) values
  ('c0000000-0000-4000-8000-0000000000a1', pg_temp.f('org'), 'SPF-REG1', 'Sara Magdy', '+201112345678', 'active');
select is(pg_temp.people('+201112345678'), 1::bigint, '19: reception registering the same name and phone leaves one person');
select is((select count(*) from public.appointments a where a.org_id = pg_temp.f('org')
            and a.contact_id in (select public.contact_ids_of('c0000000-0000-4000-8000-0000000000a1'))), 1::bigint,
  '20: the booking follows the registered person');
select is((select stage from public.contacts where id = 'c0000000-0000-4000-8000-0000000000a1'), 'booked',
  '21: the registered person is at "booked": the website booking is part of their history');

-- 5 an existing patient fills the form: no duplicate, a line on the patient
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle) values
  ('c0000000-0000-4000-8000-0000000000a2', pg_temp.f('org'), 'SPF-P2', 'Omar Sami', '+201223334445', 'active');
select pg_temp.form('012 2333 4445', 'Omar');
select is(pg_temp.people('+201223334445'), 1::bigint, '22: a patient who fills the form is not duplicated');
select is((select string_agg(data ->> 'person', ',') from public.flow_tasks where contact_id = 'c0000000-0000-4000-8000-0000000000a2' and kind = 'web_request'),
  'patient', '23: the line says "patient"');
select ok(exists (select 1 from public.events where contact_id = 'c0000000-0000-4000-8000-0000000000a2' and event_type_key = 'form_filled'),
  '24: the timeline of the patient shows the form');

-- 6 two different names on one phone, no "for someone else": two people, reception is asked
select pg_temp.form('012 2333 4445', 'Salma Nabil');
select is(pg_temp.people('+201223334445'), 2::bigint, '25: a different name is never merged silently');
select is((select string_agg(data ->> 'person' || '/' || (data ->> 'same_phone') || '/' || (data ->> 'file_name'), ',') from public.flow_tasks
            where contact_id = pg_temp.pid('+201223334445', 'Salma Nabil') and kind = 'web_request'),
  'new/1/Omar Sami', '26: the line asks "same phone as Omar Sami"');
select pg_temp.form('012 2333 4445', 'Omar Hassan');
-- Owner decision (spec 031, names compared as tokens): the same first name with another second name is never merged
-- silently. It is a third person on the number; reception is asked through the line, and the earlier file gets nothing.
select is(pg_temp.people('+201223334445'), 3::bigint, '27a: the same first name, another second name: a separate person, not merged');
select is((select string_agg(data ->> 'person' || '/' || (data ->> 'same_phone'), ',') from public.flow_tasks
            where contact_id = pg_temp.pid('+201223334445', 'Omar Hassan') and kind = 'web_request'),
  'new/2', '27b: its line asks reception: a new person on a phone two others already use');
select is((select count(*) from public.flow_tasks where contact_id = 'c0000000-0000-4000-8000-0000000000a2'
             and kind = 'web_request' and data ? 'name_differs' and deleted_at is null), 0::bigint,
  '27c: the patient Omar Sami is not given the other Omar''s request');

-- 7 a parent books for a child on the parent's phone
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle) values
  ('c0000000-0000-4000-8000-0000000000a3', pg_temp.f('org'), 'SPF-P3', 'Mohamed Hassan', '+201554443332', 'active');
select is(pg_temp.book('docI', '01554443332', 'Mohamed Ali', '{"time": "10:30", "for_other": "1", "relation": "son"}') ->> 'kind', 'booked',
  '28: the parent books for the child');
select is(pg_temp.people('+201554443332'), 2::bigint, '29: the child is a separate person on the parent''s phone');
select is((select c.phone_relation || '/' || (public.phone_owner_of(c.org_id, c.phone_e164) = 'c0000000-0000-4000-8000-0000000000a3')::text
            from public.contacts c where c.id = pg_temp.pid('+201554443332', 'Mohamed Ali')),
  'son/true', '30: the child is "son" on the parent''s phone; the parent stays the primary owner');
select is((select count(*) from public.appointments where contact_id = 'c0000000-0000-4000-8000-0000000000a3'), 0::bigint,
  '31: the parent has no visit; it is the child''s');
select is((select count(*) from public.appointments where contact_id = pg_temp.pid('+201554443332', 'Mohamed Ali')), 1::bigint, '32: the child has the visit');
select pg_temp.book('docI', '01554443332', 'Mohamed Ali', '{"time": "11:00", "for_other": "1", "relation": "son"}');
select is(pg_temp.people('+201554443332'), 2::bigint, '33: the child booking again is the same child');
select is((select string_agg(data ->> 'for_other' || '/' || (data ->> 'relation') || '/' || (data ->> 'owner_name'), ',') from public.flow_tasks
            where contact_id = pg_temp.pid('+201554443332', 'Mohamed Ali') and kind = 'web_request' and data ->> 'time' = '11:00'),
  'true/son/Mohamed Hassan', '34: the line says: for a son, on Mohamed Hassan''s phone');
-- the booker gives their own name and is not in the system yet: they become the owner
select pg_temp.book('docI', '01533344455', 'Layla Tarek', '{"time": "12:00", "for_other": "1", "relation": "son", "booker": "Dina Tarek"}');
select is((select string_agg(full_name, ',') from public.contacts where id = public.phone_owner_of(pg_temp.f('org'), '+201533344455')),
  'Dina Tarek', '35: the booker is the primary owner of the phone');

create function pg_temp.period() returns text language sql as $$
  select (public.site_booking_slots('spf-test.bondxtech.com', pg_temp.f('docR'), null, null, pg_temp.day(), pg_temp.day())) #>> '{days,0,periods,0,id}'
$$;
select is(pg_temp.book('docR', '01011122233', 'Nour Fathy', jsonb_build_object('period_id', pg_temp.period())) ->> 'confirm', 'reception',
  '36: a request tells the visitor that the clinic will confirm');
select is((select string_agg(status, ',') from public.appointments where contact_id = pg_temp.pid('+201011122233', 'Nour Fathy')), 'requested', '37: the visit is requested');
select is((select string_agg(stage, ',') from public.contacts where id = pg_temp.pid('+201011122233', 'Nour Fathy')), 'new', '38: an unconfirmed request is not a booking');
select pg_temp.book('docR', '01022233344', 'Kareem Zaki', jsonb_build_object('period_id', pg_temp.period()));
insert into fx select 'apN', id from public.appointments where contact_id = pg_temp.pid('+201011122233', 'Nour Fathy');
insert into fx select 'apK', id from public.appointments where contact_id = pg_temp.pid('+201022233344', 'Kareem Zaki');
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-0000000000f1","role":"authenticated"}';
select public.site_request_confirm(pg_temp.f('apN'));
select throws_ok($$select public.site_request_decline(pg_temp.f('apK'), '')$$,
  'P0001', 'reason_required', '39: declining needs a reason');
select public.site_request_decline(pg_temp.f('apK'), 'No place that day');
reset role;
select is((select string_agg(a.status || '/' || t.outcome, ',') from public.appointments a join public.flow_tasks t on t.data ->> 'appointment_id' = a.id::text
            where a.contact_id = pg_temp.pid('+201011122233', 'Nour Fathy')), 'booked/booked', '40: confirmed: a booking, the line is closed');
select is((select string_agg(stage, ',') from public.contacts where id = pg_temp.pid('+201011122233', 'Nour Fathy')), 'booked', '41: confirming moves the person to "booked"');
select is((select string_agg(a.status || '/' || a.cancel_reason_code || '/' || t.outcome, ',') from public.appointments a join public.flow_tasks t on t.data ->> 'appointment_id' = a.id::text
            where a.contact_id = pg_temp.pid('+201022233344', 'Kareem Zaki')), 'cancelled/request_declined/declined', '42: declined: the place is freed, the line closed');
select ok((select lifecycle = 'lead' from public.contacts where id = pg_temp.pid('+201022233344', 'Kareem Zaki')), '43: a declined request leaves the person a lead');

-- 9 consent is respected
select is(pg_temp.form('01055566677', 'No Consent', '{"consent": ""}') ->> 'ok', 'false', '44: no consent, no request');
select is(pg_temp.people('+201055566677'), 0::bigint, '45: and no person is made from it');
insert into public.channel_consents (id, org_id, channel, address, status, source, changed_at)
values (gen_random_uuid(), pg_temp.f('org'), 'whatsapp', '+201044455566', 'refused', 'patient_request', now() + interval '1 hour');
select pg_temp.form('01044455566', 'Refuser One');
select is((select status from public.channel_consents where org_id = pg_temp.f('org') and channel = 'whatsapp' and address = '+201044455566'),
  'refused', '46: a later refusal is never overwritten by an earlier consent');

-- 10 the owner's report counts PEOPLE (a merged file counts once), WhatsApp people and the taps on the buttons
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle, source) values
  ('c0000000-0000-4000-8000-0000000000a4', pg_temp.f('org'), 'WA-SPF1', 'Wa Person', '+201066677788', 'lead', 'whatsapp');
insert into public.ad_touches (id, org_id, contact_id, channel, headline, source_url, source_type, touched_at)
values ('d0000000-0000-4000-8000-0000000000a4', pg_temp.f('org'), 'c0000000-0000-4000-8000-0000000000a4', 'whatsapp', 'page:home',
        'https://spf-test.bondxtech.com/', 'page', now());
update public.contacts set first_touch_id = 'd0000000-0000-4000-8000-0000000000a4' where id = 'c0000000-0000-4000-8000-0000000000a4';
select public.site_stats_add(jsonb_build_array(jsonb_build_object('host', 'spf-test.bondxtech.com', 'page', '',
  'day', current_date::text, 'visits', 40, 'wa_clicks', 3, 'call_clicks', 2)));
create temp table rep (j jsonb);
grant all on rep to public;
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-0000000000f1","role":"authenticated"}';
insert into rep select public.site_report(pg_temp.f('org'), current_date - 1, current_date + 1);
reset role;
select is((select (j -> 'totals' ->> 'leads')::int from rep),
  (select count(distinct coalesce(c.merged_into_id, x.contact_id))::int + 1 from public.site_submissions x join public.contacts c on c.id = x.contact_id
    where x.org_id = pg_temp.f('org')),
  '47: the report counts people, not submissions (a folded file counts once; the WhatsApp person is one more)');
select ok((select (j -> 'totals' ->> 'requests')::int > (j -> 'totals' ->> 'leads')::int - 1 from rep), '48: requests are submissions, so there are more of them than people');
select is((select j -> 'totals' ->> 'from_whatsapp' from rep), '1', '49: the person who came by WhatsApp from the page is a lead of the page');
select is((select (j -> 'totals' ->> 'wa_clicks') || '/' || (j -> 'totals' ->> 'call_clicks') from rep), '3/2', '50: taps on WhatsApp and call are counted');
select is((select (e ->> 'wa_clicks') || '/' || (e ->> 'visits') from rep, jsonb_array_elements(j -> 'pages') e where e ->> 'slug' = ''), '3/40', '51: per page too');
select ok((select (j -> 'totals' ->> 'booked')::int >= 3 from rep), '52: bookings are counted by person');

select * from finish();
rollback;
