-- Spec 024 US8 (T054) and the holds of FR-034a: online keys inherit through the booking-policy resolver, a member
-- without booking.online_settings cannot set them, presets and the fit check, the read for the booking flow, and
-- held requests (confirm, decline from the desk task, expiry as a state change). Applies the constraint part
-- (20270320100100, main session) inside the rolled-back run.
begin;
select plan(34);
--@include supabase/migrations/20270320100100_online_booking_constraints.sql org=null
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-0000000000b1', 'ob.owner@staff.synapse.invalid'),
  ('a0000000-0000-4000-8000-0000000000b2', 'ob.bm@staff.synapse.invalid'),
  ('a0000000-0000-4000-8000-0000000000b3', 'ob.doc@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic OB', '[{"name":"Main","code":"OB"}]'::jsonb,
  'a0000000-0000-4000-8000-0000000000b1', 'Owner OB', 'ob.owner');
reset request.jwt.claims;

insert into fx select 'branch', id from public.branches where org_id = pg_temp.f('org');
insert into fx select 'owner', id from public.members where sign_in_name = 'ob.owner';
insert into fx select 'dept', gen_random_uuid();
insert into fx select 'dept2', gen_random_uuid();
insert into public.departments (id, org_id, name) values (pg_temp.f('dept'), pg_temp.f('org'), 'Dental OB'),
  (pg_temp.f('dept2'), pg_temp.f('org'), 'Skin OB');
insert into fx select 'docT', gen_random_uuid();
insert into fx select 'docP', gen_random_uuid();
insert into public.doctors (id, org_id, name, department_id) values
  (pg_temp.f('docT'), pg_temp.f('org'), 'Dr Time', pg_temp.f('dept')),
  (pg_temp.f('docP'), pg_temp.f('org'), 'Dr Period', pg_temp.f('dept2'));
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('org'), 'a0000000-0000-4000-8000-0000000000b2',
       (select r.id from public.roles r where r.org_id = pg_temp.f('org') and r.key = 'branch_manager'), 'BM', 'ob.bm';
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name, doctor_id)
select pg_temp.f('org'), 'a0000000-0000-4000-8000-0000000000b3',
       (select r.id from public.roles r where r.org_id = pg_temp.f('org') and r.key = 'doctor'), 'Doc', 'ob.doc',
       pg_temp.f('docT');
insert into public.contacts (id, org_id, code, full_name, phone_e164) values
  ('c0000000-0000-4000-8000-0000000000b1', pg_temp.f('org'), 'OB-1', 'Lead 1', '+201000000101'),
  ('c0000000-0000-4000-8000-0000000000b2', pg_temp.f('org'), 'OB-2', 'Lead 2', '+201000000102'),
  ('c0000000-0000-4000-8000-0000000000b3', pg_temp.f('org'), 'OB-3', 'Lead 3', '+201000000103');

-- hold(n, expires): a website request holding 10:00 + n*30 for Dr Time in 7 days, and its web_request task.
create function pg_temp.hold(p_n int, p_expires timestamptz) returns uuid language plpgsql as $$
declare v_id uuid := gen_random_uuid();
begin
  insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends,
                                   status, booking_mode, hold_counts, hold_expires_at)
  values (v_id, pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('docT'),
          ('c0000000-0000-4000-8000-0000000000b' || p_n)::uuid, 'new', 'website', current_date + 7,
          to_char(time '10:00' + make_interval(mins => p_n * 30), 'HH24:MI'),
          to_char(time '10:30' + make_interval(mins => p_n * 30), 'HH24:MI'),
          'requested', 'fixed_time', 'capacity', p_expires);
  insert into public.flow_tasks (id, org_id, contact_id, kind, data)
  values (gen_random_uuid(), pg_temp.f('org'), ('c0000000-0000-4000-8000-0000000000b' || p_n)::uuid, 'web_request',
          jsonb_build_object('appointment_id', v_id, 'doctor_id', pg_temp.f('docT')));
  return v_id;
end $$;
grant execute on function pg_temp.hold(int, timestamptz) to public;

-- Dr Period books by period (all branches).
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-0000000000b1","role":"authenticated"}';
select public.set_booking_policy(pg_temp.f('org'), 'doctor', null, null, pg_temp.f('docP'), 'policy', '"period"'::jsonb);

-- 1-4 defaults
select is(public.resolve_booking_policy(pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('docT')) -> 'online_mode',
  '{"v":"request","from":"default"}'::jsonb, '1: online_mode defaults to request');
select is(public.resolve_booking_policy(pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('docT')) -> 'online_request_hold',
  '{"v":true,"from":"default"}'::jsonb, '2: holds are on by default');
select is(public.resolve_booking_policy(pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('docT')) #>> '{online_hold_counts,v}',
  'capacity', '3: a hold takes a real place by default');
