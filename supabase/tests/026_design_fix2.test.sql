-- Spec 026 design fix round 2 (20270505010000_design_fix2_proof_promises): everything the editor saves in fix round 2 is
-- accepted server-side. The owner saves «وعود العيادة» (`promises` keys and `promises_custom` lines) with the other
-- trust data and reads them back; a bad key, a duplicate, a seventh custom line and markup are refused; _site_data
-- carries them. A landing draft with `page.sells_service` (a service id), `page.sells_match` and an offer with
-- `sells` / `offer_example` / `example` saves and publishes. Run with tool/pgtap_wrap.py through the Supabase MCP (the
-- run ends with an exception: nothing is kept). Accounts are fake.
begin;
select plan(10);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.v(p_k text) returns uuid language sql as $$ select v from fx where k = p_k $$;
grant execute on function pg_temp.v(text) to public;
create function pg_temp.as_user(p_uid text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
end $$;
grant execute on function pg_temp.as_user(text) to public;
create function pg_temp.rev(p_page uuid) returns int language sql security definer as $$ select rev from public.site_pages where id = p_page $$;
grant execute on function pg_temp.rev(uuid) to public;
create temp table pb (j jsonb);
grant all on pb to public;

insert into auth.users (id, email) values ('a2620000-0000-4000-8000-00000000000a', 'e262.a@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Fix2 A', '[{"name":"Main","code":"FA"}]'::jsonb,
  'a2620000-0000-4000-8000-00000000000a', 'Owner A', 'e262.a');
reset request.jwt.claims;
insert into fx values ('svc', gen_random_uuid());

set local role authenticated;
select pg_temp.as_user('a2620000-0000-4000-8000-00000000000a');
insert into fx select 'siteA', public.site_create(pg_temp.v('orgA'), 'e262-fix2-a', 'clinical_home');
insert into fx select 'home', id from public.site_pages where site_id = pg_temp.v('siteA') and slug = '';

-- (1) Promises in the trust data.
select lives_ok($$select public.site_proof_save(pg_temp.v('orgA'), '{"payments": ["كاش", "InstaPay"], "instalments": false,
  "promises": ["sterile_tools", "same_doctor", "price_upfront"],
  "promises_custom": [{"ar": "نرد على الواتساب في ساعة", "en": "We answer WhatsApp within an hour"}]}'::jsonb)$$,
  '1.1 promises and an own promise line are saved with the trust data');
select is(public.site_proof_get(pg_temp.v('orgA')) -> 'proof' -> 'promises' ->> 1, 'same_doctor', '1.2 the promise keys read back');
select is(public.site_proof_get(pg_temp.v('orgA')) -> 'proof' -> 'promises_custom' -> 0 ->> 'en', 'We answer WhatsApp within an hour',
  '1.3 the own promise line reads back');
select throws_ok($$select public.site_proof_save(pg_temp.v('orgA'), '{"promises": ["Sterile Tools!"]}'::jsonb)$$,
  'P0001', 'invalid_value', '1.4 a promise key outside ^[a-z_]{2,24}$ is refused');
select throws_ok($$select public.site_proof_save(pg_temp.v('orgA'), '{"promises": ["same_doctor", "same_doctor"]}'::jsonb)$$,
  'P0001', 'invalid_value', '1.5 a promise ticked twice is refused');
select throws_ok($$select public.site_proof_save(pg_temp.v('orgA'), '{"promises_custom": [{"ar": "a"}, {"ar": "b"}, {"ar": "c"}, {"ar": "d"}, {"ar": "e"}, {"ar": "f"}, {"ar": "g"}]}'::jsonb)$$,
  'P0001', 'invalid_value', '1.6 a seventh own promise line is refused');
select throws_ok($$select public.site_proof_save(pg_temp.v('orgA'), '{"promises_custom": [{"ar": "<b>وعد</b>"}]}'::jsonb)$$,
  'P0001', 'invalid_value', '1.7 markup in an own promise line is refused');
reset role;
select is(public._site_data(pg_temp.v('orgA')) -> 'proof' -> 'promises' ->> 0, 'sterile_tools', '1.8 _site_data carries the promises');
set local role authenticated;

-- (2) A landing draft with the sold service and an example offer saves and publishes.
select lives_ok(format($$select public.site_page_save(pg_temp.v('orgA'), pg_temp.v('home'), pg_temp.rev(pg_temp.v('home')), %L::jsonb)$$,
  json_build_object('schema', 2, 'page', json_build_object('vertical', 'dental', 'sells_service', pg_temp.v('svc'), 'sells_match', 'زراعة|implant'),
    'sections', json_build_array(json_build_object('id', 's1', 'type', 'section', 'props', json_build_object('anchor', 'offer'), 'children', json_build_array(
      json_build_object('id', 'r1', 'type', 'row', 'props', json_build_object('layout', '1'), 'children', json_build_array(
        json_build_object('id', 'c1', 'type', 'column', 'children', json_build_array(
          json_build_object('id', 'h1', 'type', 'heading', 'props', json_build_object('level', 1, 'text', json_build_object('ar', 'زراعة الأسنان'))),
          json_build_object('id', 'o1', 'type', 'offer', 'props', json_build_object('variant', 'hero', 'sells', true, 'offer_example', true,
            'example', true, 'title', json_build_object('ar', 'زراعة سنة'), 'price', 9000, 'was', 12000))))))))))::text),
  '2.1 a draft with page.sells_service / sells_match and an offer with sells / offer_example saves');
insert into pb select public.site_publish_begin(pg_temp.v('orgA'), false);
select lives_ok($$select public.site_publish_commit(pg_temp.v('orgA'), 1, (select j -> 'pages' from pb),
  (select j -> 'data' from pb), '[{"path":"index.html","bytes":10}]'::jsonb, 10, 'test')$$, '2.2 and publishes');
select * from finish();
rollback;
