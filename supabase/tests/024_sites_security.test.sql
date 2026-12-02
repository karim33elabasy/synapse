-- Spec 024 T062 + T070: booking concurrency and capacity, and the public surface's database guards.
--   1-4    the last place: two visitors, then a desk booking; the day lock site_book takes (advisory, per clinic,
--          doctor, branch and day) is held by the booking transaction until it ends
--   5-10   online_hold_counts: capacity | online_share | outside, stamped on the hold by site_book and counted so
--   11-13  online_hold_max: over the maximum a request is kept as a lead and a task, without a hold
--   14-16  hold expiry (site_holds_expire) frees the place and turns the task into a call-back
--   17-19  urgent visit: the daily cap holds under the lock, the third visitor is refused
--   20-23  T070 surface: no public grant on any site_* table or function except the three Worker doors, which refuse
--          a caller without the Worker secret; site_book refuses an org_id smuggled in the payload
--   24-29  T070 F1: where online_who (existing / new) decides, a known patient and an unknown phone get byte-identical
--          answers apart from the random `ref`; the server still books / requests correctly. The no-show rule answers
--          for real (owner, 2026-12-02): with who = all and the default limit 2 a clean phone gets the instant answer and
--          a phone over the limit the request answer; 36: online_who = new is neutral too
--   30-35  T070 F2: default caps (1,000 submissions, 200,000 views), the view cap closes the form (site stays live),
--          80 % / 100 % alerts once per month, raising the cap reopens
-- Includes the two T070 migrations so the file runs before they are applied.
-- Concurrency note: the tooling runs one session (MCP execute_sql; dblink cannot connect back without a password), so
-- the lock is proven by ordering: the lock is in pg_locks after site_book returns (held to the end of the transaction),
-- capacity is read only after it is taken (a second session asking for the same key would wait), and the sequential
-- outcomes below are what the second session sees once the first commits.
-- Run: python3 tool/pgtap_wrap.py supabase/tests/024_sites_security.test.sql (expected: an ERROR starting with "TAP").
begin;
select plan(36);
--@include supabase/migrations/20270325010000_sites_sec_neutral_answer.sql org=null
--@include supabase/migrations/20270325010100_sites_sec_caps.sql org=null
--@include supabase/migrations/20270325010200_sites_sec_no_show_answer.sql org=null
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values ('a0000000-0000-4000-8000-0000000000f1', 'sec.owner@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic SEC', '[{"name":"Main","code":"SC"}]'::jsonb,
  'a0000000-0000-4000-8000-0000000000f1', 'Owner SEC', 'sec.owner');
reset request.jwt.claims;
insert into fx select 'branch', id from public.branches where org_id = pg_temp.f('org');
insert into fx values ('dept', gen_random_uuid()), ('site', gen_random_uuid()), ('item', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.f('dept'), pg_temp.f('org'), 'General SEC');
insert into public.catalog_items (id, org_id, department_id, kind, service_type, duration_min, name, default_price_minor, is_active, shown_online)
values (pg_temp.f('item'), pg_temp.f('org'), pg_temp.f('dept'), 'service', 'consultation', 15, 'Urgent visit', 30000, true, false);

-- A doctor shown online, working every day; settings at the doctor level.
create function pg_temp.doctor(p_key text, p_from text, p_to text) returns void language plpgsql as $$
declare v_d uuid := gen_random_uuid(); v_s uuid := gen_random_uuid(); i int;
begin
  insert into fx values (p_key, v_d);
  insert into public.doctors (id, org_id, name, department_id, shown_online)
  values (v_d, pg_temp.f('org'), 'Dr ' || p_key, pg_temp.f('dept'), true);
  insert into public.doctor_schedules (id, org_id, doctor_id, kind) values (v_s, pg_temp.f('org'), v_d, 'regular');
  for i in 1..7 loop
    insert into public.doctor_periods (id, org_id, schedule_id, doctor_id, branch_id, weekday, starts, ends)
    values (gen_random_uuid(), pg_temp.f('org'), v_s, v_d, pg_temp.f('branch'), i, p_from, p_to);
  end loop;
