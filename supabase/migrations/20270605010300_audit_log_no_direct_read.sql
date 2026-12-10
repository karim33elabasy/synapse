-- 20270605010100 added a direct select policy on audit_log; it is withdrawn. The audit log is deliberately not readable
-- through the API by any signed-in member (pgTAP tenancy_isolation: "audit_log is not readable"): it reaches the app only
-- through the role-gated PowerSync `audit` stream (admin.view_audit_log), which is not subject to row security. Opening a
-- second read path would widen who can read health-adjacent history for no gain. The "every synced table has a select
-- policy" rule names audit_log as the one documented exception instead.
drop policy if exists audit_log_select on public.audit_log;
