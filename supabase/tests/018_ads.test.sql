-- specs/018 server contract, tests (few, by the owner's instruction): 1 attribution (T026, against M5
-- 20261230100400_ads_report and the sample seed; run through tool/pgtap_wrap.py, which loads the seed), 2 spend
-- saves (T021, against M2 20261230100100_ads_connect and M3 20261230100200_ads_pull), 3 outcomes (T034, against M6
-- 20261230100500_ads_outcomes), 4 visibility and isolation (against M1 20261230100000_ads_tables), 5 watching (T037–T039,
-- against M8 20261230100700_ads_checks and M9 20261230100800_ads_console).
-- Run with tool/pgtap_wrap.py through the Supabase MCP (nothing is kept). Phone numbers are fake.
begin;
select plan(100);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create temp table fx_j (k text primary key, j jsonb);
grant all on fx_j to public;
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
       'Staff ' || u.role_key, 'e18.' || replace(u.role_key, '_', '-')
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
  '4.4 create_clinic seeds the ad settings, sending on');
update public.organizations set settings = settings || '{"country":"SA"}'::jsonb where id = pg_temp.v('orgB');
select is((select send_outcomes from public.ad_settings where org_id = pg_temp.v('orgB')), true,
  '4.5 a Gulf clinic sends by default too; a change of country leaves the switch alone (decision 2, 2026-11-25)');
select is((select id from public.ad_settings where org_id = pg_temp.org()), public._uuid_v5(pg_temp.org()::text || 'ad_settings'),
  '4.6 the settings row has the id every device computes');

set local role authenticated;
select pg_temp.as_user('a1800000-0000-4000-8000-00000000000a');
select is(pg_temp.spend_rows(pg_temp.org()), 5, '4.7 the owner reads the clinic''s spend, objects and rates');
select throws_ok($$select public.save_role(gen_random_uuid(), 'Marketing', array['reports.money_ads'], '{}'::jsonb)$$,
  'P0001', 'owner_only_permission', '4.8 save_role refuses reports.money_ads in a custom role');
