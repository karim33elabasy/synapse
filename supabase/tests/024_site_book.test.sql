-- Spec 024 US9 (T056, T057, T062 part): the public booking flow. Options list the doctors shown online with their
-- effective way; slots honour capacity, the online share, min notice and the schedule; site_book re-checks under a
-- lock (the last place goes once), applies online_who and online_hold_max, books instantly or holds a request, and
-- an idempotency key books a double submit once. Includes the migration so it runs before being applied.
begin;
select plan(28);
--@include supabase/migrations/20270322010000_site_booking_core.sql org=null
--@include supabase/migrations/20270322010300_site_booking_hold_rule.sql org=null
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values ('a0000000-0000-4000-8000-0000000000d1', 'bk.owner@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic BK', '[{"name":"Main","code":"BK"}]'::jsonb,
  'a0000000-0000-4000-8000-0000000000d1', 'Owner BK', 'bk.owner');
reset request.jwt.claims;
insert into fx select 'branch', id from public.branches where org_id = pg_temp.f('org');
insert into fx values ('dept', gen_random_uuid()), ('docT', gen_random_uuid()), ('docP', gen_random_uuid()),
  ('docR', gen_random_uuid()), ('docW', gen_random_uuid()), ('docH', gen_random_uuid()),
  ('site', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.f('dept'), pg_temp.f('org'), 'General BK');
insert into public.doctors (id, org_id, name, department_id, shown_online) values
  (pg_temp.f('docT'), pg_temp.f('org'), 'Dr Time', pg_temp.f('dept'), true),
  (pg_temp.f('docP'), pg_temp.f('org'), 'Dr Queue', pg_temp.f('dept'), true),
  (pg_temp.f('docR'), pg_temp.f('org'), 'Dr Request', pg_temp.f('dept'), true),
  (pg_temp.f('docW'), pg_temp.f('org'), 'Dr Who', pg_temp.f('dept'), true),
  (pg_temp.f('docH'), pg_temp.f('org'), 'Dr Hold', pg_temp.f('dept'), true);
-- Every weekday: Dr Time 10:00-11:00 (two 30-minute places), the others 16:00-20:00.
create function pg_temp.week(p_doc uuid, p_from text, p_to text) returns void language plpgsql as $$
declare v_s uuid := gen_random_uuid(); i int;
begin
  insert into public.doctor_schedules (id, org_id, doctor_id, kind) values (v_s, pg_temp.f('org'), p_doc, 'regular');
  for i in 1..7 loop
    insert into public.doctor_periods (id, org_id, schedule_id, doctor_id, branch_id, weekday, starts, ends)
    values (gen_random_uuid(), pg_temp.f('org'), v_s, p_doc, pg_temp.f('branch'), i, p_from, p_to);
  end loop;
end $$;
select pg_temp.week(pg_temp.f('docT'), '10:00', '11:00');
select pg_temp.week(pg_temp.f('docP'), '16:00', '20:00');
select pg_temp.week(pg_temp.f('docR'), '16:00', '20:00');
select pg_temp.week(pg_temp.f('docW'), '10:00', '12:00');
select pg_temp.week(pg_temp.f('docH'), '16:00', '20:00');
create function pg_temp.set(p_doc uuid, p_key text, p_v jsonb) returns void language sql as $$
  insert into public.booking_policy_settings (id, org_id, level, doctor_id, key, value)
  values (gen_random_uuid(), pg_temp.f('org'), 'doctor', p_doc, p_key, jsonb_build_object('v', p_v))
$$;
select pg_temp.set(pg_temp.f('docT'), 'online_mode', '"instant"'), pg_temp.set(pg_temp.f('docT'), 'online_pick', '"exact_time"'),
       pg_temp.set(pg_temp.f('docT'), 'online_confirm', '"instant"'), pg_temp.set(pg_temp.f('docT'), 'online_share_pct', '100');
select pg_temp.set(pg_temp.f('docP'), 'policy', '"booking_order"'), pg_temp.set(pg_temp.f('docP'), 'period_max', '4'),
       pg_temp.set(pg_temp.f('docP'), 'online_mode', '"instant"'), pg_temp.set(pg_temp.f('docP'), 'online_pick', '"queue_number"'),
       pg_temp.set(pg_temp.f('docP'), 'online_confirm', '"instant"');
select pg_temp.set(pg_temp.f('docR'), 'policy', '"period"'), pg_temp.set(pg_temp.f('docR'), 'online_pick', '"day_period"'),
       pg_temp.set(pg_temp.f('docR'), 'online_hold_max', '1');
select pg_temp.set(pg_temp.f('docW'), 'online_mode', '"instant"'), pg_temp.set(pg_temp.f('docW'), 'online_pick', '"exact_time"'),
       pg_temp.set(pg_temp.f('docW'), 'online_who', '"existing"'), pg_temp.set(pg_temp.f('docW'), 'online_share_pct', '100');
