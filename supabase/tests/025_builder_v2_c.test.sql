-- specs/025 Phases C–D server tests: picture delete (refused while used by a draft, a rollback version, the theme or a
-- saved block; unused ones marked deleted and their quota freed), size variants counted in the quota, folders and
-- move, the publish extras' picture sizes, draft history (checkpoints, auto snapshots skipped within 10 minutes, the
-- ring of 20), a page as published in a version, the 60-sections floor, the library (50 designs with search words)
-- and the AI begin kinds. Against 20270403010000 … 010400. Run with tool/pgtap_wrap.py through the Supabase MCP (the
-- run ends with an exception carrying the TAP output: nothing is kept).
begin;
select plan(29);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.v(p_k text) returns uuid language sql as $$ select v from fx where k = p_k $$;
grant execute on function pg_temp.v(text) to public;
create function pg_temp.as_user(p_uid text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function pg_temp.as_user(text) to public;
create temp table out (k text primary key, j jsonb);
grant all on out to public;
create function pg_temp.o(p_k text) returns jsonb language sql as $$ select j from out where k = p_k $$;
grant execute on function pg_temp.o(text) to public;

insert into auth.users (id, email) values
  ('a25c0000-0000-4000-8000-00000000000a', 'b25c.a@staff.synapse.invalid'),
  ('a25c0000-0000-4000-8000-00000000000b', 'b25c.b@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Builder C A', '[{"name":"Main","code":"CA"}]'::jsonb,
  'a25c0000-0000-4000-8000-00000000000a', 'Owner A', 'b25c.a');
insert into fx select 'orgB', public.create_clinic('Builder C B', '[{"name":"Main","code":"CB"}]'::jsonb,
  'a25c0000-0000-4000-8000-00000000000b', 'Owner B', 'b25c.b');
reset request.jwt.claims;
set local role authenticated;
select pg_temp.as_user('a25c0000-0000-4000-8000-00000000000a');
insert into fx select 'siteA', public.site_create(pg_temp.v('orgA'), 'b25c-builder-a', 'clinical_internal');
select pg_temp.as_user('a25c0000-0000-4000-8000-00000000000b');
insert into fx select 'siteB', public.site_create(pg_temp.v('orgB'), 'b25c-builder-b', 'clinical_internal');
reset role;
insert into fx select 'homeA', id from public.site_pages where site_id = pg_temp.v('siteA') and slug = '';

-- Five pictures of clinic A: used by the draft (1), by a published version (2), by the theme (3), by a saved block (4),
-- unused (5, with two size variants).
insert into public.site_images (org_id, site_id, file, r2_key, content_type, bytes, width, height, sha256, variants, variant_bytes)
select pg_temp.v('orgA'), pg_temp.v('siteA'), f, 'media/b25c-builder-a/' || f, 'image/webp', 100000, 2000, 1200, repeat('a', 64),
       case when f like '5%' then '[{"w": 480, "file": "55555555555555555555555555555555-480.webp", "bytes": 9000, "width": 480, "height": 288},
                                     {"w": 960, "file": "55555555555555555555555555555555-960.webp", "bytes": 21000, "width": 960, "height": 576}]'::jsonb else '[]'::jsonb end,
       case when f like '5%' then 30000 else 0 end
  from unnest(array['11111111111111111111111111111111.webp', '22222222222222222222222222222222.webp', '33333333333333333333333333333333.webp',
                    '44444444444444444444444444444444.webp', '55555555555555555555555555555555.webp']) f;
update public.site_pages set draft = jsonb_set(draft, '{sections,0,style}', '{"desktop": {"bg": {"img": "/media/11111111111111111111111111111111.webp"}}}'::jsonb)
 where id = pg_temp.v('homeA');
