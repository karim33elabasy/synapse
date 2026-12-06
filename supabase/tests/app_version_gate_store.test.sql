-- app_version_gate_store: migration 20270512010100. Store-only install per platform: off by default, only the
-- platform admin sets it, never without the store link; a write from a PC not installed from the store is refused
-- with 53400 install_source_not_allowed and nothing is written; not sticky. All names and links are made up.
begin;
select plan(18);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a3000000-0000-4000-8000-0000000000a3', 'pgtap.store.owner@staff.synapse.invalid'),
  ('f3000000-0000-4000-8000-0000000000f3', 'pgtap.store.admin@staff.synapse.invalid');
insert into public.platform_admins (user_id) values ('f3000000-0000-4000-8000-0000000000f3');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Store Clinic', '[{"name":"Main","code":"ST"}]'::jsonb,
  'a3000000-0000-4000-8000-0000000000a3', 'Owner S', 'pgtap.store');
reset request.jwt.claims;
insert into fx select 'owner', id from public.members where sign_in_name = 'pgtap.store';
insert into fx select 'branch', id from public.branches where org_id = (select v from fx where k = 'org');
insert into fx values ('dev', gen_random_uuid()), ('d1', gen_random_uuid()), ('d2', gen_random_uuid()),
  ('d3', gen_random_uuid()), ('d4', gen_random_uuid()), ('d5', gen_random_uuid());
insert into public.devices (id, org_id, branch_id, name, code)
select (select v from fx where k = 'dev'), (select v from fx where k = 'org'), (select v from fx where k = 'branch'),
       'Store PC', 'S';

create function public._t_sdept(p_id uuid) returns jsonb language sql stable as $$
  select jsonb_build_object('org_id', (select v from fx where k = 'org'), 'name', 'Dept ' || left(p_id::text, 4),
    'color_index', 3, 'is_active', true, 'updated_by', (select v from fx where k = 'owner'))
$$;
grant execute on function public._t_sdept(uuid) to public;
create function public._t_scount(p_id uuid) returns int language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.departments where id = p_id
$$;
grant execute on function public._t_scount(uuid) to public;

-- 1. Off everywhere by default.
select is(public._app_versions() -> 'store_only',
  '{"windows": false, "android": false, "macos": false, "ios": false}'::jsonb, '1. store-only is off by default');

set local role authenticated;
set local request.jwt.claims to '{"sub":"a3000000-0000-4000-8000-0000000000a3","role":"authenticated"}';
select throws_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0"},"latest":{"version":"2.3.0"},
  "store_only":{"windows":true},"store_urls":{"windows":"https://apps.microsoft.com/detail/example"}}') $$,
  'P0001', 'not_allowed', '2. a clinic owner cannot switch it on');
select throws_ok($$ select public._app_lease_record((select v from fx where k = 'dev'), 'store', true) $$,
  '42501', null, '3. a member cannot record an install source');

set local request.jwt.claims to '{"sub":"f3000000-0000-4000-8000-0000000000f3","role":"authenticated"}';
select throws_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0"},"latest":{"version":"2.3.0"},
  "store_only":{"windows":true}}') $$, 'P0001', 'invalid_value', '4. not without the store link');
select throws_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0"},"latest":{"version":"2.3.0"},
  "store_only":{"linux":true},"store_urls":{"linux":"https://example.com/x"}}') $$, 'P0001', 'invalid_value',
  '5. Linux has no store');
select throws_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0"},"latest":{"version":"2.3.0"},
  "store_only":{"windows":true},"store_urls":{"windows":"http://apps.microsoft.com/x"}}') $$, 'P0001', 'invalid_value',
  '6. a store link that is not https');
select lives_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0"},"latest":{"version":"2.3.0"},
  "store_only":{"windows":true},"store_urls":{"windows":"https://apps.microsoft.com/detail/example"},
  "play_integrity_enabled":false}') $$, '7. the admin switches Windows to store-only with its link');
select is(public.platform_app_versions_get() -> 'settings' -> 'store_only' ->> 'windows', 'true', '8. it is stored');