-- Dr Hold: periods of 2 places, all of them open online.
select pg_temp.set(pg_temp.f('docH'), 'policy', '"period"'), pg_temp.set(pg_temp.f('docH'), 'period_max', '2'),
       pg_temp.set(pg_temp.f('docH'), 'online_mode', '"instant"'), pg_temp.set(pg_temp.f('docH'), 'online_pick', '"day_period"'),
       pg_temp.set(pg_temp.f('docH'), 'online_share_pct', '100');

insert into public.sites (id, org_id, subdomain, state, live_version) values
  (pg_temp.f('site'), pg_temp.f('org'), 'e24bk-test', 'live', 1);
insert into public.site_versions (org_id, site_id, number, pages, data)
values (pg_temp.f('org'), pg_temp.f('site'), 1, '[{"slug": ""}]', '{}');

create function pg_temp.day() returns date language sql as $$ select (now() at time zone 'Africa/Cairo')::date + 3 $$;
create function pg_temp.book(p_doc text, p_phone text, p_idem text, p_extra jsonb default '{}') returns jsonb
language sql as $$
  select public.site_book('e24bk-test.bondxtech.com',
    jsonb_build_object('page', '', 'name', 'Visitor', 'phone', p_phone, 'consent', 'consent.v1', 'idem', p_idem,
                       'doctor_id', pg_temp.f(p_doc), 'day', pg_temp.day()::text) || p_extra,
    md5(p_idem), 'test')
$$;
create function pg_temp.slots(p_doc text) returns jsonb language sql as $$
  select public.site_booking_slots('e24bk-test.bondxtech.com', pg_temp.f(p_doc), null, null, pg_temp.day(), pg_temp.day())
$$;
create function pg_temp.n(p_doc text) returns bigint language sql as $$
  select count(*) from public.appointments where doctor_id = pg_temp.f(p_doc) and status <> 'cancelled'
$$;

-- 1-3 options
select is(jsonb_array_length(public.site_booking_options('e24bk-test.bondxtech.com') -> 'doctors'), 5,
  '1: the five doctors shown online are offered');
select is((select x -> 'branches' -> 0 ->> 'pick' from jsonb_array_elements(public.site_booking_options('e24bk-test.bondxtech.com') -> 'doctors') x
            where x ->> 'id' = pg_temp.f('docT')::text), 'exact_time', '2: each doctor carries the effective pick');
update public.doctors set shown_online = false where id = pg_temp.f('docW');
select is(jsonb_array_length(public.site_booking_options('e24bk-test.bondxtech.com') -> 'doctors'), 4,
  '3: a doctor not shown online is not offered');
update public.doctors set shown_online = true where id = pg_temp.f('docW');