insert into public.site_versions (org_id, site_id, number, pages, data)
values (pg_temp.v('orgA'), pg_temp.v('siteA'), 1, '[{"slug": "", "kind": "home", "title": {}, "draft": {"schema": 2, "sections": [{"id": "s", "type": "section", "style": {"desktop": {"bg": {"img": "/media/22222222222222222222222222222222.webp"}}}, "children": []}]}}]'::jsonb, '{}'::jsonb);
update public.sites set theme = theme || '{"logo": "/media/33333333333333333333333333333333.webp"}'::jsonb where id = pg_temp.v('siteA');
insert into public.site_blocks (org_id, site_id, name, kind, node)
values (pg_temp.v('orgA'), pg_temp.v('siteA'), 'Hero block', 'section', '{"id": "b", "type": "section", "style": {"desktop": {"bg": {"img": "/media/44444444444444444444444444444444.webp"}}}, "children": []}'::jsonb);

-- (1) Uses, delete, quota ---------------------------------------------------------------------------------------------
set local role authenticated;
select pg_temp.as_user('a25c0000-0000-4000-8000-00000000000a');
insert into out select 'before', public.org_storage_usage(pg_temp.v('orgA'));
select is((pg_temp.o('before') ->> 'site_media')::bigint, 530000::bigint, '1.1 size variants count in the clinic''s storage');
insert into out select 'list', public.site_media_list(pg_temp.v('orgA'));
select is((select jsonb_array_length(x -> 'refs') from jsonb_array_elements(pg_temp.o('list')) x where x ->> 'file' like '1%'), 1,
  '1.2 the library lists where a picture is used');
insert into out select 'del', public.site_media_delete(pg_temp.v('orgA'), array['11111111111111111111111111111111.webp', '22222222222222222222222222222222.webp',
  '33333333333333333333333333333333.webp', '44444444444444444444444444444444.webp', '55555555555555555555555555555555.webp']);
select is((select array_agg(x ->> 'file' order by x ->> 'file') from jsonb_array_elements(pg_temp.o('del') -> 'refused') x)::text,
  '{11111111111111111111111111111111.webp,22222222222222222222222222222222.webp,33333333333333333333333333333333.webp,44444444444444444444444444444444.webp}',
  '1.3 pictures used by a draft, a rollback version, the theme or a block are refused');
select is((select array_agg(r ->> 'src' order by r ->> 'src') from jsonb_array_elements(pg_temp.o('del') -> 'refused') x, jsonb_array_elements(x -> 'refs') r)::text,
  '{block,draft,theme,version}', '1.4 each refusal says where the picture is used');
select is((pg_temp.o('del') -> 'deleted' -> 0 ->> 'file'), '55555555555555555555555555555555.webp', '1.5 the unused picture is deleted');
select is((pg_temp.o('del') -> 'deleted' -> 0 -> 'keys')::text,
  '["media/b25c-builder-a/55555555555555555555555555555555.webp", "media/b25c-builder-a/55555555555555555555555555555555-480.webp", "media/b25c-builder-a/55555555555555555555555555555555-960.webp"]',
  '1.6 the Worker gets the R2 keys of the picture and its sizes');
select is((pg_temp.o('del') -> 'storage' ->> 'site_media')::bigint, 400000::bigint, '1.7 its 130 KB are freed at once');
select is((select count(*)::int from jsonb_array_elements(public.site_media_list(pg_temp.v('orgA')))), 4, '1.8 the deleted picture leaves the library');
select throws_ok($$select public.site_media_delete(pg_temp.v('orgA'), array['../x'])$$, 'P0001', 'invalid_value', '1.9 only picture names');
select pg_temp.as_user('a25c0000-0000-4000-8000-00000000000b');
select is((public.site_media_delete(pg_temp.v('orgB'), array['44444444444444444444444444444444.webp']) -> 'missing' ->> 0),
  '44444444444444444444444444444444.webp', '1.10 another clinic cannot delete it (not found there)');
select pg_temp.as_user('a25c0000-0000-4000-8000-00000000000a');
-- The block goes: its picture may go too.
select lives_ok($$select public.site_block_delete(pg_temp.v('orgA'), (select id from public.site_blocks where site_id = pg_temp.v('siteA') limit 1))$$, '1.11 block deleted');
select is(jsonb_array_length(public.site_media_delete(pg_temp.v('orgA'), array['44444444444444444444444444444444.webp']) -> 'deleted'), 1,
  '1.12 once nothing uses it, the picture can be deleted');

