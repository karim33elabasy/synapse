-- specs/024 server tests (T029, few by the constitution X): two clinics for the tables and functions, the org id in
-- a public body is ignored, limits, the cap closes the form, public functions not executable by anon /
-- authenticated, web_request tasks hidden without appointments.manage, the form makes one lead, touch, submission
-- and task; unpublish, the cap meter in site_get, reasons for platform takedowns (WP6, 100800); (8) the editor's
-- page functions, one-time link and session (20270310100000, US5). Against
-- 20270305100000 … 100800; 20270305100010 and 100610 (DROP CONSTRAINT, main session) are
-- applied inside this run when the database does not have them yet. Run with tool/pgtap_wrap.py through the Supabase
-- MCP (the run ends with an exception: nothing is kept). Phone numbers are fake.
begin;
select plan(71);

do $m0$
begin
  if not exists (select 1 from pg_constraint where conname = 'flow_tasks_kind_check'
                   and pg_get_constraintdef(oid) like '%web_request%') then
    alter table public.flow_tasks drop constraint if exists flow_tasks_kind_check;
    alter table public.flow_tasks add constraint flow_tasks_kind_check check (kind in ('call', 'web_request'));
    alter table public.flow_tasks drop constraint if exists flow_tasks_outcome_check;
    alter table public.flow_tasks add constraint flow_tasks_outcome_check
      check (outcome is null or outcome in ('booked', 'reached', 'no_answer', 'not_interested', 'wrong_number', 'declined'));
  end if;
  -- 20270305100610_sites_page_kind: a landing page may be the site root.
  if not exists (select 1 from pg_constraint where conname = 'site_pages_check'
                   and pg_get_constraintdef(oid) like '%landing%') then
    alter table public.site_pages drop constraint if exists site_pages_check;
    alter table public.site_pages add constraint site_pages_check
      check ((kind <> 'home' or slug = '') and (slug <> '' or kind in ('home', 'landing')));
  end if;
end
$m0$;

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
  ('a2400000-0000-4000-8000-00000000000a', 'e24.a@staff.synapse.invalid'),
  ('a2400000-0000-4000-8000-0000000000a1', 'e24.recep@staff.synapse.invalid'),
  ('a2400000-0000-4000-8000-0000000000a2', 'e24.acct@staff.synapse.invalid'),
  ('a2400000-0000-4000-8000-00000000000b', 'e24.b@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Sites A', '[{"name":"Main","code":"SA"}]'::jsonb,
  'a2400000-0000-4000-8000-00000000000a', 'Owner A', 'e24.a');
insert into fx select 'orgB', public.create_clinic('Sites B', '[{"name":"Main","code":"SB"}]'::jsonb,
  'a2400000-0000-4000-8000-00000000000b', 'Owner B', 'e24.b');
reset request.jwt.claims;
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.v('orgA'), 'a2400000-0000-4000-8000-0000000000a1',
       (select r.id from public.roles r where r.org_id = pg_temp.v('orgA') and r.key = 'receptionist'), 'Reception', 'e24.recep';
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.v('orgA'), 'a2400000-0000-4000-8000-0000000000a2',
       (select r.id from public.roles r where r.org_id = pg_temp.v('orgA') and r.key = 'accountant'), 'Accounts', 'e24.acct';
insert into fx values ('deptA', gen_random_uuid()), ('docA', gen_random_uuid()), ('docHidden', gen_random_uuid()),
                      ('deptB', gen_random_uuid()), ('docB', gen_random_uuid());
insert into public.departments (id, org_id, name) values (pg_temp.v('deptA'), pg_temp.v('orgA'), 'Dental A'),
                                                         (pg_temp.v('deptB'), pg_temp.v('orgB'), 'Dental B');
