-- specs/018 server contract, tests (few, by the owner's instruction): 1 attribution (T026, needs M5 ads_report and
-- the sample seed), 2 spend saves (T021, against M2 20261230100100_ads_connect and M3 20261230100200_ads_pull),
-- 3 outcomes (T034, needs M6), 4 visibility and isolation (against M1 20261230100000_ads_tables). Groups 1 and 3 are
-- added by their tasks; the plan grows with them.
-- Run with tool/pgtap_wrap.py through the Supabase MCP (nothing is kept). Phone numbers are fake.
begin;
select plan(36);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.v(p_k text) returns uuid language sql as $$ select v from fx where k = p_k $$;
grant execute on function pg_temp.v(text) to public;
create function pg_temp.org() returns uuid language sql as $$ select pg_temp.v('orgA') $$;
grant execute on function pg_temp.org() to public;

insert into auth.users (id, email) values
  ('a1800000-0000-4000-8000-00000000000a', 'e18.a@staff.synapse.invalid'),
  ('b1800000-0000-4000-8000-00000000000b', 'e18.b@staff.synapse.invalid'),
  ('a1800000-0000-4000-8000-0000000000a1', 'e18.recep@staff.synapse.invalid'),
  ('a1800000-0000-4000-8000-0000000000a2', 'e18.doctor@staff.synapse.invalid'),
  ('a1800000-0000-4000-8000-0000000000a3', 'e18.acct@staff.synapse.invalid'),
  ('a1800000-0000-4000-8000-0000000000a4', 'e18.mgr@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Ads A', '[{"name":"Main","code":"DA"}]'::jsonb,
  'a1800000-0000-4000-8000-00000000000a', 'Owner A', 'e18.a');
insert into fx select 'orgB', public.create_clinic('Ads B', '[{"name":"Main","code":"DB"}]'::jsonb,
  'b1800000-0000-4000-8000-00000000000b', 'Owner B', 'e18.b');
reset request.jwt.claims;
update public.organizations set settings = coalesce(settings, '{}'::jsonb) || '{"country":"EG"}'::jsonb, timezone = 'Africa/Cairo'
 where id in (select v from fx where k in ('orgA', 'orgB'));

-- Staff of clinic A on the four system roles that must never see spend.
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.org(), u.uid::uuid, (select r.id from public.roles r where r.org_id = pg_temp.org() and r.key = u.role_key),
       'Staff ' || u.role_key, 'e18.' || u.role_key
  from (values ('a1800000-0000-4000-8000-0000000000a1', 'receptionist'),
               ('a1800000-0000-4000-8000-0000000000a2', 'doctor'),
               ('a1800000-0000-4000-8000-0000000000a3', 'accountant'),
               ('a1800000-0000-4000-8000-0000000000a4', 'branch_manager')) as u(uid, role_key);

-- Clinic A's (fake) ad account with one campaign, ad set and ad, a day of spend and a rate.
insert into fx values ('accA', gen_random_uuid());
insert into public.ad_accounts (id, org_id, meta_account_id, name, currency, timezone_name, is_sample)
values (pg_temp.v('accA'), pg_temp.org(), '900000000000018', 'Test ads A', 'EGP', 'Africa/Cairo', true);
insert into public.ad_objects (org_id, account_id, level, meta_id, parent_meta_id, name) values
  (pg_temp.org(), pg_temp.v('accA'), 'campaign', '9100018', null, 'Campaign'),
  (pg_temp.org(), pg_temp.v('accA'), 'adset', '9200018', '9100018', 'Ad set'),
  (pg_temp.org(), pg_temp.v('accA'), 'ad', '9300018', '9200018', 'Ad');
insert into public.ad_spend_days (id, org_id, account_id, ad_meta_id, adset_meta_id, campaign_meta_id, day, spend_minor)
values (public._uuid_v5(pg_temp.org()::text || '9300018' || '2026-10-01'), pg_temp.org(), pg_temp.v('accA'),
        '9300018', '9200018', '9100018', date '2026-10-01', 125000);
insert into public.ad_fx_rates (org_id, month, from_currency, to_currency, rate_ppm)
values (pg_temp.org(), date '2026-10-01', 'USD', 'EGP', 50100000);