select is(public.resolve_booking_policy(pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('docT')) #>> '{online_hold_expire_min,v}',
  '1440', '4: a hold expires after 24 hours by default');

-- 5-8 inheritance clinic > specialty > doctor@branch
select lives_ok($$select public.set_booking_policy(pg_temp.f('org'), 'institution', null, null, null, 'online_mode', '"instant"'::jsonb)$$,
  '5: owner sets the clinic online mode');
select is(public.resolve_booking_policy(pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('docT')) -> 'online_mode',
  '{"v":"instant","from":"institution"}'::jsonb, '6: the doctor follows the clinic');
select public.set_booking_policy(pg_temp.f('org'), 'department', null, pg_temp.f('dept'), null, 'online_hold_max', '3'::jsonb);
select is(public.resolve_booking_policy(pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('docT')) -> 'online_hold_max',
  '{"v":3,"from":"department"}'::jsonb, '7: the specialty value wins over the clinic');
select public.set_booking_policy(pg_temp.f('org'), 'doctor', pg_temp.f('branch'), null, pg_temp.f('docT'), 'online_hold_max', '5'::jsonb);
select is(public.resolve_booking_policy(pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('docT')) #>> '{online_hold_max,v}',
  '5', '8: the doctor''s value for this branch wins');

-- 9-10 values and audit
select throws_ok($$select public.set_booking_policy(pg_temp.f('org'), 'institution', null, null, null, 'online_share_pct', '150'::jsonb)$$,
  'P0001', 'bad_value', '9: a share above 100 is refused');
reset role;
select ok(exists (select 1 from public.audit_log l where l.org_id = pg_temp.f('org') and l.action = 'booking_policy.set'
                    and l.diff ->> 'key' = 'online_mode' and l.diff ->> 'level' = 'institution'
                    and l.diff ->> 'after' = 'instant' and l.actor_member_id = pg_temp.f('owner')),
  '10: the change is audited with who, level and after');

-- 11-12 a member without booking.online_settings (branch manager: booking.settings only)
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-0000000000b2","role":"authenticated"}';
select throws_ok($$select public.set_booking_policy(pg_temp.f('org'), 'branch', pg_temp.f('branch'), null, null, 'online_mode', '"off"'::jsonb)$$,
  'P0001', 'forbidden', '11: booking.settings alone cannot set an online key');
select throws_ok($$select public.apply_online_preset(pg_temp.f('org'), 'branch', pg_temp.f('branch'), null, null, 'walk_in')$$,
  'P0001', 'forbidden', '12: nor apply a preset');

-- 13-17 presets and the fit check (owner)
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-0000000000b1","role":"authenticated"}';
select is((select jsonb_agg(x ->> 'name') from jsonb_array_elements(
             public.online_preset_check(pg_temp.f('org'), 'institution', null, null, null, 'exact_time')) x),
  '["Dr Period"]'::jsonb, '13: exact time does not fit the period doctor');
select is((public.apply_online_preset(pg_temp.f('org'), 'doctor', null, null, pg_temp.f('docP'), 'exact_time') #> '{misfits,0}')
            - 'doctor_id' - 'branch_id',
  '{"name":"Dr Period","policy":"period","fits":false,"reason":"no_times","mode":"instant","pick":"day_period","preset":"queue"}'::jsonb,
  '14: applying it says why and what it falls back to');
select is(public.online_booking_settings(pg_temp.f('org'), pg_temp.f('docP'), pg_temp.f('branch')) -> 'effective',
  '{"mode":"instant","pick":"day_period","confirm":"instant"}'::jsonb, '15: the read gives the fallback way');
select is(public.online_booking_settings(pg_temp.f('org'), pg_temp.f('docP'), pg_temp.f('branch')) #> '{keys,online_pick}',
  '{"v":"exact_time","from":"doctor"}'::jsonb, '16: the read gives each value with its source');
select public.set_booking_policy(pg_temp.f('org'), 'institution', null, null, null, 'online_confirm', '"wa_code"'::jsonb);
select public.apply_online_preset(pg_temp.f('org'), 'institution', null, null, null, 'day');
select is(public.resolve_booking_policy(pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('docT')) #>> '{online_confirm,v}',
  'wa_code', '17: an instant preset keeps the WhatsApp code the clinic turned on');

-- 18-24 holds
reset role;
update public.contacts set lifecycle = 'lead' where id = 'c0000000-0000-4000-8000-0000000000b2';
insert into fx select 'h1', pg_temp.hold(1, now() - interval '1 minute');
insert into fx select 'h2', pg_temp.hold(2, now() + interval '1 day');
insert into fx select 'h3', pg_temp.hold(3, now() + interval '1 day');

-- 25-32 the one rule for a request (20270321010000_requested_status_rule): a capacity hold takes a place, it is not
-- a booking, it cannot arrive or turn into a booking but through confirm, and it makes nobody a patient or Ready.
select ok(public._appt_takes_place('requested', 'capacity') and not public._appt_takes_place('requested', 'online_share')
          and not public._appt_takes_place('requested', 'outside') and public._appt_takes_place('booked', null)
          and not public._appt_takes_place('cancelled', null),
  '25: a capacity hold takes a place; online-share and outside holds do not');
select ok(not public._appt_is_booking('requested', null) and not public._appt_is_booking('cancelled', 'request_declined')
          and not public._appt_is_booking('cancelled', 'request_expired') and public._appt_is_booking('cancelled', 'patient')
          and public._appt_is_booking('booked', null),
  '26: a waiting, declined or expired request is not a booking');
select is((select lifecycle from public.contacts where id = 'c0000000-0000-4000-8000-0000000000b2'), 'lead',
  '27: a request does not make a lead a patient');
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status,
                                 booking_mode)