end $$;
create function pg_temp.set(p_doc text, p_key text, p_v jsonb) returns void language sql as $$
  insert into public.booking_policy_settings (id, org_id, level, doctor_id, key, value)
  values (gen_random_uuid(), pg_temp.f('org'), 'doctor', pg_temp.f(p_doc), p_key, jsonb_build_object('v', p_v))
$$;
-- Period doctor: one period of p_max places, picked by day and period, all of them (or p_share %) online.
create function pg_temp.period_doc(p_key text, p_max int, p_mode text, p_share int) returns void language sql as $$
  select pg_temp.doctor(p_key, '16:00', '20:00');
  select pg_temp.set(p_key, 'policy', '"period"'), pg_temp.set(p_key, 'period_max', to_jsonb(p_max)),
         pg_temp.set(p_key, 'online_mode', to_jsonb(p_mode)), pg_temp.set(p_key, 'online_pick', '"day_period"'),
         pg_temp.set(p_key, 'online_share_pct', to_jsonb(p_share));
$$;

insert into public.sites (id, org_id, subdomain, state, live_version) values
  (pg_temp.f('site'), pg_temp.f('org'), 'e24sec-test', 'live', 1);
insert into public.site_versions (org_id, site_id, number, pages, data)
values (pg_temp.f('org'), pg_temp.f('site'), 1, '[{"slug": ""}]', '{}');

create function pg_temp.day() returns date language sql as $$ select (now() at time zone 'Africa/Cairo')::date + 3 $$;
create function pg_temp.book(p_doc text, p_phone text, p_idem text, p_extra jsonb default '{}') returns jsonb
language sql as $$
  select public.site_book('e24sec-test.bondxtech.com',
    jsonb_build_object('page', '', 'name', 'Visitor', 'phone', p_phone, 'consent', 'consent.v1', 'idem', p_idem,
                       'doctor_id', pg_temp.f(p_doc), 'day', pg_temp.day()::text) || p_extra,
    md5(p_idem), 'test')
$$;
create function pg_temp.slots(p_doc text) returns jsonb language sql as $$
  select public.site_booking_slots('e24sec-test.bondxtech.com', pg_temp.f(p_doc), null, null, pg_temp.day(), pg_temp.day())
$$;
create function pg_temp.days(p_doc text) returns int language sql as $$ select jsonb_array_length(pg_temp.slots(p_doc) -> 'days') $$;
create function pg_temp.period(p_doc text) returns jsonb language sql as $$
  select jsonb_build_object('period_id', (select p.id from public.doctor_periods p where p.doctor_id = pg_temp.f(p_doc)
                                           and p.weekday = extract(isodow from pg_temp.day())::int))
$$;
-- A desk booking (what the app's sync writes): a booked appointment in that period.
create function pg_temp.desk(p_doc text, p_phone text) returns void language sql as $$
  insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, status, booking_mode, period_id)
  select gen_random_uuid(), pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f(p_doc),
         public._grow_new_lead(pg_temp.f('org'), 'Desk', p_phone, 'walk_in'), 'new', 'desk', pg_temp.day(), 'booked', 'period',
         (pg_temp.period(p_doc) ->> 'period_id')::uuid
$$;
create function pg_temp.lock_held(p_doc text) returns boolean language sql as $$
  select exists (select 1 from pg_locks l
     where l.locktype = 'advisory' and l.pid = pg_backend_pid() and l.granted and l.mode = 'ExclusiveLock'
       and l.objsubid = 1
       and (l.classid::bigint << 32) | l.objid::bigint =
           hashtextextended('site_book:' || pg_temp.f('org')::text || ':' || pg_temp.f(p_doc)::text || ':'
                            || pg_temp.f('branch')::text || ':' || pg_temp.day()::text, 0))
