-- app_version_gate: migration 20270512010000. Settings only the platform admin writes (checked, audited); writes from
-- an app below the minimum are refused with 53400 app_version_unsupported and nothing is written; supported and
-- legacy (no header, Dart client) versions go through; the lease inputs. All names and numbers are made up.
begin;
select plan(36);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a2000000-0000-4000-8000-0000000000a2', 'pgtap.gate.owner@staff.synapse.invalid'),
  ('f2000000-0000-4000-8000-0000000000f2', 'pgtap.gate.admin@staff.synapse.invalid'),
  ('b2000000-0000-4000-8000-0000000000b2', 'pgtap.gate.other@staff.synapse.invalid');
insert into public.platform_admins (user_id) values ('f2000000-0000-4000-8000-0000000000f2');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Gate Clinic', '[{"name":"Main","code":"GT"}]'::jsonb,
  'a2000000-0000-4000-8000-0000000000a2', 'Owner G', 'pgtap.gate');
insert into fx select 'org2', public.create_clinic('Other Clinic', '[{"name":"Main","code":"GO"}]'::jsonb,
  'b2000000-0000-4000-8000-0000000000b2', 'Owner O', 'pgtap.gate.other');
reset request.jwt.claims;
insert into fx select 'owner', id from public.members where sign_in_name = 'pgtap.gate';
insert into fx select 'branch', id from public.branches where org_id = (select v from fx where k = 'org');
insert into fx values ('dev', gen_random_uuid()), ('d1', gen_random_uuid()), ('d2', gen_random_uuid()),
  ('d3', gen_random_uuid()), ('d4', gen_random_uuid()), ('d5', gen_random_uuid()), ('i1', gen_random_uuid()),
  ('i2', gen_random_uuid());
insert into public.devices (id, org_id, branch_id, name, code)
select (select v from fx where k = 'dev'), (select v from fx where k = 'org'), (select v from fx where k = 'branch'),
       'Gate PC', 'Q';
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
select 'c2000000-0000-4000-8000-0000000000c2', (select v from fx where k = 'org'), 'GT-Q-1', 'Patient G',
       '+201000000021', (select v from fx where k = 'owner'), (select v from fx where k = 'owner');

create function public._t_gdept(p_id uuid) returns jsonb language sql stable as $$
  select jsonb_build_object('org_id', (select v from fx where k = 'org'), 'name', 'Dept ' || left(p_id::text, 4),
    'color_index', 3, 'is_active', true, 'updated_by', (select v from fx where k = 'owner'))
$$;
grant execute on function public._t_gdept(uuid) to public;
create function public._t_ginv(p_id uuid, p_num text) returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', (select v from fx where k = 'org'), 'number', p_num,
    'contact_id', 'c2000000-0000-4000-8000-0000000000c2', 'branch_id', (select v from fx where k = 'branch'),
    'currency', 'EGP', 'subtotal_minor', 1000, 'line_discount_minor', 0, 'invoice_discount_minor', 0,
    'total_minor', 1000, 'line_count', 1, 'issued_at', now(),
    'issued_by', (select v from fx where k = 'owner'), 'created_by', (select v from fx where k = 'owner'),
    'updated_by', (select v from fx where k = 'owner'))
$$;
grant execute on function public._t_ginv(uuid, text) to public;
-- Rows written, read past RLS.
create function public._t_gcount(p_table text, p_id uuid) returns int language plpgsql security definer
set search_path = '' as $$
declare v_n int;
begin
  execute format('select count(*)::int from public.%I where id = $1', p_table) into v_n using p_id;
  return v_n;
end $$;
grant execute on function public._t_gcount(text, uuid) to public;

-- 1-3. The defaults lock nobody.
select is(public._app_versions() -> 'min_supported' ->> 'default', '2.3.0', '1. default minimum is 2.3.0');
select is((public._app_versions() ->> 'max_offline_days')::int, 30, '2. default offline period is 30 days');
select ok(public._semver_cmp('2.10.0', '2.9.9') = 1 and public._semver_cmp('2.3.0', '2.3.0') = 0
  and public._semver_cmp('1.9.9', '2.0.0') = -1 and public._semver_cmp('x', '0.0.1') = -1, '3. versions compare as numbers');

