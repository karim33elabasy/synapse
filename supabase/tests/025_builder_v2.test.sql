-- specs/025 Phase A server tests: the v2 draft floor, the custom code guard (permission, kill switch, audit), saved
-- blocks (RLS, sites.edit), consent in v2 trees, theme tokens and the platform palette lock, the platform switches,
-- the clinic storage limit and the permission catalogue. Against 20270401010000 … 010300. Run with tool/pgtap_wrap.py
-- through the Supabase MCP (the run ends with an exception carrying the TAP output: nothing is kept).
begin;
select plan(31);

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
  ('a2500000-0000-4000-8000-00000000000a', 'b25.a@staff.synapse.invalid'),
  ('a2500000-0000-4000-8000-0000000000e1', 'b25.editor@staff.synapse.invalid'),
  ('a2500000-0000-4000-8000-00000000000b', 'b25.b@staff.synapse.invalid'),
  ('a2500000-0000-4000-8000-0000000000ad', 'b25.admin@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Builder A', '[{"name":"Main","code":"BA"}]'::jsonb,
  'a2500000-0000-4000-8000-00000000000a', 'Owner A', 'b25.a');
insert into fx select 'orgB', public.create_clinic('Builder B', '[{"name":"Main","code":"BB"}]'::jsonb,
  'a2500000-0000-4000-8000-00000000000b', 'Owner B', 'b25.b');
reset request.jwt.claims;
-- An editor in clinic A: sites.edit, without sites.custom_code.
insert into fx values ('editRole', gen_random_uuid());
insert into public.roles (id, org_id, key, name, is_system, permissions)
values (pg_temp.v('editRole'), pg_temp.v('orgA'), null, 'Site editor', false, '{"sites.view": true, "sites.edit": true}'::jsonb);
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
values (pg_temp.v('orgA'), 'a2500000-0000-4000-8000-0000000000e1', pg_temp.v('editRole'), 'Editor', 'b25.editor');
insert into public.platform_admins (user_id) values ('a2500000-0000-4000-8000-0000000000ad');

-- Sites from the v2 templates.
set local role authenticated;
select pg_temp.as_user('a2500000-0000-4000-8000-00000000000a');
insert into fx select 'siteA', public.site_create(pg_temp.v('orgA'), 'b25-builder-a', 'clinical_internal');
select pg_temp.as_user('a2500000-0000-4000-8000-00000000000b');
insert into fx select 'siteB', public.site_create(pg_temp.v('orgB'), 'b25-builder-b', 'clinical_dental');
reset role;
insert into fx select 'homeA', id from public.site_pages where site_id = pg_temp.v('siteA') and slug = '';
insert into fx select 'privA', id from public.site_pages where site_id = pg_temp.v('siteA') and slug = 'privacy';
create temp table drafts (k text primary key, d jsonb);
grant all on drafts to public;
insert into drafts select 'home', draft from public.site_pages where id = pg_temp.v('homeA');
insert into drafts values ('code', '{"schema": 2, "sections": [{"id": "c1", "type": "section", "children": [{"id": "c2", "type": "row", "props": {"layout": "1"}, "children": [{"id": "c3", "type": "column", "children": [{"id": "c4", "type": "code", "props": {"html": "<p>hi</p>", "js": "x()"}}]}]}]}]}'::jsonb);
create function pg_temp.d(p_k text) returns jsonb language sql as $$ select d from drafts where k = p_k $$;
grant execute on function pg_temp.d(text) to public;
create function pg_temp.rev(p_page uuid) returns int language sql security definer as $$ select rev from public.site_pages where id = p_page $$;
grant execute on function pg_temp.rev(uuid) to public;

-- (1) The v2 draft floor ---------------------------------------------------------------------------------------------
select is((select count(*)::int from public.site_pages where site_id = pg_temp.v('siteA') and draft ? 'schema'), 2,
  '1.1 a site made from a template today holds v2 drafts (schema 2) on every page');
select lives_ok($$select public._site_draft_check(pg_temp.d('home'))$$, '1.2 the template home page passes the floor check');
select throws_ok($$select public._site_draft_check('{"schema": 2, "sections": [{"id": "a", "type": "section", "children": [{"id": "b", "type": "section", "children": []}]}]}')$$,
  'P0001', 'invalid_value', '1.3 a section inside a section is refused');
select throws_ok($$select public._site_draft_check('{"schema": 2, "sections": [{"id": "a", "type": "section", "children": [{"id": "b", "type": "row", "props": {"layout": "1-1"}, "children": [{"id": "c", "type": "column", "children": []}]}]}]}')$$,
  'P0001', 'invalid_value', '1.4 a row whose columns do not match its layout is refused');
select throws_ok($$select public._site_draft_check('{"schema": 2, "sections": [{"id": "a", "type": "section", "children": [{"id": "b", "type": "row", "props": {"layout": "1"}, "children": [{"id": "c", "type": "column", "children": [{"id": "d", "type": "script"}]}]}]}]}')$$,
  'P0001', 'invalid_value', '1.5 an unknown element type is refused');