select throws_ok(format($q$select public.save_role(%L, 'receptionist',
    (select array_agg(k) || 'reports.money_ads'::text from jsonb_each_text(permissions) e(k, v) where v = 'true'), '{}'::jsonb)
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

-- (1) Attribution (T026): clinic B with the sample's base month saved again and the people of
-- supabase/seed/ad_sample/sample_people.sql (loaded by tool/pgtap_wrap.py's include line below), against
-- specs/018-ad-to-cash/fixtures/expected_report.json for October 2026. ads_report is read as clinic B's owner.
select public.ads_set_variant(pg_temp.v('orgB'), 'base');
update public.organizations set currency = 'EGP' where id = pg_temp.v('orgB');
insert into fx select 'run6', public.ads_pull_start(pg_temp.v('accB'), 'gap', date '2026-10-01', date '2026-10-31');
select public.ads_pull_save(pg_temp.v('run6'), pg_temp.sample('base', 1, 31), '{120000000000106}', 3);
--@include supabase/seed/ad_sample/sample_people.sql org=pg_temp.v('orgB')
create function pg_temp.fig(r jsonb) returns text language sql as $$
  select concat_ws(',', r ->> 'spend_minor', r ->> 'conversations', coalesce(r ->> 'meta_conversations', 'n'),
    r ->> 'leads', r ->> 'booked', r ->> 'came', r ->> 'paying', r ->> 'paid_90_minor', r ->> 'paid_total_minor',
    coalesce(r ->> 'cost_per_lead_minor', 'n'), coalesce(r ->> 'cost_per_booking_minor', 'n'),
    coalesce(r ->> 'cost_per_paying_minor', 'n'), coalesce(r ->> 'roas_x1000', 'n')) $$;
create function pg_temp.ad(j jsonb, p_meta text) returns jsonb language sql as $$
  select a from jsonb_path_query(j, '$.campaigns[*].adsets[*].ads[*]') a where a ->> 'meta_id' = p_meta $$;
create function pg_temp.person(j jsonb, p_meta text, p_code text) returns jsonb language sql as $$
  select p from jsonb_array_elements(pg_temp.ad(j, p_meta) -> 'people') p where p ->> 'code' = p_code $$;
grant execute on function pg_temp.fig(jsonb), pg_temp.ad(jsonb, text), pg_temp.person(jsonb, text, text) to public;
set local role authenticated;
select pg_temp.as_user('b1800000-0000-4000-8000-00000000000b');
insert into fx_j select 'new', public.ads_report(pg_temp.v('orgB'), date '2026-10-01', date '2026-10-31', false);
insert into fx_j select 'ret', public.ads_report(pg_temp.v('orgB'), date '2026-10-01', date '2026-10-31', true);
select pg_temp.as_user('a1800000-0000-4000-8000-0000000000a1');
select throws_ok($$select public.ads_report(pg_temp.org(), date '2026-10-01', date '2026-10-31', false)$$,
  'P0001', 'not_allowed', '1.1 a receptionist cannot call ads_report');
reset role;
reset request.jwt.claims;

select is(pg_temp.fig((select j -> 'account' from fx_j where k = 'new')),
  '1348550,34,44,32,21,18,17,2450000,2450000,42142,64217,79326,1817',
  '1.2 the account line, new people only, equals the expected sheet');
select is((select concat_ws(',', j -> 'tracking' ->> 'known_ad', j -> 'tracking' ->> 'direct', j -> 'tracking' ->> 'unknown',
                  j -> 'tracking' ->> 'new_people', j ->> 'returning_people') from fx_j where k = 'new'),
  '35,2,2,39,0', '1.3 the tracking rate: 35 known ad, 2 direct, 2 unknown of 39 new people');
select is((select string_agg(b.key || '=' || concat_ws(',', b.value ->> 'conversations', b.value ->> 'leads',
                  b.value ->> 'booked', b.value ->> 'came', b.value ->> 'paying', b.value ->> 'paid_90_minor'), ';' order by b.key)
             from fx_j, jsonb_each(j -> 'buckets') b where fx_j.k = 'new'),
  'direct=2,2,1,1,1,50000;not_connected=2,2,1,1,1,100000;post=1,1,1,0,0,0;unknown=2,1,1,1,70000',
  '1.4 buckets: ad not in a connected account, boosted post, direct and unknown, outcomes only');
select is((select pg_temp.fig(c) from fx_j, jsonb_array_elements(j -> 'campaigns') c
            where fx_j.k = 'new' and c ->> 'meta_id' = '120000000000001'),
  '590550,19,23,17,10,8,8,1350000,1350000,34738,59055,73819,2286', '1.5 a campaign is the sum of its ads');
select is((select pg_temp.fig(a) || ' also ' || (a ->> 'also_touched') from fx_j, pg_temp.ad(j, '120000000000101') a where fx_j.k = 'new'),
  '310000,10,12,8,5,4,4,770000,770000,38750,62000,77500,2484 also 1',
  '1.6 ad A1: the later touch of P09 counts in its conversations and "also touched", never in its leads or money');
select is((select pg_temp.fig(a) from fx_j, pg_temp.ad(j, '120000000000102') a where fx_j.k = 'new'),
  '155000,5,6,5,3,2,2,270000,270000,31000,51667,77500,1742', '1.7 ad A2 keeps P09 (first ad decides)');
select is((select (p ->> 'paid_90_minor') || '/' || (p ->> 'stage') from fx_j, pg_temp.person(j, '120000000000101', 'ADS-P01') p
            where fx_j.k = 'new'), '150000/paid', '1.8 a 2,000 payment and a 500 refund give 1,500 (refunds net)');
select is((select (a -> 'dashes' ->> 'cost_per_paying_minor') || '/' || coalesce(a ->> 'cost_per_paying_minor', 'null') || '/'
                  || (pg_temp.person(j, '120000000000105', 'ADS-P22') ->> 'stage')
             from fx_j, pg_temp.ad(j, '120000000000105') a where fx_j.k = 'new'),
  'no_paying/null/came', '1.9 paid then refunded in full: came, not paying; cost per paying patient is a dash');
select is((select pg_temp.fig(a) || ' ' || (a -> 'dashes')::text from fx_j, pg_temp.ad(j, '120000000000108') a where fx_j.k = 'new'),
  '62000,0,n,0,0,0,0,0,0,n,n,n,0 {"cost_per_lead_minor": "no_leads", "cost_per_paying_minor": "no_paying", "cost_per_booking_minor": "no_bookings"}',
  '1.10 an ad that spends and brings nobody: dashes with reasons, ROAS 0, no Meta count');
select is((select (a ->> 'name') || '/' || (a ->> 'spend_minor') || ' ' || (b ->> 'removed_at_meta') || '/' || (b ->> 'spend_minor')
             from fx_j, pg_temp.ad(j, '120000000000104') a, pg_temp.ad(j, '120000000000106') b where fx_j.k = 'new'),
  'Family plan v2/186000 true/200000', '1.11 a renamed ad shows its new name over the month; a removed ad keeps its spend');
select is(pg_temp.fig((select j -> 'account' from fx_j where k = 'ret')),
  '1348550,34,44,33,22,19,18,2550000,2550000,40865,61298,74919,1891',
  '1.12 with returning people: the account line equals the expected sheet');
select is((select (p ->> 'returning') || '/' || (p ->> 'paid_90_minor') || ' ' || (j ->> 'returning_people') || ' '
                  || (j -> 'tracking' ->> 'new_people')
             from fx_j, pg_temp.person(j, '120000000000101', 'ADS-R01') p where fx_j.k = 'ret'),
  'true/100000 1 40', '1.13 returning via ad: only with the switch, and only the money paid after the touch');
select is((select (j ->> 'still_counting') || '/' || (j ->> 'may_change') from fx_j where k = 'new'),
  ((current_date < date '2027-01-29')::text || '/false'), '1.14 "still counting" until 90 days after the period');

-- 90 days against total, money kinds, and the rate (R21).
insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id, payment_method_id, amount_minor,
                             currency, received_by, paid_at, created_at)
select gen_random_uuid(), x.org_id, 'ADS-Z-R990301', gen_random_uuid(), 'deposit', x.contact_id, x.branch_id,
       x.payment_method_id, 40000, 'EGP', x.received_by, timestamptz '2027-01-13 12:00+00', now()
  from public.payments x where x.org_id = pg_temp.v('orgB') and x.receipt_no = 'ADS-Z-R000300';
insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id, amount_minor, currency,
                             received_by, paid_at, created_at)
select gen_random_uuid(), x.org_id, 'ADS-Z-R990302', gen_random_uuid(), 'opening_balance', x.contact_id, x.branch_id,
       99900, 'EGP', x.received_by, timestamptz '2026-10-06 12:00+00', now()
  from public.payments x where x.org_id = pg_temp.v('orgB') and x.receipt_no = 'ADS-Z-R000300';
set local request.jwt.claims to '{"role":"service_role"}';
select is((select (p ->> 'paid_90_minor') || '/' || (p ->> 'paid_total_minor')
             from pg_temp.person(public.ads_report(pg_temp.v('orgB'), date '2026-10-01', date '2026-10-31', false),
                                 '120000000000101', 'ADS-P03') p),
  '300000/340000', '1.15 money after 90 days counts in the total only; an opening balance never counts');
update public.ad_accounts set currency = 'USD' where id = pg_temp.v('accB');
insert into fx_j select 'norate', public.ads_report(pg_temp.v('orgB'), date '2026-10-01', date '2026-10-31', false);
select public.ads_set_rate(pg_temp.v('orgB'), date '2026-09-01', 'USD', 50000000, null, null);
insert into fx_j select 'rate', public.ads_report(pg_temp.v('orgB'), date '2026-10-01', date '2026-10-31', false);
reset request.jwt.claims;
select is((select coalesce(a ->> 'roas_x1000', 'null') || '/' || (a -> 'dashes' ->> 'roas_x1000') || '/' || (a ->> 'spend_minor')
             from fx_j, pg_temp.ad(j, '120000000000101') a where fx_j.k = 'norate'),
  'null/no_rate/310000', '1.16 an account in another currency with no rate: spend in its own currency, costs and ROAS dashes');
select is((select (a ->> 'cost_per_lead_minor') || '/' || (a ->> 'roas_x1000') || ' ' || (j -> 'rates' -> 0 ->> 'rate_month')
             from fx_j, pg_temp.ad(j, '120000000000101') a where fx_j.k = 'rate'),
  '1937500/50 2026-09-01', '1.17 September''s rate used for October ("last month''s rate"), converted before dividing');

-- (3) Outcomes (T034, against M6 20261230100500_ads_outcomes), on clinic A put on the sample account with a dataset.
-- People touched 2 days ago by an ad (or a boosted post); phones and click ids are fake. Everything as the server
-- would see it arrive (triggers), then the sender's claim and Meta's answers (ads_claim_outcomes, ads_outcome_results).
update public.ad_settings set mode = 'sample', state = 'connected', dataset_id = '000000000000005', send_outcomes = true,
       send_outcomes_at = null, test_mode = false, blocked_events = '' where org_id = pg_temp.org();
select is(public.ads_set_event_map('{"qualified": "QualifiedLead", "booked": "OrderCreated", "arrived": "OrderDelivered", "paid": "Purchase"}'::jsonb)::text,
  '{"paid": "Purchase", "booked": "OrderCreated", "arrived": "OrderDelivered", "qualified": "QualifiedLead"}',
  '3.0a the clinic names of decision 8 are accepted (QualifiedLead, OrderCreated, OrderDelivered, Purchase)');
select throws_ok($q$select public.ads_set_event_map('{"qualified": "QualifiedLead", "booked": "OrderCreated", "arrived": "OrderDelivered", "paid": "OrderCreated"}'::jsonb)$q$,
  'P0001', 'invalid_input', '3.0b paid takes only Purchase (it carries the amount)');
select throws_ok($q$select public.ads_set_event_map('{"qualified": "Purchase", "booked": "OrderCreated", "arrived": null, "paid": "Purchase"}'::jsonb)$q$,
  'P0001', 'invalid_input', '3.0c Purchase is for paid only');
insert into fx select 'branchA', id from public.branches where org_id = pg_temp.org() order by created_at limit 1;
insert into fx select 'ownerA', m.id from public.members m join public.roles r on r.id = m.role_id
  where m.org_id = pg_temp.org() and r.key = 'owner' limit 1;
insert into fx select 'cashA', id from public.payment_methods where org_id = pg_temp.org() and code = 'cash';
insert into fx values ('deptA', gen_random_uuid()), ('docA', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.v('deptA'), pg_temp.org(), 'Department');
insert into public.doctors (id, org_id, name, department_id) values (pg_temp.v('docA'), pg_temp.org(), 'Doctor', pg_temp.v('deptA'));
create function pg_temp.p3(p_key text) returns uuid language sql as $$ select public._uuid_v5(pg_temp.org()::text || 'o18|' || p_key) $$;
create function pg_temp.t3(p_key text) returns uuid language sql as $$ select public._uuid_v5(pg_temp.org()::text || 'o18|touch|' || p_key) $$;
grant execute on function pg_temp.p3(text), pg_temp.t3(text) to public;
-- key, number, touch ('ad', 'post', none), do not message, said stop, touched days ago
create temp table o18 (key text primary key, n int, tk text, dnm boolean, stop boolean, ago int);
insert into o18 values ('L1', 1, 'ad', false, false, 2), ('L2', 2, 'ad', true, false, 2), ('L3', 3, 'ad', false, true, 2),
  ('L4', 4, 'post', false, false, 2), ('L5', 5, null, false, false, 2), ('L6', 6, 'ad', false, false, 10),
  ('L7', 7, 'ad', false, false, 2), ('L8', 8, 'ad', false, false, 2);
insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle, created_at, first_branch_id, do_not_message)
select pg_temp.p3(o.key), pg_temp.org(), 'O18-' || o.key, 'Outcome person ' || o.key, '+2010000183' || lpad(o.n::text, 2, '0'),
       'whatsapp', 'lead', now() - make_interval(days => o.ago, hours => 1, mins => 10 - o.n), pg_temp.v('branchA'), o.dnm
  from o18 o;
