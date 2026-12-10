-- specs/023 server tests (few, by the owner's instruction): 1 "Share with Meta" (default on, off from a PC by the
-- owner only, waiting outcomes cancelled as a state change, merge keeps it off), 2 outcomes for every patient (first
-- booking and payments as offline events, the event Meta receives, nothing forbidden), 3 the minute no longer sends
-- and the night makes exactly one Edge call. Against M1–M3 (20270201100100 … 20270201100300); M0
-- (20270201100000_meta_value_checks) is applied inside this run when the database does not have it yet, so the file
-- runs before and after the main session applies it. Run with tool/pgtap_wrap.py through the Supabase MCP (the run
-- ends with an exception: nothing is kept, no HTTP request leaves). Phone numbers are fake.
begin;
select plan(24);

do $m0$
begin
  if not exists (select 1 from pg_constraint where conname = 'engine_calls_name_check'
                   and pg_get_constraintdef(oid) like '%nightly%') then
    alter table public.engine_calls drop constraint if exists engine_calls_name_check;
    alter table public.engine_calls add constraint engine_calls_name_check
      check (name in ('flow-send', 'ai-rate', 'spend_reconcile', 'ads_send', 'ads_pull', 'wa_health', 'nightly'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'ad_outcomes_reason_check'
                   and pg_get_constraintdef(oid) like '%no_consent%') then
    alter table public.ad_outcomes drop constraint if exists ad_outcomes_reason_check;
    alter table public.ad_outcomes add constraint ad_outcomes_reason_check
      check (reason is null
             or reason in ('do_not_message', 'stopped', 'not_from_ad', 'sending_off', 'gulf_off', 'no_meta_event',
                           'blocked_event', 'switched_off', 'licence', 'no_consent')
             or reason ~ '^meta_[0-9a-z_]{1,50}$');
  end if;
end
$m0$;

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create temp table fx_j (k text primary key, j jsonb);
grant all on fx_j to public;
create function pg_temp.v(p_k text) returns uuid language sql as $$ select v from fx where k = p_k $$;
grant execute on function pg_temp.v(text) to public;
create function pg_temp.org() returns uuid language sql as $$ select pg_temp.v('org') $$;
grant execute on function pg_temp.org() to public;
create function pg_temp.as_user(p_uid text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function pg_temp.as_user(text) to public;

insert into auth.users (id, email) values
  ('a2300000-0000-4000-8000-00000000000a', 'e23.a@staff.synapse.invalid'),
  ('a2300000-0000-4000-8000-0000000000a1', 'e23.recep@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Meta value A', '[{"name":"Main","code":"MV"}]'::jsonb,
  'a2300000-0000-4000-8000-00000000000a', 'Owner A', 'e23.a');
reset request.jwt.claims;
update public.organizations set settings = coalesce(settings, '{}'::jsonb) || '{"country":"EG"}'::jsonb, timezone = 'Africa/Cairo'
 where id = pg_temp.org();
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.org(), 'a2300000-0000-4000-8000-0000000000a1',
       (select r.id from public.roles r where r.org_id = pg_temp.org() and r.key = 'receptionist'), 'Reception', 'e23.recep';
update public.ad_settings set mode = 'sample', state = 'connected', dataset_id = '000000000000005', send_outcomes = true,
       test_mode = false, blocked_events = '' where org_id = pg_temp.org();
insert into fx select 'branch', id from public.branches where org_id = pg_temp.org() order by created_at limit 1;
insert into fx select 'owner', m.id from public.members m join public.roles r on r.id = m.role_id
  where m.org_id = pg_temp.org() and r.key = 'owner' limit 1;
insert into fx select 'cash', id from public.payment_methods where org_id = pg_temp.org() and code = 'cash';
insert into fx values ('dept', gen_random_uuid()), ('doc', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.v('dept'), pg_temp.org(), 'Department');
insert into public.doctors (id, org_id, name, department_id) values (pg_temp.v('doc'), pg_temp.org(), 'Doctor', pg_temp.v('dept'));

create function pg_temp.p(p_key text) returns uuid language sql as $$ select public._uuid_v5(pg_temp.org()::text || 'o23|' || p_key) $$;
grant execute on function pg_temp.p(text) to public;
-- key, number, has an ad touch, do not message
create temp table o23 (key text primary key, n int, ad boolean, dnm boolean);
insert into o23 values ('W1', 1, false, false), ('W2', 2, false, false), ('W3', 3, false, false), ('W4', 4, false, true),
  ('A1', 5, true, false), ('W5', 6, false, false), ('W6', 7, false, false), ('W7', 8, false, false), ('W8', 9, false, false),
  ('W9', 10, false, false);
insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle, created_at, first_branch_id, do_not_message)
select pg_temp.p(o.key), pg_temp.org(), 'O23-' || o.key, 'Value person ' || o.key, '+2010000230' || lpad(o.n::text, 2, '0'),
       'walk_in', 'active', now() - interval '3 days', pg_temp.v('branch'), o.dnm
  from o23 o;
insert into public.ad_touches (id, org_id, contact_id, channel, ad_id, click_id, headline, source_type, touched_at, created_at)
select public._uuid_v5(pg_temp.org()::text || 'o23|touch|' || o.key), pg_temp.org(), pg_temp.p(o.key), 'whatsapp', '9300023',
       'SAMPLE-CLID-O23-' || o.key, 'Offer headline', 'ad', now() - interval '2 days', now() - interval '2 days'
  from o23 o where o.ad;
update public.contacts c set first_touch_id = public._uuid_v5(pg_temp.org()::text || 'o23|touch|' || o.key)
  from o23 o where c.id = pg_temp.p(o.key) and o.ad;
create function pg_temp.book(p_key text, p_n text) returns void language sql as $$
  insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status,
                                   booking_mode, created_at)
  values (public._uuid_v5(pg_temp.org()::text || 'o23|appt|' || p_key || p_n), pg_temp.org(), pg_temp.v('branch'),
          pg_temp.v('doc'), pg_temp.p(p_key), 'new', 'whatsapp', current_date, '10:00', '10:15', 'booked',
          'fixed_time', now() - interval '1 day' + make_interval(mins => ascii(p_n))) $$;