select throws_ok($$select public._site_draft_check('{"schema": 2, "sections": [], "css": "body{}"}')$$,
  'P0001', 'invalid_value', '1.6 an unknown key on the draft is refused');
select throws_ok($$select public._site_draft_check(jsonb_build_object('schema', 2, 'sections', jsonb_build_array(jsonb_build_object('id', 'a', 'type', 'section', 'children', jsonb_build_array(jsonb_build_object('id', 'b', 'type', 'row', 'props', '{"layout": "1"}'::jsonb, 'children', jsonb_build_array(jsonb_build_object('id', 'c', 'type', 'column', 'children', jsonb_build_array(jsonb_build_object('id', 'd', 'type', 'code', 'props', jsonb_build_object('html', repeat('x', 61441))))))))))))$$,
  'P0001', 'invalid_value', '1.7 a custom code element over 60 KB is refused');
select lives_ok($$select public._site_draft_check('{"v": 1, "sections": [{"id": "s1", "type": "hero", "version": 1, "content": {}}]}')$$,
  '1.8 a v1 draft still passes (old drafts keep working until they are saved as v2)');

-- (2) Custom code: permission, audit, kill switch ---------------------------------------------------------------------
set local role authenticated;
select pg_temp.as_user('a2500000-0000-4000-8000-0000000000e1');
select throws_ok($$select public.site_page_save(pg_temp.v('orgA'), pg_temp.v('privA'), pg_temp.rev(pg_temp.v('privA')), pg_temp.d('code'))$$,
  'P0001', 'not_allowed', '2.1 an editor without sites.custom_code cannot add custom code');
select pg_temp.as_user('a2500000-0000-4000-8000-00000000000a');
select lives_ok($$select public.site_page_save(pg_temp.v('orgA'), pg_temp.v('privA'), pg_temp.rev(pg_temp.v('privA')), pg_temp.d('code'))$$,
  '2.2 the owner (sites.custom_code) saves a page with custom code');
reset role;
select is((select detail -> 'nodes' from public.site_audit where site_id = pg_temp.v('siteA') and detail ->> 'what' = 'custom_code_saved'
           order by at desc limit 1), '[{"id": "c4", "bytes": 12}]'::jsonb,
  '2.3 the save is audited with the node and its size, never the code');
set local role authenticated;
select pg_temp.as_user('a2500000-0000-4000-8000-0000000000e1');
select lives_ok($$select public.site_page_save(pg_temp.v('orgA'), pg_temp.v('privA'), pg_temp.rev(pg_temp.v('privA')),
  jsonb_set(pg_temp.d('code'), '{sections,0,children,0,children,0,children}', '[{"id": "c5", "type": "spacer"}, {"id": "c4", "type": "code", "props": {"html": "<p>hi</p>", "js": "x()"}}]'))$$,
  '2.4 the editor may change the rest of a page that holds unchanged custom code');
select lives_ok($$select public.site_page_save(pg_temp.v('orgA'), pg_temp.v('privA'), pg_temp.rev(pg_temp.v('privA')), '{"schema": 2, "sections": []}')$$,
  '2.5 the editor may remove custom code');
select throws_ok($$select public.site_page_save(pg_temp.v('orgA'), pg_temp.v('privA'), pg_temp.rev(pg_temp.v('privA')),
  '{"schema": 2, "sections": [], "header": {"id": "h", "type": "section", "children": [{"id": "r", "type": "row", "props": {"layout": "1"}, "children": [{"id": "c", "type": "column", "children": []}]}]}}')$$,
  'P0001', 'invalid_value', '2.6 the site header lives on the home page only');
-- Kill switch (platform console).
select pg_temp.as_user('a2500000-0000-4000-8000-0000000000ad');
select throws_ok($$select public.platform_site_set(pg_temp.v('siteA'), '{"custom_code": "off"}')$$,
  'P0001', 'reason_required', '2.7 switching custom code off needs a reason');
select is(public.platform_site_set(pg_temp.v('siteA'), '{"custom_code": "off", "reason": "phishing report"}') -> 'changed',
  '["custom_code"]'::jsonb, '2.8 the platform switches custom code off for the site');
select pg_temp.as_user('a2500000-0000-4000-8000-00000000000a');
select throws_ok($$select public.site_page_save(pg_temp.v('orgA'), pg_temp.v('privA'), pg_temp.rev(pg_temp.v('privA')), pg_temp.d('code'))$$,
  'P0001', 'custom_code_off', '2.9 with the switch off even the owner cannot add custom code');

-- (3) Credit footer and palette lock (platform only) -----------------------------------------------------------------
select throws_ok($$select public.platform_site_set(pg_temp.v('siteA'), '{"credit_footer": "off", "reason": "agency"}')$$,
  'P0001', 'not_allowed', '3.1 a clinic owner cannot switch the platform credit off');
