-- Spec 026 design fix round 3 (20270506010000_design_fix3_proof_equipment): the trust data keeps the owner's own
-- equipment lines (`equipment`: up to 4 i18n texts of at most 80 characters) and up to 32 promise keys. A fifth
-- equipment line, an empty or over-long one, markup and a 33rd promise are refused; _site_data carries the lines. Run
-- with tool/pgtap_wrap.py through the Supabase MCP (the run ends with an exception: nothing is kept). Accounts are fake.
begin;
select plan(9);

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

insert into auth.users (id, email) values ('a2630000-0000-4000-8000-00000000000a', 'e263.a@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Fix3 A', '[{"name":"Main","code":"FA"}]'::jsonb,
  'a2630000-0000-4000-8000-00000000000a', 'Owner A', 'e263.a');
reset request.jwt.claims;
insert into fx values ('svc', gen_random_uuid());

set local role authenticated;
select pg_temp.as_user('a2630000-0000-4000-8000-00000000000a');
insert into fx select 'siteA', public.site_create(pg_temp.v('orgA'), 'e263-fix3-a', 'clinical_home');
insert into fx select 'home', id from public.site_pages where site_id = pg_temp.v('siteA') and slug = '';

-- (1) Equipment lines and the raised promise cap.
select lives_ok($$select public.site_proof_save(pg_temp.v('orgA'), jsonb_build_object(
  'equipment', '[{"ar": "جهاز ليزر ديود بتبريد", "en": "A cooled diode laser"}, {"ar": "أشعة بانوراما رقمية"}]'::jsonb,
  'promises', (select jsonb_agg('p_' || chr(96 + g) || chr(96 + g)) from generate_series(1, 26) g)))$$,
  '1.1 two equipment lines and 26 promise keys are saved with the trust data');
select is(public.site_proof_get(pg_temp.v('orgA')) -> 'proof' -> 'equipment' -> 0 ->> 'en', 'A cooled diode laser', '1.2 the equipment line reads back');
select lives_ok($$select public.site_proof_save(pg_temp.v('orgA'), jsonb_build_object('promises',
  (select jsonb_agg('k_' || translate(g::text, '0123456789', 'abcdefghij')) from generate_series(10, 41) g)) || '{"payments": ["كاش"]}'::jsonb)$$, '1.3 32 promise keys are accepted');
select throws_ok($$select public.site_proof_save(pg_temp.v('orgA'), jsonb_build_object('promises',
  (select jsonb_agg('k_' || translate(g::text, '0123456789', 'abcdefghij')) from generate_series(10, 42) g)))$$, 'P0001', 'invalid_value', '1.4 a 33rd promise key is refused');
select throws_ok($$select public.site_proof_save(pg_temp.v('orgA'), '{"equipment": [{"ar": "a"}, {"ar": "b"}, {"ar": "c"}, {"ar": "d"}, {"ar": "e"}]}'::jsonb)$$,
  'P0001', 'invalid_value', '1.5 a fifth equipment line is refused');
select throws_ok($$select public.site_proof_save(pg_temp.v('orgA'), jsonb_build_object('equipment', jsonb_build_array(jsonb_build_object('ar', repeat('ج', 81)))))$$,
  'P0001', 'invalid_value', '1.6 an equipment line over 80 characters is refused');
select throws_ok($$select public.site_proof_save(pg_temp.v('orgA'), '{"equipment": [{"ar": "<b>جهاز</b>"}]}'::jsonb)$$,
  'P0001', 'invalid_value', '1.7 markup in an equipment line is refused');
select lives_ok($$select public.site_proof_save(pg_temp.v('orgA'), '{"equipment": [{"ar": "جهاز ليزر ديود بتبريد"}], "promises": ["sterile"]}'::jsonb)$$,
  '1.8 the equipment line is saved again');
reset role;
select is(public._site_data(pg_temp.v('orgA')) -> 'proof' -> 'equipment' -> 0 ->> 'ar', 'جهاز ليزر ديود بتبريد', '1.9 _site_data carries the equipment lines');
select * from finish();
rollback;
