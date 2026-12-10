-- QA round D: anon may execute only the public functions the website and the pre-sign-in calls need.
-- A new public function that is meant for anon must be added to this list on purpose.
begin;
select plan(2);

select is(
  (select coalesce(string_agg(p.proname, ',' order by p.proname), '')
   from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.prokind = 'f'
     and has_function_privilege('anon', p.oid, 'EXECUTE')
     and p.proname <> all (array['app_version_status', 'clinic_exists', 'org_storage_ok', 'meta_data_status',
                                 'site_domain_door', 'site_editor_c', 'site_editor_call', 'site_editor_gaps',
                                 'site_editor_more', 'site_editor_open'])),
  '', 'anon can execute no public function outside the allowlist');
select ok(has_function_privilege('anon', 'public.clinic_exists(uuid)', 'EXECUTE'), 'the pre-sign-in clinic check stays open to anon');

select * from finish();
rollback;
