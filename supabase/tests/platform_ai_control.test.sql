-- platform_ai_control: migration 20270607010000. New tables are server-only (RLS on, no client policy, no grants); Bo's
-- settings and the clinic agent's platform settings are saved with a version row and an audit row, restorable; the
-- per-clinic switch and the daily cap stop the agent's gate; new clinics start from the platform defaults.
-- All people and clinics are made up.
begin;
select plan(28);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
insert into auth.users (id, email) values
  ('a7000000-0000-4000-8000-0000000000a7', 'pgtap.aictl.owner@staff.synapse.invalid'),
  ('f7000000-0000-4000-8000-0000000000f7', 'pgtap.aictl.admin@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('AI Ctl Clinic', '[{"name":"Main","code":"AC"}]'::jsonb,
  'a7000000-0000-4000-8000-0000000000a7', 'Owner A', 'pgtap.aictl');
reset request.jwt.claims;

-- 1. Server-only tables.
select is((select count(*)::int from pg_tables where schemaname = 'public'
            and tablename in ('platform_ai_versions', 'site_chat_files', 'ai_agent_platform', 'ai_agent_clinic_override')
            and rowsecurity), 4, 'the four new tables have row level security on');
select is((select count(*)::int from pg_policies where schemaname = 'public'
            and tablename in ('platform_ai_versions', 'site_chat_files', 'ai_agent_platform', 'ai_agent_clinic_override')),
          0, 'and no policy, so no client can read or write them');
select is((select count(*)::int from information_schema.role_table_grants
            where table_schema = 'public' and grantee in ('anon', 'authenticated')
              and table_name in ('platform_ai_versions', 'site_chat_files', 'ai_agent_platform', 'ai_agent_clinic_override')),
          0, 'anon and authenticated hold no table privilege on them');
select is(has_function_privilege('authenticated', 'public.site_chat_settings_apply(uuid, jsonb, text)', 'execute'), false,
          'a signed-in user cannot run the save function');
select is(has_function_privilege('service_role', 'public.platform_ai_agent_apply(uuid, jsonb, text)', 'execute'), true,
          'the service role can');

-- 2. Bo settings: save makes a version and an audit row; invalid values are refused; restore brings an old state back.
select is((select version from public.site_chat_settings where id = 1), (select max(version) from public.platform_ai_versions where scope = 'bo'),
          'the baseline version matches the settings');
create temp table v0 as select version from public.site_chat_settings where id = 1;
select is(public.site_chat_settings_apply('f7000000-0000-4000-8000-0000000000f7',
          '{"persona":"Be warm","temperature":0.7,"max_tokens":300,"model":"gemini-3.5-flash","collect_leads":false}'::jsonb, 'first'),
          (select version + 1 from v0), 'a save returns the next version');
select is((select temperature::text || '/' || max_tokens::text || '/' || collect_leads::text from public.site_chat_settings where id = 1),
          '0.70/300/false', 'the values are stored');
select is((select changed_by::text || '/' || note from public.platform_ai_versions where scope = 'bo' order by version desc limit 1),
          'f7000000-0000-4000-8000-0000000000f7/first', 'the version row says who and why');
select is((select count(*)::int from public.platform_audit where action = 'bo_settings_set' and admin_id = 'f7000000-0000-4000-8000-0000000000f7'),
          1, 'the audit row is written');
select throws_ok($$select public.site_chat_settings_apply(null, '{"temperature":9}'::jsonb, 'x')$$, '23514', null, 'a temperature out of range is refused');
select throws_ok($$select public.site_chat_settings_apply(null, '{"model":"Bad Model"}'::jsonb, 'x')$$, '23514', null, 'a bad model name is refused');
select is((select temperature::text from public.site_chat_settings where id = 1), '0.70', 'a refused save changes nothing');
select is(public.site_chat_settings_apply('f7000000-0000-4000-8000-0000000000f7', '{"model":""}'::jsonb, 'back to default'),
          (select version + 2 from v0), 'an empty model means the platform default');
select is((select model from public.site_chat_settings where id = 1), null, 'stored as null');
select is(public.site_chat_settings_restore('f7000000-0000-4000-8000-0000000000f7', (select version from v0)),
          (select version + 3 from v0), 'restoring an old version makes a new one');
select is((select persona like 'Personality:%' from public.site_chat_settings where id = 1), true, 'and brings the old text back');
select throws_ok($$select public.site_chat_settings_restore(null, 99999)$$, 'P0001', null, 'an unknown version is refused');

-- 3. Clinic agent: switch, daily cap, defaults for new clinics.
select is(public.ai_agent_gate((select v from fx where k = 'org'), 'message'), 'ok', 'the gate is open at first');
select is((select (public.platform_ai_clinic_apply('f7000000-0000-4000-8000-0000000000f7', (select v from fx where k = 'org'),
          '{"force_off":true,"force_off_reason":"abuse"}'::jsonb)) ->> 'force_off'), 'true', 'the platform switches one clinic off');
select is(public.ai_agent_gate((select v from fx where k = 'org'), 'message'), 'off', 'the gate stops it');
select is((select public.ai_agent_platform_for((select v from fx where k = 'org')) ->> 'force_off'), 'true', 'ai-agent reads the switch');
select public.platform_ai_clinic_apply('f7000000-0000-4000-8000-0000000000f7', (select v from fx where k = 'org'), '{"force_off":false}'::jsonb);
create temp table av as select public.platform_ai_agent_apply('f7000000-0000-4000-8000-0000000000f7',
  '{"guidance":"Thank every customer","defaults":{"handover_after_unknown":4,"tone":"brief"},"quota":{"daily_messages":2}}'::jsonb, 'defaults') as v;
select is((select v from av), (select max(version) from public.platform_ai_versions where scope = 'agent'), 'platform settings are saved with a version');
select throws_ok($$select public.platform_ai_agent_apply(null, '{"defaults":{"tone":"rude"}}'::jsonb, 'x')$$, 'P0001', null, 'a bad default is refused');
select is((select (public.ai_agent_platform_for((select v from fx where k = 'org')) ->> 'guidance')), 'Thank every customer', 'guidance reaches the agent');

-- A clinic created after the defaults were set starts from them; the daily reply cap stops the gate.
insert into auth.users (id, email) values ('a8000000-0000-4000-8000-0000000000a8', 'pgtap.aictl.owner2@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org2', public.create_clinic('AI Ctl Two', '[{"name":"Main","code":"AT"}]'::jsonb,
  'a8000000-0000-4000-8000-0000000000a8', 'Owner B', 'pgtap.aictl2');
reset request.jwt.claims;
insert into public.ai_agent_settings (org_id, agent_name) select v, 'Two' from fx where k = 'org2';
select is((select tone || '/' || handover_after_unknown::text from public.ai_agent_settings where org_id = (select v from fx where k = 'org2')),
          'brief/4', 'a new clinic starts from the platform defaults');
insert into public.ai_agent_runs (org_id, kind, model, billable, units, outcome)
select v, 'message', 'rule', true, 1, 'ok' from fx, generate_series(1, 2) where k = 'org2';
select is(public.ai_agent_gate((select v from fx where k = 'org2'), 'message'), 'daily_cap', 'the daily reply cap stops the gate');
select is(public.ai_agent_gate((select v from fx where k = 'org2'), 'comments'), 'ok', 'it does not stop comment handling');

select * from finish();
rollback;
