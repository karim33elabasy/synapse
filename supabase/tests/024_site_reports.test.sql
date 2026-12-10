-- specs/024 US6 / US11 server tests (few, constitution X): the page report's funnel on a small fixture (visits →
-- requests → leads → bookings → arrivals → cash, per page, variant, campaign and QR), org isolation, the permission
-- gates (sites.view for counts, reports.money_ads for money, sites.edit for QR codes, sites.publish for variants and the
-- pixel), the QR redirect, the A / B verdict rule, site_resolve's px / ab, the pixel's off states and the platform
-- template functions. Against 20270323010000 … 010200. Run with tool/pgtap_wrap.py through the Supabase MCP (the run
-- ends with an exception: nothing is kept). Phone numbers are fake.
begin;
select plan(30);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create temp table fj (k text primary key, j jsonb);
grant all on fj to public;
create function pg_temp.v(p_k text) returns uuid language sql as $$ select v from fx where k = p_k $$;
grant execute on function pg_temp.v(text) to public;
create function pg_temp.j(p_k text) returns jsonb language sql as $$ select j from fj where k = p_k $$;
grant execute on function pg_temp.j(text) to public;
create function pg_temp.as_user(p_uid text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function pg_temp.as_user(text) to public;

insert into auth.users (id, email) values
  ('a2460000-0000-4000-8000-00000000000a', 'r24.a@staff.synapse.invalid'),
  ('a2460000-0000-4000-8000-0000000000a1', 'r24.view@staff.synapse.invalid'),
  ('a2460000-0000-4000-8000-0000000000a2', 'r24.recep@staff.synapse.invalid'),
  ('a2460000-0000-4000-8000-00000000000b', 'r24.b@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Report A', '[{"name":"Main","code":"RA"}]'::jsonb,
  'a2460000-0000-4000-8000-00000000000a', 'Owner A', 'r24.a');
insert into fx select 'orgB', public.create_clinic('Report B', '[{"name":"Main","code":"RB"}]'::jsonb,
  'a2460000-0000-4000-8000-00000000000b', 'Owner B', 'r24.b');
reset request.jwt.claims;
update public.organizations set timezone = 'Africa/Cairo', currency = 'EGP' where id in (pg_temp.v('orgA'), pg_temp.v('orgB'));
-- A custom role with sites.view only (no money, no edit).
insert into fx values ('viewRole', gen_random_uuid());
insert into public.roles (id, org_id, key, name, is_system, permissions)
values (pg_temp.v('viewRole'), pg_temp.v('orgA'), null, 'Site viewer', false, '{"sites.view": true}'::jsonb);
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
values (pg_temp.v('orgA'), 'a2460000-0000-4000-8000-0000000000a1', pg_temp.v('viewRole'), 'Viewer', 'r24.view');
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.v('orgA'), 'a2460000-0000-4000-8000-0000000000a2',
       (select r.id from public.roles r where r.org_id = pg_temp.v('orgA') and r.key = 'receptionist'), 'Reception', 'r24.recep';
insert into fx select 'branch', id from public.branches where org_id = pg_temp.v('orgA') order by created_at limit 1;
insert into fx select 'owner', m.id from public.members m join public.roles r on r.id = m.role_id
  where m.org_id = pg_temp.v('orgA') and r.key = 'owner' limit 1;
insert into fx select 'cash', id from public.payment_methods where org_id = pg_temp.v('orgA') and code = 'cash';
insert into fx values ('dept', gen_random_uuid()), ('doc', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.v('dept'), pg_temp.v('orgA'), 'Department');
insert into public.doctors (id, org_id, name, department_id) values (pg_temp.v('doc'), pg_temp.v('orgA'), 'Doctor', pg_temp.v('dept'));

-- (1) Site A from a template whose root page is made a landing page (the landing_offer template was retired by the
-- design library; a landing page is still a page kind the builder adds); variant B of the root landing page; a QR code; publish.
set local role authenticated;
select pg_temp.as_user('a2460000-0000-4000-8000-00000000000a');
insert into fx select 'siteA', public.site_create(pg_temp.v('orgA'), 'r24-clinic-a', 'clinical_internal');
insert into fx select 'pageA', id from public.site_pages where site_id = pg_temp.v('siteA') and slug = '';
reset role;
update public.site_pages set kind = 'landing' where id = pg_temp.v('pageA');
set local role authenticated;
select pg_temp.as_user('a2460000-0000-4000-8000-00000000000a');
select is((public.site_variant_create(pg_temp.v('orgA'), pg_temp.v('pageA')) ->> 'slug'), 'v-b',
  '1.1 the owner makes variant B of the root landing page (slug v-b)');
select throws_ok($$select public.site_variant_create(pg_temp.v('orgA'), pg_temp.v('pageA'))$$, 'P0001', 'variant_exists',
  '1.2 one variant per page');
insert into fj select 'qr', public.site_qr_create(pg_temp.v('orgA'), 'Flyer December', '');
select ok((pg_temp.j('qr') ->> 'code') ~ '^[a-z0-9]{6}$', '1.3 a QR code gets a neutral six-character code');
select throws_ok($$select public.site_qr_create(pg_temp.v('orgA'), 'Nowhere', 'no-such-page')$$, 'P0001', 'not_found',
  '1.4 a QR code must point at a page of the site');
select throws_ok($$select public.site_pixel_set(pg_temp.v('orgA'), 'fbq(123)')$$, 'P0001', 'invalid_value',
  '1.5 the pixel id is digits only');
select is(public.site_pixel_set(pg_temp.v('orgA'), '123456789012345') ->> 'off_reason', 'ads_not_connected',
  '1.6 a pixel without an ads connection stays off');
insert into fj select 'pb', public.site_publish_begin(pg_temp.v('orgA'), false);
select lives_ok($$select public.site_publish_commit(pg_temp.v('orgA'), 1, pg_temp.j('pb') -> 'pages',
  pg_temp.j('pb') -> 'data', '[{"path":"index.html","bytes":10}]'::jsonb, 10, 'test')$$, '1.7 publish version 1');
reset role;
reset request.jwt.claims;
set local role service_role;
select is(public.site_resolve('r24-clinic-a.bondxtech.com') -> 'ab', '{"": "v-b"}'::jsonb,
  '1.8 resolve: the variant map of the live version');
select is(public.site_resolve('r24-clinic-a.bondxtech.com') ->> 'px', null, '1.9 resolve: no pixel while ads are not connected');
reset role;
update public.ad_settings set mode = 'sample', state = 'connected', dataset_id = '000000000000005' where org_id = pg_temp.v('orgA');
set local role service_role;
select is(public.site_resolve('r24-clinic-a.bondxtech.com') ->> 'px', null, '1.10 resolve: no pixel in sample mode');
reset role;
update public.ad_settings set mode = 'live' where org_id = pg_temp.v('orgA');
set local role service_role;
select is(public.site_resolve('r24-clinic-a.bondxtech.com') ->> 'px', '123456789012345',
  '1.11 resolve: the pixel once the clinic is live and connected');

-- (2) The QR redirect and its scan count; unknown codes are nothing.
select is(public.site_qr_hit('r24-clinic-a.bondxtech.com', pg_temp.j('qr') ->> 'code', true),
  jsonb_build_object('path', '/', 'campaign', pg_temp.j('qr') ->> 'code'), '2.1 a scan → the target page with the campaign');
select is(public.site_qr_hit('r24-clinic-a.bondxtech.com', 'zzzzzz', true), null, '2.2 an unknown code is nothing');
select is(public.site_qr_hit('r24-clinic-b.bondxtech.com', pg_temp.j('qr') ->> 'code', true), null,
  '2.3 another site''s host does not open the code');

-- (3) The fixture: visits, four requests from three people, bookings, an arrival, cash.
select public.site_stats_add(jsonb_build_array(
  jsonb_build_object('host', 'r24-clinic-a.bondxtech.com', 'page', '', 'day', current_date, 'visits', 120, 'form_opens', 30),
  jsonb_build_object('host', 'r24-clinic-a.bondxtech.com', 'page', 'v-b', 'day', current_date, 'visits', 110, 'form_opens', 25)));
select is((select string_agg(public.site_form_submit('r24-clinic-a.bondxtech.com', x.p, md5(x.n::text), 'test') ->> 'ok', ',' order by x.n)
             from (values
               (1, jsonb_build_object('page', '', 'name', 'Person One', 'phone', '01012460001', 'consent', 'v1',
                                      'utm_source', 'qr', 'utm_medium', 'print', 'utm_campaign', pg_temp.j('qr') ->> 'code',
                                      'event_id', '0b6f3c1e-1111-4a1a-8a1a-111111111111')),
               (2, jsonb_build_object('page', 'v-b', 'name', 'Person Two', 'phone', '01012460002', 'consent', 'v1',
                                      'ad_id', '120200000000077', 'fbclid', 'IwAR-test')),
               (3, jsonb_build_object('page', '', 'name', 'Person Three', 'phone', '01012460003', 'consent', 'v1',
                                      'utm_campaign', 'spring')),
               (4, jsonb_build_object('page', 'privacy', 'name', 'Person One', 'phone', '01012460001', 'consent', 'v1'))
             ) x(n, p)), 'true,true,true,true', '3.1 four requests accepted');
reset role;
select is((select source ->> 'event_id' from public.site_submissions where site_id = pg_temp.v('siteA')
            and answers ->> 'phone' = '+201012460001' and page_slug = ''), '0b6f3c1e-1111-4a1a-8a1a-111111111111',
  '3.2 the browser''s event id is kept for the server event');
-- One transaction has one now(): Person One's second request comes a minute later, as it would.
update public.site_submissions set created_at = created_at + interval '1 minute'
 where site_id = pg_temp.v('siteA') and page_slug = 'privacy';
insert into fx select 'p1', id from public.contacts where org_id = pg_temp.v('orgA') and phone_e164 = '+201012460001';
insert into fx select 'p2', id from public.contacts where org_id = pg_temp.v('orgA') and phone_e164 = '+201012460002';
insert into fx values ('ap1', gen_random_uuid());
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status, booking_mode)
values (pg_temp.v('ap1'), pg_temp.v('orgA'), pg_temp.v('branch'), pg_temp.v('doc'), pg_temp.v('p1'), 'new', 'website',
        current_date + 1, '10:00', '10:15', 'booked', 'fixed_time'),
       (gen_random_uuid(), pg_temp.v('orgA'), pg_temp.v('branch'), pg_temp.v('doc'), pg_temp.v('p2'), 'new', 'website',
        current_date + 1, '10:30', '10:45', 'booked', 'fixed_time');
