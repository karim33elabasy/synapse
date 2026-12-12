-- specs/019 server contract, tests (few, by the owner's instruction): 1 "earned you" (T014, against M3
-- 20270105100200_growth_earned and the sample seeds), 2 dashboard, funnel and flows (T020/T024/T028, M4), 3 alerts and
-- suggestions (T033/T037, M5-M8, on a second clinic with sample_alerts.sql), 4 weekly report (T040, M9), 5 visibility
-- and isolation (against M1 20270105100000_growth_tables, M2 20270105100100_growth_marks and the audit actions of
-- 20270105100110_growth_audit_actions); group 3 also holds the suggestions (3.31-3.66, M8) and group 4 the weekly
-- report (M9), both at the end of the file, and group 6 the console's actions (M10); the review fixes of
-- 20270120100000_review_fixes are checked in groups 3 and 6 (3.33b, 3.56b-c, 3.58b, 3.63b, 3.66b-e, 6.1-6.6). The shared setup: a throwaway sample clinic A with the 018 sample people and the 019 growth sample (loaded by
-- tool/pgtap_wrap.py's include lines), and clinic B.
-- Run with tool/pgtap_wrap.py through the Supabase MCP (nothing is kept). Phone numbers are fake.
begin;
select plan(193);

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
values (public._uuid_v5(pg_temp.org()::text || 'weekly' || '2026-10-31'), pg_temp.org(), '2026-10-31', '2026-11-06', 'ready');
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

-- (1) "Synapse earned you" (T014, against M3 20270105100200_growth_earned): the sample's spend as the pull saves it
-- (018's recorded month, as 018's test builds it), then growth_earned against specs/019-reports/fixtures/
-- expected_growth.json, the cases of spec US1, growth_prepare_months, and the SC-003 property check.
create function pg_temp.sample(p_from int, p_to int) returns jsonb language sql as $f$
  select jsonb_agg(jsonb_build_object('campaign_id', a.c, 'campaign_name', a.cn, 'adset_id', a.s, 'adset_name', a.sn,
    'ad_id', a.id, 'ad_name', case when a.id = '120000000000104' and d >= 20 then 'Family plan v2' else a.n end,
    'day', make_date(2026, 10, d)::text, 'spend_minor', a.sp,
    'meta_conversations', case when d = 10 then a.cv end, 'impressions', 1000, 'clicks', 20))
  from generate_series(p_from, p_to) d,
   (values ('120000000000001', 'New patients', '120000000000011', 'Cairo 25-55', '120000000000101', 'First visit offer', 10000, 12),
           ('120000000000001', 'New patients', '120000000000011', 'Cairo 25-55', '120000000000102', 'Clinic tour video', 5000, 6),
           ('120000000000001', 'New patients', '120000000000012', 'Giza 30-60', '120000000000103', 'Price list', 4050, 5),
           ('120000000000002', 'Treatment plans', '120000000000013', 'Parents', '120000000000104', 'Family plan', 6000, 6),
           ('120000000000002', 'Treatment plans', '120000000000013', 'Parents', '120000000000105', 'Payment plan', 3000, 3),
           ('120000000000002', 'Treatment plans', '120000000000014', 'Adults', '120000000000106', 'Evening hours', 8000, 4),
           ('120000000000003', 'Seasonal', '120000000000015', 'All Cairo', '120000000000107', '50% off checkup', 7000, 8),
           ('120000000000003', 'Seasonal', '120000000000015', 'All Cairo', '120000000000108', 'Before and after', 2000, null))
     a(c, cn, s, sn, id, n, sp, cv)
  where not (a.id = '120000000000106' and d > 25)
$f$;
insert into fx select 'acc', id from public.ad_accounts where org_id = pg_temp.org() and meta_account_id = '000000000000019';
insert into fx select 'run', public.ads_pull_start(pg_temp.v('acc'), 'first', date '2026-10-01', date '2026-10-31');
select public.ads_pull_save(pg_temp.v('run'), pg_temp.sample(1, 31), '{120000000000106}', 3);

-- The figures in the sheet's order: ads, flows_new, brought_back (amount, people), total (amount, people), ad spend,
-- message µUSD, message cost, after spend.
create function pg_temp.fig(e jsonb) returns text language sql as $$
  select concat_ws(',', e #>> '{parts,ads,amount_minor}', e #>> '{parts,ads,people}',
    e #>> '{parts,flows_new,amount_minor}', e #>> '{parts,flows_new,people}',
    e #>> '{parts,brought_back,amount_minor}', e #>> '{parts,brought_back,people}',
    e #>> '{total,amount_minor}', e #>> '{total,people}', coalesce(e ->> 'spend_ads_minor', 'n'),
    e ->> 'message_usd_micro', coalesce(e ->> 'message_cost_minor', 'n'), coalesce(e ->> 'after_spend_minor', 'n')) $$;
create function pg_temp.codes(e jsonb, p_part text) returns text language sql as $$
  select coalesce(string_agg(substr(pe ->> 'code', 5), ',' order by pe ->> 'code'), '')
    from jsonb_array_elements(e -> 'people') pe where (pe -> 'parts' ->> p_part)::bigint > 0 $$;
-- A person's counted and uncounted money over the whole sample (09-01 → 11-25): kind:amount:part:source[:also].
create function pg_temp.money(p_seed text, p_key text) returns text language sql as $$
  select string_agg(g.kind || ':' || g.amount_minor || ':' || coalesce(g.part, '-') || ':' || coalesce(g.source_label, '-')
                    || coalesce(':' || (select string_agg(a ->> 'name_en', '+') from jsonb_array_elements(g.also) a), ''),
                    ' ' order by g.paid_at)
    from public.growth_attributed_payments(pg_temp.org(), date '2026-09-01', date '2026-11-25') g
   where g.contact_id = pg_temp.person(p_seed, p_key) $$;
create temp table fx_e (k text primary key, j jsonb);
grant all on fx_e to public;
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx_e select 'oct', public.growth_earned(pg_temp.org(), date '2026-10-01', date '2026-10-31', null, true);
insert into fx_e select 'nov', public.growth_earned(pg_temp.org(), date '2026-11-01', date '2026-11-25');
insert into fx_e select 'since', public.growth_earned(pg_temp.org(), date '2026-09-01', date '2026-11-25');
insert into fx_e select 'w1107', public.growth_earned(pg_temp.org(), date '2026-11-07', date '2026-11-13');
insert into fx_e select 'w1031', public.growth_earned(pg_temp.org(), date '2026-10-31', date '2026-11-06');
reset request.jwt.claims;

select is(pg_temp.fig((select j from fx_e where k = 'oct')),
  '2550000,18,50000,1,400000,3,3000000,22,1348550,6000000,30000,1621450',
  '1.1 October equals the sheet: ads 25,500 (18), flows 500 (1), brought back 4,000 (3), 30,000 for 22 people; spend, message cost, after spend');
select is(pg_temp.fig((select j from fx_e where k = 'nov')),
  '0,0,100000,1,100000,1,200000,2,0,2000000,10000,190000',
  '1.2 November to the 25th equals the sheet (the refund lowers brought back; last month''s rate for messages)');
select is(pg_temp.fig((select j from fx_e where k = 'since')),
  '2550000,18,150000,2,500000,3,3200000,23,1348550,8000000,40000,1811450',
  '1.3 since the start (2026-09-01) equals the sheet; people are distinct over the whole range');
select is(pg_temp.fig((select j from fx_e where k = 'w1107')),
  '0,0,100000,1,150000,1,250000,2,0,2000000,10000,240000', '1.4 the week of 2026-11-07 equals the sheet');
select is(pg_temp.fig((select j from fx_e where k = 'w1031')),
  '0,0,0,0,-50000,0,-50000,0,37050,0,0,-87050',
  '1.5 the week of 2026-10-31: only E09''s refund, a negative part with nobody behind it; October 31st''s spend');
select is((select pg_temp.codes(j, 'ads') || ' | ' || pg_temp.codes(j, 'flows_new') || ' | ' || pg_temp.codes(j, 'brought_back')
             from fx_e where k = 'oct'),
  'P01,P02,P03,P06,P09,P10,P14,P16,P18,P19,P20,P24,P25,P27,P28,P29,P31,X01 | D01 | E01,E02,E09',
  '1.6 October''s people behind each part are the sheet''s');
select is(pg_temp.money('ad_sample', 'P02'),
  'deposit:50000:ads:First visit offer:Sample 72-hour race payment:150000:ads:First visit offer:Sample 72-hour race',
  '1.7 ad first, then a flow: ads, and the flow listed under "also", never added (US1-1)');
select is(pg_temp.money('ad_sample', 'D01'), 'payment:50000:flows_new:Sample 72-hour race',
  '1.8 a direct message won by the race flow: a new patient from a flow (US1-2)');
select is(pg_temp.money('growth_sample', 'E02'),
  'payment:120000:brought_back:Sample crown after root canal:Sample 6-month recall payment:150000:brought_back:Sample crown after root canal:Sample 6-month recall',
  '1.9 two eligible runs: the latest entry wins, the other is "also"; an earlier visit makes it brought back (US1-3)');
select is(pg_temp.money('growth_sample', 'E09'),
  'payment:200000:brought_back:Sample crown after root canal refund:-50000:brought_back:Sample crown after root canal',
  '1.10 a refund in a later month takes its payment''s part and lowers that month (US1-6, FR-013)');
select is(concat_ws(' ', pg_temp.money('growth_sample', 'E08'), pg_temp.money('growth_sample', 'E10'),
                    pg_temp.money('growth_sample', 'L02'), pg_temp.money('growth_sample', 'T01'),
                    pg_temp.money('ad_sample', 'R01'), pg_temp.money('ad_sample', 'U01')),
  'payment:40000:-:- payment:90000:-:- payment:60000:-:- payment:70000:-:- payment:100000:-:- payment:70000:-:-',
  '1.11 never counted: reminders (care, booked before entry), 158 days after entry, booked before entering, the test number and test run, returning via ad, no touch and no flow');
select is(pg_temp.money('ad_sample', 'X01'), 'payment:100000:ads:Other account offer',
  '1.12 an ad not in the connected account is still an ad (its headline names it)');
select is((select string_agg(e.k || ':' || (e.j #>> '{parts,ads,still_counting}') || '/' || (e.j #>> '{parts,flows_new,still_counting}'),
                             ' ' order by e.k)
             from fx_e e where e.k in ('oct', 'since')),
  'oct:' || ((now() at time zone 'Africa/Cairo')::date < date '2026-12-30') || '/' || ((now() at time zone 'Africa/Cairo')::date < date '2027-01-29')
  || ' since:' || ((now() at time zone 'Africa/Cairo')::date < date '2026-11-30') || '/' || ((now() at time zone 'Africa/Cairo')::date < date '2026-12-30'),
  '1.13 "still counting": the ads part for 90 days after the period began, the flow parts for 120');

set local role authenticated;
select pg_temp.as_user('a1900000-0000-4000-8000-00000000000a');
select is(pg_temp.fig(public.growth_earned(pg_temp.org(), date '2026-10-01', date '2026-10-31')),
  pg_temp.fig((select j from fx_e where k = 'oct')), '1.14 the owner (reports.money_ads) gets the same October');
select is(public.growth_earned(pg_temp.org(), date '2026-10-01', date '2026-10-31', gen_random_uuid()) #>> '{total,amount_minor}',
  '0', '1.15 a branch with no money earns nothing (spend stays whole clinic)');
select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a1');
select throws_ok($$select public.growth_earned(pg_temp.org(), date '2026-10-01', date '2026-10-31')$$,
  'P0001', 'not_allowed', '1.16 a receptionist cannot call growth_earned');
select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a4');
select throws_ok($$select public.growth_earned(pg_temp.org(), date '2026-10-01', date '2026-10-31')$$,
  'P0001', 'not_allowed', '1.17 nor a branch manager with reports.growth (money is reports.money_ads only)');
select throws_ok($$select count(*) from public.growth_attributed_payments(pg_temp.org(), date '2026-10-01', date '2026-10-31')$$,
  '42501', null, '1.18 the attribution rows and the months'' preparation are server only');
reset role;
reset request.jwt.claims;

-- The closed months (September, October; the clock is in November or later).
insert into fx_e select 'prep1', to_jsonb(public.growth_prepare_months(pg_temp.org()));
insert into fx_e select 'prep2', to_jsonb(public.growth_prepare_months(pg_temp.org()));
select is((select string_agg(m.part || '=' || coalesce(m.amount_minor::text, 'n') || '/' || coalesce(m.people::text, '-'), ','
                             order by m.part)
             from public.growth_months m where m.org_id = pg_temp.org() and m.kind = 'earned' and m.month = '2026-10-01'),
  'ads=2550000/18,brought_back=400000/3,flows_new=50000/1,spend_ads=1348550/-,spend_messages=30000/-',
  '1.19 October''s prepared month equals growth_earned for October');
select is((select (select count(*) from public.growth_months m where m.org_id = pg_temp.org() and m.kind = 'earned'
                     and m.month = '2026-09-01' and coalesce(m.amount_minor, 0) = 0)
                  || '/' || (select count(*) from jsonb_object_keys((select details -> 'by_person' from public.growth_months
                     where org_id = pg_temp.org() and month = '2026-10-01' and kind = 'earned' and part = 'ads')))
                  || '/' || (select (months_prepared_at is not null)::text from public.growth_settings where org_id = pg_temp.org())),
  '5/19/true', '1.20 September is prepared at zero; each part keeps every counted person''s net (P22, refunded in full, at 0) for since the start on a PC; prepared on');
select is((select j::text from fx_e where k = 'prep2'), '0', '1.21 a second preparation the same day writes nothing');

-- SC-003 property check: 1,000 money rows (850 deposits, 150 refunds of them) in 2027 over 150 generated people with
-- random mixes of first touches (ad, boosted post, direct, none), earlier visits, 0-2 runs of the four sample flows
-- (reached or not, test runs), bookings, and four test numbers.
update public.messaging_settings set test_numbers = test_numbers || ',+2010000195025,+2010000195050,+2010000195075,+2010000195100'
 where org_id = pg_temp.org();
do $prop$
declare
  v_org uuid := pg_temp.org();
  v_branch uuid;
  v_owner uuid;
  v_cash uuid;
  v_doctor uuid := public._uuid_v5(pg_temp.org()::text || 'ad_sample|doctor');
  v_c uuid;
  v_t timestamptz;
  f record;
  i integer;
  j integer;
begin
  perform setseed(0.19);
  select b.id into v_branch from public.branches b where b.org_id = v_org order by b.created_at limit 1;
  select m.id into v_owner from public.members m join public.roles r on r.id = m.role_id
   where m.org_id = v_org and r.key = 'owner' order by m.created_at limit 1;
  select pm.id into v_cash from public.payment_methods pm where pm.org_id = v_org and pm.code = 'cash';
  for i in 1..150 loop
    v_c := public._uuid_v5(v_org::text || 'prop|' || i);
    insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle, created_at, first_branch_id)
    values (v_c, v_org, 'PRP-' || i, 'Property person ' || i, '+2010000195' || lpad(i::text, 3, '0'), 'whatsapp', 'lead',
            timestamptz '2026-12-01 10:00+00', v_branch);
    if random() < 0.3 then
      insert into public.visits (id, org_id, contact_id, branch_id, doctor_id, visited_at, created_at)
      values (gen_random_uuid(), v_org, v_c, v_branch, v_doctor, timestamptz '2026-12-15 10:00+00', timestamptz '2026-12-15 10:00+00');
    end if;
    if random() < 0.7 then
      v_t := timestamptz '2027-01-01 10:00+00' + make_interval(days => floor(random() * 180)::int);
      insert into public.ad_touches (id, org_id, contact_id, channel, ad_id, source_type, headline, touched_at, created_at)
      values (public._uuid_v5(v_org::text || 'prop|touch|' || i), v_org, v_c, 'whatsapp',
              case when random() < 0.7 then '1200000000001' || lpad((1 + floor(random() * 8))::int::text, 2, '0') end,
              case when random() < 0.1 then 'post' else 'ad' end, 'Property headline', v_t, v_t);
      update public.ad_touches set source_type = null where id = public._uuid_v5(v_org::text || 'prop|touch|' || i) and ad_id is null;
      update public.contacts set first_touch_id = public._uuid_v5(v_org::text || 'prop|touch|' || i) where id = v_c;
    end if;
    for j in 1..floor(random() * 3)::int loop
      select fl.* into f from public.flows fl where fl.org_id = v_org and fl.key like 'sample\_%'
       order by fl.key offset floor(random() * 4)::int limit 1;
      v_t := timestamptz '2027-01-01 09:00+00' + make_interval(days => floor(random() * 240)::int);
      insert into public.flow_runs (id, org_id, flow_id, version_id, contact_id, status, kind, priority, is_test, entered_at,
                                    ended_at, end_reason, entered_by, reached_at, report_group, created_at)
      values (gen_random_uuid(), v_org, f.id, f.current_version_id, v_c, 'ended', f.kind, f.priority, random() < 0.1, v_t,
              v_t + interval '3 days', 'ended', 'rule', case when random() < 0.8 then v_t + interval '1 minute' end,
              (array['new_leads', 'bring_back', 'next_treatment', 'care'])[1 + floor(random() * 4)::int], v_t);
    end loop;
    for j in 1..floor(random() * 3)::int loop
      v_t := timestamptz '2027-01-01 11:00+00' + make_interval(days => floor(random() * 300)::int);
      insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status,
                                       booking_mode, created_at)
      values (gen_random_uuid(), v_org, v_branch, v_doctor, v_c, 'new', 'whatsapp', (v_t + interval '3 days')::date,
              '10:00', '10:15', 'booked', 'fixed_time', v_t);
    end loop;
  end loop;
  for i in 1..850 loop
    v_t := timestamptz '2027-01-02 12:00+00' + make_interval(days => floor(random() * 330)::int);
    insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id, payment_method_id,
                                 amount_minor, currency, received_by, paid_at, created_at)
    values (public._uuid_v5(v_org::text || 'prop|pay|' || i), v_org, 'PRP-Z-R' || lpad(i::text, 6, '0'), gen_random_uuid(),
            'deposit', public._uuid_v5(v_org::text || 'prop|' || (1 + floor(random() * 150))::int), v_branch, v_cash,
            1000 + floor(random() * 99000)::int, 'EGP', v_owner, v_t, v_t);
  end loop;
  for i in 1..150 loop
    insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id, reverses_payment_id,
                                 amount_minor, currency, reason_code, received_by, paid_at, created_at)
    select gen_random_uuid(), v_org, 'PRP-Z-R' || lpad((1000 + i)::text, 6, '0'), gen_random_uuid(), 'refund', p.contact_id,
           v_branch, p.id, -(1 + floor(random() * p.amount_minor)::bigint), 'EGP', 'other', v_owner,
           least(p.paid_at + make_interval(days => floor(random() * 30)::int), timestamptz '2027-12-30 12:00+00'),
           least(p.paid_at + make_interval(days => floor(random() * 30)::int), timestamptz '2027-12-30 12:00+00')
      from public.payments p where p.id = public._uuid_v5(v_org::text || 'prop|pay|' || (i * 5));
  end loop;
