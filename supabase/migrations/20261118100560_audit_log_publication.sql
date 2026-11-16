-- Slice 007: the audit log syncs to members whose role holds admin.view_audit_log (the sync stream filters).
do $$
begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'powersync' and schemaname = 'public' and tablename = 'audit_log') then
    alter publication powersync add table public.audit_log;
  end if;
end $$;
