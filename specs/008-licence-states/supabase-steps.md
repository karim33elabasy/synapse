# Supabase and PowerSync steps for slice 008

- From the session: write and apply the 6 migrations (`20261119100000` to `20261119100500`) in order on the dev
  project, advisors (security and performance) after each, then pgTAP `licence_states` (15 checks). Migrations 4 and
  5 use the exact-replace pattern and stop if `record_money`, `merge_row` or `merge_contact` changed since slice 007.
- Migration 3 adds `subscriptions` and `platform_settings` to the `powersync` publication. If the session cannot
  alter the publication, the owner pastes `supabase/migrations/20261119100200_licence_sync.sql` into the SQL editor
  and says so.
- Owner: deploy `powersync/sync-config.yaml` (the `subscriptions` query in `clinic`, the new global `platform`
  stream) in the PowerSync dashboard after migration 3; fill in the real phone, WhatsApp, hours and payment methods
  under console → Renewal contact; run quickstart Q1–Q12 on the test PCs.