select pg_temp.as_user('a2500000-0000-4000-8000-0000000000ad');
select is(public.platform_site_set(pg_temp.v('siteA'), '{"credit_footer": "light", "palette_locked": true, "colors": {"primary": "#123456"}, "reason": "agency client"}') -> 'changed',
  '["credit_footer", "palette_locked", "colors"]'::jsonb, '3.2 the platform sets the credit footer, locks and sets the palette');
select pg_temp.as_user('a2500000-0000-4000-8000-00000000000a');
select throws_ok($$select public.site_theme_save(pg_temp.v('orgA'), (select draft_rev from public.sites where id = pg_temp.v('siteA')),
  '{"palette": "teal", "colors": {"primary": "#ff0000"}}')$$, 'P0001', 'palette_locked', '3.3 a locked palette keeps its colours');
select lives_ok($$select public.site_theme_save(pg_temp.v('orgA'), (select draft_rev from public.sites where id = pg_temp.v('siteA')),
  (select theme || '{"font": "cairo", "font_heading": "tajawal", "buttons": "soft"}' from public.sites where id = pg_temp.v('siteA')))$$,
  '3.4 v2 tokens (fonts, buttons) are accepted while the colours stay');
select throws_ok($$select public.site_theme_save(pg_temp.v('orgA'), (select draft_rev from public.sites where id = pg_temp.v('siteA')),
  '{"colors": {"primary": "red"}}')$$, 'P0001', 'invalid_value', '3.5 a colour is #rrggbb only');

-- (4) Saved blocks: sites.edit, own clinic only --------------------------------------------------------------------
insert into fx select 'blk', (public.site_block_save(pg_temp.v('orgA'), null, 'Hero', 'section',
  (select pg_temp.d('home') -> 'sections' -> 0)) ->> 'id')::uuid;
select isnt(pg_temp.v('blk'), null, '4.1 the owner saves a section as a block');
select is(jsonb_array_length(public.site_block_list(pg_temp.v('orgA'))), 1, '4.2 and lists it');
select pg_temp.as_user('a2500000-0000-4000-8000-00000000000b');
select is((select count(*)::int from public.site_blocks), 0, '4.3 another clinic reads none of it (RLS)');
select throws_ok($$select public.site_block_delete(pg_temp.v('orgB'), pg_temp.v('blk'))$$, 'P0001', 'not_found',
  '4.4 and cannot delete it through its own clinic');
select throws_ok($$select public.site_block_save(pg_temp.v('orgB'), null, 'Bad', 'section', '{"id": "a", "type": "section", "children": []}')$$,
  'P0001', 'invalid_value', '4.5 a block that fails the draft floor check is refused');

-- (5) Consent in v2 trees; storage; permission ------------------------------------------------------------------------
reset role;
select is(public._site_consent_gaps(pg_temp.v('siteA'), jsonb_build_array(jsonb_build_object('slug', '', 'draft', jsonb_build_object('schema', 2, 'sections', jsonb_build_array(
  jsonb_build_object('id', 's', 'type', 'section', 'children', jsonb_build_array(jsonb_build_object('id', 'r', 'type', 'row', 'props', '{"layout": "1"}'::jsonb,
    'children', jsonb_build_array(jsonb_build_object('id', 'c', 'type', 'column', 'children', jsonb_build_array(
      jsonb_build_object('id', 'w', 'type', 'testimonials', 'props', '{"items": [{"text": {"ar": "x"}, "name": "س", "consented": false}]}'::jsonb)))))))))))) -> 0 ->> 'code',
  'consent_missing', '5.1 a testimonial without consent deep in a v2 tree is found by the publish backstop');
insert into public.org_storage_limits (org_id, limit_bytes, reason) values (pg_temp.v('orgA'), 1048576, 'test');
insert into public.site_images (org_id, site_id, file, r2_key, content_type, bytes, width, height, sha256)
values (pg_temp.v('orgA'), pg_temp.v('siteA'), 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.webp', 'media/b25-builder-a/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.webp',
        'image/webp', 1000000, 10, 10, repeat('a', 64));
set local role authenticated;
select pg_temp.as_user('a2500000-0000-4000-8000-00000000000a');
select is((public.org_storage_usage(pg_temp.v('orgA')) ->> 'site_media')::bigint, 1000000::bigint, '5.2 the clinic sees its storage by kind');
select throws_ok($$select public.site_media_quota(pg_temp.v('orgA'), 100000)$$, 'P0001', 'quota',
  '5.3 an upload that would pass the clinic limit is refused with quota');
select is((select count(*)::int from public.permission_catalogue() where key = 'sites.custom_code'), 1,
  '5.4 sites.custom_code is in the permission catalogue');
reset role;

select * from finish();
rollback;
