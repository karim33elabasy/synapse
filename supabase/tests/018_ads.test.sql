-- specs/018 server contract, tests (few, by the owner's instruction): 1 attribution (T026, against M5
-- 20261230100400_ads_report and the sample seed; run through tool/pgtap_wrap.py, which loads the seed), 2 spend
-- saves (T021, against M2 20261230100100_ads_connect and M3 20261230100200_ads_pull), 3 outcomes (T034, needs
-- M6), 4 visibility and isolation (against M1 20261230100000_ads_tables). Group 3 is added by its task; the plan
-- grows with it.
-- Run with tool/pgtap_wrap.py through the Supabase MCP (nothing is kept). Phone numbers are fake.
begin;
select plan(53);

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

select * from finish();
rollback;