insert into public.doctors (id, org_id, name, department_id, shown_online) values
  (pg_temp.v('docA'), pg_temp.v('orgA'), 'Doctor A', pg_temp.v('deptA'), true),
  (pg_temp.v('docHidden'), pg_temp.v('orgA'), 'Doctor hidden', pg_temp.v('deptA'), false),
  (pg_temp.v('docB'), pg_temp.v('orgB'), 'Doctor B', pg_temp.v('deptB'), true);

-- (1) Member functions: keys, subdomain rules, two clinics.
set local role authenticated;
select pg_temp.as_user('a2400000-0000-4000-8000-00000000000a');
select throws_ok($$select public.site_create(pg_temp.v('orgA'), 'admin', 'clinical_internal')$$, 'P0001', 'name_reserved',
  '1.1 a reserved name is refused');
select throws_ok($$select public.site_create(pg_temp.v('orgA'), 'Bad_Name', 'clinical_internal')$$, 'P0001', 'name_invalid',
  '1.2 a malformed name is refused');
select throws_ok($$select public.site_create(pg_temp.v('orgA'), 'my-synapse-clinic', 'clinical_internal')$$, 'P0001', 'name_reserved',
  '1.3 a name that looks like the company is refused');
select lives_ok($$insert into fx select 'siteA', public.site_create(pg_temp.v('orgA'), 'e24-clinic-a', 'clinical_internal')$$,
  '1.4 the owner (sites.edit) makes the site from a template');
select is((select count(*)::int from public.site_pages where site_id = pg_temp.v('siteA')), 2,
  '1.5 the template''s pages are the drafts');
select throws_ok($$select public.site_create(pg_temp.v('orgA'), 'e24-clinic-a2', 'clinical_internal')$$, 'P0001', 'site_exists',
  '1.6 one site per clinic');
select throws_ok($$select public.site_create(pg_temp.v('orgB'), 'e24-clinic-b', 'clinical_internal')$$, 'P0001', 'not_allowed',
  '1.7 owner A cannot make a site for clinic B');
select throws_ok($$select public.site_get(pg_temp.v('orgB'))$$, 'P0001', 'not_allowed', '1.8 nor read clinic B''s site');
select lives_ok($$select public.site_set_languages(pg_temp.v('orgA'), 'ar', array['en'])$$, '1.9 languages ar + en');
select throws_ok($$select public.site_set_languages(pg_temp.v('orgA'), 'ar', array['ar'])$$, 'P0001', 'invalid_value',
  '1.10 the default cannot also be an extra language');
select pg_temp.as_user('a2400000-0000-4000-8000-00000000000b');
select throws_ok($$select public.site_create(pg_temp.v('orgB'), 'e24-clinic-a', 'clinical_internal')$$, 'P0001', 'name_taken',
  '1.11 clinic B cannot take clinic A''s name');
select lives_ok($$insert into fx select 'siteB', public.site_create(pg_temp.v('orgB'), 'e24-clinic-b', 'clinical_dental')$$,
  '1.12 clinic B makes its own site');
select is((select count(*)::int from public.sites where org_id = pg_temp.v('orgA'))
          + (select count(*)::int from public.site_pages where org_id = pg_temp.v('orgA'))
          + (select count(*)::int from public.site_audit where org_id = pg_temp.v('orgA')), 0,
  '1.13 RLS: owner B reads none of clinic A''s site rows');
select pg_temp.as_user('a2400000-0000-4000-8000-0000000000a1');
select throws_ok($$select public.site_get(pg_temp.v('orgA'))$$, 'P0001', 'not_allowed',
  '1.14 a receptionist (no sites.view) cannot read the site');
select is((select count(*)::int from public.sites), 0, '1.15 RLS: nor its rows');

