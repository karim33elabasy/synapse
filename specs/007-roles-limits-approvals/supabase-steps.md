# Supabase and PowerSync steps for slice 007

- From the session: write and apply the 11 migrations (`20261118100000` to `20261118101000`) in order on the dev
  project, advisors (security and performance) after each, then pgTAP `roles_security` (11 checks).
- Migrations 4, 5 and 6 drop and re-add the `audit_log.entity`, `audit_log.action` and `review_flags.rule`
  checks and may ask for a confirmation the session cannot answer; then the owner pastes
  `supabase/migrations/20261118100300_audit_entity_check.sql`,
  `supabase/migrations/20261118100400_audit_action_check.sql` and
  `supabase/migrations/20261118100500_review_flags_rule_check.sql` into the SQL editor and says so.
- Owner: deploy `powersync/sync-config.yaml` (new `approvals` query; `audit_log` limited to members with
  `admin.view_audit_log`) in the PowerSync dashboard after migrations 3 and 9; confirm the pg_cron job
  `expire_approvals` is listed; run quickstart 1–27 on two PCs.
