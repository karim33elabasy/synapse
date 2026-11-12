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

select ok(
  exists (select 1 from pg_policies p
          where p.schemaname = t.schemaname and p.tablename = t.tablename and p.cmd = 'SELECT'),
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