-- (2) Publish: begin writes nothing, commit refuses a wrong number, rollback re-points.
select pg_temp.as_user('a2400000-0000-4000-8000-00000000000a');
create temp table pb (j jsonb);
grant all on pb to public;
insert into pb select public.site_publish_begin(pg_temp.v('orgA'), false);
select is((select (j ->> 'number')::int || ' ' || jsonb_array_length(j -> 'pages') || ' '
                  || (j -> 'data' -> 'doctors' -> 0 -> 'name' ->> 'ar') || ' ' || jsonb_array_length(j -> 'data' -> 'doctors')
                  || ' ' || (j -> 'page_codes' ->> 'privacy' ~ '^SP-[A-Z0-9]{6}$')::text from pb),
  '1 2 Doctor A 1 true', '2.1 begin: next number, drafts, clinic data with shown_online doctors only, page codes');
select throws_ok($$select public.site_publish_commit(pg_temp.v('orgA'), 2, (select j -> 'pages' from pb),
  (select j -> 'data' from pb), '[]'::jsonb, 0)$$, 'P0001', 'version_conflict', '2.2 a number other than max + 1 is refused');
select lives_ok($$select public.site_publish_commit(pg_temp.v('orgA'), 1, (select j -> 'pages' from pb),
  (select j -> 'data' from pb), '[{"path":"index.html","bytes":10}]'::jsonb, 10, 'test')$$, '2.3 commit version 1');
select lives_ok($$select public.site_publish_commit(pg_temp.v('orgA'), 2, (select j -> 'pages' from pb),
  (select j -> 'data' from pb), '[]'::jsonb, 0)$$, '2.4 commit version 2');
select lives_ok($$select public.site_rollback(pg_temp.v('orgA'), 1)$$, '2.5 roll back to version 1');
select is((select (j -> 'site' ->> 'state') || ' ' || (j -> 'site' ->> 'live_version') || ' ' || (j ->> 'behind_draft')
                  || ' ' || (j ->> 'behind_data') || ' ' || jsonb_array_length(j -> 'versions')
             from (select public.site_get(pg_temp.v('orgA')) j) x),
  'live 1 false false 2', '2.6 after the rollback: live, not behind the draft or the data, two versions listed');
reset role;
reset request.jwt.claims;

-- (3) Public functions: service role only; the org comes from the host.
select is((select string_agg(f || ':' || has_function_privilege(r, f, 'execute')::text, ' ' order by f, r)
             from unnest(array['public.site_form_submit(text,jsonb,text,text)', 'public.site_resolve(text)',
                               'public.site_stats_add(jsonb)', 'public.sites_secret_ok(text)']) f,
                  unnest(array['anon', 'authenticated']) r),
  'public.site_form_submit(text,jsonb,text,text):false public.site_form_submit(text,jsonb,text,text):false '
  || 'public.site_resolve(text):false public.site_resolve(text):false public.site_stats_add(jsonb):false '
  || 'public.site_stats_add(jsonb):false public.sites_secret_ok(text):false public.sites_secret_ok(text):false',
  '3.1 public functions are not executable by anon or authenticated');
set local role service_role;
select is(public.site_resolve('E24-Clinic-A.bondxtech.com:443') ->> 'form', 'open', '3.2 resolve: host → live site, form open');
select is(public.site_resolve('e24-clinic-a.evil.com'), null, '3.3 resolve: another domain is nothing');
select is(public.site_form_submit('e24-clinic-a.bondxtech.com',
  jsonb_build_object('page', '', 'name', '  Visitor   One ', 'phone', '٠١٠١٢٣٤٥٦٠١', 'consent', 'v1',
                     'doctor_id', pg_temp.v('docB'), 'item_id', 'x', 'day', current_date + 2, 'note', 'Back pain',
                     'org_id', pg_temp.v('orgB'), 'site_id', pg_temp.v('siteB'), 'utm_campaign', 'spring',
                     'ad_id', '120200000000001'),
  repeat('a', 32), 'test-agent') ->> 'ok', 'true', '3.4 a valid submission is accepted');