-- A reader: how many of clinic A's ad rows of each kind the signed-in member sees.
create function pg_temp.spend_rows(p_org uuid) returns int language sql as $$
  select (select count(*)::int from public.ad_spend_days where org_id = p_org)
       + (select count(*)::int from public.ad_objects where org_id = p_org)
       + (select count(*)::int from public.ad_fx_rates where org_id = p_org) $$;
grant execute on function pg_temp.spend_rows(uuid) to public;
create function pg_temp.as_user(p_uid text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function pg_temp.as_user(text) to public;

-- (4) Visibility and isolation.
select is((select group_key || '/' || is_sensitive::text from public.permission_catalogue() where key = 'reports.money_ads'),
  'reports/true', '4.1 reports.money_ads is in the catalogue (Reports group, sensitive)');
select is((select array_agg(key order by key) from public.role_templates() where permissions ? 'reports.money_ads'),
  array['owner'], '4.2 only the owner template holds it');
select is((select count(*)::int from public.roles where key in ('owner', 'synapse_team') and not (permissions ? 'reports.money_ads')),
  0, '4.3 every owner and Synapse team role holds it (backfill)');
select is((select send_outcomes from public.ad_settings where org_id = pg_temp.org()), true,
  '4.4 create_clinic seeds the ad settings, sending on outside the Gulf');
update public.organizations set settings = settings || '{"country":"SA"}'::jsonb where id = pg_temp.v('orgB');
select is((select send_outcomes from public.ad_settings where org_id = pg_temp.v('orgB')), false,
  '4.5 a Gulf clinic starts with sending off until the owner turns it on (decision 2)');
select is((select id from public.ad_settings where org_id = pg_temp.org()), public._uuid_v5(pg_temp.org()::text || 'ad_settings'),
  '4.6 the settings row has the id every device computes');

set local role authenticated;
select pg_temp.as_user('a1800000-0000-4000-8000-00000000000a');
select is(pg_temp.spend_rows(pg_temp.org()), 5, '4.7 the owner reads the clinic''s spend, objects and rates');
select throws_ok($$select public.save_role(gen_random_uuid(), 'Marketing', array['reports.money_ads'], '{}'::jsonb)$$,
  'P0001', 'owner_only_permission', '4.8 save_role refuses reports.money_ads in a custom role');
select throws_ok(format($q$select public.save_role(%L, 'receptionist',
    (select array_agg(k) || 'reports.money_ads' from jsonb_each_text(permissions) e(k, v) where v = 'true'), '{}'::jsonb)
    from public.roles where id = %L$q$,
    (select id from public.roles where org_id = pg_temp.org() and key = 'receptionist'),
    (select id from public.roles where org_id = pg_temp.org() and key = 'receptionist')),
  'P0001', 'owner_only_permission', '4.9 nor in a system role other than the owner''s');
insert into fx select 'copy', (public.copy_role((select id from public.roles where org_id = pg_temp.org() and key = 'owner'),
  gen_random_uuid(), 'Owner copy') ->> 'id')::uuid;
select ok((select not (permissions ? 'reports.money_ads') and permissions ? 'reports.view'
             from public.roles where id = pg_temp.v('copy')),
  '4.10 a copy of the owner''s role keeps everything but reports.money_ads');
select throws_ok($$select count(*) from public.ad_outcomes$$, '42501', null, '4.11 outcomes are server only');
select throws_ok($$select count(*) from public.ad_pull_runs$$, '42501', null, '4.12 pull runs are server only');
select throws_ok($$select count(*) from public.ad_secrets$$, '42501', null, '4.13 the secrets table is server only');
select throws_ok(format($q$select public.merge_row('ad_spend_days', %L, 'PATCH', '{"spend_minor": 1}'::jsonb, now())$q$,
    public._uuid_v5(pg_temp.org()::text || '9300018' || '2026-10-01')),
  'P0001', null, '4.14 merge_row refuses spend rows');
select throws_ok(format($q$select public.merge_row('ad_accounts', %L, 'PATCH', '{"name": "x"}'::jsonb, now())$q$, pg_temp.v('accA')),
  'P0001', null, '4.15 merge_row refuses ad accounts');

select pg_temp.as_user('a1800000-0000-4000-8000-0000000000a1');
select is(pg_temp.spend_rows(pg_temp.org()), 0, '4.16 a receptionist reads no spend, objects or rates');
select is((select count(*)::int from public.ad_settings where org_id = pg_temp.org())
        + (select count(*)::int from public.ad_accounts where org_id = pg_temp.org()), 2,
  '4.17 a receptionist reads the connection state and account name (Settings › Ads)');
select pg_temp.as_user('a1800000-0000-4000-8000-0000000000a2');
select is(pg_temp.spend_rows(pg_temp.org()), 0, '4.18 a doctor reads none');
select pg_temp.as_user('a1800000-0000-4000-8000-0000000000a3');
select is(pg_temp.spend_rows(pg_temp.org()), 0, '4.19 an accountant reads none');
select pg_temp.as_user('a1800000-0000-4000-8000-0000000000a4');
select is(pg_temp.spend_rows(pg_temp.org()), 0, '4.20 a branch manager reads none');

select pg_temp.as_user('b1800000-0000-4000-8000-00000000000b');
select is(pg_temp.spend_rows(pg_temp.org())
        + (select count(*)::int from public.ad_settings where org_id = pg_temp.org())
        + (select count(*)::int from public.ad_accounts where org_id = pg_temp.org()), 0,
  '4.21 the owner of clinic B reads none of clinic A''s ad rows');
select is((select count(*)::int from public.ad_settings where org_id = pg_temp.v('orgB')), 1,
  '4.22 and reads its own settings row');
reset role;
reset request.jwt.claims;

select throws_ok($$insert into public.ad_accounts (org_id, meta_account_id, currency)
                   values (pg_temp.v('orgB'), '900000000000018', 'EGP')$$,
  '23505', null, '4.23 an ad account connected to clinic A cannot be connected to clinic B (FR-004)');
select ok(not has_table_privilege('authenticated', 'public.ad_outcomes', 'select')
          and not has_table_privilege('anon', 'public.ad_secrets', 'select'),
  '4.24 no client role holds a grant on the server-only tables');

-- (2) Spend saves (T021), on clinic B with the recorded sample account, as the meta-ads function would (service
-- role). pg_temp.sample() is the sample's Insights rows in our shape (supabase/functions/_shared/fixtures/
-- meta_ads_sample: 8 ads; A4 renamed from day 20; A6 not returned after day 25; A8 without Meta's conversations;
-- variant 'corr' = day8_corrected: A1 130.00 and A7 absent on day 8).
create function pg_temp.sample(p_var text, p_from int, p_to int) returns jsonb language sql as $f$
  select jsonb_agg(jsonb_build_object('campaign_id', a.c, 'campaign_name', a.cn, 'adset_id', a.s, 'adset_name', a.sn,
    'ad_id', a.id, 'ad_name', case when a.id = '120000000000104' and d >= 20 then 'Family plan v2' else a.n end,
    'day', make_date(2026, 10, d)::text,
    'spend_minor', case when p_var = 'corr' and d = 8 and a.id = '120000000000101' then 13000 else a.sp end,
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
  where not (a.id = '120000000000106' and d > 25) and not (p_var = 'corr' and d = 8 and a.id = '120000000000107')
$f$;
create function pg_temp.spend_b() returns bigint language sql as $$
  select coalesce(sum(spend_minor), 0) from public.ad_spend_days where org_id = pg_temp.v('orgB') $$;
create function pg_temp.sample_account() returns jsonb language sql as $$
  select '[{"meta_account_id": "000000000000001", "name": "Sample clinic ads", "currency": "EGP",
            "timezone_name": "Africa/Cairo", "meta_status": 1}]'::jsonb $$;