$$;

-- 1-4 the last place ------------------------------------------------------------------------------------------------
select pg_temp.period_doc('docL', 2, 'instant', 100);
select pg_temp.set('docL', 'online_confirm', '"instant"'), pg_temp.set('docL', 'online_no_show_limit', '0');
select is(pg_temp.book('docL', '01000000501', 'sec-key-0000000001', pg_temp.period('docL')) ->> 'kind', 'booked',
  '1: the first visitor books one of the two places');
select ok(pg_temp.lock_held('docL'),
  '2: site_book took the day lock and holds it to the end of the transaction (a second booker waits for it)');
select pg_temp.desk('docL', '+201000000502');
select is(pg_temp.book('docL', '01000000503', 'sec-key-0000000003', pg_temp.period('docL')) ->> 'code', 'taken',
  '3: after a desk booking took the last place, the next visitor is told it was taken');
select is((select count(*) from public.appointments where doctor_id = pg_temp.f('docL') and status = 'booked'), 2::bigint,
  '4: the period holds exactly its two places');

-- 5-10 online_hold_counts --------------------------------------------------------------------------------------------
-- capacity: two places; a held request takes one, a desk booking the other: nothing left online.
select pg_temp.period_doc('docC', 2, 'request', 100);
select pg_temp.set('docC', 'online_hold_counts', '"capacity"');
select pg_temp.book('docC', '01000000511', 'sec-key-0000000011', pg_temp.period('docC'));
select is((select status || '/' || hold_counts from public.appointments where doctor_id = pg_temp.f('docC')),
  'requested/capacity', '5: a capacity hold is stamped capacity');
select pg_temp.desk('docC', '+201000000512');
select is(pg_temp.days('docC'), 0, '6: capacity: the hold and one desk booking fill the two places');
-- online_share: the hold uses the online share only; the desk place it would take stays free.
select pg_temp.period_doc('docS', 2, 'request', 100);
select pg_temp.set('docS', 'online_hold_counts', '"online_share"');
select pg_temp.book('docS', '01000000521', 'sec-key-0000000021', pg_temp.period('docS'));
select is((select hold_counts from public.appointments where doctor_id = pg_temp.f('docS')), 'online_share',
  '7: an online_share hold is stamped online_share');
select pg_temp.desk('docS', '+201000000522');
select is(pg_temp.days('docS'), 1, '8: online_share: one desk booking + the hold still leave a place (the hold takes no desk place)');
-- outside: with one online place (50 % of 2) an outside hold blocks nothing.
select pg_temp.period_doc('docO', 2, 'request', 50);
select pg_temp.set('docO', 'online_hold_counts', '"outside"');
select pg_temp.book('docO', '01000000531', 'sec-key-0000000031', pg_temp.period('docO'));
select is((select hold_counts from public.appointments where doctor_id = pg_temp.f('docO')), 'outside',
  '9: an outside hold is stamped outside');
select is(pg_temp.days('docO'), 1, '10: outside: the hold counts against nothing, the online place is still offered');

-- 11-13 online_hold_max ----------------------------------------------------------------------------------------------
select pg_temp.period_doc('docM', 4, 'request', 100);
select pg_temp.set('docM', 'online_hold_max', '1');
select is(pg_temp.book('docM', '01000000541', 'sec-key-0000000041', pg_temp.period('docM')) ->> 'kind', 'requested',
  '11: the first request holds');
select is(pg_temp.book('docM', '01000000542', 'sec-key-0000000042', pg_temp.period('docM')) ->> 'kind', 'requested',
  '12: over online_hold_max the request is still accepted');
select is((select count(*) from public.appointments where doctor_id = pg_temp.f('docM')) || '/' ||
          (select count(*) from public.flow_tasks where org_id = pg_temp.f('org') and kind = 'web_request'
             and data ->> 'doctor_id' = pg_temp.f('docM')::text), '1/2',
  '13: one hold, two tasks (the second request is a lead and a task only)');

