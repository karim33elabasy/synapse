-- specs/019 server contract, tests (few, by the owner's instruction): 1 "earned you" (T014, against M3
-- 20270105100200_growth_earned and the sample seeds), 2 dashboard, funnel and flows (T020/T024/T028, M4), 3 alerts and
-- suggestions (T033/T037, M5-M8, on a second clinic with sample_alerts.sql), 4 weekly report (T040, M9), 5 visibility
-- and isolation (against M1 20270105100000_growth_tables, M2 20270105100100_growth_marks and the audit actions of
-- 20270105100110_growth_audit_actions). Groups 1-4 are added by their tasks; this file holds group 5 and the shared
-- setup: a throwaway sample clinic A with the 018 sample people and the 019 growth sample (loaded by
-- tool/pgtap_wrap.py's include lines), and clinic B.
-- Run with tool/pgtap_wrap.py through the Supabase MCP (nothing is kept). Phone numbers are fake.
begin;
select plan(40);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.v(p_k text) returns uuid language sql as $$ select v from fx where k = p_k $$;
grant execute on function pg_temp.v(text) to public;
create function pg_temp.org() returns uuid language sql as $$ select pg_temp.v('orgA') $$;
grant execute on function pg_temp.org() to public;
create function pg_temp.as_user(p_uid text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function pg_temp.as_user(text) to public;

insert into auth.users (id, email) values
  ('a1900000-0000-4000-8000-00000000000a', 'e19.a@staff.synapse.invalid'),
  ('b1900000-0000-4000-8000-00000000000b', 'e19.b@staff.synapse.invalid'),
  ('a1900000-0000-4000-8000-0000000000a1', 'e19.recep@staff.synapse.invalid'),
  ('a1900000-0000-4000-8000-0000000000a2', 'e19.doctor@staff.synapse.invalid'),
  ('a1900000-0000-4000-8000-0000000000a3', 'e19.acct@staff.synapse.invalid'),
  ('a1900000-0000-4000-8000-0000000000a4', 'e19.mgr@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Growth A', '[{"name":"Main","code":"GA"}]'::jsonb,
  'a1900000-0000-4000-8000-00000000000a', 'Owner A', 'e19.a');
insert into fx select 'orgB', public.create_clinic('Growth B', '[{"name":"Main","code":"GB"}]'::jsonb,
  'b1900000-0000-4000-8000-00000000000b', 'Owner B', 'e19.b');
reset request.jwt.claims;
update public.organizations set settings = coalesce(settings, '{}'::jsonb) || '{"country":"EG"}'::jsonb,
       timezone = 'Africa/Cairo', currency = 'EGP'
 where id in (select v from fx where k in ('orgA', 'orgB'));

-- Staff of clinic A on the four system roles; the branch manager is given reports.growth by the owner.
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.org(), u.uid::uuid, (select r.id from public.roles r where r.org_id = pg_temp.org() and r.key = u.role_key),
       'Staff ' || u.role_key, 'e19.' || replace(u.role_key, '_', '-')
  from (values ('a1900000-0000-4000-8000-0000000000a1', 'receptionist'),
               ('a1900000-0000-4000-8000-0000000000a2', 'doctor'),
               ('a1900000-0000-4000-8000-0000000000a3', 'accountant'),
               ('a1900000-0000-4000-8000-0000000000a4', 'branch_manager')) as u(uid, role_key);
update public.roles set permissions = permissions || '{"reports.growth": true}'::jsonb
 where org_id = pg_temp.org() and key = 'branch_manager';
insert into fx select 'owner', id from public.members where org_id = pg_temp.org() and user_id = 'a1900000-0000-4000-8000-00000000000a';

-- Clinic A is a sample clinic: the recorded sample account (no spend needed here), the 018 people, the 019 sample.
select public.ads_connect_sample(pg_temp.org(), 'base',
  '[{"meta_account_id": "000000000000019", "name": "Sample clinic ads", "currency": "EGP", "timezone_name": "Africa/Cairo", "meta_status": 1}]'::jsonb,
  '000000000000005', 'Sample clinic WhatsApp events');
--@include supabase/seed/ad_sample/sample_people.sql org=pg_temp.org()
--@include supabase/seed/growth_sample/sample_flows.sql org=pg_temp.org()

-- Server-prepared Growth rows of clinic A (the jobs of M3-M9 write these; here by hand).
insert into fx values ('conn', gen_random_uuid()), ('alert_ad', gen_random_uuid()), ('alert_late', gen_random_uuid());
insert into public.channel_connections (id, org_id, channel, phone_number_id, status, created_at)
values (pg_temp.v('conn'), pg_temp.org(), 'whatsapp', '900000000000191', 'connected', now());
insert into public.wa_quality_readings (org_id, connection_id, quality, quality_raw, source)
values (pg_temp.org(), pg_temp.v('conn'), 'high', 'GREEN', 'sample');
insert into public.growth_months (id, org_id, month, kind, part, amount_minor, people) values
  (public._uuid_v5(pg_temp.org()::text || '2026-10-01' || 'earned' || 'ads'), pg_temp.org(), '2026-10-01', 'earned', 'ads', 2550000, 18),
  (public._uuid_v5(pg_temp.org()::text || '2026-10-01' || 'counts' || 'leads'), pg_temp.org(), '2026-10-01', 'counts', 'leads', null, 37);
insert into public.growth_alerts (id, org_id, kind, audience, subject_key, subject_label, opened_day, last_seen_day) values
  (pg_temp.v('alert_ad'), pg_temp.org(), 'ad_no_result', 'money_ads', '120000000000108', 'Before and after', '2026-11-24', '2026-11-24'),
  (pg_temp.v('alert_late'), pg_temp.org(), 'late_messages', 'growth', 'clinic', null, '2026-11-24', '2026-11-24');
insert into public.growth_weekly_reports (id, org_id, week_start, week_end, state)
values (public._uuid_v5(pg_temp.org()::text || 'weekly' || '2026-11-07'), pg_temp.org(), '2026-11-07', '2026-11-13', 'ready');
insert into public.growth_suggestion_marks (id, org_id, rule_key, mark, until, created_by)
values (gen_random_uuid(), pg_temp.org(), 'recall_not_booked', 'not_now', now() + interval '14 days', pg_temp.v('owner'));

-- A reader: what of clinic A's Growth rows the signed-in member sees, as
-- earned months / count months / money alerts / growth alerts / weekly reports / marks / settings.
create function pg_temp.growth_rows(p_org uuid) returns text language sql as $$
  select concat_ws('/',
    (select count(*) from public.growth_months where org_id = p_org and kind = 'earned'),
    (select count(*) from public.growth_months where org_id = p_org and kind = 'counts'),
    (select count(*) from public.growth_alerts where org_id = p_org and audience = 'money_ads'),
    (select count(*) from public.growth_alerts where org_id = p_org and audience = 'growth'),
    (select count(*) from public.growth_weekly_reports where org_id = p_org),
    (select count(*) from public.growth_suggestion_marks where org_id = p_org),
    (select count(*) from public.growth_settings where org_id = p_org)) $$;
grant execute on function pg_temp.growth_rows(uuid) to public;
create function pg_temp.flow(p_key text) returns uuid language sql as $$
  select id from public.flows where org_id = pg_temp.org() and key = p_key $$;
grant execute on function pg_temp.flow(text) to public;
create function pg_temp.person(p_seed text, p_key text) returns uuid language sql as $$
  select public._uuid_v5(pg_temp.org()::text || p_seed || '|' || p_key) $$;
grant execute on function pg_temp.person(text, text) to public;

-- (5) Visibility and isolation.
select is((select group_key || '/' || array_to_string(requires, ',') from public.permission_catalogue() where key = 'reports.growth'),
  'reports/inbox.view,automation.view', '5.1 reports.growth is in the catalogue (Reports group) and needs Inbox and Automation');
select is((select count(*)::int from public.roles where key in ('owner', 'synapse_team') and not (permissions ? 'reports.growth')),
  0, '5.2 every owner and Synapse team role holds it (template and backfill)');
select is((select id from public.growth_settings where org_id = pg_temp.org()), public._uuid_v5(pg_temp.org()::text || 'growth_settings'),
  '5.3 create_clinic makes the growth settings row with the id every device computes');
select is((select week_start || ' ' || start_date from public.growth_settings where org_id = pg_temp.org())
          || ' ' || (public.growth_thresholds(pg_temp.org()) ->> 'msg_min_sent'),
  '6 2026-09-01 40', '5.4 the week starts on Saturday; the sample''s start date; the default thresholds');
select is((select string_agg(key || '=' || report_group || '/' || state, ',' order by key) from public.flows where org_id = pg_temp.org()),
  'sample_crown_after_rc=next_treatment/active,sample_race_72h=new_leads/active,sample_recall_6m=bring_back/active,sample_reminders=care/paused',
  '5.5 the growth sample''s four flows, their report groups (as their rules suggest) and states');
select is((select string_agg(distinct r.report_group || ':' || r.in_reports, ',' order by r.report_group || ':' || r.in_reports)
             from public.flow_runs r where r.org_id = pg_temp.org()),
  'bring_back:true,care:true,new_leads:false,new_leads:true,next_treatment:true',
  '5.6 each run took its flow''s group at entry; real runs of the last 200 days are in reports, the test run is not');

insert into fx select 'mine', gen_random_uuid();
set local role authenticated;
select pg_temp.as_user('a1900000-0000-4000-8000-00000000000a');
select throws_ok(format($q$select public.save_role(%L, 'Growth reader', array['reports.view', 'reports.growth'], '{}'::jsonb)$q$,
    pg_temp.v('mine')),
  'P0001', 'growth_needs_inbox_automation', '5.7 save_role refuses reports.growth without inbox.view and automation.view');
select lives_ok(format($q$select public.save_role(%L, 'Growth reader', array['reports.view', 'reports.growth', 'inbox.view',
    'automation.view'], '{}'::jsonb)$q$, pg_temp.v('mine')),
  '5.8 and accepts it with them (any custom role may hold it)');
insert into fx select 'copy', (public.copy_role(pg_temp.v('mine'), gen_random_uuid(), 'Growth reader copy') ->> 'id')::uuid;
select ok((select permissions ? 'reports.growth' from public.roles where id = pg_temp.v('copy')),
  '5.9 a copy of a role with the three keeps reports.growth');
select is(pg_temp.growth_rows(pg_temp.org()), '1/1/1/1/1/1/1', '5.10 the owner reads every Growth row of the clinic');
select throws_ok($$select count(*) from public.wa_quality_readings$$, '42501', null,
  '5.11 the number''s readings are server only');

select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a1');
select is(pg_temp.growth_rows(pg_temp.org()), '0/0/0/0/0/0/1', '5.12 a receptionist reads only the growth settings');
select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a2');
select is(pg_temp.growth_rows(pg_temp.org()), '0/0/0/0/0/0/1', '5.13 a doctor reads only the growth settings');
select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a3');
select is(pg_temp.growth_rows(pg_temp.org()), '0/0/0/0/0/0/1', '5.14 an accountant reads only the growth settings');
select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a4');
select is(pg_temp.growth_rows(pg_temp.org()), '0/1/0/1/0/1/1',
  '5.15 a branch manager with reports.growth reads counts, growth alerts and marks, never earned months, ad alerts or weekly reports');
select pg_temp.as_user('b1900000-0000-4000-8000-00000000000b');
select is(pg_temp.growth_rows(pg_temp.org()), '0/0/0/0/0/0/0', '5.16 the owner of clinic B reads none of clinic A''s Growth rows');
select is((select count(*)::int from public.growth_settings where org_id = pg_temp.v('orgB')), 1,
  '5.17 and reads its own settings row');

-- merge_row: the server's tables are refused; milestone columns are never taken from a device.
select pg_temp.as_user('a1900000-0000-4000-8000-00000000000a');
select throws_ok(format($q$select public.merge_row('growth_months', %L, 'PATCH', '{"amount_minor": 1}'::jsonb, now())$q$,
    public._uuid_v5(pg_temp.org()::text || '2026-10-01' || 'earned' || 'ads')),
  'P0001', 'server_only', '5.18 merge_row refuses the prepared months');
select throws_ok(format($q$select public.merge_row('growth_weekly_reports', %L, 'PATCH', '{"state": "ready"}'::jsonb, now())$q$,
    public._uuid_v5(pg_temp.org()::text || 'weekly' || '2026-11-07')),
  'P0001', 'server_only', '5.19 merge_row refuses the weekly reports');
select throws_ok(format($q$select public.merge_row('growth_settings', %L, 'PATCH', '{"week_start": 1}'::jsonb, now())$q$,
    public._uuid_v5(pg_temp.org()::text || 'growth_settings')),
  'P0001', 'server_only', '5.20 merge_row refuses the growth settings (console only)');
select throws_ok(format($q$select public.merge_row('growth_alerts', %L, 'PATCH', '{"closed_at": "2026-11-25T00:00:00Z"}'::jsonb, now())$q$,
    pg_temp.v('alert_late')),
  'P0001', 'server_only', '5.21 merge_row refuses any alert column but hidden_until');
select lives_ok(format($q$select public.merge_row('contacts', %L, 'PATCH',
    '{"talked_at": "2020-01-01T00:00:00Z", "ready_at": "2020-01-01T00:00:00Z", "needs_completion": false}'::jsonb, now())$q$,
    pg_temp.person('ad_sample', 'P01')), '5.22 a contact patch carrying milestone columns is accepted for its own columns');
select is((select (talked_at > '2026-01-01' and ready_at > '2026-01-01') from public.contacts where id = pg_temp.person('ad_sample', 'P01')),
  true, '5.23 and the milestones keep the server''s values');

-- The device routes.
select lives_ok(format($q$select public.merge_row('growth_alerts', %L, 'PATCH',
    jsonb_build_object('hidden_until', now() + interval '30 days'), now())$q$, pg_temp.v('alert_ad')),
  '5.24 the owner hides an ad alert');
select ok((select hidden_until <= now() + interval '7 days 1 minute' and hidden_by = pg_temp.v('owner')
             from public.growth_alerts where id = pg_temp.v('alert_ad')),
  '5.25 for at most the clinic''s hide_alert_days (7), with who hid it');
select lives_ok(format($q$select public.merge_row('opportunities', %L, 'PATCH', '{"lost_reason_code": "fear"}'::jsonb, now())$q$,
    pg_temp.person('growth_sample', 'journey|P11')), '5.26 the lost reason of a lost journey is written (patients.edit)');
select is((select lost_reason_code || '/' || coalesce(lost_reason, '') from public.opportunities
            where id = pg_temp.person('growth_sample', 'journey|P11')),
  'fear/Said it is too expensive for now', '5.27 the old free text stays as the note');
select throws_ok(format($q$select public.merge_row('opportunities', %L, 'PATCH', '{"lost_reason_code": "brave"}'::jsonb, now())$q$,
    pg_temp.person('growth_sample', 'journey|P11')),
  'P0001', 'invalid_value', '5.28 a reason outside the nine is refused');
select lives_ok(format($q$select public.merge_row('flows', %L, 'PATCH', '{"report_group": "bring_back"}'::jsonb, now())$q$,
    pg_temp.flow('sample_reminders')), '5.29 the owner changes a flow''s report group (automation.manage)');
select is((select f.report_group || '/' || (f.report_group_by = pg_temp.v('owner'))::text
                  || '/' || (select string_agg(distinct r.report_group, ',') from public.flow_runs r where r.flow_id = f.id)
             from public.flows f where f.id = pg_temp.flow('sample_reminders')),
  'bring_back/true/care', '5.30 the flow keeps who set it; its past runs keep the group they entered with (Q15)');

select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a4');
insert into fx values ('task1', gen_random_uuid()), ('task2', gen_random_uuid());
select lives_ok(format($q$select public.merge_row('flow_tasks', %L, 'PUT', jsonb_build_object('org_id', %L, 'contact_id', %L,
    'kind', 'call', 'status', 'open', 'suggestion_key', 'recall_not_booked', 'title_en', 'Call about the recall'), now())$q$,
    pg_temp.v('task1'), pg_temp.org(), pg_temp.person('growth_sample', 'E03')),
  '5.31 a reports.growth member makes a suggestion call task offline');
select lives_ok(format($q$select public.merge_row('flow_tasks', %L, 'PUT', jsonb_build_object('org_id', %L, 'contact_id', %L,
    'kind', 'call', 'status', 'open', 'suggestion_key', 'recall_not_booked', 'title_en', 'Call about the recall'), now())$q$,
    pg_temp.v('task2'), pg_temp.org(), pg_temp.person('growth_sample', 'E03')),
  '5.32 a second PC''s task for the same person and suggestion is accepted without an error');
select is((select count(*)::int from public.flow_tasks where org_id = pg_temp.org() and suggestion_key = 'recall_not_booked'
             and status = 'open'), 1, '5.33 and only one open task exists for that person and suggestion');
select lives_ok(format($q$select public.merge_row('growth_suggestion_marks', %L, 'PUT', jsonb_build_object('org_id', %L,
    'rule_key', 'change_message', 'subject_key', '', 'mark', 'done', 'created_by', %L), now())$q$,
    gen_random_uuid(), pg_temp.org(), (select id from public.members where user_id = 'a1900000-0000-4000-8000-0000000000a4')),
  '5.34 a reports.growth member marks a suggestion done');
select throws_ok(format($q$select public.merge_row('growth_suggestion_marks', %L, 'PUT', jsonb_build_object('org_id', %L,
    'rule_key', 'weak_ad', 'subject_key', '120000000000108', 'mark', 'done', 'created_by', %L), now())$q$,
    gen_random_uuid(), pg_temp.org(), (select id from public.members where user_id = 'a1900000-0000-4000-8000-0000000000a4')),
  'P0001', 'not_allowed', '5.35 but not the weak-ad suggestion (reports.money_ads)');
select throws_ok(format($q$select public.merge_row('growth_alerts', %L, 'PATCH', jsonb_build_object('hidden_until', now()), now())$q$,
    pg_temp.v('alert_ad')),
  'P0001', 'not_allowed', '5.36 nor hide an ad alert');

select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a1');
select throws_ok(format($q$select public.merge_row('growth_alerts', %L, 'PATCH', jsonb_build_object('hidden_until', now()), now())$q$,
    pg_temp.v('alert_late')),
  'P0001', 'not_allowed', '5.37 a receptionist cannot hide a growth alert');
select throws_ok(format($q$select public.merge_row('flow_tasks', %L, 'PUT', jsonb_build_object('org_id', %L, 'contact_id', %L,
    'kind', 'call', 'status', 'open', 'suggestion_key', 'recall_not_booked'), now())$q$,
    gen_random_uuid(), pg_temp.org(), pg_temp.person('growth_sample', 'E04')),
  'P0001', 'not_allowed', '5.38 nor make suggestion call tasks');
select throws_ok(format($q$select public.merge_row('flows', %L, 'PATCH', '{"report_group": "new_leads"}'::jsonb, now())$q$,
    pg_temp.flow('sample_reminders')),
  'P0001', 'not_allowed', '5.39 nor change a report group');
reset role;
reset request.jwt.claims;

select is((select count(*)::int from public.audit_log where org_id = pg_temp.org()
            and action in ('growth_alert_hidden', 'journey_lost_reason', 'flow_report_group_set', 'growth_tasks_made',
                           'growth_suggestion_marked')), 5,
  '5.40 each route wrote its audit row (hide, lost reason, report group, one per press of call tasks, mark)');

select * from finish();
rollback;
