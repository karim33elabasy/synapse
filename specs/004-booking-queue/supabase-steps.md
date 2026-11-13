# Supabase steps for the owner (slice 004)

Two server changes are still not applied to the dev project (`synapse`, ref `cusbnavrvygblecvqlcj`).
Until they are, the server refuses the audit rows of the new booking actions (they show in
**Needs attention**) and **Settings › Clinic › Region and calendar** cannot save.

## 1. Apply the two migrations (about 2 minutes)

1. Open <https://supabase.com/dashboard/project/cusbnavrvygblecvqlcj/sql/new> (Supabase › project
   `synapse` › **SQL Editor** › **New query**).
2. Open `supabase/migrations/20261113100600_extend_audit_log_booking.sql` in the repository, copy
   all of it, paste it into the editor and press **Run**. Expected: "Success. No rows returned".
3. Press **New query** again. Copy all of
   `supabase/migrations/20261113100800_create_set_clinic_rules.sql`, paste, **Run**. Expected:
   "Success. No rows returned".

Run them in this order, and only once each. (2026-11-13: the first file is applied. The second
failed with `syntax error at or near "all"`; the file is fixed and was tested on dev inside a
rolled-back transaction: the owner saves, unknown keys and bad values are refused, the currency
locks once a price exists, a receptionist is refused. Copy it again from the repository.) If the editor shows a warning about destructive
statements (the first file drops and re-creates a check constraint and a policy), confirm it: that
is expected.

## 2. Check the PowerSync sync config (1 minute)

1. Open the PowerSync dashboard › the instance
   `6af57b1cad4a50bf9ce248b6` › **Sync Streams** (or **Sync Rules**).
2. Compare it with `powersync/sync-config.yaml` in the repository. It must contain the four
   slice 004 queries (`doctor_booking_settings`, `appointments`, `queue_tickets`, `queue_moves`).
3. If they are missing, paste the whole file and press **Validate**, then **Deploy**.

Without this step bookings work on each PC but do not reach the other PCs.

## 3. Tell Claude "done"

Claude then checks both functions exist, records the two migrations in the migration history,
runs the advisors (security and performance) and adds the `set_clinic_rules` pgTAP checks.

**Status (2026-11-13): done.** Both migrations applied, recorded in the history, pgTAP 15/15,
advisors no ERROR.
PowerSync sync config: checked 2026-11-13, Sync Streams v4 (2c9d) Active with all four queries.
