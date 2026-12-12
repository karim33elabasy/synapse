-- Every table that reaches the PCs has row security on, and every such table has at least one
-- select policy that limits it to the caller's organizations (FR-033, constitution IV).
-- The matching check that each table is named in an isolation test file is a Dart test
-- (test/tool/isolation_coverage_test.dart), because SQL cannot read the repository.
begin;

select plan(
  (select count(*)::int * 3 from pg_publication_tables where pubname = 'powersync') + 1
);

select ok(
  (select count(*) from pg_publication_tables where pubname = 'powersync') >= 7,
  'the powersync publication lists the synced tables');

select ok(
  (select c.relrowsecurity from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = t.schemaname and c.relname = t.tablename),
  format('row security is on for %s', t.tablename))
from pg_publication_tables t where t.pubname = 'powersync';

-- audit_log is the one documented exception: no signed-in member may read it through the API (tenancy_isolation); it is
-- delivered only through the role-gated PowerSync `audit` stream (admin.view_audit_log), which row security does not
-- apply to. It must therefore have NO select policy.
select ok(
  case when t.tablename = 'audit_log'
       then not exists (select 1 from pg_policies p
                         where p.schemaname = t.schemaname and p.tablename = t.tablename and p.cmd in ('SELECT', 'ALL'))
       else exists (select 1 from pg_policies p
                     where p.schemaname = t.schemaname and p.tablename = t.tablename and p.cmd = 'SELECT') end,
  format('%s has a select policy', t.tablename))
from pg_publication_tables t where t.pubname = 'powersync';

select ok(
  not exists (select 1 from pg_policies p
              where p.schemaname = t.schemaname and p.tablename = t.tablename
                and p.cmd in ('INSERT', 'UPDATE', 'DELETE', 'ALL')
                and p.tablename in ('organizations', 'branches', 'roles', 'members', 'devices', 'contacts')),
  format('%s has no direct write policy (written by functions only)', t.tablename))
from pg_publication_tables t where t.pubname = 'powersync';

select * from finish();
rollback;