-- 14-16 hold expiry --------------------------------------------------------------------------------------------------
select pg_temp.period_doc('docE', 1, 'request', 100);
select pg_temp.set('docE', 'online_hold_counts', '"capacity"');
select pg_temp.book('docE', '01000000551', 'sec-key-0000000051', pg_temp.period('docE'));
select is(pg_temp.days('docE'), 0, '14: the hold takes the only place');
update public.appointments set hold_expires_at = now() - interval '1 minute' where doctor_id = pg_temp.f('docE');
select public.site_holds_expire();
select is(pg_temp.days('docE'), 1, '15: once expired (site_holds_expire) the place is offered again');
select is((select a.status || '/' || a.cancel_reason_code || '/' || t.title_en from public.appointments a
             join public.flow_tasks t on t.data ->> 'appointment_id' = a.id::text
            where a.doctor_id = pg_temp.f('docE')), 'cancelled/request_expired/Request expired: call back',
  '16: the hold is cancelled (never deleted) and its task asks for a call-back');

-- 17-19 urgent cap ---------------------------------------------------------------------------------------------------
-- Around the clock every day, so "today, with time left" holds (but 23:45-24:00 clinic time).
select pg_temp.doctor('docU', '00:00', '00:00');
select pg_temp.set('docU', 'online_mode', '"instant"'), pg_temp.set('docU', 'online_urgent', 'true'),
       pg_temp.set('docU', 'online_urgent_item', to_jsonb(pg_temp.f('item')::text)), pg_temp.set('docU', 'online_urgent_cap', '2');
create function pg_temp.urgent(p_phone text, p_idem text) returns jsonb language sql as $$
  select public.site_book('e24sec-test.bondxtech.com',
    jsonb_build_object('page', '', 'name', 'Visitor', 'phone', p_phone, 'consent', 'consent.v1', 'idem', p_idem,
                       'doctor_id', pg_temp.f('docU'), 'day', ((now() at time zone 'Africa/Cairo')::date)::text, 'urgent', '1'),
    md5(p_idem), 'test')
$$;
select is((pg_temp.urgent('01000000561', 'sec-key-0000000061') ->> 'urgent') || '/' ||
          (pg_temp.urgent('01000000562', 'sec-key-0000000062') ->> 'urgent'), 'true/true',
  '17: two urgent visits fit the daily cap of 2');
select is(pg_temp.urgent('01000000563', 'sec-key-0000000063') ->> 'code', 'taken',
  '18: the third is refused (the cap is re-read under the day lock)');
select is((select count(*) from public.appointments where doctor_id = pg_temp.f('docU') and kind = 'urgent'), 2::bigint,
  '19: exactly two urgent appointments');

-- 20-23 the public surface -------------------------------------------------------------------------------------------
select is((select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'public' and c.relkind = 'r' and c.relname like 'site%'
              and (not c.relrowsecurity or has_table_privilege('anon', c.oid, 'select,insert,update,delete')
                   or has_table_privilege('authenticated', c.oid, 'insert,update,delete'))), 0::bigint,
  '20: every site_* table has RLS, nothing for anon, no direct writes for members');
select is((select string_agg(p.proname, ',' order by p.proname) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and (p.proname ~ '^_?sites?_' or p.proname ~ '^_?online_')
              and has_function_privilege('anon', p.oid, 'execute')),
  'site_editor_call,site_editor_more,site_editor_open',
  '21: only the three editor doors are callable by anon (each checks the Worker secret)');
set local role anon;
select throws_ok($$select public.site_editor_open(repeat('a', 64), 'e24sec-test.bondxtech.com')$$, 'P0001', 'not_found',
  '22: without the Worker secret header the editor door answers not_found');