select public.ads_connect_sample(pg_temp.v('orgB'), 'base', pg_temp.sample_account(), '000000000000005',
                                 'Sample clinic WhatsApp events');
select is((select t.kind || ' ' || t.from_day || '…' || t.to_day from public.ads_pull_targets(pg_temp.v('orgB')) t),
  'first 2026-10-01…2026-10-31', '2.1 a sample clinic''s first pull is October, in one piece');
insert into fx select 'accB', id from public.ad_accounts where org_id = pg_temp.v('orgB') and meta_account_id = '000000000000001';
insert into fx select 'run1', public.ads_pull_start(pg_temp.v('accB'), 'first', date '2026-10-01', date '2026-10-31');
select is(public.ads_pull_save(pg_temp.v('run1'), pg_temp.sample('base', 1, 31), '{120000000000106}', 3) ->> 'result', 'done',
  '2.2 the pulled range is saved');
select is(pg_temp.spend_b() || ' / ' || (select count(*) from public.ad_spend_days where org_id = pg_temp.v('orgB')),
  '1348550 / 242', '2.3 October totals 13,485.50 EGP in 242 ad days, as the sample file');
insert into fx select 'run2', public.ads_pull_start(pg_temp.v('accB'), 'now', date '2026-10-04', date '2026-10-31');
select public.ads_pull_save(pg_temp.v('run2'), pg_temp.sample('base', 4, 31), '{120000000000106}', 3);
select is(pg_temp.spend_b() || ' / ' || (select count(*) from public.ad_spend_days where org_id = pg_temp.v('orgB')),
  '1348550 / 242', '2.4 a range saved twice gives the same totals (nothing added on top)');