insert into public.channel_identities (id, org_id, channel, address, contact_id, wa_state, permission, permission_source)
select public._uuid_v5(pg_temp.org()::text || 'o18|id|' || o.key), pg_temp.org(), 'whatsapp', '+2010000183' || lpad(o.n::text, 2, '0'),
       pg_temp.p3(o.key), 'confirmed', case when o.stop then 'withdrawn' else 'given' end,
       case when o.stop then 'stop' else 'inbound_message' end
  from o18 o;
insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, ad_id, click_id, headline, source_type, touched_at, created_at)
select pg_temp.t3(o.key), pg_temp.org(), pg_temp.p3(o.key), public._uuid_v5(pg_temp.org()::text || 'o18|id|' || o.key), 'whatsapp',
       case when o.tk = 'ad' then '9300018' else '100000000000555_200000000000777' end, 'SAMPLE-CLID-O18-' || o.key,
       'Offer headline', o.tk, now() - make_interval(days => o.ago), now() - make_interval(days => o.ago)
  from o18 o where o.tk is not null;
update public.contacts c set first_touch_id = pg_temp.t3(o.key) from o18 o where c.id = pg_temp.p3(o.key) and o.tk is not null;
create function pg_temp.book3(p_key text, p_n text) returns void language sql as $$
  insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status,
                                   booking_mode, created_at)
  values (public._uuid_v5(pg_temp.org()::text || 'o18|appt|' || p_key || p_n), pg_temp.org(), pg_temp.v('branchA'),
          pg_temp.v('docA'), pg_temp.p3(p_key), 'new', 'whatsapp', current_date - 1, '10:00', '10:15', 'booked',
          'fixed_time', now() - interval '1 day') $$;