end
$prop$;
create temp table prop as select * from public.growth_attributed_payments(pg_temp.org(), date '2027-01-01', date '2027-12-31');
select is((select count(*) || '/' || count(distinct payment_id) || '/' || count(distinct part) from prop), '1000/1000/3',
  '1.22 SC-003: each of the 1,000 money rows is attributed exactly once, over all three parts');
select ok((select coalesce(sum(amount_minor) filter (where part is not null), 0) <= sum(amount_minor)
                  and coalesce(sum(amount_minor) filter (where part is not null), 0)
                      = (public._growth_earned(pg_temp.org(), date '2027-01-01', date '2027-12-31') #>> '{total,amount_minor}')::bigint
             from prop),
  '1.23 SC-003: the parts never exceed the money taken, and the total is exactly the counted rows');
select ok(not exists (select 1 from prop r join public.payments x on x.id = r.payment_id join prop b on b.payment_id = x.reverses_payment_id
                       where r.kind = 'refund' and r.part is distinct from b.part),
  '1.24 SC-003: every refund takes its payment''s part');
select ok(not exists (select 1 from prop g join public.contacts c on c.id = g.contact_id
                       where g.part is not null and regexp_replace(c.phone_e164, '[^0-9]', '', 'g')
                             in ('2010000195025', '2010000195050', '2010000195075', '2010000195100'))
          and not exists (select 1 from prop g join public.flow_runs r on r.id = g.source_id
                           where g.source_kind = 'run' and (r.is_test or r.reached_at is null or r.report_group = 'care')),
  '1.25 SC-003: test numbers, test runs, unreached runs and care flows never count');

-- (2) Dashboard, funnel and flows (T020, T024, against M4 20270105100300_growth_report) as of the sheet's clock,
-- 2026-11-25 12:00 Cairo: growth_report's sections against specs/019-reports/fixtures/expected_growth.json.
create function pg_temp.rep(p_from date, p_to date, p_sections text[], p_branch uuid default null,
                            p_source text default null, p_campaign text default null, p_money boolean default true)
returns jsonb language sql as $$
  select public._growth_report(pg_temp.org(), p_from, p_to, p_branch, p_sections, p_money,
                               timestamptz '2026-11-25 12:00+02', p_source, p_campaign) $$;
grant execute on function pg_temp.rep(date, date, text[], uuid, text, text, boolean) to public;
-- A tile as this/before.
create function pg_temp.tb(j jsonb) returns text language sql as $$
  select coalesce(j ->> 'this', 'n') || '/' || coalesce(j ->> 'before', 'n') $$;
grant execute on function pg_temp.tb(jsonb) to public;
create function pg_temp.tiles(d jsonb) returns text language sql as $$
  select concat_ws(' ',
    'leads=' || pg_temp.tb(d -> 'leads') || ':' || (d #>> '{leads,from_ad}') || ',' || (d #>> '{leads,boosted_post}')
      || ',' || (d #>> '{leads,direct}') || ',' || (d #>> '{leads,unknown}'),
    'bookings=' || pg_temp.tb(d -> 'bookings') || ':' || (d #>> '{bookings,new}') || ',' || (d #>> '{bookings,existing}')
      || ',' || (d #>> '{bookings,cancelled}'),
    'arrivals=' || pg_temp.tb(d -> 'arrivals') || ':' || (d #>> '{arrivals,new}') || ',' || (d #>> '{arrivals,existing}'),
    'revenue=' || pg_temp.tb(d -> 'revenue_minor'),
    'recall=' || pg_temp.tb(d -> 'recall_not_booked'),
    'planned=' || (d #>> '{pending_money,planned_minor}') || ',' || (d #>> '{pending_money,planned_without_item}'),
    'unanswered=' || (d #>> '{unanswered,waiting_now}') || ',' || (d #>> '{unanswered,late_now}') || ','
      || coalesce(d #>> '{unanswered,late_share_permille}', 'n') || ','
      || coalesce(d #>> '{unanswered,median_first_reply_minutes}', 'n')) $$;
grant execute on function pg_temp.tiles(jsonb) to public;
-- Funnel steps, skipped, overall permille, median and the loss table with its people (the seeds' keys).
create function pg_temp.key_of(p_id text) returns text language sql as $$
  select substr(c.code, 5) from public.contacts c where c.id = p_id::uuid $$;
grant execute on function pg_temp.key_of(text) to public;
create function pg_temp.fun(f jsonb) returns text language sql as $$
  select concat_ws(' ',
    (select string_agg(f #>> array['counts', s], ',' order by n) from unnest(array['lead', 'talked', 'ready', 'booked',
       'arrived', 'paid']) with ordinality u(s, n)),
    (select string_agg(f #>> array['skipped', s], ',' order by n) from unnest(array['lead', 'talked', 'ready', 'booked',
       'arrived', 'paid']) with ordinality u(s, n)),
    coalesce((select string_agg(f #>> array['overall_permille', s], ',' order by n) from unnest(array['lead', 'talked',
       'ready', 'booked', 'arrived', 'paid']) with ordinality u(s, n)), 'n'),
    coalesce(f ->> 'median_minutes_to_booking', 'n'),
    coalesce((select string_agg(e.key || '=' || e.value || ':' || (
       select string_agg(pg_temp.key_of(x), '+' order by pg_temp.key_of(x))
         from jsonb_array_elements_text(f -> 'loss_people' -> e.key) x), ',' order by e.key)
       from jsonb_each_text(f -> 'loss') e), '-')) $$;
grant execute on function pg_temp.fun(jsonb) to public;
-- Group 5 changed P11's reason and F4's group (the routes); back to the sample's.
update public.opportunities set lost_reason_code = null where id = pg_temp.person('growth_sample', 'journey|P11');
update public.flows set report_group = 'care' where id = pg_temp.flow('sample_reminders');
create temp table fx_r (k text primary key, j jsonb);
grant all on fx_r to public;
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx_r select 'oct', pg_temp.rep('2026-10-01', '2026-10-31', array['dashboard', 'funnel', 'flows', 'messages']);

select is(pg_temp.tiles((select j -> 'dashboard' from fx_r where k = 'oct')),
  'leads=37/0:34,1,2,0 bookings=30/0:26,4,0 arrivals=26/0:22,4 revenue=3210000/0 recall=5/0 planned=0,0 unanswered=0,0,n,n',
  '2.1 October''s tiles and September''s equal the sheet (leads by source, bookings and arrivals new / existing, revenue, recall not booked, pending plans, unanswered)');
select is((select concat_ws('/', j #>> '{dashboard,spend_minor,this}', j #>> '{dashboard,roas_x1000,this}',
                  j #>> '{dashboard,spend_minor,before}', j #>> '{dashboard,ads_connected}') from fx_r where k = 'oct'),
  '1348550/1817/0/true', '2.2 spend and ROAS for October equal the sheet (13,485.50, ×1.817)');
select is((select (j #>> '{dashboard,spend_minor,this}') || '/' || (j #>> '{dashboard,roas_x1000,this}') from fx_r where k = 'oct'),
  (select (a #>> '{account,spend_minor}') || '/' || (a #>> '{account,roas_x1000}')
     from (select public.ads_report(pg_temp.org(), date '2026-10-01', date '2026-10-31') as a) x),
  '2.3 and equal From ad to cash (ads_report) for the same period');
select is((select (j #>> '{dashboard,revenue_minor,this}')::bigint from fx_r where k = 'oct'),
  (select coalesce(sum(p.amount_minor), 0)::bigint from public.payments p
    where p.org_id = pg_temp.org() and p.kind <> 'credit_use' and p.cash_day_id is null
      and p.paid_at >= '2026-10-01 00:00+00' and p.paid_at < '2026-11-01 00:00+00'),
  '2.4 revenue is the Income report''s rule (every money row but credit use, by its day)');
select is((select (j #>> '{dashboard,pending_money,debts_minor}')::bigint from fx_r where k = 'oct'),
  (select coalesce(sum(x.owed), 0)::bigint from (
     select i.total_minor - coalesce((select sum(p.amount_minor) from public.payments p where p.invoice_id = i.id), 0) as owed
       from public.invoices i where i.org_id = pg_temp.org()
        and not exists (select 1 from public.invoice_voids v where v.invoice_id = i.id)) x where x.owed > 0),
  '2.5 pending money''s owed part is the Debts report''s total now');
insert into fx_r select 'nov', pg_temp.rep('2026-11-07', '2026-11-13', array['dashboard']);
select is(pg_temp.tiles((select j -> 'dashboard' from fx_r where k = 'nov')),
  'leads=2/1:0,0,2,0 bookings=1/3:1,0,0 arrivals=2/2:1,1 revenue=250000/170000 recall=5/5 planned=0,0 unanswered=0,0,n,n',
  '2.6 the week of 2026-11-07 against the week before equals the sheet''s weekly figures (the test number left out, but in revenue)');

insert into fx_r select 'branch', pg_temp.rep('2026-10-01', '2026-10-31', array['dashboard'],
  (select b.id from public.branches b where b.org_id = pg_temp.org() order by b.created_at limit 1));
insert into fx_r select 'other', pg_temp.rep('2026-10-01', '2026-10-31', array['dashboard'], gen_random_uuid());
select is(pg_temp.tiles((select j -> 'dashboard' from fx_r where k = 'branch')),
  pg_temp.tiles((select j -> 'dashboard' from fx_r where k = 'oct')), '2.7 the sample''s one branch shows every tile');
select is(pg_temp.tiles((select j -> 'dashboard' from fx_r where k = 'other'))
          || ' ' || (select concat_ws('/', j #>> '{dashboard,spend_minor,this}', j #>> '{dashboard,roas_x1000,this}',
                     j #>> '{dashboard,spend_minor,whole_clinic}') from fx_r where k = 'other'),
  'leads=0/0:0,0,0,0 bookings=0/0:0,0,0 arrivals=0/0:0,0 revenue=0/0 recall=0/0 planned=0,0 unanswered=0,0,n,n 1348550/1817/true',
  '2.8 another branch filters every tile but spend and ROAS, which say "whole clinic" (FR-020)');

select is(pg_temp.fun((select j -> 'funnel' from fx_r where k = 'oct')),
  '37,20,12,24,20,19 0,11,16,0,0,0 1000,540,324,648,540,513 60 later=1:P08,other_written=1:P11,price=2:P05+P07,went_quiet=5:D02+P15+P21+P23+X02',
  '2.9 October''s funnel (all) equals the sheet: steps, skipped (11 booked without talking), overall shares, median, the loss table and its people');
select is(pg_temp.fun(pg_temp.rep('2026-10-01', '2026-10-31', array['funnel'], null, 'ad') -> 'funnel'),
  '34,20,12,22,19,18 0,9,14,0,0,0 1000,588,352,647,558,529 60 later=1:P08,other_written=1:P11,price=2:P05+P07,went_quiet=4:P15+P21+P23+X02',
  '2.10 from ads equals the sheet (018''s account plus the ad not in a connected account: 34 leads, Q12)');
select is(pg_temp.fun(pg_temp.rep('2026-10-01', '2026-10-31', array['funnel'], null, 'direct') -> 'funnel')
          || ' | ' || pg_temp.fun(pg_temp.rep('2026-10-01', '2026-10-31', array['funnel'], null, 'post') -> 'funnel'),
  '2,0,0,1,1,1 0,1,1,0,0,0 1000,0,0,500,500,500 60 went_quiet=1:D02 | 1,0,0,1,0,0 0,1,1,0,0,0 1000,0,0,1000,0,0 60 -',
  '2.11 direct and boosted post equal the sheet');
select is((pg_temp.rep('2026-10-01', '2026-10-31', array['funnel'], null, null, '120000000000001') #>> '{funnel,counts,lead}'),
  '17', '2.12 a campaign keeps the people whose first ad is in it (New patients: P01-P17 but R01, returning)');

-- A lost person who books leaves the loss table; old text counts as other (written); the lost-reason route.
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status,
                                 booking_mode, created_at)
values (gen_random_uuid(), pg_temp.org(), (select b.id from public.branches b where b.org_id = pg_temp.org() order by b.created_at limit 1),
        public._uuid_v5(pg_temp.org()::text || 'ad_sample|doctor'), pg_temp.person('ad_sample', 'P05'), 'new', 'whatsapp',
        '2026-11-30', '10:00', '10:15', 'booked', 'fixed_time', timestamptz '2026-11-20 10:00+00');
select is((pg_temp.rep('2026-10-01', '2026-10-31', array['funnel']) -> 'funnel' -> 'loss' ->> 'price')
          || '/' || (pg_temp.rep('2026-10-01', '2026-10-31', array['funnel']) #>> '{funnel,counts,booked}'),
  '1/25', '2.13 P05 books after being lost for price: out of the loss table, counted at booked (US3-4)');
insert into fx values ('open_journey', gen_random_uuid());
insert into public.opportunities (id, org_id, contact_id, subject_kind, subject_text, stage, opened_at, stage_at, created_at)
values (pg_temp.v('open_journey'), pg_temp.org(), pg_temp.person('ad_sample', 'P13'), 'free', 'First visit', 'lead',
        timestamptz '2026-10-29 11:00+00', timestamptz '2026-10-29 11:00+00', timestamptz '2026-10-29 11:00+00');
set local role authenticated;
select pg_temp.as_user('a1900000-0000-4000-8000-00000000000a');
select throws_ok(format($q$select public.merge_row('opportunities', %L, 'PATCH', '{"lost_reason_code": "price"}'::jsonb, now())$q$,
    pg_temp.v('open_journey')),
  'P0001', 'invalid_value', '2.14 a lost reason is refused on a journey that is not lost');
select lives_ok(format($q$select public.merge_row('opportunities', %L, 'PATCH',
    '{"stage": "lost", "stage_at": "2026-11-25T09:00:00Z", "lost_reason_code": "other_clinic", "lost_reason": "Closer clinic"}'::jsonb, now())$q$,
    pg_temp.v('open_journey')),
  '2.15 marking it lost with a reason and a note in one change (the journey dialog, offline)');
reset role;
set local request.jwt.claims to '{"role":"service_role"}';
select is((select pg_temp.rep('2026-10-01', '2026-10-31', array['funnel']) #>> '{funnel,loss,other_clinic}'), '1',
  '2.16 the loss table counts it under its reason (Q13)');

-- Who sees what.
set local role authenticated;
select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a4');
select is((select concat_ws('/', r ? 'dashboard', (r -> 'dashboard') ? 'spend_minor', (r -> 'dashboard') ? 'roas_x1000',
                  (r -> 'flows' -> 'brought_back') ? 'amount_minor', (r -> 'flows' -> 'per_flow' -> 0) ? 'cost_usd_micro',
                  r ->> 'money')
             from (select public.growth_report(pg_temp.org(), date '2026-10-01', date '2026-10-31', null,
                                               array['dashboard', 'flows']) as r) x),
  't/f/f/f/f/false', '2.17 a branch manager with reports.growth gets the tiles but no money keys');
select throws_ok($$select public.growth_report(pg_temp.org(), date '2026-10-01', date '2026-10-31', null, array['funnel'], null, '120000000000001')$$,
  'P0001', 'not_allowed', '2.18 nor the campaign filter (reports.money_ads)');
select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a1');
select throws_ok($$select public.growth_report(pg_temp.org(), date '2026-10-01', date '2026-10-31')$$,
  'P0001', 'not_allowed', '2.19 a receptionist cannot call growth_report');
select pg_temp.as_user('a1900000-0000-4000-8000-00000000000a');
select is((select (r #>> '{dashboard,leads,this}') || '/' || (r #>> '{dashboard,spend_minor,this}')
             from (select public.growth_report(pg_temp.org(), date '2026-10-01', date '2026-10-31') as r) x),
  '37/1348550', '2.20 the owner gets the tiles with the money');
select throws_ok($$select public._growth_report(pg_temp.org(), date '2026-10-01', date '2026-10-31', null, array['dashboard'], true, now())$$,
  '42501', null, '2.21 the inner report is server only');
reset role;
reset request.jwt.claims;

-- Flows and messages (M4's sections; the flows page is US4).
create function pg_temp.flow_line(r jsonb, p_key text) returns text language sql as $$
  select concat_ws(',', e ->> 'group', e ->> 'runs_entered', e ->> 'sent', e ->> 'delivered', e ->> 'read',
                   e ->> 'replied', e ->> 'stopped', e ->> 'booked_after', e ->> 'arrived_after', e ->> 'paid_after_minor',
                   coalesce(e ->> 'cost_usd_micro', 'n'))
    from jsonb_array_elements(r -> 'flows' -> 'per_flow') e where e ->> 'key' = p_key $$;
select is((select concat_ws(' | ', pg_temp.flow_line(j, 'sample_race_72h'), pg_temp.flow_line(j, 'sample_recall_6m'),
                            pg_temp.flow_line(j, 'sample_crown_after_rc'), pg_temp.flow_line(j, 'sample_reminders'))
             from fx_r where k = 'oct'),
  'new_leads,3,40,40,32,1,1,2,2,250000,2000000 | bring_back,7,50,48,30,3,4,2,2,350000,3000000 | next_treatment,2,12,12,10,5,0,2,2,420000,1000000 | care,1,20,20,18,2,0,0,1,40000,0',
  '2.22 October per flow equals the sheet (runs, step statistics, booked and arrived after entering, money after the flow, message cost)');
select is((select string_agg(e.key || '=' || (e.value ->> 'runs_entered') || ',' || (e.value ->> 'paid_after_minor'), ' ' order by e.key)
             from fx_r, jsonb_each(j -> 'flows' -> 'per_group') e where k = 'oct'),
  'bring_back=7,350000 care=1,40000 new_leads=3,250000 next_treatment=2,420000', '2.23 each group totals its flows');
select is((select concat_ws('/', j #>> '{flows,brought_back,people}', j #>> '{flows,brought_back,people_since_start}',
                  j #>> '{flows,brought_back,amount_minor}') from fx_r where k = 'oct'),
  '3/3/400000', '2.24 "Synapse brought you back" 3 in October, 3 since the start, who paid 4,000 (FR-026)');
select is((select string_agg((e ->> 'flow_key') || ':' || (e -> 'warnings')::text, ' ' order by e ->> 'flow_key')
             from fx_r, jsonb_array_elements(j -> 'messages' -> 'per_step') e where k = 'oct'),
  'sample_crown_after_rc:[] sample_race_72h:["read_not_answered"] sample_recall_6m:["many_stop"] sample_reminders:[]',
  '2.25 the two message warnings (read but not answered; many stop) and none under 40 sent');

-- A flow's report group changed after the period: its runs keep the group they entered with (Q15), so the card and
-- the brought-back line stay; the flows page lists the flow under its group now.
update public.flows set report_group = 'bring_back' where id = pg_temp.flow('sample_reminders');
select is((select concat_ws('/', (public._growth_earned(pg_temp.org(), date '2026-10-01', date '2026-10-31', null, false) #>> '{total,amount_minor}'),
                  r #>> '{flows,brought_back,people}', (select e ->> 'group' from jsonb_array_elements(r -> 'flows' -> 'per_flow') e
                                                         where e ->> 'key' = 'sample_reminders'))
             from (select pg_temp.rep('2026-10-01', '2026-10-31', array['flows']) as r) x),
  '3000000/3/bring_back', '2.28 a changed report group leaves October''s card and brought-back line as they were (Q15)');
update public.flows set report_group = 'care' where id = pg_temp.flow('sample_reminders');

-- The prepared months' counts (growth_prepare_months, replaced by M4).
select lives_ok($$select public.growth_prepare_months(pg_temp.org())$$, '2.26 the months are prepared again with their counts');
select is((select string_agg(m.part || '=' || m.people, ',' order by m.part) from public.growth_months m
            where m.org_id = pg_temp.org() and m.kind = 'counts' and m.month = '2026-10-01'),
  'arrivals=26,bookings=30,brought_back_people=3,funnel=37,leads=37', '2.27 October''s counts equal the dashboard');

-- (3) Alerts (T033, against M5 20270105100400_growth_quality, M6 20270105100500_growth_checks and M7
-- 20270105100600_growth_jobs) on a second throwaway sample clinic C with supabase/seed/growth_sample/sample_alerts.sql
-- only (its own people; the 018 people would add October appointments to the no-show base); "yesterday" is 2026-11-24.
insert into auth.users (id, email) values
  ('c1900000-0000-4000-8000-00000000000c', 'e19.c@staff.synapse.invalid'),
  ('c1900000-0000-4000-8000-0000000000c4', 'e19.cmgr@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgC', public.create_clinic('Growth C', '[{"name":"Main","code":"GC"}]'::jsonb,
  'c1900000-0000-4000-8000-00000000000c', 'Owner C', 'e19.c');
reset request.jwt.claims;
update public.organizations set settings = coalesce(settings, '{}'::jsonb) || '{"country":"EG"}'::jsonb,
       timezone = 'Africa/Cairo', currency = 'EGP'
 where id = pg_temp.v('orgC');
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.v('orgC'), 'c1900000-0000-4000-8000-0000000000c4',
       (select r.id from public.roles r where r.org_id = pg_temp.v('orgC') and r.key = 'branch_manager'), 'Staff C', 'e19.cmgr';
update public.roles set permissions = permissions || '{"reports.growth": true}'::jsonb
 where org_id = pg_temp.v('orgC') and key = 'branch_manager';
select public.ads_connect_sample(pg_temp.v('orgC'), 'base',
  '[{"meta_account_id": "000000000000039", "name": "Sample clinic ads C", "currency": "EGP", "timezone_name": "Africa/Cairo", "meta_status": 1}]'::jsonb,
  '000000000000007', 'Sample clinic C WhatsApp events');
--@include supabase/seed/growth_sample/sample_alerts.sql org=pg_temp.v('orgC')
insert into fx values ('connC', public._uuid_v5(pg_temp.v('orgC')::text || 'growth_alerts|connection'));
create function pg_temp.open_alerts(p_org uuid) returns text language sql as $$
  select coalesce(string_agg(a.kind || '/' || a.audience || '/' || coalesce(a.reason, '-'), ',' order by a.kind, a.subject_key), '-')
    from public.growth_alerts a where a.org_id = p_org and a.closed_at is null $$;
grant execute on function pg_temp.open_alerts(uuid) to public;
create function pg_temp.ran(j jsonb) returns text language sql as $$
  select concat_ws('/', j ->> 'opened', j ->> 'kept', j ->> 'closed') $$;

-- Under 4 weeks of history before the window the no-show check stays silent (US5-5): 12 weeks asked here.
update public.growth_settings set thresholds = '{"noshow_min_weeks": 12}'::jsonb where org_id = pg_temp.v('orgC');
select is(pg_temp.ran(public.growth_checks(pg_temp.v('orgC'), date '2026-11-24')), '4/0/0',
  '3.1 the first check opens four alerts while the no-show history is too short for the clinic''s setting');
select is(pg_temp.open_alerts(pg_temp.v('orgC')),
  'ad_no_result/money_ads/no_lead,late_messages/growth/-,tracking/money_ads/ad_ids_missing,wa_quality/growth/medium',
  '3.2 ad with no result, late messages, tracking and the number''s quality, each with its audience (FR-030)');
update public.growth_settings set thresholds = '{}'::jsonb where org_id = pg_temp.v('orgC');
select is(pg_temp.ran(public.growth_checks(pg_temp.v('orgC'), date '2026-11-24')), '1/4/0',
  '3.3 with the default 4 weeks the rising no-shows open too; the four others are kept, not opened again');
select is(pg_temp.ran(public.growth_checks(pg_temp.v('orgC'), date '2026-11-24')), '0/5/0',
  '3.4 a second check the same day adds nothing (SC-005)');
select is((select count(*)::int from public.growth_alerts where org_id = pg_temp.v('orgC')), 5,
  '3.5 five rows: one per kind and subject');
select is((select concat_ws(' ',
    (select (numbers ->> 'conversations') || ',' || (numbers ->> 'late') || ',' || (numbers ->> 'share_pct') || ',' || (numbers ->> 'limit_minutes')
       from public.growth_alerts where org_id = pg_temp.v('orgC') and kind = 'late_messages'),
    (select (numbers ->> 'no_shows') || ',' || (numbers ->> 'due') || ',' || (numbers ->> 'rate_pct')
       from public.growth_alerts where org_id = pg_temp.v('orgC') and kind = 'noshow_rising'),
    (select (numbers ->> 'with_ad') || ',' || (numbers ->> 'whatsapp_new')
       from public.growth_alerts where org_id = pg_temp.v('orgC') and kind = 'tracking'),
    (select subject_key || ',' || (numbers ->> 'spend_minor') || ',' || (numbers ->> 'days')
       from public.growth_alerts where org_id = pg_temp.v('orgC') and kind = 'ad_no_result'),
    (select (subject_key = pg_temp.v('connC')::text) || ',' || (numbers ->> 'quality') || ',' || (numbers ->> 'before')
       from public.growth_alerts where org_id = pg_temp.v('orgC') and kind = 'wa_quality'))),
  '20,6,30,60 6,24,25 2,10 120000000000108,6000,3 true,medium,high',
  '3.6 each alert carries its numbers (6 of 20 late; 6 of 24 no-shows; 2 of 10 leads with an ad id; A8 spent 3 days; high → medium)');
select is((select (numbers ->> 'base_no_shows') || ',' || (numbers ->> 'base_due') || ',' || (numbers ->> 'base_rate_pct')
             from public.growth_alerts where org_id = pg_temp.v('orgC') and kind = 'noshow_rising'),
  '8,100,8', '3.7 against the 8 weeks before (8 of 100, 8 %)');
select is((select count(*)::int from public.platform_audit where org_id = pg_temp.v('orgC') and action like 'ads\_%'), 0,
  '3.8 the team''s 018 alerts are neither read nor written: no second team alert (FR-033)');

-- Who sees them, and hiding.
set local role authenticated;
select pg_temp.as_user('c1900000-0000-4000-8000-0000000000c4');
select is((select string_agg(kind, ',' order by kind) from public.growth_alerts where org_id = pg_temp.v('orgC')),
  'late_messages,noshow_rising,wa_quality', '3.9 a reports.growth member reads the three growth alerts, never the ad ones (US5-4)');
select pg_temp.as_user('c1900000-0000-4000-8000-00000000000c');
select is((select count(*)::int from public.growth_alerts where org_id = pg_temp.v('orgC')), 5, '3.10 the owner reads all five');
select lives_ok(format($q$select public.merge_row('growth_alerts', %L, 'PATCH',
    jsonb_build_object('hidden_until', now() + interval '7 days'), now())$q$,
    (select id from public.growth_alerts where org_id = pg_temp.v('orgC') and kind = 'late_messages')),
  '3.11 the owner hides the late-messages alert for 7 days');
select throws_ok($$select public.growth_checks(pg_temp.v('orgC'), date '2026-11-24')$$, '42501', null,
  '3.12 the checks are server only');
select throws_ok(format($q$select public.wa_health_save(%L, '{"quality_raw": "GREEN"}'::jsonb)$q$, pg_temp.v('connC')),
  '42501', null, '3.13 and so is saving a reading');
reset role;
reset request.jwt.claims;
select is(pg_temp.ran(public.growth_checks(pg_temp.v('orgC'), date '2026-11-24')), '0/5/0',
  '3.14 the hidden alert stays open while its condition holds');
select ok((select hidden_until > now() + interval '6 days' and closed_at is null from public.growth_alerts
            where org_id = pg_temp.v('orgC') and kind = 'late_messages'),
  '3.15 and stays hidden (US5-3)');

-- Each condition removed (the seed's undo blocks): the next day's check closes all five, kept in history.
select set_config('growth_sample.undo', 'all', true);
--@include supabase/seed/growth_sample/sample_alerts.sql org=pg_temp.v('orgC')
select is(pg_temp.ran(public.growth_checks(pg_temp.v('orgC'), date '2026-11-25')), '0/0/5',
  '3.16 the next day every alert closes by itself (US5-2)');
select is((select count(*) filter (where closed_at is not null)::text || '/' || count(*)::text
             from public.growth_alerts where org_id = pg_temp.v('orgC')), '5/5',
  '3.17 and stays in the history');
select is(pg_temp.ran(public.growth_checks(pg_temp.v('orgC'), date '2026-11-25')), '0/0/0',
  '3.18 a second check that day reopens nothing');

-- The number's reading (wa_health_save, as platform-admin's wa_health and wa-send refresh_health call it).
set local request.jwt.claims to '{"role":"service_role"}';
select is((select (public.wa_health_save(pg_temp.v('connC'), '{"quality_raw": "RED", "limit_tier": "TIER_1K", "throughput": "STANDARD", "status": "CONNECTED", "source": "team"}'::jsonb)) ->> 'quality'),
  'low', '3.19 a reading maps Meta''s colour (RED → low)');
select is((select c.quality || '/' || c.messaging_limit || '/' || (c.checked_at > now() - interval '1 minute')::text
                  || '/' || (select r.source || ',' || r.limit_tier from public.wa_quality_readings r
                              where r.connection_id = c.id order by r.read_at desc, r.created_at desc limit 1)
             from public.channel_connections c where c.id = pg_temp.v('connC')),
  'low/TIER_1K/true/team,TIER_1K', '3.20 and is kept as a reading and copied to the connection');
select is((select string_agg(public.wa_health_save(pg_temp.v('connC'), '{"code": "meta_100"}'::jsonb) ->> 'code', ',')
             from generate_series(1, 2)), 'meta_100,meta_100', '3.21 a failed reading answers with its code');
select is((select count(*)::int from public.platform_audit where org_id = pg_temp.v('orgC') and action = 'wa_health_failed'), 1,
  '3.22 and writes wa_health_failed once a day per clinic');
select is((select count(*)::int from public.wa_health_targets() t where t.connection_id = pg_temp.v('connC')), 0,
  '3.23 a number read in the last 20 hours is not read again');
-- Saved in its own statement: a later statement sees the connection the save updated (one statement keeps its snapshot).
insert into fx_e select 'token_expired', public.wa_health_save(pg_temp.v('connC'), '{"code": "token_expired"}'::jsonb);
select is((select j ->> 'broken' from fx_e where k = 'token_expired')
          || '/' || (select status || ',' || broken_reason from public.channel_connections where id = pg_temp.v('connC')),
  'true/broken,token_expired', '3.24 an expired token (190 / 102) marks the connection broken as 016 does');
reset request.jwt.claims;
select is(pg_temp.ran(public.growth_checks(pg_temp.v('orgC'), date '2026-11-26')), '1/0/0',
  '3.25 a broken WhatsApp connection opens one alert the next day');
select is((select reason || '/' || audience from public.growth_alerts
            where org_id = pg_temp.v('orgC') and kind = 'tracking' and closed_at is null),
  'whatsapp_broken/growth', '3.26 a tracking alert about WhatsApp, for reports.growth');

-- The daily work (M7).
select is((select public.growth_daily(pg_temp.v('orgC'), true) ?& array['day', 'on', 'months', 'checks']), true,
  '3.27 growth_daily prepares the months and runs the checks');
select is((select (last_daily_day = (now() at time zone 'Africa/Cairo')::date)::text || '/' || public._growth_daily_due(org_id, now())::text
             from public.growth_settings where org_id = pg_temp.v('orgC')),
  'true/false', '3.28 and records the day, so it is not due again today');
select is(public.growth_daily(pg_temp.v('orgC'), false) ->> 'skipped', 'not_due', '3.29 a second call the same day does nothing');
select ok((select pg_get_functiondef('public.growth_tick()'::regprocedure) like '%(growth) daily%'), '3.30 growth_tick runs the due clinics');

-- (3b) Suggestions (T037, against M8 20270105100700_growth_suggestions) on clinic A as of now (2026-11-25): each of
-- the ten when its condition is seeded on its own, with its count, money at stake and button, and not otherwise;
-- the order; marks; the call-task route. The clinic's average paid per arriving patient over 90 days is 121,000
-- (3,630,000 by 30 people who arrived in October and November), so an "estimate" is people × 121,000.
-- Earlier groups' tasks and marks are set aside first (a group may run on its own).
update public.flow_tasks set status = 'cancelled' where org_id = pg_temp.org() and suggestion_key is not null and status = 'open';
update public.growth_suggestion_marks set until = now() - interval '1 second' where org_id = pg_temp.org();
create function pg_temp.sg(p_money boolean default true, p_marked boolean default false) returns text language sql as $$
  select coalesce(string_agg(concat_ws(':', e ->> 'rule', e ->> 'count', coalesce(e ->> 'money_minor', '-'),
                                       case when (e ->> 'estimate')::boolean then 'est' end, e ->> 'button'),
                             ',' order by n), 'none')
    from jsonb_array_elements(public._growth_suggestions(pg_temp.org(), now(), p_money, p_marked)) with ordinality s(e, n) $$;
grant execute on function pg_temp.sg(boolean, boolean) to public;
create function pg_temp.sgrule(p_rule text) returns jsonb language sql as $$
  select e from jsonb_array_elements(public._growth_suggestions(pg_temp.org(), now(), true, true)) e
   where e ->> 'rule' = p_rule $$;
-- Without money (reports.growth only) every rule that holds is collected, to check none carries money (3.66e).
create temp table sg_nm (rule text, money text);
create function pg_temp.nm() returns void language sql as $$
  insert into sg_nm select e ->> 'rule', e ->> 'money_minor'
    from jsonb_array_elements(public._growth_suggestions(pg_temp.org(), now(), false, true)) e $$;
create function pg_temp.th(p jsonb) returns void language sql as $$
  update public.growth_settings set thresholds = thresholds || p where org_id = pg_temp.org() $$;

select is(public._growth_avg_paid(pg_temp.org(), now()), 121000::bigint,
  '3.31 the estimate''s base: the average paid per arriving patient over 90 days');
select pg_temp.th('{"sugg_recall_min": 6}'::jsonb);
select is(pg_temp.sg(), 'none', '3.32 with no condition holding there is nothing to suggest (US6-5)');

-- 1. Answer faster: P01 asked two hours ago and nobody answered (limit 30 minutes).
insert into fx values ('convP01', gen_random_uuid());
insert into public.conversations (id, org_id, identity_id, contact_id, connection_id, created_at)
values (pg_temp.v('convP01'), pg_temp.org(), pg_temp.person('ad_sample', 'identity|P01'), pg_temp.person('ad_sample', 'P01'),
        pg_temp.v('conn'), now() - interval '2 hours');
insert into public.messages (id, org_id, conversation_id, direction, kind, body, state, occurred_at, created_at)
values (gen_random_uuid(), pg_temp.org(), pg_temp.v('convP01'), 'in', 'text', 'Sample question', 'received',
        now() - interval '2 hours', now() - interval '2 hours');
select is(pg_temp.sg(), 'answer_faster:1:121000:est:open_list', '3.33 answer faster: one late reply, the waiting list');
select pg_temp.nm();
-- T01 (a test number) also asked two hours ago, unanswered: not a person, so still one late (review fix).
insert into fx values ('convT01', gen_random_uuid());
insert into public.conversations (id, org_id, identity_id, contact_id, connection_id, created_at)
values (pg_temp.v('convT01'), pg_temp.org(), pg_temp.person('growth_sample', 'identity|T01'),
        pg_temp.person('growth_sample', 'T01'), pg_temp.v('conn'), now() - interval '2 hours');
insert into public.messages (id, org_id, conversation_id, direction, kind, body, state, occurred_at, created_at)
values (gen_random_uuid(), pg_temp.org(), pg_temp.v('convT01'), 'in', 'text', 'Sample question', 'received',
        now() - interval '2 hours', now() - interval '2 hours');
select is(pg_temp.sg(), 'answer_faster:1:121000:est:open_list', '3.33b a test number''s question does not count');
insert into public.messages (id, org_id, conversation_id, direction, kind, body, state, sent_via, occurred_at, sent_at, created_at)
values (gen_random_uuid(), pg_temp.org(), pg_temp.v('convP01'), 'out', 'text', 'Sample answer', 'sent', 'api',
        now() - interval '110 minutes', now() - interval '110 minutes', now() - interval '110 minutes');
select is(pg_temp.sg(), 'none', '3.34 answered within the limit: gone');

-- 2. Turn on the race: five leads from ad A1 two days ago, the new-leads flow paused.
insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle, created_at, first_branch_id)
select pg_temp.person('growth_test', 'N' || i), pg_temp.org(), 'GRT-N' || i, 'Sample lead N' || i, '+2010000197' || lpad(i::text, 3, '0'),
       'whatsapp', 'lead', now() - interval '2 days', (select id from public.branches where org_id = pg_temp.org() limit 1)
  from generate_series(1, 5) i;
insert into public.ad_touches (id, org_id, contact_id, channel, ad_id, click_id, headline, source_type, touched_at, created_at)
select gen_random_uuid(), pg_temp.org(), pg_temp.person('growth_test', 'N' || i), 'whatsapp', '120000000000101',
       'SAMPLE-CLID-N' || i, 'First visit offer', 'ad', now() - interval '2 days', now() - interval '2 days'
  from generate_series(1, 5) i;
select is(pg_temp.sg(), 'none', '3.35 five ad leads while the 72-hour race is on: nothing to suggest');
update public.flows set state = 'paused' where id = pg_temp.flow('sample_race_72h');
select is(pg_temp.sg() || '/' || (pg_temp.sgrule('turn_on_race') ->> 'subject'),
  'turn_on_race:5:605000:est:turn_on_flow/' || pg_temp.flow('sample_race_72h'),
  '3.36 turn on the race: 5 leads, the paused flow to turn on (no preset is applied by a button)');
select pg_temp.nm();
select pg_temp.th('{"sugg_race_min_leads": 6}'::jsonb);
select is(pg_temp.sg(), 'none', '3.37 under the clinic''s minimum of leads: gone');

-- 3. Turn on reminders (F4 paused): one no-show among the six appointments due in the last 30 days (17 %).
-- The sample's appointments sit in November 2026, and this rule looks at the 30 days before today, so they are moved by
-- the days since the sample's own "today" (2026-11-25) and moved back after 3.66e: the test no longer depends on the day
-- it runs. (Triggers off: this is the fixture, not a product path.)
-- The moved rows are remembered by id: moving "the rows in the shifted window" back also hit an appointment that was
-- never moved (a November 30th booking), which then counted as a late entry of the week of 7 Nov from 30 Nov on.
create temp table fx_moved as
  select id from public.appointments
   where org_id = pg_temp.org() and created_at < timestamptz '2026-11-26 00:00+00' and date between date '2026-11-01' and date '2026-11-25';
set local session_replication_role = replica;
update public.appointments set date = date + (current_date - date '2026-11-25')
 where id in (select id from fx_moved);
set local session_replication_role = origin;
update public.appointments set status = 'no_show' where id = pg_temp.person('growth_sample', 'appt|L02|0');
select is(pg_temp.sg() || '/' || (pg_temp.sgrule('turn_on_reminders') #>> '{numbers,rate_pct}'),
  'turn_on_reminders:1:121000:est:turn_on_flow/17', '3.38 turn on reminders: 1 no-show of 6 due (17 %), the paused flow');
select pg_temp.nm();
update public.flows set report_group = 'bring_back' where id = pg_temp.flow('sample_reminders');
select is(pg_temp.sgrule('turn_on_reminders') ->> 'button', 'ask_team',
  '3.39 with no reminder flow to turn on, the button asks the Synapse team (US6-3)');
update public.appointments set status = 'done' where id = pg_temp.person('growth_sample', 'appt|L02|0');
update public.flows set report_group = 'care' where id = pg_temp.flow('sample_reminders');
select is(pg_temp.sg(), 'none', '3.40 no no-show: gone');

-- 4. Call the Ready leads: P07 (Ready in October, no booking, asked to stop messages) is hot again.
update public.contacts set temperature = 'hot' where id = pg_temp.person('ad_sample', 'P07');
update public.channel_identities set permission = 'withdrawn', permission_source = 'stop'
 where id = pg_temp.person('ad_sample', 'identity|P07');
select is(pg_temp.sg(), 'call_ready:1:121000:est:make_call_tasks',
  '3.41 call the Ready leads: one person, even one who asked for no messages (a call, never a message; FR-037)');
select pg_temp.nm();

-- 5. Recall not booked: E03-E07 (reached in October, no booking since), at the clinic's minimum of 5.
select pg_temp.th('{"sugg_recall_min": 5}'::jsonb);
select is(pg_temp.sg(), 'recall_not_booked:5:605000:est:make_call_tasks,call_ready:1:121000:est:make_call_tasks',
  '3.42 recall not booked: 5 people; ordered by money at stake');
select pg_temp.nm();

-- Make call tasks (the device route): one open task per person and suggestion; a second press and a second PC add none.
-- The people are read first, as the server (the suggestions' inner function is server only; the app reads them online).
insert into fx_e select 'recall_people', pg_temp.sgrule('recall_not_booked') -> 'people';
set local role authenticated;
select pg_temp.as_user('a1900000-0000-4000-8000-00000000000a');
select lives_ok(format($q$select public.merge_row('flow_tasks', public._uuid_v5(%L || x::text || 'recall_not_booked' || '2026-11-25'),
    'PUT', jsonb_build_object('org_id', %L, 'contact_id', x, 'kind', 'call', 'status', 'open',
    'suggestion_key', 'recall_not_booked', 'title_en', 'Recall not booked', 'title_ar', 'متابعة لم تحجز'), now())
    from jsonb_array_elements_text(%L::jsonb) x$q$,
    pg_temp.org(), pg_temp.org(), (select j from fx_e where k = 'recall_people')),
  '3.43 the owner makes the five call tasks (ids from person, rule and clinic day)');
select lives_ok(format($q$select public.merge_row('flow_tasks', gen_random_uuid(), 'PUT', jsonb_build_object('org_id', %L,
    'contact_id', x, 'kind', 'call', 'status', 'open', 'suggestion_key', 'recall_not_booked'), now())
    from jsonb_array_elements_text(%L::jsonb) x$q$,
    pg_temp.org(), (select jsonb_agg(contact_id) from public.flow_tasks where org_id = pg_temp.org()
                     and suggestion_key = 'recall_not_booked' and status = 'open')),
  '3.44 a second press (or a second PC) is accepted without an error');
reset role;
reset request.jwt.claims;
select is((select count(*)::text || '/' || count(distinct contact_id)::text from public.flow_tasks
            where org_id = pg_temp.org() and suggestion_key = 'recall_not_booked' and status = 'open'),
  '5/5', '3.45 five open tasks, one per person (Q21)');
select is(pg_temp.sg(), 'call_ready:1:121000:est:make_call_tasks', '3.46 people with a task are not suggested again');
update public.flow_tasks set status = 'done', outcome = 'no_answer', done_at = now()
 where org_id = pg_temp.org() and suggestion_key = 'recall_not_booked' and status = 'open';
select is(pg_temp.sg(), 'recall_not_booked:5:605000:est:make_call_tasks,call_ready:1:121000:est:make_call_tasks',
  '3.47 once the calls are done and they still have not booked, it holds again (a new task may be made)');

-- Marks: Not now hides for 14 days with who and when; the rule comes back after.
set local role authenticated;
select pg_temp.as_user('a1900000-0000-4000-8000-00000000000a');
select lives_ok(format($q$select public.merge_row('growth_suggestion_marks', gen_random_uuid(), 'PUT', jsonb_build_object(
    'org_id', %L, 'rule_key', 'recall_not_booked', 'subject_key', '', 'mark', 'not_now', 'created_by', %L), now())$q$,
    pg_temp.org(), pg_temp.v('owner')), '3.48 the owner marks recall not booked "Not now"');
reset role;
reset request.jwt.claims;
select is(pg_temp.sg(), 'call_ready:1:121000:est:make_call_tasks', '3.49 hidden (Q22)');
select is((select (pg_temp.sgrule('recall_not_booked') ->> 'marked') || '/' || (
             select (until between now() + interval '13 days 23 hours' and now() + interval '14 days 1 minute')::text
                    || '/' || (created_by = pg_temp.v('owner'))::text
               from public.growth_suggestion_marks where org_id = pg_temp.org() and rule_key = 'recall_not_booked'
                and until > now())),
  'true/true/true', '3.50 kept with who and when, for 14 days; the weekly job can still see it marked');
select ok(public._growth_suggestions(pg_temp.org(), now() + interval '15 days', true, false) @> '[{"rule": "recall_not_booked"}]'::jsonb,
  '3.51 and it shows again after 14 days while it still holds (US6-4)');
update public.contacts set temperature = 'warm' where id = pg_temp.person('ad_sample', 'P07');
select is(pg_temp.sg(), 'none', '3.52 call the Ready leads: gone when no longer hot');

-- 6. Treatment not done: a plan of 40 days for E08 (a priced item) and one for E09 (free text), no booking since.
insert into fx values ('item', gen_random_uuid());
insert into public.catalog_items (id, org_id, department_id, kind, name, default_price_minor, service_type, duration_min)
values (pg_temp.v('item'), pg_temp.org(), public._uuid_v5(pg_temp.org()::text || 'ad_sample|department'), 'service',
        'Sample service', 150000, 'procedure', 30);
insert into public.opportunities (id, org_id, contact_id, subject_kind, subject_id, subject_text, stage, opened_at, stage_at, created_at)
values (gen_random_uuid(), pg_temp.org(), pg_temp.person('growth_sample', 'E08'), 'item', pg_temp.v('item'), null, 'plan',
        now() - interval '40 days', now() - interval '40 days', now() - interval '40 days'),
       (gen_random_uuid(), pg_temp.org(), pg_temp.person('growth_sample', 'E09'), 'free', null, 'Next session', 'plan',
        now() - interval '40 days', now() - interval '40 days', now() - interval '40 days');
select is(pg_temp.sg(), 'plan_not_done:2:150000:make_call_tasks',
  '3.53 treatment not done: 2 people, money at stake the planned items'' list prices (not an estimate)');
select pg_temp.nm();
update public.opportunities set stage_at = now() - interval '20 days' where org_id = pg_temp.org() and stage = 'plan';
select is(pg_temp.sg(), 'none', '3.54 plans under 30 days: gone');

-- 7. Services with no next step: the sample service recorded 10 times this month for L03 (no booking, no live run).
insert into fx values ('visitL03', gen_random_uuid());
insert into public.visits (id, org_id, contact_id, branch_id, doctor_id, visited_at, created_at)
values (pg_temp.v('visitL03'), pg_temp.org(), pg_temp.person('growth_sample', 'L03'),
        (select id from public.branches where org_id = pg_temp.org() limit 1),
        public._uuid_v5(pg_temp.org()::text || 'ad_sample|doctor'), now() - interval '5 days', now() - interval '5 days');
insert into public.visit_items (id, org_id, visit_id, item_id, kind)
select gen_random_uuid(), pg_temp.org(), pg_temp.v('visitL03'), pg_temp.v('item'), 'service' from generate_series(1, 9);
select is(pg_temp.sg(), 'none', '3.55 recorded 9 times: under the minimum of 10');
insert into public.visit_items (id, org_id, visit_id, item_id, kind)
values (gen_random_uuid(), pg_temp.org(), pg_temp.v('visitL03'), pg_temp.v('item'), 'service');
select is(pg_temp.sg() || '/' || (pg_temp.sgrule('service_no_next_step') ->> 'label'),
  'service_no_next_step:1:121000:est:open_next_steps/Sample service',
  '3.56 services with no next step: the service named, 1 patient, the Next steps tab');
select pg_temp.nm();
-- T01 (a test number) gets the service once: not a patient, so still 10 times and 1 patient (review fix); 3.57 then
-- shows it is not counted against the minimum of 11 either.
insert into fx values ('visitT01', gen_random_uuid());
insert into public.visits (id, org_id, contact_id, branch_id, doctor_id, visited_at, created_at)
values (pg_temp.v('visitT01'), pg_temp.org(), pg_temp.person('growth_sample', 'T01'),
        (select id from public.branches where org_id = pg_temp.org() limit 1),
        public._uuid_v5(pg_temp.org()::text || 'ad_sample|doctor'), now() - interval '5 days', now() - interval '5 days');
insert into public.visit_items (id, org_id, visit_id, item_id, kind)
values (gen_random_uuid(), pg_temp.org(), pg_temp.v('visitT01'), pg_temp.v('item'), 'service');
select is(pg_temp.sg() || '/' || (pg_temp.sgrule('service_no_next_step') #>> '{numbers,recorded}'),
  'service_no_next_step:1:121000:est:open_next_steps/10', '3.56b a test number''s visit does not count');
-- L03's visit at 00:30 Cairo (22:30 UTC the day before) and the booking it came from, made before it on that same
-- clinic day: a booking on the visit's own clinic day is not a next step (the UTC day would have counted it).
update public.visits set visited_at = ((now() at time zone 'Africa/Cairo')::date - 5)::timestamp at time zone 'Africa/Cairo'
                                      + interval '30 minutes'
 where id = pg_temp.v('visitL03');
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status,
                                 booking_mode, created_at)
values (gen_random_uuid(), pg_temp.org(), (select id from public.branches where org_id = pg_temp.org() limit 1),
        public._uuid_v5(pg_temp.org()::text || 'ad_sample|doctor'), pg_temp.person('growth_sample', 'L03'), 'new', 'whatsapp',
        (now() at time zone 'Africa/Cairo')::date - 5, '00:15', '00:45', 'done', 'fixed_time',
        ((now() at time zone 'Africa/Cairo')::date - 5)::timestamp at time zone 'Africa/Cairo');
select is(pg_temp.sg(), 'service_no_next_step:1:121000:est:open_next_steps',
  '3.56c the visit''s day is the clinic''s day: the booking of that same day is not a next step');
select pg_temp.th('{"sugg_service_min": 11}'::jsonb);
select is(pg_temp.sg(), 'none', '3.57 under the clinic''s minimum of times: gone');

-- 8. Weak ad (owner only): over 14 days A1 spent 100.00 with 2 bookings, A2 300.00 with none (the account: 400.00 for
--    2 bookings, 200.00 a booking); A2 is the weak one, 300.00 at stake, A1 the best.
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status,
                                 booking_mode, created_at)
select gen_random_uuid(), pg_temp.org(), (select id from public.branches where org_id = pg_temp.org() limit 1),
       public._uuid_v5(pg_temp.org()::text || 'ad_sample|doctor'), pg_temp.person('growth_test', 'N' || i), 'new', 'whatsapp',
       current_date + 3, '1' || i || ':00', '1' || i || ':15', 'booked', 'fixed_time', now() - interval '1 day'
  from generate_series(1, 2) i;
insert into public.ad_spend_days (id, org_id, account_id, ad_meta_id, adset_meta_id, campaign_meta_id, day, spend_minor)
values (gen_random_uuid(), pg_temp.org(), pg_temp.v('acc'), '120000000000101', '120000000000011', '120000000000001',
        (now() at time zone 'Africa/Cairo')::date - 1, 10000),
       (gen_random_uuid(), pg_temp.org(), pg_temp.v('acc'), '120000000000102', '120000000000011', '120000000000001',
        (now() at time zone 'Africa/Cairo')::date - 1, 30000);
select is(pg_temp.sg() || '/' || (pg_temp.sgrule('weak_ad') ->> 'subject') || '/' || (pg_temp.sgrule('weak_ad') #>> '{numbers,best_ad_id}'),
  'weak_ad:1:30000:open_ad/120000000000102/120000000000101',
  '3.58 weak ad: A2 with 300.00 at stake, the best ad of the period named');
-- Two bookings from ad A3, which spent nothing in the window: they are left out of the cost per booking, as their
-- spend is (review fix; with them the account's cost per booking would be 100.00 and A2's multiple 3.0).
insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle, created_at, first_branch_id)
select pg_temp.person('growth_test', 'M' || i), pg_temp.org(), 'GRT-M' || i, 'Sample lead M' || i, '+2010000198' || lpad(i::text, 3, '0'),
       'whatsapp', 'lead', least(now() - interval '40 days', timestamptz '2026-09-15 10:00+00'), (select id from public.branches where org_id = pg_temp.org() limit 1)
  from generate_series(1, 2) i;
insert into public.ad_touches (id, org_id, contact_id, channel, ad_id, click_id, headline, source_type, touched_at, created_at)
select gen_random_uuid(), pg_temp.org(), pg_temp.person('growth_test', 'M' || i), 'whatsapp', '120000000000103',
       'SAMPLE-CLID-M' || i, 'Sample third ad', 'ad', least(now() - interval '40 days', timestamptz '2026-09-15 10:00+00'), least(now() - interval '40 days', timestamptz '2026-09-15 10:00+00')
  from generate_series(1, 2) i;
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status,
                                 booking_mode, created_at)
select gen_random_uuid(), pg_temp.org(), (select id from public.branches where org_id = pg_temp.org() limit 1),
       public._uuid_v5(pg_temp.org()::text || 'ad_sample|doctor'), pg_temp.person('growth_test', 'M' || i), 'new', 'whatsapp',
       current_date + 4, '1' || i || ':00', '1' || i || ':15', 'booked', 'fixed_time', now() - interval '1 day'
  from generate_series(1, 2) i;
select is(pg_temp.sg() || '/' || (pg_temp.sgrule('weak_ad') #>> '{numbers,multiple}') || '/'
          || (pg_temp.sgrule('weak_ad') #>> '{numbers,cost_per_booking_minor}'),
  'weak_ad:1:30000:open_ad/1.5/20000', '3.58b bookings of an ad with no spend in the window are not in the cost per booking');
select is(pg_temp.sg(false), 'none', '3.59 never for a member without reports.money_ads');
update public.ad_spend_days set spend_minor = 0 where org_id = pg_temp.org() and day = (now() at time zone 'Africa/Cairo')::date - 1;
select is(pg_temp.sg(), 'none', '3.60 no spend: gone');

-- 9. Change a message: F2's step had 50 sent and 5 stops three days ago.
insert into public.flow_step_stats (id, org_id, flow_id, version_id, step_id, day, split_side, entered, sent, delivered, read,
                                    replied, booked, stopped)
values (gen_random_uuid(), pg_temp.org(), pg_temp.flow('sample_recall_6m'),
        pg_temp.person('growth_sample', 'version|sample_recall_6m'), pg_temp.person('growth_sample', 'step|sample_recall_6m'),
        (now() at time zone 'Africa/Cairo')::date - 3, '', 50, 50, 50, 20, 5, 0, 5);
select is(pg_temp.sg() || '/' || (pg_temp.sgrule('change_message') ->> 'subject'),
  'change_message:1:-:open_message/' || pg_temp.person('growth_sample', 'step|sample_recall_6m'),
  '3.61 change a message: the step with the warning (no money at stake)');
select pg_temp.nm();
update public.flow_step_stats set stopped = 0 where step_id = pg_temp.person('growth_sample', 'step|sample_recall_6m')
   and day = (now() at time zone 'Africa/Cairo')::date - 3;
select is(pg_temp.sg(), 'none', '3.62 no warning: gone');

-- 10. Old balances: an unpaid invoice of 700.00 issued 40 days ago.
insert into public.invoices (id, org_id, number, contact_id, branch_id, currency, subtotal_minor, total_minor, line_count,
                             issued_at, issued_by)
values (gen_random_uuid(), pg_temp.org(), 'GRT-Z-I000001', pg_temp.person('growth_sample', 'E05'),
        (select id from public.branches where org_id = pg_temp.org() limit 1), 'EGP', 70000, 70000, 1,
        now() - interval '40 days', pg_temp.v('owner'));
select is(pg_temp.sg(), 'old_balances:1:70000:open_debts', '3.63 collect old balances: 1 person, 700.00, the Debts report');
select pg_temp.nm();
-- T01 (a test number) owes 500.00 on an invoice of 40 days: not a person, so not counted (review fix).
insert into public.invoices (id, org_id, number, contact_id, branch_id, currency, subtotal_minor, total_minor, line_count,
                             issued_at, issued_by)
values (gen_random_uuid(), pg_temp.org(), 'GRT-Z-I000003', pg_temp.person('growth_sample', 'T01'),
        (select id from public.branches where org_id = pg_temp.org() limit 1), 'EGP', 50000, 50000, 1,
        now() - interval '40 days', pg_temp.v('owner'));
select is(pg_temp.sg(), 'old_balances:1:70000:open_debts', '3.63b a test number''s balance does not count');

-- Together, ordered by money at stake then the rule order.
select pg_temp.th('{"sugg_race_min_leads": 5}'::jsonb);
select is(pg_temp.sg(), 'turn_on_race:5:605000:est:turn_on_flow,old_balances:1:70000:open_debts',
  '3.64 ordered by money at stake (FR-035)');
set local request.jwt.claims to '{"role":"service_role"}';
select is((select string_agg(e ->> 'rule', ',') from jsonb_array_elements(public.growth_suggestions(pg_temp.org(), current_date)) e),
  'turn_on_race,old_balances', '3.65 growth_suggestions (as of today) gives the same');
reset request.jwt.claims;
set local role authenticated;
select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a1');
select throws_ok($$select public.growth_suggestions(pg_temp.org(), current_date)$$, 'P0001', 'not_allowed',
  '3.66 a receptionist may not read the suggestions');
reset role;
reset request.jwt.claims;

-- Without reports.money_ads no rule carries money, and the order is the rule order alone (review fix): E05 owes
-- 6,000.00 more, so with money the balances (6,700.00) come before the race (6,050.00).
insert into fx values ('inv2', gen_random_uuid());
insert into public.invoices (id, org_id, number, contact_id, branch_id, currency, subtotal_minor, total_minor, line_count,
                             issued_at, issued_by)
values (pg_temp.v('inv2'), pg_temp.org(), 'GRT-Z-I000002', pg_temp.person('growth_sample', 'E05'),
        (select id from public.branches where org_id = pg_temp.org() limit 1), 'EGP', 600000, 600000, 1,
        now() - interval '40 days', pg_temp.v('owner'));
select is(pg_temp.sg(), 'old_balances:1:670000:open_debts,turn_on_race:5:605000:est:turn_on_flow',
  '3.66b with money: ordered by money at stake');
select is(pg_temp.sg(false), 'turn_on_race:5:-:est:turn_on_flow,old_balances:1:-:open_debts',
  '3.66c without money: no money on any rule, in the rule order');
set local role authenticated;
select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a4');
select is((select string_agg((e ->> 'rule') || ':' || coalesce(e ->> 'money_minor', '-'), ',')
             from jsonb_array_elements(public.growth_suggestions(pg_temp.org(), current_date)) e),
  'turn_on_race:-,old_balances:-', '3.66d a reports.growth-only member sees no balances and no estimates (FR-003)');
reset role;
reset request.jwt.claims;
select is((select string_agg(distinct rule, ',' order by rule) || '/' || count(*) filter (where money is not null)
             from sg_nm),
  'answer_faster,call_ready,change_message,old_balances,plan_not_done,recall_not_booked,service_no_next_step,turn_on_race,turn_on_reminders/0',
  '3.66e every rule but the weak ad held without money above, none with money');
-- Invoices are insert-only (forbid_change trigger), so the test's own fixture row is moved with triggers off, not by a
-- product path: the row only exists to prove the money ordering above.
set local session_replication_role = replica;
update public.invoices set issued_at = now() where id = pg_temp.v('inv2');
update public.appointments set date = date - (current_date - date '2026-11-25')
 where id in (select id from fx_moved);
set local session_replication_role = origin;

-- (4) Weekly report (T040, against M9 20270105100800_growth_weekly): the week of 2026-11-07 against the sheet
-- (specs/019-reports/fixtures/expected_growth.json `weekly_2026_11_07`). (The setup's hand-made row is the week of
-- 2026-10-31.)
insert into fx_e select 'wk1107', public.growth_weekly_prepare(pg_temp.org(), date '2026-11-07');
create function pg_temp.wk(p_week date) returns jsonb language sql as $$
  select to_jsonb(r) from public.growth_weekly_reports r where r.org_id = pg_temp.org() and r.week_start = p_week $$;
select is((select (j ->> 'state') || '/' || (j ->> 'id') from fx_e where k = 'wk1107'),
  'ready/' || public._uuid_v5(pg_temp.org()::text || 'weekly' || '2026-11-07'), '4.1 the week of 7 Nov is prepared, ready');
select is(public.growth_weekly_prepare(pg_temp.org(), date '2026-11-07') ->> 'skipped', 'exists',
  '4.2 a second call for the same week does nothing (one row per clinic and week)');
select is((select concat_ws(',', f #>> '{earned,this}', f #>> '{earned,before}', f #>> '{earned,parts_this,ads}',
                            f #>> '{earned,parts_this,flows_new}', f #>> '{earned,parts_this,brought_back}',
                            f #>> '{earned,parts_before,brought_back}', f #>> '{earned_since_start,amount_minor}')
             from (select pg_temp.wk('2026-11-07') -> 'figures' as f) x),
  '250000,-50000,0,100000,150000,-50000,3200000',
  '4.3 earned 2,500 against -500 the week before, with its parts, and 32,000 since the start (the sheet)');
select is((select concat_ws(',', f #>> '{leads,this}', f #>> '{leads,before}', f #>> '{bookings,this}', f #>> '{bookings,before}',
                            f #>> '{arrivals,this}', f #>> '{arrivals,before}', f #>> '{revenue_minor,this}',
                            f #>> '{revenue_minor,before}')
             from (select pg_temp.wk('2026-11-07') -> 'figures' as f) x),
  '2,1,1,3,2,2,250000,170000', '4.4 leads, bookings, arrivals and revenue with the week before (the sheet)');
select is((select concat_ws(',', f #>> '{spend_minor,this}', f #>> '{spend_minor,before}', f #>> '{message_cost_minor,this}',
                            f #>> '{message_cost_minor,before}')
             from (select pg_temp.wk('2026-11-07') -> 'figures' as f) x),
  '0,37050,10000,0', '4.5 ad spend (October 31st''s 370.50 falls in the week before) and message cost (the sheet)');
select is((select jsonb_array_length(j -> 'suggestions')::text || '/' || (j #>> '{suggestions,0,rule}') || '/'
                  || (not (j -> 'suggestions' -> 0 ? 'people'))::text
             from (select pg_temp.wk('2026-11-07') as j) x),
  '2/turn_on_race/true', '4.6 the top suggestions at preparation, without the people behind them');
select is((select string_agg(audience || ':' || subject_key || ':' || (closed_at is null)::text, ',')
             from public.growth_alerts where org_id = pg_temp.org() and kind = 'weekly_ready'),
  'money_ads:2026-11-07:true', '4.7 the owner''s notice: one weekly_ready alert for reports.money_ads (FR-043)');

-- A payment for the week recorded afterwards: the report stays, its late entries say so (Q24). In one transaction
-- every row reached the server at the same moment, so the report is moved an hour back: then the week's 6 rows of the
-- sample (2 payments, 2 appointments, 2 arrivals) count as late too, and the new payment makes 7.
update public.growth_weekly_reports set prepared_at = prepared_at - interval '1 hour'
 where org_id = pg_temp.org() and week_start = date '2026-11-07';
insert into fx_e select 'w1107_figs', pg_temp.wk('2026-11-07') -> 'figures';
-- Calendar independence: growth_late_entries only recounts reports of the last 63 days, and the sample week sits in
-- November 2026. So for 4.8 to 4.10 the report and the rows dated in its week move by the same whole days, to the week
-- that began 7 to 63 days ago with none of the clinic's other rows (always inside the recount's 63 days), and move
-- back after 4.10. The recount sees the same
-- structure on any day; the product function and its window are untouched. (Triggers off: fixture, not a product path.)
create temp table fx_sp as select p.id from public.payments p
 where p.org_id = pg_temp.org() and (p.paid_at at time zone 'Africa/Cairo')::date between date '2026-11-07' and date '2026-11-13';
create temp table fx_sa as select a.id from public.appointments a
 where a.org_id = pg_temp.org() and a.date between date '2026-11-07' and date '2026-11-13';
create temp table fx_sq as select q.id from public.queue_tickets q
 where q.org_id = pg_temp.org() and q.date between date '2026-11-07' and date '2026-11-13';
-- The target week: the latest week (start 7..63 days ago) in which the clinic has no other payment, appointment or ticket.
create temp table fx_off as
  select (w.s - date '2026-11-07')::int as d
    from (select current_date - n as s from generate_series(7, 63) n) w
   where not exists (select 1 from public.growth_weekly_reports r where r.org_id = pg_temp.org() and r.week_start = w.s)
     and not exists (select 1 from public.payments p where p.org_id = pg_temp.org() and p.id not in (select id from fx_sp)
                       and (p.paid_at at time zone 'Africa/Cairo')::date between w.s and w.s + 6)
     and not exists (select 1 from public.appointments p where p.org_id = pg_temp.org() and p.id not in (select id from fx_sa)
                       and p.date between w.s and w.s + 6)
     and not exists (select 1 from public.queue_tickets p where p.org_id = pg_temp.org() and p.id not in (select id from fx_sq)
                       and p.date between w.s and w.s + 6)
   order by w.s desc limit 1;
set local session_replication_role = replica;
update public.payments set paid_at = paid_at + (select d from fx_off) * interval '1 day' where id in (select id from fx_sp);
update public.appointments set date = date + (select d from fx_off) where id in (select id from fx_sa);
update public.queue_tickets set date = date + (select d from fx_off) where id in (select id from fx_sq);
update public.growth_weekly_reports set week_start = week_start + (select d from fx_off), week_end = week_end + (select d from fx_off)
 where org_id = pg_temp.org() and week_start = date '2026-11-07';
set local session_replication_role = origin;
create function pg_temp.wkm() returns jsonb language sql as $$ select pg_temp.wk(date '2026-11-07' + (select d from fx_off)) $$;
select ok(public.growth_late_entries() >= 1, '4.8 the nightly recount runs');
select is((pg_temp.wkm() ->> 'late_entries')::int, 6, '4.8b the week''s 6 sample rows count as late once the report is moved back');
insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id, payment_method_id, amount_minor,
                             currency, received_by, paid_at, created_at)
values (gen_random_uuid(), pg_temp.org(), 'GRT-Z-R000001', gen_random_uuid(), 'deposit', pg_temp.person('growth_sample', 'E04'),
        (select id from public.branches where org_id = pg_temp.org() limit 1),
        (select id from public.payment_methods where org_id = pg_temp.org() and code = 'cash'), 25000, 'EGP',
        pg_temp.v('owner'), timestamptz '2026-11-10 12:00+00' + (select d from fx_off) * interval '1 day', now());
insert into fx_sp select id from public.payments where org_id = pg_temp.org() and receipt_no = 'GRT-Z-R000001';
insert into fx_e select 'late_n', to_jsonb(public.growth_late_entries());
select is((select f.j ->> 0 from (select jsonb_build_array(x.j ->> 'late_entries') as j
             from (select pg_temp.wkm() as j) x) f) || '/' || (select j::text from fx_e where k = 'late_n')
          || '/' || ((pg_temp.wkm() -> 'figures') = (select fx_e.j from fx_e where k = 'w1107_figs'))::text,
  '7/1/true', '4.9 a payment of the week recorded afterwards makes 7 late entries (6 before it); the frozen figures unchanged (FR-042)');
select is(public.growth_late_entries(), 0, '4.10 a second recount changes nothing');
set local session_replication_role = replica;
update public.growth_weekly_reports set week_start = week_start - (select d from fx_off), week_end = week_end - (select d from fx_off)
 where org_id = pg_temp.org() and week_start = date '2026-11-07' + (select d from fx_off);
update public.payments set paid_at = paid_at - (select d from fx_off) * interval '1 day' where id in (select id from fx_sp);
update public.appointments set date = date - (select d from fx_off) where id in (select id from fx_sa);
update public.queue_tickets set date = date - (select d from fx_off) where id in (select id from fx_sq);
set local session_replication_role = origin;

-- A week with nothing, and a switched-off clinic, still get a report saying so (FR-044).
select is(public.growth_weekly_prepare(pg_temp.org(), date '2026-08-01') ->> 'state', 'no_activity', '4.11 an empty week: no activity');
update public.app_config set switches = coalesce(switches, '{}'::jsonb) || '{"growth": false}'::jsonb where org_id = pg_temp.v('orgB');
insert into public.app_config (org_id, switches) select pg_temp.v('orgB'), '{"growth": false}'::jsonb
 where not exists (select 1 from public.app_config where org_id = pg_temp.v('orgB'));
select is(public.growth_weekly_prepare(pg_temp.v('orgB'), date '2026-11-07') ->> 'state', 'clinic_off', '4.12 a switched-off clinic: clinic off');
select is((select count(*)::int from public.growth_alerts where org_id = pg_temp.org() and kind = 'weekly_ready' and closed_at is null),
  1, '4.13 one open notice, the latest week''s: an older week prepared later opens none');
update public.growth_alerts set opened_at = now() - interval '8 days' where org_id = pg_temp.org() and kind = 'weekly_ready';
select public.growth_late_entries();
select is((select count(*)::int from public.growth_alerts where org_id = pg_temp.org() and kind = 'weekly_ready' and closed_at is null),
  0, '4.14 the notice closes after 7 days (kept in history)');

-- Trial T2: the daily work is due on the week's first morning in each zone, from 04:00 local (no ad pull in clinic B).
update public.organizations set timezone = 'Asia/Riyadh' where id = pg_temp.v('orgB');
update public.growth_settings set last_daily_day = date '2026-11-27' where org_id in (pg_temp.org(), pg_temp.v('orgB'));
select is(concat_ws(',', public._growth_daily_due(pg_temp.v('orgB'), timestamptz '2026-11-28 03:59+03'),
                         public._growth_daily_due(pg_temp.v('orgB'), timestamptz '2026-11-28 04:00+03'),
                         public._growth_daily_due(pg_temp.org(), timestamptz '2026-11-28 05:59+02'),
                         public._growth_daily_due(pg_temp.org(), timestamptz '2026-11-28 06:00+02')),
  'f,t,f,t', '4.15 T2: due from 04:00 in Riyadh (no ad pull), by 06:00 in Cairo whatever the pull — before 08:00 local');
set local role authenticated;
select pg_temp.as_user('a1900000-0000-4000-8000-00000000000a');
select throws_ok($$select public.growth_weekly_prepare(pg_temp.org(), date '2026-11-14')$$, '42501', null,
  '4.16 preparing a weekly report is server only');
select is((select count(*)::int from public.growth_weekly_reports where org_id = pg_temp.org()), 3,
  '4.17 the owner reads the clinic''s weekly reports (reports.money_ads)');
select pg_temp.as_user('a1900000-0000-4000-8000-0000000000a4');
select is((select count(*)::int from public.growth_weekly_reports where org_id = pg_temp.org()), 0,
  '4.18 a reports.growth branch manager reads none');
reset role;
reset request.jwt.claims;

-- (6) The console's actions (M10, review fix 20270120100000): platform_growth_set and platform_growth_prepare for a
-- real platform admin only, so every platform_audit row names its admin; the start date at most the clinic's today.
insert into auth.users (id, email) values ('a1900000-0000-4000-8000-0000000000ad', 'e19.platform@staff.synapse.invalid');
insert into public.platform_admins (user_id, display_name) values ('a1900000-0000-4000-8000-0000000000ad', 'Sample admin');
set local request.jwt.claims to '{"role":"service_role"}';
select throws_ok(format('select public.platform_growth_set(%L, %L::jsonb)', pg_temp.org(), '{"week_start": 1}'),
  'P0001', 'not_allowed', '6.1 the service role may not set a clinic''s Growth settings (no admin to audit)');
select throws_ok(format('select public.platform_growth_prepare(%L)', pg_temp.org()),
  'P0001', 'not_allowed', '6.2 nor prepare now');
reset request.jwt.claims;
set local role authenticated;
select pg_temp.as_user('a1900000-0000-4000-8000-0000000000ad');
select throws_ok(format('select public.platform_growth_set(%L, %L::jsonb)', pg_temp.org(),
                        jsonb_build_object('start_date', (now() at time zone 'Africa/Cairo')::date + 1, 'reason', 'Sample')),
  'P0001', 'invalid_value', '6.3 a start date after the clinic''s today is refused');
select is(public.platform_growth_set(pg_temp.org(), jsonb_build_object('start_date', (now() at time zone 'Africa/Cairo')::date,
                                                                    'reason', 'Sample start')) ->> 'changed',
  '["start_date"]', '6.4 a platform admin sets the start date to the clinic''s today');
select is((public.platform_growth_prepare(pg_temp.org()) ? 'day')::text, 'true', '6.5 and prepares now');
reset role;
reset request.jwt.claims;
select is((select string_agg(action || ':' || (admin_id = 'a1900000-0000-4000-8000-0000000000ad')::text, ',' order by action)
             from public.platform_audit where org_id = pg_temp.org() and action in ('growth_start_set', 'growth_prepare_now')),
  'growth_prepare_now:true,growth_start_set:true', '6.6 each audited with the admin');

select * from finish();
rollback;