reset role;
select is((select c.org_id = pg_temp.v('orgA') and c.source = 'form' and c.lifecycle = 'lead' and c.full_name = 'Visitor One'
                  and c.first_touch_id = t.id and t.channel = 'form' and t.ad_id = '120200000000001'
                  and t.headline = 'spring'
             from public.contacts c join public.ad_touches t on t.contact_id = c.id
            where c.phone_e164 = '+201012345601'),
  true, '3.5 one lead in clinic A (org id and site id in the body ignored) with its form touch as first touch');
select is((select count(*)::int from public.site_submissions s where s.site_id = pg_temp.v('siteA')
             and s.answers ->> 'doctor_id' is null and s.answers ->> 'phone' = '+201012345601' and s.is_new_lead)
          + (select count(*)::int from public.site_submissions where site_id = pg_temp.v('siteB'))
          + (select count(*)::int from public.events e join public.contacts c on c.id = e.contact_id
              where c.phone_e164 = '+201012345601' and e.event_type_key = 'form_filled'),
  2, '3.6 one submission (clinic B''s doctor dropped), none for clinic B, one form_filled event');

-- (4) web_request: on the desk for appointments.manage only.
select is((select count(*)::int from public.flow_tasks t where t.org_id = pg_temp.v('orgA') and t.kind = 'web_request'
             and t.status = 'open' and t.data ->> 'phone' = '+201012345601'), 1, '4.1 one open web_request task');
insert into fx select 'task', id from public.flow_tasks where org_id = pg_temp.v('orgA') and kind = 'web_request';
set local role authenticated;
select pg_temp.as_user('a2400000-0000-4000-8000-0000000000a2');
select is((select count(*)::int from public.flow_tasks where kind = 'web_request'), 0,
  '4.2 an accountant (no appointments.manage) does not see it');
select throws_ok($$select public.web_request_done(pg_temp.v('task'), 'reached', null)$$, 'P0001', 'not_allowed',
  '4.3 nor close it');
select pg_temp.as_user('a2400000-0000-4000-8000-0000000000a1');
select is((select count(*)::int from public.flow_tasks where kind = 'web_request'), 1, '4.4 reception sees it');
select throws_ok($$select public.web_request_done(pg_temp.v('task'), 'declined', ' ')$$, 'P0001', 'reason_required',
  '4.5 declining needs a reason');
select lives_ok($$select public.web_request_done(pg_temp.v('task'), 'declined', 'Doctor away that week')$$,
  '4.6 reception declines with a reason');
reset role;
reset request.jwt.claims;

-- (5) Limits and cap.
set local role service_role;
select is((select string_agg(public.site_form_submit('e24-clinic-a.bondxtech.com',
             jsonb_build_object('page', '', 'name', 'Same phone', 'phone', '01012345602', 'consent', 'v1'),
             md5(i::text), null) ->> 'ok', ',' order by i) from generate_series(1, 4) i),
  'true,true,true,false', '5.1 the 4th request of one phone in a day is limited');
select is((select string_agg(coalesce(public.site_form_submit('e24-clinic-a.bondxtech.com',
             jsonb_build_object('page', '', 'name', 'Same IP', 'phone', '0101234561' || i, 'consent', 'v1'),
             repeat('b', 32), null) ->> 'code', 'ok'), ',' order by i) from generate_series(0, 5) i),
  'ok,ok,ok,ok,ok,limited', '5.2 the 6th request of one IP in a minute is limited');
reset role;
update public.sites set submission_cap = (select count(*)::int + 1 from public.site_submissions where site_id = pg_temp.v('siteA'))
 where id = pg_temp.v('siteA');
set local role service_role;
select is(public.site_form_submit('e24-clinic-a.bondxtech.com',
  jsonb_build_object('page', 'privacy', 'name', 'At the cap', 'phone', '01012345690', 'consent', 'v1'),
  repeat('c', 32), null) ->> 'ok', 'true', '5.3 the submission that reaches the cap is accepted');
select is(public.site_form_submit('e24-clinic-a.bondxtech.com',
  jsonb_build_object('page', 'privacy', 'name', 'After the cap', 'phone', '01012345691', 'consent', 'v1'),
  repeat('d', 32), null) ->> 'code', 'closed', '5.4 … and closes the form');
