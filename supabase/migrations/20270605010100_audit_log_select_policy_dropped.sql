-- audit_log had row security on and only an insert policy ("PCs never read it in this slice"). It has since joined the
-- PowerSync publication (read through the role-gated `audit` stream), so a direct read by a signed-in member answered
-- with nothing, and the rule "every synced table has a select policy for its clinic" (pgTAP every_synced_table_has_rls)
-- failed. The rows are now readable, as in that stream, only by members of the clinic whose permissions include
-- admin.view_audit_log. Nothing else changes: still insert-only, never updated or deleted.
drop policy if exists audit_log_select on public.audit_log;
create policy audit_log_select on public.audit_log
  for select to authenticated
  using (org_id in (select public.my_org_ids()) and public.has_permission(org_id, 'admin.view_audit_log'));
