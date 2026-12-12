-- QA2 F66 / F67 server tests: re-applying the SAME design is a no-op (drafts and extra pages stay), a different design can
-- keep the pages it does not have, the default still replaces them; site_get lists each page's id (what the variant
-- functions take). Fixture header copied from 024_site_reports (kept short):
-- specs/024 US6 / US11 server tests (few, constitution X): the page report's funnel on a small fixture (visits →
-- requests → leads → bookings → arrivals → cash, per page, variant, campaign and QR), org isolation, the permission
-- gates (sites.view for counts, reports.money_ads for money, sites.edit for QR codes, sites.publish for variants and the
-- pixel), the QR redirect, the A / B verdict rule, site_resolve's px / ab, the pixel's off states and the platform
-- template functions. Against 20270323010000 … 010200. Run with tool/pgtap_wrap.py through the Supabase MCP (the run
-- ends with an exception: nothing is kept). Phone numbers are fake.
begin;
select plan(9);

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
  ('a2660000-0000-4000-8000-00000000000a', 'q2s.a@staff.synapse.invalid'),
  ('a2660000-0000-4000-8000-0000000000a1', 'q2s.view@staff.synapse.invalid'),
  ('a2660000-0000-4000-8000-0000000000a2', 'q2s.recep@staff.synapse.invalid'),
  ('a2660000-0000-4000-8000-00000000000b', 'q2s.b@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Tpl A', '[{"name":"Main","code":"RA"}]'::jsonb,
  'a2660000-0000-4000-8000-00000000000a', 'Owner A', 'q2s.a');
insert into fx select 'orgB', public.create_clinic('Tpl B', '[{"name":"Main","code":"RB"}]'::jsonb,
  'a2660000-0000-4000-8000-00000000000b', 'Owner B', 'q2s.b');
reset request.jwt.claims;
update public.organizations set timezone = 'Africa/Cairo', currency = 'EGP' where id in (pg_temp.v('orgA'), pg_temp.v('orgB'));
-- A custom role with sites.view only (no money, no edit).
insert into fx values ('viewRole', gen_random_uuid());
insert into public.roles (id, org_id, key, name, is_system, permissions)
values (pg_temp.v('viewRole'), pg_temp.v('orgA'), null, 'Site viewer', false, '{"sites.view": true}'::jsonb);
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
values (pg_temp.v('orgA'), 'a2660000-0000-4000-8000-0000000000a1', pg_temp.v('viewRole'), 'Viewer', 'q2s.view');
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.v('orgA'), 'a2660000-0000-4000-8000-0000000000a2',
       (select r.id from public.roles r where r.org_id = pg_temp.v('orgA') and r.key = 'receptionist'), 'Reception', 'q2s.recep';
insert into fx select 'branch', id from public.branches where org_id = pg_temp.v('orgA') order by created_at limit 1;
insert into fx select 'owner', m.id from public.members m join public.roles r on r.id = m.role_id
  where m.org_id = pg_temp.v('orgA') and r.key = 'owner' limit 1;
insert into fx select 'cash', id from public.payment_methods where org_id = pg_temp.v('orgA') and code = 'cash';

set local role authenticated;
select pg_temp.as_user('a2660000-0000-4000-8000-00000000000a');
insert into fx select 'site', public.site_create(pg_temp.v('orgA'), 'q2s-clinic', 'clinical_dental');
reset role;
-- The owner's own work: an edited home draft and an extra landing page that is not in any template.
update public.site_pages set draft = '{"v":1,"sections":[{"id":"x1","type":"text","version":1,"content":{"title":{"en":"MY EDIT"}}}]}'::jsonb
 where site_id = pg_temp.v('site') and slug = '';
insert into public.site_pages (org_id, site_id, kind, slug, title, position, draft)
values (pg_temp.v('orgA'), pg_temp.v('site'), 'landing', 'dental-offer', '{"en":"Offer"}', 9, '{"v":1,"sections":[]}');
set local role authenticated;
select pg_temp.as_user('a2660000-0000-4000-8000-00000000000a');

select lives_ok($$select public.site_apply_template(pg_temp.v('orgA'), 'clinical_dental')$$, '1.1 re-applying the same design does not fail');
reset role;
select is((select draft #>> '{sections,0,content,title,en}' from public.site_pages where site_id = pg_temp.v('site') and slug = ''),
  'MY EDIT', '1.2 ... and leaves the edited draft alone');
select is((select count(*)::int from public.site_pages where site_id = pg_temp.v('site') and slug = 'dental-offer' and deleted_at is null),
  1, '1.3 ... and the extra page stays');

set local role authenticated;
select pg_temp.as_user('a2660000-0000-4000-8000-00000000000a');
select lives_ok($$select public.site_apply_template(pg_temp.v('orgA'), 'clinical_internal', true)$$, '2.1 another design, keeping the other pages');
reset role;
select is((select count(*)::int from public.site_pages where site_id = pg_temp.v('site') and slug = 'dental-offer' and deleted_at is null),
  1, '2.2 the page that is not in the design is kept');
select isnt((select draft #>> '{sections,0,content,title,en}' from public.site_pages where site_id = pg_temp.v('site') and slug = ''),
  'MY EDIT', '2.3 the pages that are in the design take its content');

set local role authenticated;
select pg_temp.as_user('a2660000-0000-4000-8000-00000000000a');
select lives_ok($$select public.site_apply_template(pg_temp.v('orgA'), 'clinical_dental')$$, '3.1 the default still replaces the other pages');
reset role;
select is((select count(*)::int from public.site_pages where site_id = pg_temp.v('site') and slug = 'dental-offer' and deleted_at is null),
  0, '3.2 the extra page is set aside (soft-deleted)');

set local role authenticated;
select pg_temp.as_user('a2660000-0000-4000-8000-00000000000a');
select ok((select bool_and(p ->> 'id' ~ '^[0-9a-f-]{36}$') from jsonb_array_elements(public.site_get(pg_temp.v('orgA')) -> 'pages') p),
  '4.1 site_get lists every page with its id (the variant functions take it)');
reset role;
reset request.jwt.claims;

select * from finish();
rollback;