create function pg_temp.pay(p_key text, p_kind text, p_minor bigint) returns void language sql as $$
  insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id, payment_method_id,
                               amount_minor, currency, received_by, paid_at, created_at)
  values (gen_random_uuid(), pg_temp.org(), 'O23-Z-R' || lpad((abs(hashtext(p_key || p_minor)) % 1000000)::text, 6, '0'),
          gen_random_uuid(), p_kind, pg_temp.p(p_key), pg_temp.v('branch'), pg_temp.v('cash'), p_minor, 'EGP',
          pg_temp.v('owner'), now() - interval '2 hours', now() - interval '2 hours') $$;
create function pg_temp.o(p_key text) returns text language sql as $$
  select coalesce(string_agg(kind || ':' || state || ':' || coalesce(reason, '-') || ':' || action_source, ' '
                             order by kind, created_at), '-')
    from public.ad_outcomes where contact_id = pg_temp.p(p_key) $$;
create function pg_temp.share(p_key text, p_on boolean) returns timestamptz language sql as $$
  select public.merge_contact(pg_temp.p(p_key), 'PATCH', jsonb_build_object('ads_share', p_on), now()) $$;
grant execute on function pg_temp.share(text, boolean), pg_temp.o(text) to public;

-- (1) "Share with Meta": default, the owner turns it off from a PC, a receptionist cannot.
select is((select count(*)::int from public.contacts where org_id = pg_temp.org() and ads_share), 10,
  '1.1 every patient shares by default (contacts.ads_share default true)');