insert into public.queue_tickets (id, org_id, appointment_id, branch_id, doctor_id, contact_id, date, ticket_no, due_key, status,
                                  arrived_at)
values (gen_random_uuid(), pg_temp.v('orgA'), pg_temp.v('ap1'), pg_temp.v('branch'), pg_temp.v('doc'), pg_temp.v('p1'), current_date, 'R-1', 1,
        'done', now());
insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id, payment_method_id, amount_minor,
                             currency, received_by, paid_at)
values (gen_random_uuid(), pg_temp.v('orgA'), 'R24-Z-R000001', gen_random_uuid(), 'deposit', pg_temp.v('p1'),
        pg_temp.v('branch'), pg_temp.v('cash'), 50000, 'EGP', pg_temp.v('owner'), now());

-- (4) The report: counts for sites.view, money for reports.money_ads.
set local role authenticated;
select pg_temp.as_user('a2460000-0000-4000-8000-00000000000a');
insert into fj select 'rep', public.site_report(pg_temp.v('orgA'), current_date - 7, current_date + 1);
select is(pg_temp.j('rep') -> 'totals',
  '{"came": 1, "leads": 3, "booked": 2, "paying": 1, "visits": 230, "qr_scans": 1, "requests": 4, "new_leads": 3, "wa_clicks": 0, "form_opens": 55, "call_clicks": 0, "from_whatsapp": 0, "paid_90_minor": 50000}'::jsonb,
  '4.1 totals: 230 visits, 55 form opens, 4 requests, 3 people, 2 booked, 1 came, 500.00 paid');