reset role;
select is((select s.form_state || ' ' || (select count(*) from public.site_audit a where a.site_id = s.id
                                           and a.action = 'form_closed_cap')
             from public.sites s where s.id = pg_temp.v('siteA')), 'closed_cap 1', '5.5 closed_cap, audited once');

-- (6) Platform functions need a platform admin.
set local role authenticated;
select pg_temp.as_user('a2400000-0000-4000-8000-00000000000a');
select throws_ok($$select public.platform_site_set(pg_temp.v('siteA'), '{"form_state":"open"}')$$, 'P0001', 'not_allowed',
  '6.1 a clinic owner cannot reopen the form');
reset role;
reset request.jwt.claims;

-- (7) WP6: unpublish, the cap meter, takedown needs a reason (20270305100800).
insert into auth.users (id, email) values ('a2400000-0000-4000-8000-0000000000c0', 'e24.platform@staff.synapse.invalid');
insert into public.platform_admins (user_id, display_name) values ('a2400000-0000-4000-8000-0000000000c0', 'E24 platform');
set local role authenticated;
select pg_temp.as_user('a2400000-0000-4000-8000-00000000000a');
select is((select (j -> 'numbers' ->> 'cap')::int = (j -> 'numbers' ->> 'month_submissions')::int
                  and (j -> 'numbers' ? 'form_opens')
             from (select public.site_get(pg_temp.v('orgA')) j) x), true,
  '7.1 site_get: the cap, this month''s requests (at the cap) and form opens');
select pg_temp.as_user('a2400000-0000-4000-8000-0000000000a1');
select throws_ok($$select public.site_unpublish(pg_temp.v('orgA'))$$, 'P0001', 'not_allowed',
  '7.2 a receptionist (no sites.publish) cannot unpublish');
select pg_temp.as_user('a2400000-0000-4000-8000-00000000000a');
select is(public.site_unpublish(pg_temp.v('orgA')) ->> 'state', 'draft', '7.3 the owner unpublishes');
reset role;
reset request.jwt.claims;
select is((select s.state || ' ' || coalesce(s.live_version::text, 'none') || ' '
                  || (select count(*) from public.site_audit a where a.site_id = s.id and a.action = 'unpublished')
             from public.sites s where s.id = pg_temp.v('siteA')), 'draft none 1',
  '7.4 draft, no live version, audited');
set local role authenticated;
select pg_temp.as_user('a2400000-0000-4000-8000-0000000000c0');
select throws_ok($$select public.platform_site_set(pg_temp.v('siteA'), '{"state":"taken_down"}')$$, 'P0001',
  'reason_required', '7.5 a takedown needs a reason');
select lives_ok($$select public.platform_site_set(pg_temp.v('siteA'), '{"state":"taken_down","reason":"Test takedown"}')$$,
  '7.6 the platform takes the site down with a reason');
select pg_temp.as_user('a2400000-0000-4000-8000-00000000000a');
select throws_ok($$select public.site_unpublish(pg_temp.v('orgA'))$$, 'P0001', 'not_allowed',
  '7.7 the clinic cannot unpublish its way out of a takedown');
select pg_temp.as_user('a2400000-0000-4000-8000-0000000000c0');
select is(public.platform_site_set(pg_temp.v('siteA'), '{"state":"live","reason":"Test restore"}') ->> 'changed',
  '["state"]', '7.8 restore of a site with no live version …');
select is((select x ->> 'state' from jsonb_array_elements(public.platform_sites() -> 'sites') x
            where (x ->> 'id')::uuid = pg_temp.v('siteA') and x ? 'month_visits' and x ? 'month_form_opens'), 'draft',
  '7.9 … puts it back to draft; the console list has this month''s visits and form opens');
reset role;
reset request.jwt.claims;