create function pg_temp.pay3(p_id uuid, p_key text, p_kind text, p_minor bigint, p_at timestamptz, p_rev uuid)
returns void language sql as $$
  insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id, payment_method_id,
                               reverses_payment_id, amount_minor, currency, reason_code, received_by, paid_at, created_at)
  values (p_id, pg_temp.org(), 'O18-Z-R' || lpad((abs(hashtext(p_id::text)) % 1000000)::text, 6, '0'), gen_random_uuid(),
          p_kind, pg_temp.p3(p_key), pg_temp.v('branchA'), case when p_kind in ('payment', 'deposit') then pg_temp.v('cashA') end,
          p_rev, p_minor, 'EGP', case when p_kind = 'refund' then 'other' end, pg_temp.v('ownerA'), p_at, p_at) $$;
create function pg_temp.o3(p_key text) returns text language sql as $$
  select coalesce(string_agg(kind || ':' || state || ':' || coalesce(reason, '-'), ' ' order by kind, created_at), '-')
    from public.ad_outcomes where contact_id = pg_temp.p3(p_key) $$;

-- L1 becomes Ready twice (Ready, warm, Ready), books twice, arrives, pays a deposit; refunds part of it.
update public.contacts set temperature = 'hot', temperature_at = now() - interval '1 day' where id = pg_temp.p3('L1');
update public.contacts set temperature = 'warm' where id = pg_temp.p3('L1');
update public.contacts set temperature = 'hot', temperature_at = now() where id = pg_temp.p3('L1');
select pg_temp.book3('L1', 'a');
update public.appointments set status = 'cancelled', cancel_reason_code = 'other' where id = public._uuid_v5(pg_temp.org()::text || 'o18|appt|L1a');
select pg_temp.book3('L1', 'b');
insert into public.queue_tickets (id, org_id, appointment_id, branch_id, doctor_id, contact_id, date, ticket_no, due_key, status,
                                  arrived_at, created_at)
values (gen_random_uuid(), pg_temp.org(), public._uuid_v5(pg_temp.org()::text || 'o18|appt|L1b'), pg_temp.v('branchA'),
        pg_temp.v('docA'), pg_temp.p3('L1'), current_date - 1, 'O-1', 1, 'done', now() - interval '20 hours',
        now() - interval '20 hours');
insert into fx values ('payL1', gen_random_uuid()), ('payL1b', gen_random_uuid());
select pg_temp.pay3(pg_temp.v('payL1'), 'L1', 'deposit', 150000, now() - interval '18 hours', null);
select pg_temp.pay3(pg_temp.v('payL1b'), 'L1', 'deposit', 20000, now() - interval '17 hours', null);
select pg_temp.pay3(gen_random_uuid(), 'L1', 'refund', -50000, now() - interval '16 hours', pg_temp.v('payL1'));
select pg_temp.pay3(gen_random_uuid(), 'L1', 'opening_balance', 99900, now() - interval '16 hours', null);
select pg_temp.book3('L2', 'a');
select pg_temp.book3('L3', 'a');
select pg_temp.book3('L4', 'a');
select pg_temp.book3('L5', 'a');
select pg_temp.pay3(gen_random_uuid(), 'L6', 'deposit', 70000, now() - interval '8 days', null);
select pg_temp.book3('L8', 'a');

select is(pg_temp.o3('L1'),
  'arrived:waiting:- booked:waiting:- paid:waiting:- paid:waiting:- qualified:waiting:-',
  '3.1 one qualified, booked and arrived per person and first ad (Ready twice and a re-booking add nothing); arrived is sent too');
select is((select string_agg(event_name || ' ' || value_minor || ' ' || currency, ',' order by value_minor)
             from public.ad_outcomes where contact_id = pg_temp.p3('L1') and kind = 'paid'),
  'Purchase 20000 EGP,Purchase 150000 EGP', '3.2 one paid per payment with its amount; no refund, no opening balance');
select is(public._ads_outcome_make(pg_temp.org(), pg_temp.p3('L1'), 'paid', pg_temp.v('payL1'), now(), 150000, 'EGP', null)
          || '/' || (select count(*) from public.ad_outcomes where contact_id = pg_temp.p3('L1')),
  null, '3.3 the same payment arriving again (a second PC, a late sync) makes no row');
select is((select count(*)::int from public.ad_outcomes where contact_id = pg_temp.p3('L1')), 5, '3.4 and the person still has five');
select ok((select bool_and(event_id = public._uuid_v5('ad_outcome|' || kind || '|' || source_key)) from public.ad_outcomes
            where org_id = pg_temp.org())
          and (select source_key from public.ad_outcomes where contact_id = pg_temp.p3('L1') and kind = 'booked')
              = pg_temp.p3('L1')::text || ':' || pg_temp.t3('L1')::text,
  '3.5 every outcome has its stable id from the clinic''s own record (person and first touch, or the payment)');
select ok(exists (select 1 from pg_constraint where conname = 'ad_outcomes_source_key'
                   and pg_get_constraintdef(oid) = 'UNIQUE (org_id, kind, source_key)'),
  '3.6 the send log''s unique key is (org_id, kind, source_key)');
select is(pg_temp.o3('L2') || ' | ' || pg_temp.o3('L3'), 'booked:skipped:do_not_message | booked:skipped:stopped',
  '3.7 "do not message" and "stop" skip at queue time, with the reason');
select is(pg_temp.o3('L4') || ' | ' || pg_temp.o3('L5'), 'booked:waiting:- | booked:waiting:-',
  '3.8 a boosted post is not from an ad and a walk-in has no touch: since specs/023 both send their first booking as an offline event');
select is(pg_temp.o3('L6'), 'paid:too_late:-', '3.9 a payment older than Meta''s 7 days is "too late" at once');

