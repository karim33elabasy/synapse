-- specs/024 "sites more" server tests (few, constitution X): T040 recorded consent and the publish check, the booking
-- hints, the AI allowance (US7) and the urgent visit rule (US10). Against 20270324010000 … 010500. Run with
-- tool/pgtap_wrap.py through the Supabase MCP (the run ends with an exception: nothing is kept). Phone numbers are fake.
-- The urgent keys cannot be stored before 20270324010300 (CHECK); the rule is checked through `_site_urgent_eval`
-- with given keys, and the public path with the stored defaults (off).
begin;
select plan(26);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.v(p_k text) returns uuid language sql as $$ select v from fx where k = p_k $$;
grant execute on function pg_temp.v(text) to public;
create function pg_temp.as_user(p_uid text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function pg_temp.as_user(text) to public;

insert into auth.users (id, email) values
  ('a2470000-0000-4000-8000-00000000000a', 'm24.a@staff.synapse.invalid'),
  ('a2470000-0000-4000-8000-0000000000a1', 'm24.view@staff.synapse.invalid'),
  ('a2470000-0000-4000-8000-00000000000b', 'm24.b@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('More A', '[{"name":"Main","code":"MA"}]'::jsonb,
  'a2470000-0000-4000-8000-00000000000a', 'Owner A', 'm24.a');
insert into fx select 'orgB', public.create_clinic('More B', '[{"name":"Main","code":"MB"}]'::jsonb,
  'a2470000-0000-4000-8000-00000000000b', 'Owner B', 'm24.b');
reset request.jwt.claims;
update public.organizations set timezone = 'Africa/Cairo', currency = 'EGP' where id in (pg_temp.v('orgA'), pg_temp.v('orgB'));
insert into fx values ('viewRole', gen_random_uuid());
insert into public.roles (id, org_id, key, name, is_system, permissions)
values (pg_temp.v('viewRole'), pg_temp.v('orgA'), null, 'Site viewer', false, '{"sites.view": true}'::jsonb);
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
values (pg_temp.v('orgA'), 'a2470000-0000-4000-8000-0000000000a1', pg_temp.v('viewRole'), 'Viewer', 'm24.view');
insert into fx select 'branch', id from public.branches where org_id = pg_temp.v('orgA') order by created_at limit 1;
insert into fx values ('dept', gen_random_uuid()), ('doc', gen_random_uuid()), ('item', gen_random_uuid()), ('sched', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.v('dept'), pg_temp.v('orgA'), 'Dental');
insert into public.doctors (id, org_id, name, department_id, shown_online) values (pg_temp.v('doc'), pg_temp.v('orgA'), 'Dr Urgent', pg_temp.v('dept'), true);
insert into public.catalog_items (id, org_id, department_id, kind, service_type, duration_min, name, default_price_minor, is_active, shown_online)
values (pg_temp.v('item'), pg_temp.v('orgA'), pg_temp.v('dept'), 'service', 'consultation', 15, 'Urgent visit', 50000, true, false);
-- The doctor works every day around the clock (00:00-00:00), so "today, with time left" holds when the test runs (but 23:45-24:00).
insert into public.doctor_schedules (id, org_id, doctor_id, kind) values (pg_temp.v('sched'), pg_temp.v('orgA'), pg_temp.v('doc'), 'regular');
insert into public.doctor_periods (id, org_id, schedule_id, doctor_id, branch_id, weekday, starts, ends)
select gen_random_uuid(), pg_temp.v('orgA'), pg_temp.v('sched'), pg_temp.v('doc'), pg_temp.v('branch'), i, '00:00', '00:00'
  from generate_series(1, 7) i;

-- Site A from the dental template (its home page has a booking section), live as version 1.
set local role authenticated;
select pg_temp.as_user('a2470000-0000-4000-8000-00000000000a');
insert into fx select 'siteA', public.site_create(pg_temp.v('orgA'), 'm24-more-a', 'clinical_dental');
reset role;
update public.sites set state = 'live', live_version = 1 where id = pg_temp.v('siteA');
insert into public.site_versions (org_id, site_id, number, pages, data)
values (pg_temp.v('orgA'), pg_temp.v('siteA'), 1, '[{"slug": ""}]', '{}');

-- (1) Consents ------------------------------------------------------------------------------------------------------
set local role authenticated;
select pg_temp.as_user('a2470000-0000-4000-8000-00000000000a');
insert into fx select 'consent', (public.site_consent_add(pg_temp.v('orgA'), 'before_after', 'م. أ', 'تبييض قبل وبعد', 'paper') ->> 'id')::uuid;
select isnt(pg_temp.v('consent'), null, '1.1 the owner records a before / after consent (initials, what, how)');
select throws_ok($$select public.site_consent_add(pg_temp.v('orgA'), 'before_after', 'Mona 0100', 'x', 'paper')$$,
  'P0001', 'invalid_value', '1.2 a label with digits (a phone, a file number) is refused');
select is(jsonb_array_length(public.site_consent_list(pg_temp.v('orgA')) -> 'consents'), 1, '1.3 the owner lists the consent');
-- A home draft with an unconsented testimonial, a pair with an unknown consent and a pair with the recorded one.
reset role;
update public.site_pages set draft = jsonb_build_object('v', 1, 'sections', jsonb_build_array(
    jsonb_build_object('id', 't1', 'type', 'testimonials', 'version', 1, 'content', jsonb_build_object('items', jsonb_build_array(
      jsonb_build_object('text', jsonb_build_object('ar', 'ممتاز'), 'name', 'س', 'consented', true),
      jsonb_build_object('text', jsonb_build_object('ar', 'كويس'), 'name', 'م', 'consented', false)))),
    jsonb_build_object('id', 'b1', 'type', 'before_after', 'version', 1, 'content', jsonb_build_object('pairs', jsonb_build_array(
      jsonb_build_object('before', '/media/0123456789abcdef0123456789abcdef.webp', 'after', '/media/0123456789abcdef0123456789abcdef.webp',
                         'consent', gen_random_uuid()),
      jsonb_build_object('before', '/media/0123456789abcdef0123456789abcdef.webp', 'after', '/media/0123456789abcdef0123456789abcdef.webp',
                         'consent', pg_temp.v('consent')))))))
 where site_id = pg_temp.v('siteA') and slug = '';
create temp table snap as select public._site_pages_snapshot(pg_temp.v('siteA')) as j;
grant select on snap to public;
set local role authenticated;
select pg_temp.as_user('a2470000-0000-4000-8000-00000000000a');
select is((select string_agg(g ->> 'section' || '#' || (g ->> 'item') || ':' || (g ->> 'code'), ',' order by g ->> 'section')
             from jsonb_array_elements(public.site_consent_check(pg_temp.v('orgA')) -> 'gaps') g),
  'b1#1:consent_unknown,t1#2:consent_missing', '1.4 the check names the testimonial without consent and the unknown pair');
select throws_ok($$select public.site_publish_commit(pg_temp.v('orgA'), 2, (select j from snap),
                     '{}'::jsonb, '[]'::jsonb, 0, 'test')$$,
  'P0001', 'consent_missing', '1.5 publishing is refused while an item has no consent (backstop in site_publish_commit)');
select lives_ok($$select public.site_consent_withdraw(pg_temp.v('orgA'), pg_temp.v('consent'))$$, '1.6 the owner withdraws the consent');
select is(jsonb_array_length(public.site_consent_check(pg_temp.v('orgA')) -> 'gaps'), 3, '1.7 a withdrawn consent blocks its pair too');
select pg_temp.as_user('a2470000-0000-4000-8000-0000000000a1');
select throws_ok($$select public.site_consent_add(pg_temp.v('orgA'), 'before_after', 'ع', 'x', 'paper')$$,
  'P0001', 'not_allowed', '1.8 sites.view alone cannot record a consent');
select pg_temp.as_user('a2470000-0000-4000-8000-00000000000b');
select throws_ok($$select public.site_consent_list(pg_temp.v('orgA'))$$, 'P0001', 'not_allowed', '1.9 another clinic cannot read them');

-- (2) Hints -----------------------------------------------------------------------------------------------------------
select pg_temp.as_user('a2470000-0000-4000-8000-00000000000a');
select is((select count(*)::int from jsonb_array_elements(public.site_get(pg_temp.v('orgA')) -> 'pages') p
            where jsonb_typeof(p -> 'has_booking') = 'boolean' and jsonb_typeof(p -> 'has_form') = 'boolean'),
  (select count(*)::int from public.site_pages where site_id = pg_temp.v('siteA') and deleted_at is null),
  '2.1 site_get says per page whether it has a booking and a form section');
select is(public.site_get(pg_temp.v('orgA')) #>> '{online_booking,doctors}', '1', '2.2 site_get counts the doctors offered online');
select is(public.site_editor_load(pg_temp.v('orgA')) #>> '{online_booking,request}', '1', '2.3 the editor gets the same hint');

-- (3) AI allowance ------------------------------------------------------------------------------------------------------
select is(public.site_ai_quota(pg_temp.v('orgA')) ->> 'left', '10', '3.1 a clinic starts with its day allowance');
insert into fx select 'use1', (public.site_ai_begin(pg_temp.v('orgA'), 'draft_page', 'landing') ->> 'usage_id')::uuid;
select isnt(pg_temp.v('use1'), null, '3.2 the owner starts a draft (one unit counted)');
select throws_ok($$select public.site_ai_begin(pg_temp.v('orgA'), 'draft_page', 'shop')$$, 'P0001', 'invalid_value',
  '3.3 an unknown page kind is refused before anything is counted');
reset role;
insert into public.platform_settings (key, value) values ('sites', '{"ai_daily": 1}')
  on conflict (key) do update set value = public.platform_settings.value || '{"ai_daily": 1}';
set local role authenticated;
select pg_temp.as_user('a2470000-0000-4000-8000-00000000000a');
select throws_ok($$select public.site_ai_begin(pg_temp.v('orgA'), 'rewrite_section', 'improve')$$, 'P0001', 'quota_day',
  '3.4 the day allowance is enforced');
reset role;
select is(public.site_ai_finish(pg_temp.v('use1'), 'error', 0, 0, '{}') ->> 'day_used', '0',
  '3.5 a call that failed on the service side does not count');
set local role authenticated;
select pg_temp.as_user('a2470000-0000-4000-8000-0000000000a1');
select throws_ok($$select public.site_ai_begin(pg_temp.v('orgA'), 'draft_page', 'page')$$, 'P0001', 'not_allowed',
  '3.6 sites.view alone cannot use AI');
reset role;
select is(has_function_privilege('authenticated', 'public.site_ai_finish(uuid,text,integer,integer,jsonb)', 'execute')
          or has_function_privilege('anon', 'public.site_ai_finish(uuid,text,integer,integer,jsonb)', 'execute'), false,
  '3.7 only the service role finishes a call');

-- (4) Urgent visit ----------------------------------------------------------------------------------------------------
select is((select def from public._booking_policy_defaults() where key = 'online_urgent'), 'false'::jsonb,
  '4.1 urgent is off by default (inherited like every online key)');
select ok(public._booking_policy_value_ok('online_urgent_hours', '{"v": {"from": "10:00", "to": "14:00"}}')
          and not public._booking_policy_value_ok('online_urgent_hours', '{"v": {"from": "14:00", "to": "10:00"}}')
          and not public._booking_policy_value_ok('online_urgent_cap', '{"v": 0}')
          and public._booking_policy_value_ok('online_urgent_item', jsonb_build_object('v', gen_random_uuid())),
  '4.2 the urgent values are checked (hours in order, a cap of 1-50, a service id)');
create function pg_temp.ucfg(p_cap int, p_hours jsonb default 'null') returns jsonb language sql as $$
  select jsonb_build_object('online_urgent', '{"v": true}'::jsonb, 'online_urgent_item', jsonb_build_object('v', pg_temp.v('item')),
                            'online_urgent_cap', jsonb_build_object('v', p_cap), 'online_urgent_hours', jsonb_build_object('v', p_hours))
$$;
select is((select u ->> 'fee' || '/' || (u ->> 'left') from (select public._site_urgent_eval(pg_temp.v('orgA'), pg_temp.v('doc'),
            pg_temp.v('branch'), pg_temp.ucfg(2)) u) x), '500.00/2', '4.3 on: offered today with the catalog price as the fee');
insert into fx select 'contact', public._grow_new_lead(pg_temp.v('orgA'), 'Urgent Visitor', '+201000000471', 'form');
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, item_id, kind, source, date, status, booking_mode, period_id)
select gen_random_uuid(), pg_temp.v('orgA'), pg_temp.v('branch'), pg_temp.v('doc'), pg_temp.v('contact'), pg_temp.v('item'),
       'urgent', 'website', (now() at time zone 'Africa/Cairo')::date, 'booked', 'period',
       (select p.id from public.doctor_periods p where p.doctor_id = pg_temp.v('doc')
         and p.weekday = extract(isodow from (now() at time zone 'Africa/Cairo')::date)::int)
  from generate_series(1, 2);
select is(public._site_urgent_eval(pg_temp.v('orgA'), pg_temp.v('doc'), pg_temp.v('branch'), pg_temp.ucfg(2)), null,
  '4.4 the daily cap reached: urgent is no longer offered');
select is(public._site_urgent_eval(pg_temp.v('orgA'), pg_temp.v('doc'), pg_temp.v('branch'),
            pg_temp.ucfg(5, jsonb_build_object('from', '00:00', 'to', '00:01'))), null,
  '4.5 outside the urgent hours: not offered');
select is((select coalesce(x -> 'branches' -> 0 -> 'urgent', 'null') from jsonb_array_elements(public.site_booking_options('m24-more-a.bondxtech.com') -> 'doctors') x
            where x ->> 'id' = pg_temp.v('doc')::text), 'null'::jsonb, '4.6 with the stored defaults (off) the page offers no urgent visit');
select is(public.site_book('m24-more-a.bondxtech.com', jsonb_build_object('page', '', 'name', 'Visitor', 'phone', '01000000472',
            'consent', 'consent.v1', 'idem', 'urgent-key-0000000001', 'doctor_id', pg_temp.v('doc'),
            'day', ((now() at time zone 'Africa/Cairo')::date)::text, 'urgent', '1'), md5('u1'), 'test') ->> 'code', 'taken',
  '4.7 an urgent booking where urgent is off is refused, nothing written');

select * from finish();
rollback;