-- 9-12. Writes from a Windows PC that is not a store install are refused; nothing is written.
set local request.jwt.claims to '{"sub":"a3000000-0000-4000-8000-0000000000a3","role":"authenticated"}';
set local request.headers to '{"x-synapse-version":"2.4.0","x-synapse-platform":"windows","x-synapse-source":"direct","x-client-info":"supabase-dart/2.16.5"}';
select throws_ok($$ select public.merge_row('departments', (select v from fx where k = 'd1'), 'PUT',
  public._t_sdept((select v from fx where k = 'd1')), now()) $$, '53400', 'install_source_not_allowed',
  '9. a direct install on Windows is refused (53400, retried by the app)');
select is(public._t_scount((select v from fx where k = 'd1')), 0, '10. and nothing is written');
set local request.headers to '{"x-client-info":"supabase-dart/2.16.5 platform=windows"}';
select throws_ok($$ select public.merge_row('departments', (select v from fx where k = 'd2'), 'PUT',
  public._t_sdept((select v from fx where k = 'd2')), now()) $$, '53400', 'install_source_not_allowed',
  '11. a build from before (no source) counts as not from the store');
-- Android is not store-only: its direct install writes.
set local request.headers to '{"x-synapse-version":"2.4.0","x-synapse-platform":"android","x-synapse-source":"direct","x-client-info":"supabase-dart/2.16.5"}';
select lives_ok($$ select public.merge_row('departments', (select v from fx where k = 'd3'), 'PUT',
  public._t_sdept((select v from fx where k = 'd3')), now()) $$, '12. another platform is not affected');

-- 13-14. The server's record wins over the header: a PC the lease function recorded as a store install writes,
-- whatever it says about itself.
reset role;
select public._app_lease_record((select v from fx where k = 'dev'), 'store', false);
set local role authenticated;
select set_config('request.headers', jsonb_build_object('x-synapse-version', '2.4.0', 'x-synapse-platform', 'windows',
  'x-synapse-source', 'direct', 'x-client-info', 'supabase-dart/2.16.5',
  'x-synapse-device', (select v from fx where k = 'dev'))::text, true);
select lives_ok($$ select public.merge_row('departments', (select v from fx where k = 'd4'), 'PUT',
  public._t_sdept((select v from fx where k = 'd4')), now()) $$, '13. a PC recorded as a store install writes');
reset role;
select is((select install_source from public.devices where id = (select v from fx where k = 'dev')), 'store',
  '14. the record is kept on the PC');

-- 15-16. Not sticky: switching it off lets the direct install write again.
set local role authenticated;
set local request.headers to '';
set local request.jwt.claims to '{"sub":"f3000000-0000-4000-8000-0000000000f3","role":"authenticated"}';
select lives_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0"},"latest":{"version":"2.3.0"},
  "store_only":{"windows":false},"store_urls":{"windows":"https://apps.microsoft.com/detail/example"}}') $$,
  '15. the admin switches it off');
set local request.jwt.claims to '{"sub":"a3000000-0000-4000-8000-0000000000a3","role":"authenticated"}';
set local request.headers to '{"x-synapse-version":"2.4.0","x-synapse-platform":"windows","x-synapse-source":"direct","x-client-info":"supabase-dart/2.16.5"}';
select lives_ok($$ select public.merge_row('departments', (select v from fx where k = 'd5'), 'PUT',
  public._t_sdept((select v from fx where k = 'd5')), now()) $$, '16. the direct install writes again');

-- 17-18. The lease carries the settings; the console counts PCs by source.
select is(public.app_lease_inputs((select v from fx where k = 'dev'), '2.4.0', 'windows') -> 'store_urls' ->> 'windows',
  'https://apps.microsoft.com/detail/example', '17. the lease inputs carry the store link');
set local request.jwt.claims to '{"sub":"f3000000-0000-4000-8000-0000000000f3","role":"authenticated"}';
select ok(public.platform_app_versions_get() -> 'install_sources' @> '[{"source":"store","count":1}]'::jsonb,
  '18. the console counts the store install');

reset role;
select * from finish();
rollback;