-- The sender's claim. L8 is marked "do not message" after the outcome was queued; L7's payment ages past 7 days.
update public.contacts set do_not_message = true where id = pg_temp.p3('L8');
update public.contacts set temperature = 'hot', temperature_at = now() where id = pg_temp.p3('L7');
insert into fx values ('payL7', gen_random_uuid());
select pg_temp.pay3(pg_temp.v('payL7'), 'L7', 'deposit', 5000, now() - interval '2 hours', null);
update public.ad_outcomes set event_time = now() - interval '7 days' where source_key = pg_temp.v('payL7')::text;
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx_j select 'claim', coalesce(jsonb_agg(to_jsonb(c)), '[]'::jsonb) from public.ads_claim_outcomes(500) c
 where c.org_id = pg_temp.org();
select is(pg_temp.o3('L8') || ' | ' || pg_temp.o3('L7'), 'booked:skipped:do_not_message | paid:too_late:- qualified:claimed:-',
  '3.10 the guards again at send time ("do not message" set in between), and "too late" when it aged');
select is((select string_agg(distinct kk, ',' order by kk) from fx_j, jsonb_array_elements(j) c, jsonb_array_elements(c -> 'events') e,
                  jsonb_object_keys(e) kk where fx_j.k = 'claim'),
  'action_source,custom_data,event_id,event_name,event_time,messaging_channel,user_data',
  '3.11 the built event has only the allowed keys');
select is((select string_agg(distinct kk, ',' order by kk) from fx_j, jsonb_array_elements(j) c, jsonb_array_elements(c -> 'events') e,
                  jsonb_object_keys(e -> 'user_data') kk where fx_j.k = 'claim'
                  and e ->> 'action_source' = 'business_messaging'),
  'ctwa_clid,ph,whatsapp_business_account_id', '3.12 user data: the WhatsApp account, the click id and the hashed phone only');
