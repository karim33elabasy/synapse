# Supabase and PowerSync steps for slice 009

- From the session: write and apply the 12 migrations (`20261120100000` to `20261120101100`) in order on the dev
  project, advisors (security and performance) after each, then pgTAP `patient_profile` (about 60 checks).
  Migrations 9 and 10 use the exact-replace pattern and stop if `merge_contact`, `merge_row` or
  `set_clinic_rules` changed since slice 008.
- Migration 12 adds `payers`, `patient_flags`, `contact_flags`, `contact_alerts`, `channel_consents`,
  `consent_changes` and `contact_merges` to the `powersync` publication. If the session cannot alter the
  publication, the owner pastes `supabase/migrations/20261120101100_patient_profile_sync.sql` into the SQL editor
  and says so.
- Owner: deploy `powersync/sync-config.yaml` (the wider `contacts` query, the six new `clinic` queries and the new
  `alerts` stream) in the PowerSync dashboard after migration 12; set each test clinic's country in
  Settings → Country & patient rules; run quickstart Q1–Q14 on the test PCs.