-- 4-11 exact time, instant, capacity, idempotency, last place
select is(pg_temp.slots('docT') #> '{days,0,times}', '["10:00", "10:30"]'::jsonb, '4: free times on the grid');
select is(pg_temp.book('docT', '01000000201', 'idem-key-000000001', '{"time": "10:00"}') ->> 'kind', 'booked',
  '5: instant mode books');
select is(pg_temp.book('docT', '01000000201', 'idem-key-000000001', '{"time": "10:00"}') ->> 'time', '10:00',
  '6: the same key answers the same booking');
select is(pg_temp.n('docT'), 1::bigint, '7: a double submit books once');
select is((select source || '/' || status || '/' || starts from public.appointments where doctor_id = pg_temp.f('docT')),
  'website/booked/10:00', '8: the appointment is a website booking at the picked time');
select is(pg_temp.book('docT', '01000000202', 'idem-key-000000002', '{"time": "10:00"}') ->> 'code', 'taken',
  '9: a taken time is refused');
select is(pg_temp.slots('docT') #> '{days,0,times}', '["10:30"]'::jsonb, '10: the taken time is no longer offered');
select is(pg_temp.book('docT', '01000000203', 'idem-key-000000003', '{"time": "10:30"}') ->> 'kind', 'booked',
  '11: the last place is booked');
select is(pg_temp.book('docT', '01000000204', 'idem-key-000000004', '{"time": "10:30"}') ->> 'code', 'taken',
  '12: the second visitor on the last place is told it was taken');
select is(jsonb_array_length(pg_temp.slots('docT') -> 'days'), 0, '13: a full day is not offered');

-- 14-17 queue number, online share (period_max 4, 50% online = 2)
select is(pg_temp.book('docP', '01000000205', 'idem-key-000000005',
  jsonb_build_object('period_id', pg_temp.slots('docP') #>> '{days,0,periods,0,id}')) ->> 'number', '1',
  '14: a queue booking gets its number');
select is(pg_temp.book('docP', '01000000206', 'idem-key-000000006',
  jsonb_build_object('period_id', pg_temp.slots('docP') #>> '{days,0,periods,0,id}')) ->> 'est', '16:30',
  '15: and an estimated time');
select is(jsonb_array_length(pg_temp.slots('docP') -> 'days'), 0, '16: the online share of the period is used up');
select is(pg_temp.book('docP', '01000000207', 'idem-key-000000007',
  jsonb_build_object('period_id', (select period_id from public.appointments where doctor_id = pg_temp.f('docP') limit 1))) ->> 'code',
  'taken', '17: a booking over the online share is refused');

-- 18-21 request mode: a hold, then the hold maximum
select is(pg_temp.book('docR', '01000000208', 'idem-key-000000008',
  jsonb_build_object('period_id', pg_temp.slots('docR') #>> '{days,0,periods,0,id}')) ->> 'kind', 'requested',
  '18: request mode records a request');
select is((select status || '/' || hold_counts || '/' || (hold_expires_at > now())::text from public.appointments
            where doctor_id = pg_temp.f('docR')), 'requested/capacity/true', '19: the request holds a place');
select is(pg_temp.book('docR', '01000000209', 'idem-key-000000009',
  jsonb_build_object('period_id', pg_temp.slots('docR') #>> '{days,0,periods,0,id}')) ->> 'kind', 'requested',
  '20: over the hold maximum the request is still accepted');
select is((select count(*) from public.flow_tasks where org_id = pg_temp.f('org') and kind = 'web_request'
             and data ->> 'doctor_id' = pg_temp.f('docR')::text and data ->> 'appointment_id' is null)
          || '/' || pg_temp.n('docR'), '1/1', '21: as a lead and a task, without a hold');

-- 22 who may book = existing: an unknown phone becomes a request
select is(pg_temp.book('docW', '01000000210', 'idem-key-000000010', '{"time": "10:00"}') ->> 'kind', 'requested',
  '22: an unknown phone with "existing patients only" becomes a request');

-- 23 min notice: seven days of notice leave nothing three days ahead
select pg_temp.set(pg_temp.f('docW'), 'online_min_notice_min', '10080');
select is(jsonb_array_length(pg_temp.slots('docW') -> 'days'), 0, '23: nothing sooner than the minimum notice');

-- 25-28 holds follow the requested rule (_appt_takes_place): one desk booking, then a website hold that counts as
-- outside (nothing), online_share (only the online share) or capacity (a real place).
insert into public.contacts (id, org_id, code, full_name, phone_e164) values
  ('c0000000-0000-4000-8000-0000000000e1', pg_temp.f('org'), 'BK-1', 'Desk', '+201000000301'),
  ('c0000000-0000-4000-8000-0000000000e2', pg_temp.f('org'), 'BK-2', 'Hold 1', '+201000000302'),
  ('c0000000-0000-4000-8000-0000000000e3', pg_temp.f('org'), 'BK-3', 'Hold 2', '+201000000303');
create function pg_temp.appt(p_id uuid, p_contact uuid, p_source text, p_status text, p_counts text) returns void
language sql as $$
  insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, status, booking_mode,
                                   period_id, hold_counts, hold_expires_at)
  select p_id, pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('docH'), p_contact, 'new', p_source, pg_temp.day(), p_status,
         'period', p.id, p_counts, case when p_status = 'requested' then now() + interval '1 day' end
    from public.doctor_periods p
   where p.doctor_id = pg_temp.f('docH') and p.weekday = extract(isodow from pg_temp.day())::int
$$;
select pg_temp.appt('a0000000-0000-4000-8000-0000000000e1', 'c0000000-0000-4000-8000-0000000000e1', 'desk', 'booked', null);
select pg_temp.appt('a0000000-0000-4000-8000-0000000000e2', 'c0000000-0000-4000-8000-0000000000e2', 'website', 'requested', 'outside');
select is(jsonb_array_length(pg_temp.slots('docH') -> 'days'), 1, '25: an outside hold blocks nothing');
update public.appointments set hold_counts = 'online_share' where id = 'a0000000-0000-4000-8000-0000000000e2';
select is(jsonb_array_length(pg_temp.slots('docH') -> 'days'), 1, '26: an online_share hold takes no desk place');
select pg_temp.appt('a0000000-0000-4000-8000-0000000000e3', 'c0000000-0000-4000-8000-0000000000e3', 'website', 'requested', 'online_share');
select is(jsonb_array_length(pg_temp.slots('docH') -> 'days'), 0, '27: online_share holds use up the online share');
update public.appointments set hold_counts = 'outside' where id = 'a0000000-0000-4000-8000-0000000000e3';
update public.appointments set hold_counts = 'capacity' where id = 'a0000000-0000-4000-8000-0000000000e2';
select is(jsonb_array_length(pg_temp.slots('docH') -> 'days'), 0, '28: a capacity hold takes a real place');

-- 24 only the service role
set local role anon;
select throws_ok($$select public.site_book('e24bk-test.bondxtech.com', '{}'::jsonb, 'aaaaaaaaaaaaaaaa', null)$$, '42501',
  null, '24: the public cannot call site_book directly');
reset role;

select * from finish();
rollback;