select ok((select bool_and(e ->> 'action_source' = 'business_messaging' and e ->> 'messaging_channel' = 'whatsapp'
                           and (e #>> '{user_data,ph,0}') ~ '^[0-9a-f]{64}$')
                    and bool_or(e #>> '{user_data,ph,0}' = encode(extensions.digest('201000018301', 'sha256'), 'hex')
                                and e #>> '{user_data,ctwa_clid}' = 'SAMPLE-CLID-O18-L1')
             from fx_j, jsonb_array_elements(j) c, jsonb_array_elements(c -> 'events') e where fx_j.k = 'claim'
              and e ->> 'action_source' <> 'physical_store'),
  '3.13 business messaging, the click id, and the phone as SHA-256 of its digits with the country code');
select ok((select not (j::text ~* '(Outcome person|\+2010000183|201000018301|Offer headline|Doctor|Department)')
             from fx_j where k = 'claim'),
  '3.14 no name, plain phone, headline, doctor, service or note in what is sent');
select is((select string_agg((e -> 'custom_data')::text, ',' order by (e #>> '{custom_data,value}')::numeric)
             from fx_j, jsonb_array_elements(j) c, jsonb_array_elements(c -> 'events') e
            where fx_j.k = 'claim' and e ? 'custom_data'),
  '{"value": 200.00, "currency": "EGP"},{"value": 1500.00, "currency": "EGP"}', '3.15 only paid carries value and currency');
select is((select (c ->> 'mode') || '/' || (c ->> 'test_mode') || '/' || (c ->> 'dataset_id') from fx_j, jsonb_array_elements(j) c
            where fx_j.k = 'claim'), 'sample/false/000000000000005', '3.16 one batch per clinic with its dataset and mode');

-- Meta's answers: OrderCreated refused as restricted, the rest accepted.
select is(public.ads_outcome_results((select jsonb_agg(jsonb_build_object('org_id', pg_temp.org(), 'event_id', e ->> 'event_id',
            'result', case e ->> 'event_name' when 'OrderCreated' then 'refused' else 'accepted' end,
            'code', 100, 'subcode', 2804066, 'message', 'The event is restricted for this dataset'))
            from fx_j, jsonb_array_elements(j) c, jsonb_array_elements(c -> 'events') e where fx_j.k = 'claim')) ->> 'refused',
  '1', '3.17 Meta''s answers are saved per event');
select is((select blocked_events from public.ad_settings where org_id = pg_temp.org()) || '/'
          || (select count(*) from public.platform_audit where action = 'ads_outcomes_refused' and org_id = pg_temp.org())
          || '/' || pg_temp.o3('L1'),
  'OrderCreated/1/arrived:accepted:- booked:refused:meta_100_2804066 paid:accepted:- paid:accepted:- qualified:accepted:-',
  '3.18 a restricted name is blocked for the clinic, with one alert');

-- Test mode, Gulf, merge.
update public.ad_settings set test_mode = true where org_id = pg_temp.org();
select pg_temp.book3('L7', 'a');
insert into fx values ('payL7b', gen_random_uuid());
select pg_temp.pay3(pg_temp.v('payL7b'), 'L7', 'deposit', 4000, now() - interval '1 hour', null);
insert into fx_j select 'claim2', coalesce(jsonb_agg(to_jsonb(c)), '[]'::jsonb) from public.ads_claim_outcomes(500) c
 where c.org_id = pg_temp.org();
select is((select (j -> 0 ->> 'test_mode') from fx_j where k = 'claim2') || '/'
          || (select string_agg(kind || ':' || state || ':' || coalesce(reason, '-') || ':' || is_test, ',' order by kind)
                from public.ad_outcomes where contact_id = pg_temp.p3('L7')
                 and (kind = 'booked' or source_key = pg_temp.v('payL7b')::text)),
  'true/booked:skipped:blocked_event:true,paid:claimed:-:true',
  '3.19 test mode carries the flag; a name blocked for the clinic is not sent');
reset request.jwt.claims;
update public.ad_settings set test_mode = false, send_outcomes = true, send_outcomes_at = null where org_id = pg_temp.org();
update public.organizations set settings = settings || '{"country":"AE"}'::jsonb where id = pg_temp.org();
update public.contacts set temperature = 'hot', temperature_at = now() where id = pg_temp.p3('L4');
update public.contacts set first_touch_id = pg_temp.t3('L7') where id = pg_temp.p3('L4');
select pg_temp.pay3(gen_random_uuid(), 'L4', 'deposit', 3000, now() - interval '1 hour', null);
select is((select send_outcomes::text from public.ad_settings where org_id = pg_temp.org()) || ' '
          || (select state || ':' || coalesce(reason, '-') from public.ad_outcomes where contact_id = pg_temp.p3('L4') and kind = 'paid')
          || ' ' || (select count(*) from public.ad_outcomes where reason = 'gulf_off' and org_id = pg_temp.org()),
  'true waiting:- 0', '3.20 a Gulf clinic sends like any other (decision 2, 2026-11-25): no gulf_off');
update public.organizations set settings = settings || '{"country":"EG"}'::jsonb where id = pg_temp.org();

set local role authenticated;
select pg_temp.as_user('a1800000-0000-4000-8000-0000000000a1');
select throws_ok(format($q$select public.merge_row('ad_settings', %L, 'PATCH', '{"send_outcomes": false}'::jsonb, now())$q$,
    public._uuid_v5(pg_temp.org()::text || 'ad_settings')),
  'P0001', 'not_allowed', '3.21 a receptionist cannot turn sending off');
select pg_temp.as_user('a1800000-0000-4000-8000-00000000000a');
select throws_ok(format($q$select public.merge_row('ad_settings', %L, 'PATCH', '{"send_outcomes": false, "test_mode": true}'::jsonb, now())$q$,
    public._uuid_v5(pg_temp.org()::text || 'ad_settings')),
  'P0001', 'invalid_op', '3.22 the owner writes the switch only');
select lives_ok(format($q$select public.merge_row('ad_settings', %L, 'PATCH', '{"send_outcomes": false}'::jsonb, now())$q$,
    public._uuid_v5(pg_temp.org()::text || 'ad_settings')), '3.23 the owner turns sending off from a PC');
select lives_ok(format($q$select public.merge_contacts(%L, %L, %L, '{}'::jsonb, 'test', now())$q$,
    public._uuid_v5('merge' || least(pg_temp.p3('L1'), pg_temp.p3('L8'))::text || greatest(pg_temp.p3('L1'), pg_temp.p3('L8'))::text),
    pg_temp.p3('L1'), pg_temp.p3('L8')), '3.24 two files of one person are merged');
reset role;
reset request.jwt.claims;
select is((select s.send_outcomes::text || ' ' || (s.send_outcomes_by = pg_temp.v('ownerA'))::text || ' '
                  || (select count(*) from public.audit_log a where a.org_id = s.org_id and a.action = 'ads_send_outcomes_set')
             from public.ad_settings s where s.org_id = pg_temp.org()),
  'false true 1', '3.25 the switch records who and when, with one audit row');
select is((select count(*)::int from public.ad_outcomes where contact_id = pg_temp.p3('L8'))
          || '/' || (select string_agg(kind || ':' || (source_key = pg_temp.p3('L1')::text || ':' || pg_temp.t3('L8')::text), ',')
                       from public.ad_outcomes where contact_id = pg_temp.p3('L1') and touch_id = pg_temp.t3('L8')),
  '0/booked:true', '3.26 the merged person''s outcomes follow the survivor, keyed by the survivor and their touch');

-- (5) Watching (T037–T039, against M8 20261230100700_ads_checks and M9 20261230100800_ads_console), on clinic C (live,
-- token ending in 5 days; account C1 failing its pulls, account C2 days behind with no failure; ad 111 silent for 3
-- days; the last day's new WhatsApp people mostly without an ad id; two refusals yesterday) and clinic D (live, token
-- ended an hour ago). Alerts are platform_audit rows, one per kind per clinic per UTC day.
insert into auth.users (id, email) values
  ('c1800000-0000-4000-8000-00000000000c', 'e18.c@staff.synapse.invalid'),
  ('c1800000-0000-4000-8000-00000000000d', 'e18.d@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgC', public.create_clinic('Ads C', '[{"name":"Main","code":"DC"}]'::jsonb,
  'c1800000-0000-4000-8000-00000000000c', 'Owner C', 'e18.c');
insert into fx select 'orgD', public.create_clinic('Ads D', '[{"name":"Main","code":"DD"}]'::jsonb,
  'c1800000-0000-4000-8000-00000000000d', 'Owner D', 'e18.d');
reset request.jwt.claims;
update public.organizations set settings = coalesce(settings, '{}'::jsonb) || '{"country":"EG"}'::jsonb, timezone = 'Africa/Cairo'
 where id in (select v from fx where k in ('orgC', 'orgD'));
update public.ad_settings set mode = 'live', state = 'connected', dataset_id = '000000000000001',
       token_expires_at = now() + interval '5 days' where org_id = pg_temp.v('orgC');
update public.ad_settings set mode = 'live', state = 'connected', token_expires_at = now() - interval '1 hour'
 where org_id = pg_temp.v('orgD');
create function pg_temp.yday() returns date language sql as $$ select (now() at time zone 'Africa/Cairo')::date - 1 $$;
grant execute on function pg_temp.yday() to public;
insert into fx values ('accC1', gen_random_uuid()), ('accC2', gen_random_uuid());
insert into public.ad_accounts (id, org_id, meta_account_id, name, currency, timezone_name, pulled_through, connected_at) values
  (pg_temp.v('accC1'), pg_temp.v('orgC'), '918000000000001', 'C EGP', 'EGP', 'Africa/Cairo', pg_temp.yday(), now() - interval '30 days'),
  (pg_temp.v('accC2'), pg_temp.v('orgC'), '918000000000002', 'C USD', 'USD', 'Africa/Cairo', pg_temp.yday() - 5, now() - interval '30 days');
insert into public.ad_pull_runs (org_id, account_id, kind, from_day, to_day, state, error_code, started_at, ended_at)
select pg_temp.v('orgC'), pg_temp.v('accC1'), x.k, pg_temp.yday() - 27, pg_temp.yday(), x.st, 'network', now() - x.ago, now() - x.ago
  from (values ('nightly', 'failed', interval '20 hours'), ('retry', 'throttled', interval '18 hours'),
               ('nightly', 'failed', interval '44 hours'), ('nightly', 'done', interval '70 hours')) x(k, st, ago);
insert into public.ad_pull_runs (org_id, account_id, kind, from_day, to_day, state, started_at, ended_at)
values (pg_temp.v('orgC'), pg_temp.v('accC2'), 'nightly', pg_temp.yday() - 33, pg_temp.yday() - 5, 'done',
        now() - interval '5 days', now() - interval '5 days');
insert into public.ad_objects (org_id, account_id, level, meta_id, parent_meta_id, name) values
  (pg_temp.v('orgC'), pg_temp.v('accC1'), 'campaign', '9100111', null, 'Campaign'),
  (pg_temp.v('orgC'), pg_temp.v('accC1'), 'adset', '9200111', '9100111', 'Ad set'),
  (pg_temp.v('orgC'), pg_temp.v('accC1'), 'ad', '111', '9200111', 'Silent ad'),
  (pg_temp.v('orgC'), pg_temp.v('accC1'), 'ad', '112', '9200111', 'Working ad'),
  (pg_temp.v('orgC'), pg_temp.v('accC1'), 'ad', '113', '9200111', 'New ad');
insert into public.ad_spend_days (id, org_id, account_id, ad_meta_id, adset_meta_id, campaign_meta_id, day, spend_minor)
select public._uuid_v5(pg_temp.v('orgC')::text || a.ad || (pg_temp.yday() - g)::text), pg_temp.v('orgC'), pg_temp.v('accC1'),
       a.ad, '9200111', '9100111', pg_temp.yday() - g, 10000
  from (values ('111'), ('112')) a(ad), generate_series(0, 2) g
union all
select public._uuid_v5(pg_temp.v('orgC')::text || '113' || pg_temp.yday()::text), pg_temp.v('orgC'), pg_temp.v('accC1'),
       '113', '9200111', '9100111', pg_temp.yday(), 5000;
-- People: W1 came from ad 112 two days ago; on the last day W2 from ad 113 and two direct messages (W3, W4).
create temp table w18 (key text primary key, n int, ad text, ago int);
insert into w18 values ('W1', 1, '112', 1), ('W2', 2, '113', 0), ('W3', 3, null, 0), ('W4', 4, null, 0);
create function pg_temp.w5(p text) returns uuid language sql as $$ select public._uuid_v5(pg_temp.v('orgC')::text || 'w18|' || p) $$;
grant execute on function pg_temp.w5(text) to public;
insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle, created_at, first_branch_id)
select pg_temp.w5(w.key), pg_temp.v('orgC'), 'W18-' || w.key, 'Watch person ' || w.key, '+2010000184' || lpad(w.n::text, 2, '0'),
       'whatsapp', 'lead', (pg_temp.yday() - w.ago + time '12:00') at time zone 'Africa/Cairo',
       (select b.id from public.branches b where b.org_id = pg_temp.v('orgC') order by b.created_at limit 1)
  from w18 w;
insert into public.channel_identities (id, org_id, channel, address, contact_id, wa_state)
select pg_temp.w5('id|' || w.key), pg_temp.v('orgC'), 'whatsapp', '+2010000184' || lpad(w.n::text, 2, '0'), pg_temp.w5(w.key), 'confirmed'
  from w18 w;
insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, ad_id, click_id, source_type, touched_at, created_at)
select pg_temp.w5('t|' || w.key), pg_temp.v('orgC'), pg_temp.w5(w.key), pg_temp.w5('id|' || w.key), 'whatsapp', w.ad,
       case when w.ad is not null then 'SAMPLE-CLID-W18-' || w.key end, case when w.ad is not null then 'ad' end,
       (pg_temp.yday() - w.ago + time '12:00') at time zone 'Africa/Cairo', (pg_temp.yday() - w.ago + time '12:00') at time zone 'Africa/Cairo'
  from w18 w;
update public.contacts c set first_touch_id = pg_temp.w5('t|' || w.key) from w18 w where c.id = pg_temp.w5(w.key) and w.ad is not null;
-- Outcomes Meta refused: two yesterday (UTC), one the day before.
insert into public.ad_outcomes (org_id, contact_id, touch_id, kind, source_key, event_id, event_name, event_time, state, reason,
                                meta_message, answered_at)
select pg_temp.v('orgC'), pg_temp.w5('W1'), pg_temp.w5('t|W1'), x.k, 'w18|' || x.k, gen_random_uuid(), 'LeadSubmitted',
       now() - interval '2 days', 'refused', x.r, 'Refused (test)', ((now() at time zone 'UTC')::date - x.d + time '12:00') at time zone 'UTC'
  from (values ('qualified', 'meta_100_2804066', 1), ('booked', 'meta_100', 1), ('arrived', 'meta_100', 2)) x(k, r, d);

create function pg_temp.alerts(p_org uuid) returns text language sql as $$
  select coalesce(string_agg(x.action || ':' || x.n, ',' order by x.action), '')
    from (select action, count(*) n from public.platform_audit
           where org_id = p_org and action = any (array['ads_token_expiring', 'ads_token_broken', 'ads_pull_failed',
             'ads_spend_stale', 'ads_no_result', 'ads_tracking_broken', 'ads_outcomes_refused'])
           group by action) x $$;
grant execute on function pg_temp.alerts(uuid) to public;
create function pg_temp.alert(p_org uuid, p_action text) returns jsonb language sql as $$
  select detail from public.platform_audit where org_id = p_org and action = p_action order by at desc limit 1 $$;
grant execute on function pg_temp.alert(uuid, text) to public;

select ok((select i.indisunique from pg_index i where i.indexrelid = 'public.platform_audit_ads_alert_day'::regclass),
  '5.1 one alert of a kind per clinic and day is a unique key (platform_audit_ads_alert_day)');
select ok((select position('(ads) checks' in d) between 1 and position('(ads) pull' in d) - 1
             from pg_get_functiondef('public.growth_nightly()'::regprocedure) d),
  '5.2 growth_nightly runs the checks before the night''s pull');
insert into fx_j select 'run1', public.ads_nightly_checks();
insert into fx_j select 'run2', public.ads_nightly_checks();
select is(pg_temp.alerts(pg_temp.v('orgC')),
  'ads_no_result:1,ads_outcomes_refused:1,ads_pull_failed:1,ads_spend_stale:1,ads_token_expiring:1,ads_tracking_broken:1',
  '5.3 clinic C gets one alert of each kind it has, after two runs of the checks');
select is((select j - 'clinics' from fx_j where k = 'run2'),
  '{"ads_no_result": 0, "ads_pull_failed": 0, "ads_spend_stale": 0, "ads_token_broken": 0, "ads_token_expiring": 0, "ads_tracking_broken": 0, "ads_outcomes_refused": 0}'::jsonb,
  '5.4 a second run the same day writes nothing');
select is((select state || '/' || broken_reason from public.ad_settings where org_id = pg_temp.v('orgD')) || ' ' || pg_temp.alerts(pg_temp.v('orgD')),
  'broken/token_expired ads_token_broken:1', '5.5 an ended token breaks the connection with one alert');
select is((select (pg_temp.alert(pg_temp.v('orgC'), 'ads_token_expiring') ->> 'days_left')
               || ' ' || (pg_temp.alert(pg_temp.v('orgC'), 'ads_token_expiring') ->> 'day')),
  '5 ' || (now() at time zone 'UTC')::date::text, '5.6 the token alert says the days left and carries the day key');
select is((select (a ->> 'meta_account_id') || ' ' || (a ->> 'nights') || ' ' || (a ->> 'tries')
             from jsonb_array_elements(pg_temp.alert(pg_temp.v('orgC'), 'ads_pull_failed') -> 'accounts') a),
  '918000000000001 2 2', '5.7 pulls failing: the account, two nights in a row, two tries last night');
select is((select (a ->> 'meta_account_id') || ' ' || (a ->> 'days_behind')
             from jsonb_array_elements(pg_temp.alert(pg_temp.v('orgC'), 'ads_spend_stale') -> 'accounts') a),
  '918000000000002 5', '5.8 spend not updated: only the account behind with no failing pull');
select is((select string_agg(a ->> 'ad_meta_id', ',') from jsonb_array_elements(pg_temp.alert(pg_temp.v('orgC'), 'ads_no_result') -> 'ads') a),
  '111', '5.9 no result: the ad that spent 3 days with no new person (not the one with a lead, not the one-day ad)');
select is((select (d ->> 'with_ad') || '/' || (d ->> 'whatsapp_new') || ' ' || (d ->> 'clinic_day')
             from (select pg_temp.alert(pg_temp.v('orgC'), 'ads_tracking_broken') d) x),
  '1/3 ' || pg_temp.yday()::text, '5.10 tracking: 1 of the last day''s 3 new WhatsApp people came with an ad id');
select is((select (d ->> 'refused') || ' ' || (d -> 'reasons')::text from (select pg_temp.alert(pg_temp.v('orgC'), 'ads_outcomes_refused') d) x),
  '2 [{"count": 1, "reason": "meta_100"}, {"count": 1, "reason": "meta_100_2804066"}]', '5.11 refusals of yesterday only, per reason');
select throws_ok(format($q$insert into public.platform_audit (admin_id, action, org_id, detail)
    values (null, 'ads_no_result', %L, jsonb_build_object('day', (now() at time zone 'UTC')::date))$q$, pg_temp.v('orgC')),
  '23505', null, '5.12 a second alert of the same kind and day is refused');
select ok(not has_function_privilege('authenticated', 'public.ads_nightly_checks()', 'execute')
          and not has_function_privilege('authenticated', 'public._ads_alert(uuid,text,jsonb)', 'execute'),
  '5.13 the checks are server only');
set local request.jwt.claims to '{"role":"service_role"}';
select is((select (c -> 'settings' ->> 'state') || ' ' || jsonb_array_length(c -> 'alerts') || ' ' || (c -> 'spend' -> 0 ->> 'yesterday_minor')
                  || ' ' || (c -> 'tracking' ->> 'known_ad') || '/' || (c -> 'tracking' ->> 'new_people')
                  || ' ' || (c -> 'outcomes_week' ->> 'refused') || ' ' || jsonb_typeof(c -> 'runs')
             from (select public.platform_ads_clinic(pg_temp.v('orgC')) c) x),
  'connected 6 25000 2/4 3 array', '5.14 the console''s clinic: state, alerts, spend yesterday, tracking, outcomes, pulls');
select is((select jsonb_array_length(o -> 'items') || ' ' || (o -> 'items' -> 0 -> 'event' -> 'user_data' ? 'ctwa_clid')::text
                  || ' ' || (o -> 'items' -> 0 -> 'event' ->> 'has_click_id')
                  || ' ' || ((o -> 'items' -> 0 -> 'event' -> 'user_data' -> 'ph' ->> 0) ~ '^[0-9a-f]{64}$')::text
                  || ' ' || (o -> 'top_reasons' -> 0 ->> 'reason')
             from (select public.platform_ads_outcomes(pg_temp.v('orgC'), 'refused', 10) o) x),
  '3 false true true meta_100', '5.15 refused outcomes: hashed phone, the click id only as present, top reason first');
select ok((select bool_or((e ->> 'org_id')::uuid = pg_temp.v('orgC')) and bool_or((e ->> 'org_id')::uuid = pg_temp.v('orgD'))
             from jsonb_array_elements(public.platform_ads_list()) e),
  '5.16 the console list holds every connected clinic');
reset request.jwt.claims;
set local role authenticated;
select pg_temp.as_user('c1800000-0000-4000-8000-00000000000c');
select throws_ok($$select public.platform_ads_list()$$, 'P0001', 'not_allowed', '5.17 a clinic owner cannot read the console list');
select throws_ok(format($q$select public.platform_ads_clinic(%L)$q$, pg_temp.v('orgC')), 'P0001', 'not_allowed',
  '5.18 nor their own clinic''s ads page of the console');
reset role;
reset request.jwt.claims;

select * from finish();
rollback;