-- 4-5. Only the platform admin reads or writes the settings.
set local role authenticated;
set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
select throws_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0"},"latest":{"version":"2.3.0"}}') $$,
  'P0001', 'not_allowed', '4. a clinic owner cannot set the versions');
select throws_ok($$ select public.platform_app_versions_get() $$, 'P0001', 'not_allowed', '5. nor read them');
select throws_ok($$ select public._app_lease_seed() $$, '42501', null, '6. a member cannot read the signing seed');
select is((select count(*)::int from public.platform_settings where key = 'app_versions'), 0,
  '7. members cannot read the settings row');

-- 8-17. The platform admin saves; bad values are refused.
set local request.jwt.claims to '{"sub":"f2000000-0000-4000-8000-0000000000f2","role":"authenticated"}';
select lives_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0","windows":"2.4.0"},
  "latest":{"version":"2.5.0","notes_en":"Faster sync","notes_ar":"مزامنة أسرع"},"max_offline_days":7,
  "download_base":"https://example.com/releases/download/","downloads":{"android":""}}') $$, '8. the admin saves');
select is(public.platform_app_versions_get() -> 'in_force' ->> 'windows', '2.4.0', '9. the Windows minimum is in force');
select is(public.platform_app_versions_get() -> 'settings' ->> 'download_base', 'https://example.com/releases/download',
  '10. the trailing slash is trimmed');
select throws_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3"},"latest":{"version":"2.5.0"}}') $$,
  'P0001', 'invalid_value', '11. a version of two numbers');
select throws_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.6.0"},"latest":{"version":"2.5.0"}}') $$,
  'P0001', 'invalid_value', '12. a minimum above the latest version');
select throws_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0"},"latest":{"version":"2.5.0"},"max_offline_days":0}') $$,
  'P0001', 'invalid_value', '13. zero offline days');
select throws_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0"},"latest":{"version":"2.5.0"},"max_offline_days":91}') $$,
  'P0001', 'invalid_value', '14. more than 90 offline days');
select throws_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0"},"latest":{"version":"2.5.0"},"download_base":"http://example.com"}') $$,
  'P0001', 'invalid_value', '15. a download link that is not https');
select throws_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0","ios":"2.3.0"},"latest":{"version":"2.5.0"}}') $$,
  'P0001', 'invalid_value', '16. an unknown platform');
select throws_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0"},"latest":{"version":"2.5.0"},"enforce_from":"soon"}') $$,
  'P0001', 'invalid_value', '17. an enforce date that is not a date');
reset role;
select is((select count(*)::int from public.platform_audit
            where action = 'app_versions_set' and admin_id = 'f2000000-0000-4000-8000-0000000000f2'), 1,
  '18. the one save is audited');

-- 19-20. A future enforce date keeps the minimum in force until then.
set local role authenticated;
set local request.jwt.claims to '{"sub":"f2000000-0000-4000-8000-0000000000f2","role":"authenticated"}';
select lives_ok(format($f$ select public.platform_app_versions_set('{"min_supported":{"default":"2.5.0"},"latest":{"version":"2.5.0"},"enforce_from":%s}') $f$,
  to_jsonb(now() + interval '10 days')), '19. the admin announces 2.5.0 ten days ahead');
select is(public.platform_app_versions_get() -> 'in_force' ->> 'android', '2.3.0', '20. 2.3.0 stays in force until then');
-- Now 2.4.0 at once.
select lives_ok($$ select public.platform_app_versions_set('{"min_supported":{"default":"2.4.0"},"latest":{"version":"2.5.0"},"max_offline_days":30}') $$,
  '21. the admin raises the minimum to 2.4.0 now');

-- 22-27. Writes from the app below the minimum are refused and nothing is written.
set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
set local request.headers to '{"x-synapse-version":"2.3.5","x-synapse-platform":"windows","x-client-info":"supabase-dart/2.16.5"}';
select throws_ok($$ select public.merge_row('departments', (select v from fx where k = 'd1'), 'PUT',
  public._t_gdept((select v from fx where k = 'd1')), now()) $$, '53400', 'app_version_unsupported',
  '22. merge_row from 2.3.5 is refused with app_version_unsupported (53400, retried by the app)');