select is((select jsonb_agg(jsonb_build_object('slug', e ->> 'slug', 'variant', e ->> 'variant', 'leads', e -> 'leads',
                                               'booked', e -> 'booked', 'paid', e -> 'paid_90_minor') order by e ->> 'slug')
             from jsonb_array_elements(pg_temp.j('rep') -> 'pages') e),
  '[{"slug": "", "variant": "a", "leads": 2, "booked": 1, "paid": 50000},
    {"slug": "privacy", "variant": null, "leads": 0, "booked": 0, "paid": 0},
    {"slug": "v-b", "variant": "b", "leads": 1, "booked": 1, "paid": 0}]'::jsonb,
  '4.2 per page: a person counts once, at their first request (Person One''s second request is not a lead)');
select is((select jsonb_agg(jsonb_build_object('kind', e ->> 'kind', 'leads', e -> 'leads', 'booked', e -> 'booked',
                                               'spend', e -> 'spend_minor') order by e ->> 'kind')
             from jsonb_array_elements(pg_temp.j('rep') -> 'campaigns') e),
  '[{"kind": "ad", "leads": 1, "booked": 1, "spend": 0}, {"kind": "qr", "leads": 1, "booked": 1, "spend": null},
    {"kind": "utm", "leads": 1, "booked": 0, "spend": null}]'::jsonb,
  '4.3 per campaign: the ad id, the QR code and the utm campaign');