set local role authenticated;
select pg_temp.as_user('a2300000-0000-4000-8000-0000000000a1');
select throws_ok($$select pg_temp.share('W2', false)$$, 'P0001', 'not_allowed', '1.2 a receptionist cannot change it');
select pg_temp.as_user('a2300000-0000-4000-8000-00000000000a');
select lives_ok($$select pg_temp.share('W2', false)$$, '1.3 the owner turns it off from a PC (merge_contact route)');
reset role;
reset request.jwt.claims;
select is((select c.ads_share::text || ' ' || (c.ads_share_by = pg_temp.v('owner'))::text || ' '
                  || (select count(*) from public.audit_log a where a.entity_id = c.id and a.action = 'consent_changed'
                        and a.diff ->> 'kind' = 'ads_share' and a.diff ->> 'to' = 'false')
             from public.contacts c where c.id = pg_temp.p('W2')),
  'false true 1', '1.4 who and when are kept, with one audit row');

-- (2) Outcomes for every patient.
select pg_temp.book('W1', 'a');
select pg_temp.book('W1', 'b');
select pg_temp.pay('W1', 'deposit', 30000);
select pg_temp.book('W2', 'a');
select pg_temp.pay('W2', 'deposit', 40000);
select pg_temp.book('W3', 'a');
select pg_temp.book('W4', 'a');
select pg_temp.book('A1', 'a');
select is(pg_temp.o('W1'), 'booked:waiting:-:physical_store paid:waiting:-:physical_store',
  '2.1 a walk-in: the first booking ever and each payment > 0, as offline events (refunds and opening balances: test 018)');
select is((select string_agg(event_name || coalesce(' ' || value_minor || ' ' || currency, ''), ',' order by kind)
             from public.ad_outcomes where contact_id = pg_temp.p('W1')), 'Schedule,Purchase 30000 EGP',
  '2.2 Schedule for the booking, Purchase with value and currency for the payment');
select is(pg_temp.o('W2'), '-', '2.3 "Share with Meta" off: nothing is queued at all');
select is(pg_temp.o('W4'), 'booked:skipped:do_not_message:physical_store', '2.4 "do not message" is still never sent');
select is(pg_temp.o('A1'), 'booked:waiting:-:business_messaging',
  '2.5 a person from an ad keeps 018''s business-messaging path');
select is((select source_key from public.ad_outcomes where contact_id = pg_temp.p('W1') and kind = 'booked'),
  'store:' || public._uuid_v5(pg_temp.org()::text || 'o23|appt|W1a')::text,
  '2.6 the stable id comes from the clinic''s own record (the booking)');

-- Turning it off cancels what waits (a state change, never a delete).
set local role authenticated;
select pg_temp.as_user('a2300000-0000-4000-8000-00000000000a');
select pg_temp.share('W3', false);
reset role;
reset request.jwt.claims;
select is(pg_temp.o('W3'), 'booked:skipped:no_consent:physical_store',
  '1.5 the person''s waiting outcomes become skipped / no_consent, the row stays');

-- Merge: survivor keeps it off if either was off; two offline bookings merge without a clash.
select pg_temp.book('W6', 'a');
select pg_temp.book('W7', 'a');
select pg_temp.book('W8', 'a');
update public.contacts set ads_share = false where id = pg_temp.p('W5');
set local role authenticated;
select pg_temp.as_user('a2300000-0000-4000-8000-00000000000a');
select lives_ok(format($q$select public.merge_contacts(%L, %L, %L, '{}'::jsonb, 'test', now())$q$,
    public._uuid_v5('merge' || least(pg_temp.p('W6'), pg_temp.p('W5'))::text || greatest(pg_temp.p('W6'), pg_temp.p('W5'))::text),
    pg_temp.p('W6'), pg_temp.p('W5')), '1.6 a file with sharing off is merged into one with it on');
select lives_ok(format($q$select public.merge_contacts(%L, %L, %L, '{}'::jsonb, 'test', now())$q$,
    public._uuid_v5('merge' || least(pg_temp.p('W7'), pg_temp.p('W8'))::text || greatest(pg_temp.p('W7'), pg_temp.p('W8'))::text),
    pg_temp.p('W7'), pg_temp.p('W8')), '1.7 two files with offline bookings are merged');
