# Supabase and PowerSync steps for slice 010

- From the session: write and apply the 11 migrations (`20261121100000` to `20261121101000`) in order on the dev
  project, with advisors (security and performance) after each, then pgTAP `010_*.test.sql`:

  | Order | Migration | Notes |
  |-------|-----------|-------|
  | 1 | `20261121100000_booking_policy_settings.sql` | table, checks, `_booking_policy_value_ok`, `resolve_booking_policy`; drops `doctor_booking_settings` |
  | 2 | `20261121100100_appointments_policy_columns.sql` | new columns, replaced `appointments_times`, `appointments_extra`, two partial indexes; `contacts.needs_completion`; `queue_tickets.late_reason`, `booking_no` |
  | 3 | `20261121100200_members_doctor_link_and_role.sql` | `members.doctor_id`, role key `doctor`, preset role seeded per org |
  | 4 | `20261121100300_permissions_overbook_booking_room.sql` | 3 keys → 25; update `supabase/tests/fixtures/permission_keys.txt` |
  | 5 | `20261121100400_room_signals.sql` | table, index |
  | 6 | `20261121100500_booking_conflicts.sql` | table, indexes |
  | 7 | `20261121100600_detect_booking_conflicts.sql` | function + statement-level triggers on `appointments` and `doctor_periods` |
  | 8 | `20261121100700_approvals_overbook.sql` | approvals kind `overbook` |
  | 9 | `20261121100800_rpc_set_booking_policy.sql` | RPC with apply-down `none` / `all` / `choose` |
  | 10 | `20261121100900_merge_row_booking.sql` | **exact-anchor rewrite**; stop if `merge_row` changed since slice 009 |
  | 11 | `20261121101000_cron_close_past_conflicts.sql` | `close_past_booking_conflicts()` and pg_cron `'30 0 * * *'` |

- Publication: migrations 1, 5 and 6 add `booking_policy_settings`, `room_signals` and `booking_conflicts` to the
  `powersync` publication, and migration 1 removes `doctor_booking_settings`. If the session cannot alter the
  publication, the owner pastes those statements into the SQL editor and says so.
- Performance checks after migration 11, on the generated data (record each in notes.md → Advisors):
  - `explain (analyze, buffers)` for `resolve_booking_policy` for one doctor: index scan on
    `booking_policy_settings (org_id, key, level)`, under 2 ms.
  - The numbering lookup `max(booking_no)` for (doctor, branch, date, period): index-only scan on the partial index.
  - `detect_booking_conflicts` for one busy day (60 bookings): under 20 ms; a 500-row bulk insert fires it once per
    statement, not per row.
  - RLS select on each new table uses `(select public.my_org_ids())` (initplan, not per row).
  - `get_advisors` security and performance: 0 new warnings (no unindexed FKs, no mutable `search_path`).
- pg_cron: confirm `cron.job` has `close_past_booking_conflicts` once; run it by hand once and check a past open
  conflict becomes `closed / day_passed`.
- Owner: deploy `powersync/sync-config.yaml` (new `booking_policy_settings`, `room_signals` with
  `date >= current_date - 1`, `booking_conflicts` open or closed within 30 days; `doctor_booking_settings` removed) in
  the PowerSync dashboard after migration 11; link the Doctor member to Dr Hany in Settings → Team; run quickstart
  Q1–Q14 on the test PCs and the tablet.