values (gen_random_uuid(), pg_temp.f('org'), pg_temp.f('branch'), pg_temp.f('docT'), 'c0000000-0000-4000-8000-0000000000b1',
        'new', 'desk', current_date + 7, '11:00', '11:30', 'booked', 'fixed_time');
select is((select count(*)::int from public._booking_conflicts_found(pg_temp.f('org'), pg_temp.f('docT'), pg_temp.f('branch'),
                                                                      current_date + 7) where kind = 'time_clash'),
  1, '28: a capacity hold clashes with a booking at its time');
update public.appointments set hold_counts = 'online_share' where id = pg_temp.f('h2');
select is((select count(*)::int from public._booking_conflicts_found(pg_temp.f('org'), pg_temp.f('docT'), pg_temp.f('branch'),
                                                                      current_date + 7) where kind = 'time_clash'),
  0, '29: an online-share hold does not take the place');
update public.appointments set hold_counts = 'capacity' where id = pg_temp.f('h2');
select throws_ok($$update public.appointments set status = 'arrived' where id = pg_temp.f('h2')$$,
  'P0001', 'request_not_confirmed', '30: a request cannot arrive until it is confirmed');
select throws_ok($$update public.appointments set status = 'booked' where id = pg_temp.f('h2')$$,
  'P0001', 'request_not_confirmed', '31: nor become a booking but through confirm');
select is(public._temperature_join('c0000000-0000-4000-8000-0000000000b2', pg_temp.f('org'), 'cold'), 'cold',
  '32: a request does not make the person Ready');
select is(public.site_holds_expire(), 1, '18: one hold past its time expires');
select is((select status || '/' || cancel_reason_code from public.appointments where id = pg_temp.f('h1')),
  'cancelled/request_expired', '19: expiry is a state change that frees the place');
select ok(exists (select 1 from public.flow_tasks t where t.data ->> 'appointment_id' = pg_temp.f('h1')::text
                    and t.status = 'open' and t.data ->> 'hold' = 'expired'),
  '20: the request stays open as a call back');

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-0000000000b3","role":"authenticated"}';
select throws_ok($$select public.site_request_confirm(pg_temp.f('h2'))$$, 'P0001', 'not_allowed',
  '21: a member without appointments.manage cannot confirm');
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-0000000000b1","role":"authenticated"}';
select public.site_request_confirm(pg_temp.f('h2'));
reset role;
select is((select a.status || '/' || t.outcome from public.appointments a
             join public.flow_tasks t on t.data ->> 'appointment_id' = a.id::text where a.id = pg_temp.f('h2')),
  'booked/booked', '22: confirm turns the hold into a booking and closes the request');
select is((select lifecycle from public.contacts where id = 'c0000000-0000-4000-8000-0000000000b2'), 'active',
  '33: confirming makes the lead a patient');
select ok(exists (select 1 from public.events e where e.event_type_key = 'appointment_booked'
                    and e.data ->> 'appointment_id' = pg_temp.f('h2')::text),
  '34: confirming records the booking for the flows');

-- The desk declines offline through the normal task write.
update public.flow_tasks set status = 'done', outcome = 'declined', outcome_note = 'No slot that day',
       done_by = pg_temp.f('owner'), done_at = now()
 where data ->> 'appointment_id' = pg_temp.f('h3')::text;
select is((select status || '/' || cancel_reason_code from public.appointments where id = pg_temp.f('h3')),
  'cancelled/request_declined', '23: declining the request frees the place');
select is((select count(*)::int from public.audit_log where org_id = pg_temp.f('org')
             and action in ('web_request_confirmed', 'web_request_declined', 'web_request_expired')),
  3, '24: confirm, decline and expiry are audited');

select * from finish();
rollback;