reset role;
reset request.jwt.claims;
-- The survivor of a merge is the older file (created_at ties are settled by id), so read whichever of the two stayed.
select is((select c.ads_share::text || ' ' || coalesce((select string_agg(o.kind || ':' || o.state || ':' || coalesce(o.reason, '-') || ':' || o.action_source,
                                                                        ' ' order by o.kind, o.created_at)
                                                         from public.ad_outcomes o where o.contact_id = c.id), '-')
             from public.contacts c
            where c.id = coalesce((select merged_into_id from public.contacts where id = pg_temp.p('W6')), pg_temp.p('W6'))),
  'false booked:skipped:no_consent:physical_store', '1.8 the survivor keeps sharing off and its waiting outcome stops');
select is((select count(*) || '/' || count(distinct contact_id) || '/' || count(distinct source_key)
             from public.ad_outcomes where contact_id in (pg_temp.p('W7'), pg_temp.p('W8')) and state = 'waiting'),
  '2/1/2', '1.9 each offline booking keeps its own key after a merge (both on the survivor)');

-- The sender's claim: "Share with Meta" turned off between queue and send skips it; the event Meta receives.
select pg_temp.book('W9', 'a');
update public.contacts set ads_share = false where id = pg_temp.p('W9');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx_j select 'claim', coalesce(jsonb_agg(to_jsonb(c)), '[]'::jsonb) from public.ads_claim_outcomes(500) c
 where c.org_id = pg_temp.org();
reset request.jwt.claims;
select is(pg_temp.o('W9'), 'booked:skipped:no_consent:physical_store', '2.7 the send-time guard checks the switch again');
create temp table ev as
  select e from fx_j, jsonb_array_elements(j) c, jsonb_array_elements(c -> 'events') e
   where fx_j.k = 'claim' and e ->> 'action_source' = 'physical_store';
select is((select count(*)::int from ev), 4, '2.8 the waiting offline events are claimed (W1 twice, W7 twice)');
select is((select string_agg(distinct kk, ',' order by kk) from ev, jsonb_object_keys(e) kk),
  'action_source,custom_data,event_id,event_name,event_time,user_data',
  '2.9 an offline event has only the allowed keys (no messaging channel)');
select is((select string_agg(distinct kk, ',' order by kk) from ev, jsonb_object_keys(e -> 'user_data') kk),
  'country,external_id,ph', '2.10 user data: hashed phone, hashed person id, hashed country only');
select ok((select bool_and((e #>> '{user_data,ph,0}') ~ '^[0-9a-f]{64}$'
                           and e #>> '{user_data,country,0}' = encode(extensions.digest('eg', 'sha256'), 'hex')
                           and (e #>> '{user_data,external_id,0}') ~ '^[0-9a-f]{64}$')
                  and bool_or(e #>> '{user_data,ph,0}' = encode(extensions.digest('201000023001', 'sha256'), 'hex')
                              and e #>> '{user_data,external_id,0}'
                                  = encode(extensions.digest(pg_temp.p('W1')::text, 'sha256'), 'hex'))
             from ev),
  '2.11 every customer field is SHA-256: the phone''s digits, the person''s id, the clinic''s country');
select ok((select not (string_agg(e::text, ' ') ~* '(Value person|\+20100002|201000023|Offer headline|Doctor|Department|SAMPLE-CLID)')
             from ev),
  '2.12 no name, plain phone, click id, headline, doctor, service or note in what is sent');
select is((select string_agg((e -> 'custom_data')::text, ',') from ev where e ? 'custom_data'),
  '{"value": 300.00, "currency": "EGP"}', '2.13 only the payment carries value and currency');

-- (3) The minute no longer sends; the night makes one Edge call.
delete from public.engine_calls where name in ('ads_send', 'nightly');
select public.growth_tick();
select is((select count(*)::int from public.engine_calls where name = 'ads_send'), 0,
  '3.1 growth_tick no longer wakes meta-ads send, even with outcomes waiting');
delete from public.engine_calls where at = now();
select public.growth_nightly();
select is((select string_agg(name, ',') from public.engine_calls where at = now() and name in
            ('nightly', 'spend_reconcile', 'ads_pull', 'wa_health', 'ads_send')),
  'nightly', '3.2 growth_nightly makes exactly one Edge call: meta-ads nightly');

select * from finish();
rollback;