reset role;
select pg_temp.book('docM', '01000000571', 'sec-key-0000000071',
  pg_temp.period('docM') || jsonb_build_object('org_id', gen_random_uuid(), 'site_id', gen_random_uuid()));
select is((select string_agg(distinct x.org_id::text || '/' || x.site_id::text, ',') from public.site_submissions x
            where x.answers ->> 'phone' like '%1000000571'),
          pg_temp.f('org')::text || '/' || pg_temp.f('site')::text,
  '23: an org_id / site_id in the payload is ignored (the site comes from the host)');

-- 24-29 F1: the neutral answer ----------------------------------------------------------------------------------------
create temp table res (k text primary key, v jsonb);
-- online_who = existing (no-show rule off): a patient is booked, a stranger becomes a request.
select pg_temp.period_doc('docN', 4, 'instant', 100);
select pg_temp.set('docN', 'online_confirm', '"instant"'), pg_temp.set('docN', 'online_who', '"existing"'),
       pg_temp.set('docN', 'online_no_show_limit', '0');
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle) values
  ('c0000000-0000-4000-8000-0000000006a1', pg_temp.f('org'), 'SC-601', 'Patient', '+201000000601', 'active');
insert into res select 'patient', pg_temp.book('docN', '01000000601', 'sec-key-0000000601', pg_temp.period('docN'));
insert into res select 'stranger', pg_temp.book('docN', '01000000602', 'sec-key-0000000602', pg_temp.period('docN'));
select is(((select v from res where k = 'patient') - 'ref')::text, ((select v from res where k = 'stranger') - 'ref')::text,
  '24: online_who: the patient''s and the stranger''s answers are byte-identical apart from ref');
select ok((select v ->> 'ref' from res where k = 'patient') ~ '^[0-9A-F]{8}$'
          and (select v ->> 'ref' from res where k = 'patient') <> (select v ->> 'ref' from res where k = 'stranger'),
  '25: ref is a random 8-character reference, different per booking');
select is((select v - 'ref' from res where k = 'patient') ?| array['number', 'est', 'code_fallback'], false,
  '26: the neutral answer carries no queue number, estimate or code fallback');
select is((select string_agg(x.full_name || ':' || coalesce(a.status, 'none'), ',' order by x.full_name)
             from public.contacts x left join public.appointments a on a.contact_id = x.id and a.doctor_id = pg_temp.f('docN')
            where x.org_id = pg_temp.f('org') and x.phone_e164 in ('+201000000601', '+201000000602')),
  'Patient:booked,Visitor:requested',
  '27: server side unchanged: the patient is booked at once, the stranger holds a request');
-- The no-show rule (limit 2, the default) with online_who = all: two no-shows make a request, a clean phone books, and
-- each is told so (owner's decision 2026-12-02: no-show disclosure accepted).
select pg_temp.period_doc('docX', 4, 'instant', 100);
select pg_temp.set('docX', 'online_confirm', '"instant"');
insert into public.contacts (id, org_id, code, full_name, phone_e164) values
  ('c0000000-0000-4000-8000-0000000006b1', pg_temp.f('org'), 'SC-611', 'No-show', '+201000000611');
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, status, booking_mode, period_id)
select gen_random_uuid(), pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('docX'), 'c0000000-0000-4000-8000-0000000006b1',
       'new', 'desk', (now() at time zone 'Africa/Cairo')::date - d, 'no_show', 'period',
       (select p.id from public.doctor_periods p where p.doctor_id = pg_temp.f('docX')
         and p.weekday = extract(isodow from (now() at time zone 'Africa/Cairo')::date - d)::int)
  from (values (10), (20)) v(d);