select is(public._t_gcount('departments', (select v from fx where k = 'd1')), 0, '23. and nothing is written');
select throws_ok($$ select public.record_money('invoices', public._t_ginv((select v from fx where k = 'i1'), 'GT-Q-I000001')) $$,
  '53400', 'app_version_unsupported', '24. record_money from 2.3.5 is refused');
select is(public._t_gcount('invoices', (select v from fx where k = 'i1')), 0, '25. and the invoice is not written');
select throws_ok($$ insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, updated_by)
  values (gen_random_uuid(), (select v from fx where k = 'org'), 'c2000000-0000-4000-8000-0000000000c2', 'patient_created', now(),
          (select v from fx where k = 'owner')) $$,
  '53400', 'app_version_unsupported', '26. a direct insert is refused too');
select is((public.app_version_status() ->> 'supported')::boolean, false, '27. the status says unsupported');
-- The heartbeat still records the PC (devices is not checked).
select lives_ok($$ select public.device_heartbeat((select v from fx where k = 'dev'), '2.3.5', 'windows', '11', now()) $$,
  '28. the heartbeat of a blocked PC still works');

-- 29-31. A supported version writes; an old build without the header counts as 2.3.0.
set local request.headers to '{"x-synapse-version":"2.4.0","x-synapse-platform":"windows","x-client-info":"supabase-dart/2.16.5"}';
select lives_ok($$ select public.merge_row('departments', (select v from fx where k = 'd2'), 'PUT',
  public._t_gdept((select v from fx where k = 'd2')), now()) $$, '29. merge_row from 2.4.0 goes through');
select lives_ok($$ select public.record_money('invoices', public._t_ginv((select v from fx where k = 'i2'), 'GT-Q-I000002')) $$,
  '30. record_money from 2.4.0 goes through');
set local request.headers to '{"x-client-info":"supabase-dart/2.16.5 platform=windows runtime=dart"}';
select throws_ok($$ select public.merge_row('departments', (select v from fx where k = 'd3'), 'PUT',
  public._t_gdept((select v from fx where k = 'd3')), now()) $$, '53400', 'app_version_unsupported',
  '31. a build without the header (2.3.0) is refused once the minimum is 2.4.0');
-- Requests that are not the app (console, Edge Functions) are never checked.
set local request.headers to '{"x-client-info":"supabase-js-web/2.50.0"}';
select lives_ok($$ select public.merge_row('departments', (select v from fx where k = 'd4'), 'PUT',
  public._t_gdept((select v from fx where k = 'd4')), now()) $$, '32. a request that is not the app is not checked');
-- Back to 2.3.0: the legacy build writes again.
set local request.jwt.claims to '{"sub":"f2000000-0000-4000-8000-0000000000f2","role":"authenticated"}';
select public.platform_app_versions_set('{"min_supported":{"default":"2.3.0"},"latest":{"version":"2.5.0"}}');
set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
set local request.headers to '{"x-client-info":"supabase-dart/2.16.5"}';
select lives_ok($$ select public.merge_row('departments', (select v from fx where k = 'd5'), 'PUT',
  public._t_gdept((select v from fx where k = 'd5')), now()) $$, '33. with the minimum at 2.3.0 the field build writes');

-- 34-36. The lease inputs: the member of the PC's clinic only.
select is(public.app_lease_inputs((select v from fx where k = 'dev'), '2.4.0', 'windows') ->> 'org_id',
  (select v::text from fx where k = 'org'), '34. the lease names the clinic of the PC');
select is(public.app_lease_inputs((select v from fx where k = 'dev'), '2.4.0', 'windows') -> 'min_now' ->> 'windows',
  '2.3.0', '35. and the minimum in force');
set local request.jwt.claims to '{"sub":"b2000000-0000-4000-8000-0000000000b2","role":"authenticated"}';
select throws_ok($$ select public.app_lease_inputs((select v from fx where k = 'dev'), '2.4.0', 'windows') $$,
  'P0001', 'not_allowed', '36. a member of another clinic gets no lease for this PC');

reset role;
select * from finish();
rollback;