select public.ads_set_variant(pg_temp.v('orgB'), 'day8_corrected');
insert into fx select 'run3', public.ads_pull_start(pg_temp.v('accB'), 'now', date '2026-10-04', date '2026-10-31');
select public.ads_pull_save(pg_temp.v('run3'), pg_temp.sample('corr', 4, 31), '{120000000000106}', 3);
select is(pg_temp.spend_b(), 1344550::bigint, '2.5 the corrected day replaces the old one: the corrected file''s total');
select is((select string_agg(right(ad_meta_id, 3) || '=' || spend_minor, ',' order by ad_meta_id)
             from public.ad_spend_days where org_id = pg_temp.v('orgB') and day = '2026-10-08'
              and ad_meta_id in ('120000000000101', '120000000000107')),
  '101=13000,107=0', '2.6 day 8: ad A1 raised, ad A7 no longer returned by Meta is zero');
select is((select o.name || ' / ' || (select count(*) from public.ad_spend_days d where d.org_id = o.org_id
                                       and d.ad_meta_id = o.meta_id)
             from public.ad_objects o where o.org_id = pg_temp.v('orgB') and o.level = 'ad' and o.meta_id = '120000000000104'),
  'Family plan v2 / 31', '2.7 a renamed ad keeps its whole history under its new name');
select is((select (o.removed_at_meta is not null) || ' / ' || (select sum(d.spend_minor) from public.ad_spend_days d
                                                          where d.org_id = o.org_id and d.ad_meta_id = o.meta_id)
             from public.ad_objects o where o.org_id = pg_temp.v('orgB') and o.level = 'ad' and o.meta_id = '120000000000106'),
  'true / 200000', '2.8 an ad removed at Meta is marked and keeps its spend');
select is(public.ads_pull_save(pg_temp.v('run1'), pg_temp.sample('base', 4, 4), '{}', 1) ->> 'result', 'not_running',
  '2.9 a run that is not running writes nothing');
select is(pg_temp.spend_b(), 1344550::bigint, '2.10 and the totals are unchanged');
select throws_ok(format($q$select public.ads_connect_sample(%L, 'base', pg_temp.sample_account(), null, null)$q$, pg_temp.v('orgA')),
  'P0001', 'account_in_other_clinic', '2.11 an ad account connected to clinic B is refused for clinic A (FR-004)');
insert into fx select 'run4', public.ads_pull_start(pg_temp.v('accB'), 'now', date '2026-10-04', date '2026-10-31');
select public.ads_pull_end(pg_temp.v('run4'), 'throttled', 'meta_80000');
insert into fx select 'run5', public.ads_pull_start(pg_temp.v('accB'), 'now', date '2026-10-04', date '2026-10-31');
select public.ads_pull_end(pg_temp.v('run5'), 'failed', 'network');
select is(public.ads_pull_now_allowed(pg_temp.v('orgB')) || ' / ' || pg_temp.spend_b()
          || ' / ' || coalesce((select count(*) from public.ads_pull_targets(pg_temp.v('orgB')))::text, '0'),
  '0 / 1344550 / 0', '2.12 four Pull now an hour; a throttled or failed run writes nothing and waits an hour');

select * from finish();
rollback;