select is((pg_temp.j('rep') -> 'qr' -> 0 ->> 'scans') || ' ' || (pg_temp.j('rep') -> 'qr' -> 0 ->> 'leads')
          || ' ' || (pg_temp.j('rep') -> 'qr' -> 0 ->> 'paid_90_minor'), '1 1 50000', '4.4 the QR: one scan, one lead, its cash');
select is((pg_temp.j('rep') -> 'ab' -> 0 ->> 'verdict') || ' ' || (pg_temp.j('rep') -> 'ab' -> 0 -> 'variants' -> 1 ->> 'visits'),
  'not_enough_data 110', '4.5 A / B: no winner under the minimum sample');
select ok(pg_temp.j('rep')::text !~ 'Person|01012460', '4.6 no names or phones in the report');
select pg_temp.as_user('a2460000-0000-4000-8000-0000000000a1');
insert into fj select 'repv', public.site_report(pg_temp.v('orgA'), current_date - 7, current_date + 1);
select is((pg_temp.j('repv') ->> 'money') || ' ' || coalesce(pg_temp.j('repv') -> 'totals' ->> 'paid_90_minor', 'null') || ' '
          || (pg_temp.j('repv') -> 'totals' ->> 'booked'), 'false null 2',
  '4.7 sites.view without reports.money_ads: counts, no money');
select throws_ok($$select public.site_qr_create(pg_temp.v('orgA'), 'No edit', '')$$, 'P0001', 'not_allowed',
  '4.8 sites.view alone cannot make QR codes');
select pg_temp.as_user('a2460000-0000-4000-8000-0000000000a2');
select throws_ok($$select public.site_report(pg_temp.v('orgA'), current_date - 7, current_date + 1)$$, 'P0001', 'not_allowed',
  '4.9 a receptionist (no sites.view) gets no report');
select pg_temp.as_user('a2460000-0000-4000-8000-00000000000b');
select throws_ok($$select public.site_report(pg_temp.v('orgA'), current_date - 7, current_date + 1)$$, 'P0001', 'not_allowed',
  '4.10 owner B cannot read clinic A''s report');
select is((select count(*)::int from public.site_qr_codes) + (select count(*)::int from public.site_qr_daily), 0,
  '4.11 RLS: owner B reads none of clinic A''s QR rows');

-- (5) Picking the winner archives the loser; templates are the platform's.
select pg_temp.as_user('a2460000-0000-4000-8000-00000000000a');
select lives_ok($$select public.site_variant_pick(pg_temp.v('orgA'), pg_temp.v('pageA'), 'b')$$, '5.1 the owner picks B');
reset role;
select is((select count(*)::text || ' ' || bool_and(archived_at is not null and deleted_at is not null)::text
             from public.site_pages where site_id = pg_temp.v('siteA') and variant_of = pg_temp.v('pageA')),
  '1 true', '5.2 the loser is archived, not removed');
set local role authenticated;
select throws_ok($$select public.platform_template_save('r24_tpl', '{"kind":"landing","name":{"ar":"x"},"pages":[]}'::jsonb)$$,
  'P0001', 'not_allowed', '5.3 only a platform admin saves templates');
reset role;
reset request.jwt.claims;

select * from finish();
rollback;