-- (8) US5 editor (20270310100000): page functions, versions, slugs, theme, one-time link and editor session.
insert into fx select 'homeA', p.id from public.site_pages p
 where p.site_id = pg_temp.v('siteA') and p.slug = '' and p.deleted_at is null;
set local role authenticated;
select pg_temp.as_user('a2400000-0000-4000-8000-00000000000a');
select is((select (j -> 'site' ->> 'draft_rev')::int > 0 and jsonb_array_length(j -> 'pages') > 0
                  and (j -> 'pages' -> 0 ? 'rev') and j ? 'data' and j ? 'limits'
             from (select public.site_editor_load(pg_temp.v('orgA')) j) x), true,
  '8.1 site_editor_load: site with draft_rev, pages with rev, clinic data, limits');
select is(public.site_page_save(pg_temp.v('orgA'), pg_temp.v('homeA'),
            (select rev from public.site_pages where id = pg_temp.v('homeA')),
            '{"v":1,"sections":[{"id":"h1","type":"hero","version":1,"content":{}},{"id":"t1","type":"text","version":1,"content":{}}]}')
          ->> 'rev', '2', '8.2 the owner saves the home draft; rev goes up');
select throws_ok($$select public.site_page_save(pg_temp.v('orgA'), pg_temp.v('homeA'), 1, '{"v":1,"sections":[]}')$$,
  'P0001', 'version_conflict', '8.3 an older copy is refused (version_conflict), nothing overwritten');
select throws_ok($$select public.site_page_save(pg_temp.v('orgA'), pg_temp.v('homeA'), 2,
                     '{"v":1,"sections":[{"id":"x1","type":"script","version":1,"content":{}}]}')$$,
  'P0001', 'invalid_value', '8.4 an unknown section type is refused by the server');
select throws_ok($$select public.site_page_add(pg_temp.v('orgA'), (select draft_rev from public.sites where id = pg_temp.v('siteA')),
                     'page', 'media', '{}')$$, 'P0001', 'slug_reserved', '8.5 reserved slug (media)');
select throws_ok($$select public.site_page_add(pg_temp.v('orgA'), (select draft_rev from public.sites where id = pg_temp.v('siteA')),
                     'page', 'en', '{}')$$, 'P0001', 'slug_reserved', '8.6 a language code is not a slug');
select throws_ok($$select public.site_page_add(pg_temp.v('orgA'), (select draft_rev from public.sites where id = pg_temp.v('siteA')),
                     'page', 'Bad Slug', '{}')$$, 'P0001', 'slug_invalid', '8.7 malformed slug');
select lives_ok($$insert into fx select 'offerA', (public.site_page_add(pg_temp.v('orgA'),
                     (select draft_rev from public.sites where id = pg_temp.v('siteA')), 'landing', 'offer-may',
                     '{"ar":"عرض"}') ->> 'id')::uuid$$, '8.8 the owner adds a landing page');
select throws_ok($$select public.site_page_add(pg_temp.v('orgA'), (select draft_rev from public.sites where id = pg_temp.v('siteA')),
                     'page', 'offer-may', '{}')$$, 'P0001', 'slug_taken', '8.9 a slug already in use');
select throws_ok($$select public.site_page_add(pg_temp.v('orgA'), 1, 'page', 'old-copy', '{}')$$, 'P0001',
  'version_conflict', '8.10 page list changed meanwhile (site draft_rev)');
select throws_ok($$select public.site_page_delete(pg_temp.v('orgA'), pg_temp.v('homeA'),
                     (select draft_rev from public.sites where id = pg_temp.v('siteA')))$$, 'P0001', 'not_allowed',
  '8.11 the home page cannot be deleted');
select throws_ok($$select public.site_pages_order(pg_temp.v('orgA'), (select draft_rev from public.sites where id = pg_temp.v('siteA')),
                     array[pg_temp.v('homeA')])$$, 'P0001', 'invalid_value', '8.12 the order must list every page once');