insert into res select 'noshow', pg_temp.book('docX', '01000000611', 'sec-key-0000000611', pg_temp.period('docX'));
insert into res select 'clean', pg_temp.book('docX', '01000000612', 'sec-key-0000000612', pg_temp.period('docX'));
select is((select (v ->> 'kind') || '/' || (v ? 'neutral')::text from res where k = 'noshow') || '/' ||
          (select (v ->> 'kind') || '/' || (v ->> 'confirm') || '/' || (v ? 'neutral')::text from res where k = 'clean'),
  'requested/false/booked/instant/false',
  '28: no-show rule (default limit 2): a phone over the limit gets the request answer, a clean phone the instant one');
-- who = all, no-show rule off: the instant answer stays.
select pg_temp.period_doc('docI', 4, 'instant', 100);
select pg_temp.set('docI', 'online_confirm', '"instant"');
select is((select (r ->> 'kind') || '/' || (r ? 'neutral')::text || '/' || (r ->> 'confirm')
             from (select pg_temp.book('docI', '01000000621', 'sec-key-0000000621', pg_temp.period('docI')) r) x),
  'booked/false/instant', '29: who = all with the default no-show limit: the instant confirmation is unchanged');

-- 30-35 F2: caps ----------------------------------------------------------------------------------------------------
select is((public._site_settings() ->> 'submission_cap') || '/' || (public._site_settings() ->> 'view_cap') || '/'
          || public._site_view_cap(pg_temp.f('site')), '1000/200000/200000',
  '30: platform defaults 1,000 submissions and 200,000 views apply where the site has no cap of its own');
update public.sites set view_cap = 10 where id = pg_temp.f('site');
create function pg_temp.views(p_n int) returns int language sql as $$
  select public.site_stats_add(jsonb_build_array(jsonb_build_object('host', 'e24sec-test.bondxtech.com', 'page', '',
    'day', current_date::text, 'visits', p_n, 'form_opens', 0)))
$$;
select pg_temp.views(7);
select is((select public.site_resolve('e24sec-test.bondxtech.com') ->> 'form') || '/' ||
          (select count(*) from public.platform_audit where action like 'site_cap_%' and detail ->> 'site_id' = pg_temp.f('site')::text),
  'open/0', '31: at 70 % the form is open and no alert');
select pg_temp.views(1);
select is((select string_agg(action || ':' || (detail ->> 'kind'), ',') from public.platform_audit
            where action like 'site_cap_%' and detail ->> 'site_id' = pg_temp.f('site')::text), 'site_cap_80:views',
  '32: at 80 % one alert for the views');
select pg_temp.views(2), pg_temp.views(1);
select is((select (r ->> 'state') || '/' || (r ->> 'form') || '/' || (r ->> 'vo') || '/' || (r ->> 'vl')
            from (select public.site_resolve('e24sec-test.bondxtech.com') r) x),
  'live/closed/true/0', '33: over the view cap the site stays live, the form and booking close');
select is((select count(*) from public.platform_audit where action like 'site_cap_%'
            and detail ->> 'site_id' = pg_temp.f('site')::text), 2::bigint,
  '34: one 80 % and one 100 % alert per month, not one per batch');
update public.sites set view_cap = 1000 where id = pg_temp.f('site');
select is(public.site_resolve('e24sec-test.bondxtech.com') ->> 'form', 'open',
  '35: raising the cap reopens the form (nothing stored to undo)');

-- 36 online_who = new: a returning patient (now a request) and a new phone (booked) get the same answer.
select pg_temp.period_doc('docW', 4, 'instant', 100);
select pg_temp.set('docW', 'online_confirm', '"instant"'), pg_temp.set('docW', 'online_who', '"new"');
insert into res select 'w_patient', pg_temp.book('docW', '01000000601', 'sec-key-0000000631', pg_temp.period('docW'));
insert into res select 'w_new', pg_temp.book('docW', '01000000632', 'sec-key-0000000632', pg_temp.period('docW'));
select is(((select v from res where k = 'w_patient') - 'ref')::text, ((select v from res where k = 'w_new') - 'ref')::text,
  '36: online_who = new: the patient''s and the new phone''s answers are byte-identical apart from ref');

select * from finish();
rollback;