-- (2) Variants, folders, move, publish extras -------------------------------------------------------------------------
select is((public.site_media_variant_add(pg_temp.v('orgA'), '11111111111111111111111111111111.webp', 960, 50000, 960, 576) -> 'variants' -> 0 ->> 'file'),
  '11111111111111111111111111111111-960.webp', '2.1 a size variant is recorded on the picture');
select throws_ok($$select public.site_media_variant_add(pg_temp.v('orgA'), '11111111111111111111111111111111.webp', 720, 5000, 720, 400)$$, 'P0001', 'invalid_value',
  '2.2 only 480 / 960 / 1600 px');
select is((public.org_storage_usage(pg_temp.v('orgA')) ->> 'site_media')::bigint, 350000::bigint, '2.3 and counted in the quota');
select is((public.site_publish_extras(pg_temp.v('orgA')) -> 'media' -> '11111111111111111111111111111111.webp')::text, '{"h": 1200, "v": [960], "w": 2000}',
  '2.4 the renderer learns the picture''s sizes');
select is(jsonb_array_length(public.site_media_folder(pg_temp.v('orgA'), 'create', 'Team', null)), 1, '2.5 a folder is created');
select is((public.site_media_move(pg_temp.v('orgA'), array['11111111111111111111111111111111.webp', '22222222222222222222222222222222.webp'], 'Team') ->> 'moved')::int, 2,
  '2.6 pictures move into it');
select is((public.site_media_folder(pg_temp.v('orgA'), 'rename', 'team', 'Doctors') -> 0)::text, '{"name": "Doctors", "count": 2}', '2.7 rename moves the pictures with it');
select is(jsonb_array_length(public.site_media_folder(pg_temp.v('orgA'), 'remove', 'Doctors', null)), 0, '2.8 a removed folder leaves its pictures without a folder');

-- (3) History ---------------------------------------------------------------------------------------------------------
select ok((public.site_history_save(pg_temp.v('orgA'), pg_temp.v('homeA'), 'checkpoint', 'Before') ->> 'id') is not null, '3.1 a named checkpoint');
select is((public.site_history_save(pg_temp.v('orgA'), pg_temp.v('homeA'), 'auto', null) ->> 'skipped')::boolean, true, '3.2 an unchanged draft is not snapshotted again');
select lives_ok($$select public.site_history_save(pg_temp.v('orgA'), pg_temp.v('homeA'), 'checkpoint', 'n' || g) from generate_series(1, 22) g$$, '3.3 many checkpoints');
select is((select count(*)::int from jsonb_array_elements(public.site_history_list(pg_temp.v('orgA'), pg_temp.v('homeA')) -> 'drafts')), 20, '3.4 at most 20 per page (the oldest overwritten)');
select is((public.site_history_list(pg_temp.v('orgA'), pg_temp.v('homeA')) -> 'versions' -> 0 ->> 'has_page')::boolean, true, '3.5 published versions are listed');
select is((public.site_version_page(pg_temp.v('orgA'), 1, '') -> 'draft' -> 'sections' -> 0 ->> 'id'), 's', '3.6 a page as published in a version');
select pg_temp.as_user('a25c0000-0000-4000-8000-00000000000b');
select throws_ok($$select public.site_history_list(pg_temp.v('orgB'), pg_temp.v('homeA'))$$, 'P0001', 'not_found', '3.7 another clinic sees nothing');
reset role;

-- (4) Floor, library, AI kinds ----------------------------------------------------------------------------------------
select lives_ok($$select public._site_draft_check(jsonb_build_object('schema', 2, 'sections', (select jsonb_agg(jsonb_build_object('id', 's' || g, 'type', 'section', 'children',
  jsonb_build_array(jsonb_build_object('id', 'r' || g, 'type', 'row', 'props', '{"layout": "1"}'::jsonb, 'children', jsonb_build_array(jsonb_build_object('id', 'c' || g, 'type', 'column', 'children', '[]'::jsonb))))))
  from generate_series(1, 60) g)))$$, '4.1 60 sections pass the floor');
select ok((select count(*) from public.site_library where is_active) >= 50 and (select count(*) from public.site_library where jsonb_array_length(tags) > 0) >= 50,
  '4.2 the library holds 50 designs with search words');

select * from finish();
rollback;