select throws_ok($$select public.site_theme_save(pg_temp.v('orgA'), (select draft_rev from public.sites where id = pg_temp.v('siteA')),
                     '{"palette":"#ff0000"}')$$, 'P0001', 'invalid_value', '8.13 only the fixed theme choices');
select is(public.site_theme_save(pg_temp.v('orgA'), (select draft_rev from public.sites where id = pg_temp.v('siteA')),
            '{"palette":"plum","font":"serif","corners":"round","style":"bold"}') -> 'theme' ->> 'palette', 'plum',
  '8.14 theme saved');
select pg_temp.as_user('a2400000-0000-4000-8000-00000000000b');
select throws_ok($$select public.site_page_save(pg_temp.v('orgA'), pg_temp.v('homeA'), 2, '{"v":1,"sections":[]}')$$,
  'P0001', 'not_allowed', '8.15 clinic B cannot save a page of clinic A');
select pg_temp.as_user('a2400000-0000-4000-8000-00000000000a');
create temp table lk (token text);
grant all on lk to public;
insert into lk select public.site_editor_link_create(pg_temp.v('orgA')) ->> 'token';
reset role;
reset request.jwt.claims;
-- The Worker's secret (test value, this transaction only) sent as a request header, as PostgREST passes it.
update public.site_secrets set sha256 = encode(sha256(convert_to('e24-test-worker-secret-0123456789abcdef', 'UTF8')), 'hex')
 where key = 'worker';
insert into public.site_secrets (key, sha256)
select 'worker', encode(sha256(convert_to('e24-test-worker-secret-0123456789abcdef', 'UTF8')), 'hex')
 where not exists (select 1 from public.site_secrets where key = 'worker');
set local role anon;
select throws_ok($$select public.site_editor_open((select token from lk), 'e24-clinic-a.bondxtech.com')$$, 'P0001',
  'not_found', '8.16 without the Worker''s secret header the link opens nothing');
select set_config('request.headers', '{"x-sites-secret":"e24-test-worker-secret-0123456789abcdef"}', true);
create temp table se (session text);
grant all on se to public;
insert into se select public.site_editor_open((select token from lk), 'e24-clinic-a.bondxtech.com') ->> 'session';
select is((select session ~ '^[0-9a-f]{64}$' from se), true, '8.17 the link opens one editor session');
select throws_ok($$select public.site_editor_open((select token from lk), 'e24-clinic-a.bondxtech.com')$$, 'P0001',
  'link_expired', '8.18 the link works once');
select is((select j -> 'site' ->> 'subdomain' from (select public.site_editor_call((select session from se),
            'e24-clinic-a.bondxtech.com', 'load', '{}') j) x where jsonb_array_length(j -> 'pages') > 1),
  'e24-clinic-a', '8.19 the session loads its own site''s pages');
select throws_ok($$select public.site_editor_call((select session from se), 'e24-clinic-b.bondxtech.com', 'load', '{}')$$, 'P0001',
  'unauthorized', '8.20 the session of clinic A is refused on clinic B''s host');
reset role;
select is((select count(*)::int from public.site_audit a where a.site_id = pg_temp.v('siteA') and a.action = 'settings_changed'
            and a.detail ->> 'what' in ('page_saved', 'page_added', 'theme_saved', 'editor_opened')), 4,
  '8.21 page save, page add, theme and editor opening are audited');
select is((select count(*)::int from public.site_editor_links where site_id = pg_temp.v('siteA') and used_at is not null
            and token_sha = encode(sha256(convert_to((select token from lk), 'UTF8')), 'hex')), 1, '8.22 only the hash of the link is stored, and it is used');
set local role anon;
select throws_ok($$select public.site_page_save(pg_temp.v('orgA'), pg_temp.v('homeA'), 3, '{"v":1,"sections":[]}')$$,
  '42501', null, '8.23 anon cannot call the member functions');
reset role;
reset request.jwt.claims;

select * from finish();
rollback;
