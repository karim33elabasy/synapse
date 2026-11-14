# Supabase and PowerSync steps for slice 006

- From the session: write and apply the 12 migrations in order, advisors after each, pgTAP `cash_security`.
- Migration 4 drops and re-adds the `review_flags` checks and may ask for a confirmation the session cannot
  answer; then the owner pastes `supabase/migrations/20261115100300_extend_review_flags_cash.sql` into the SQL
  editor and says so.
- Owner: deploy `powersync/sync-config.yaml` (four new queries) in the PowerSync dashboard; run quickstart 1–19 on
  two PCs.
