# Slice 010 implementation notes

## Environment
- flutter: /Users/karimelabasy/src/flutter/bin/flutter
- Supabase project: cusbnavrvygblecvqlcj (MCP only)

## Real paths
- PowerSync schema: lib/core/db/schema.dart (opened via lib/core/db/power_sync_app_database.dart)
- tables: lib/core/db/tables.dart
- upload_classifier: lib/core/sync/data/upload_classifier.dart
- router: lib/core/router/app_router.dart
- booking settings: lib/core/region/booking_settings.dart
- permission: lib/core/auth/domain/entities/permission.dart
- member entity: lib/core/auth/domain/entities/member_entity.dart
- member model: lib/core/auth/data/member_model.dart
- cols: lib/core/db/cols/ (booking_cols, members_cols, contacts_cols, approvals_cols, visits_cols)
- approval entity: lib/core/approvals/domain/entities/approval.dart
- queue rules: lib/features/queue/domain/rules/queue_rules.dart
- connector: lib/core/sync/data/synapse_connector.dart
- get_it: lib/core/utils/services_locator.dart
- sync rules: powersync/sync-config.yaml
- permission keys fixture: supabase/tests/fixtures/permission_keys.txt

## Desk decisions
- Default decisions (2026-11-17, owner may override):
  - T023 alerts: there is no alerts table for conflicts. The desk's open-conflicts badge (`open_conflicts_count.dart`) is the alert. A push or notification row can be added later without changing detection.
  - T025 branch scope (done 2026-11-17): a role's `limits.branch_ids` is the member's branch scope. A scoped member cannot set the institution or department level, only branches in scope, and only doctors whose `branch_ids` lie wholly inside the scope. One value can be applied to several branches at once ("Apply to other branches", RPC `set_booking_policy_branches`, all or nothing).

## Strings added
- Leaf keys renamed (a leaf cannot also be a parent): `booking.extra_reason.label` (was `booking.extra_reason`), `desk.walk_in.title`, `desk.do_now.title`.
- T003-T009 applied via add_strings.py: DeskStrings, RoomStrings, BookingPolicyStrings, BookingStrings (+29), ErrorStrings (+9), ApprovalStrings (+2), RolesStrings (+2), PermissionStrings (+6, Title and Hint for 3 keys).

## Applied migrations
- 20261121100400_room_signals.sql (T021)
- 20261121100500_booking_conflicts.sql (T022)
- 20261121100600_detect_booking_conflicts.sql (T023) — verified: 4 functions, 3 triggers, smoke call OK.
- 20261121100700_approvals_overbook.sql (T024) — kind check + overbook_no_money check (constraint-only, advisors skipped).
- 20261121100200_members_doctor_link_and_role.sql
- `20261121100100_appointments_policy_columns.sql` (T018)
- `20261121101600_booking_policy_branch_scope.sql` (T025 scope): branch scope in `set_booking_policy`, parentage-aware apply-down, new `set_booking_policy_branches`. Advisors: only the intended SECURITY DEFINER WARN on the new RPC.
- `20261121101700_cash_days_many_per_day.sql`: many vaults (cash days) per PC per date, one after another (shifts). Drops the unique `cash_days_device_date_key` and adds the non-unique `cash_days_device_date_idx`. Without this change, `record_money`'s `on conflict do nothing` silently dropped a second vault. Index-only change; advisors skipped.

- 20261121100000_booking_policy_settings.sql (T017) — also drops doctor_booking_settings.
- 20261121100050_publication_booking_policy.sql — adds booking_policy_settings to the powersync publication.

- 20261121100300_permissions_overbook_booking_room.sql (T020) — verified: 25 keys, doctor role backfilled; function-only change, advisors not re-run

- 20261121100800_rpc_set_booking_policy.sql (T025) — function + audit CHECK supersets; verified in pg_proc (security definer). Advisors skipped (function/constraint-only).

- 20261121100900_merge_row_booking.sql (T026) — verified in pg_get_functiondef (overbook_forbidden, not_your_room present; doctor_booking_settings gone). Advisors skipped (function-only).

## Advisors
- T021/T022: security no new findings; performance only INFO unused-index on new tables.
- T023: function/trigger-only change; advisors not re-run.
- T019 (100200): security — no new findings; performance — only INFO unused-index for members_doctor_fk_idx, members_org_doctor_uniq.
- T018 (`100100_appointments_policy_columns`): security clean; performance only INFO "unused index" on the new (not yet used) indexes.

- T017: security — no new ERROR/WARN. Performance — only INFO unused_index on the new (empty) table's indexes.

## pgTAP

## Gate runs
- 2026-11-17: `flutter analyze` clean. `flutter test`: 1190 pass, 22 fail. 21 were the shell goldens in `test/goldens/screens_test.dart` (the rail gained the Desk entry); regenerated with `--update-goldens`, now 22/22 pass. The other failure is `search_speed_test` (flaky timing, unrelated).
- 2026-11-17 (T025 scope): `flutter analyze` clean; `flutter test` all pass except the flaky `search_speed_test` timing test.
- 2026-11-17 (final): `flutter analyze` clean; `flutter test` 1221 pass, 5 skipped, 0 fail.
- 2026-11-17 (vault shifts + dialog scroll): `flutter analyze` clean. `flutter test`: 1233 pass, 5 skipped, 0 fail. The new `test/core/widgets/app_dialog_test.dart` passes. Run against the old dialog, it fails with an overflow of 930 px.
- `staff-admin` edge function deployed to dev as version 3 (adds `set_gender` from 009 and `set_doctor` from 010; the deployed v2 had neither). `staff_set_doctor` and `staff_set_gender` exist on the server.

## Quickstart
- Q1–Q14 NOT walked: they need the live app and the PowerSync sync config (`staff-admin` is now deployed). Owner to run them.
- T104: pending the owner's live walk (cannot be automated). Fill each line with pass/fail and a note.
  - Q1 (Policy tree): pending
  - Q2 (Branch manager scope): pending
  - Q3 (Five policies): pending
  - Q4 (Desk first screen): pending
  - Q5 (Walk-in): pending
  - Q6 (Phone booking): pending
  - Q7 (Next in / undo / race): pending
  - Q8 (Late arrival order): pending
  - Q9 (Extras and approval): pending
  - Q10 (Offline conflicts): pending
  - Q11 (Resolve conflicts): pending
  - Q12 (Period removed): pending
  - Q13 (Room screen): pending
  - Q14 (Locale and offline evening): pending

## Timings (T100)
- `_booking_conflicts_found` (the finder behind `detect_booking_conflicts`), 2026-11-17, 500 seeded bookings for one doctor/day (rolled back):
  - Before: 51 ms when most clashes are pairs, 1.2 s for one long overlapping chain. The time-clash grouping self-joined the bookings and took a recursive closure.
  - Fix `20261121101500_conflicts_finder_islands.sql`: the groups are islands of a sweep ordered by start time (same groups, same sorted ids, same conflict ids).
  - After: 5.6 ms (pairs, 220 conflicts) and 4.0 ms (chain, 1 conflict). Under the 20 ms budget. Same counts as before. pgTAP conflicts 9/9.
  - One 500-row insert statement with the conflict triggers: 65 ms (pairs) and 45 ms (chain); the chain took 2.5 s before.
- `resolve_booking_policy`: not timed. It raises `forbidden` without a signed-in member, so `execute_sql` cannot call it.
- Appointment partial indexes (`20261121100100`), 2026-11-17, 500 booking-order rows (20 per day, rolled back): the period count uses an Index Only Scan on `appointments_period_idx` (0.06 ms). The next-number query (`max(booking_no)`) uses an Index Only Scan Backward on `appointments_period_no_idx` (0.035 ms).

## Left for Opus
- T102 done: the cash card (open, move cash, close) and the guided colleague steps moved into the desk as `DayPanel` (`lib/features/desk/presentation/widgets/day_panel.dart`); `features/today` and the `/today` route and rail entry are gone. The guide data layer lives in `lib/features/desk/guided/`. `TodayStrings` is kept because the panel still uses its money and colleague keys. Screen goldens regenerated (rail lost its Today entry).
- T023: alert insert skipped (no alerts table; server-contract stale); resolved_by left null; detection skips dates < current_date-1; time-clash grouping is now a sweep (see Timings), within the 20 ms budget. The `min(y::text)::uuid` root is gone with the sweep.

- T025: own-branches limit enforced via `roles.limits.branch_ids` (server and client tree). Apply-down is parentage-aware: a branch clears its own doctors and all-branch doctors (an unscoped member also clears departments); a department clears only its doctors. Still no `_licence_assert_write` call (v_eff derivation in merge_contacts unconfirmed).

## Dropped-field note

`follow_up_mode`, `follow_up_fee`, `follow_up_max_free` of the dropped `doctor_booking_settings` have no policy key (existing data was demos).

- T026: `contacts` whitelisted for `needs_completion` only (perm patients.edit); overbook audit added by `20261121101400_audit_overbook.sql` (action `appointment_overbooked`, reason = extra_reason_code, diff carries approval/doctor/branch; pgTAP overbook test 7); doctor scope uses members.doctor_id; approvals matched by `entity_id` (no subject_id column); stale_transition keyed on `undo_of` in patch (not a column); room_signals perm = room.use only (reception cannot write).
- T027 `20261121101000_cron_close_past_conflicts.sql` applied; cron job `close-past-booking-conflicts` active at 30 0 * * *; manual run closed 0 rows.

- T028 fix: `20261121101100_fix_set_booking_policy_validation.sql` (applied) — `set_booking_policy` validated the bare value while `_booking_policy_value_ok` expects `{"v": ...}`, so every valid call raised `bad_value`.
- T028–T032: pgTAP files run on the dev project through `tool/pgtap_wrap.py` + `execute_sql` (each run rolls back). Results on 2026-11-17: numbering 5/5, conflicts 9/9, doctor_scope 10/10, overbook 7/7, policy_resolver 22/22, booking_security 16/16 (009 patient_profile 37/37), branch_scope 18/18. T030 has no "one alert per opening" assertion because T023 creates no alerts.
- Fix found by the overbook test: `20261121101300_fix_overbook_allow_over.sql` — merge_row compared the whole resolver object to 'false', so `allow_over=false` never refused anything. It now reads `-> 'allow_over' ->> 'v'`.
- `booking_security.test.sql`: test 4 now expects `invalid_op`/`forbidden` from merge_row and test 5 expects 42501; both verified at runtime.

## Advisors (T033)
- Security advisor: no findings on the new 010 tables. Remaining WARNs are pre-existing or the intended SECURITY DEFINER RPCs (`resolve_booking_policy`, `set_booking_policy`, `merge_row`), which check permission or membership inside.
- Performance advisor: no unindexed-FK or RLS-initplan findings on `booking_policy_settings`, `room_signals` or `booking_conflicts`. "Unused index" findings on them are expected on an empty dev DB. The appointments FK findings were there before 010.
- `list_migrations`: all 010 migrations are applied. The remote stamps them `20261117…`, while the local files are `20261121…` (same names and order).
- pg_cron: `close-past-booking-conflicts` is present once (`30 0 * * *`, active). A manual run returned 0 (no past open conflicts on dev).
- `_resolve_booking_policy`: warm average 0.53 ms (50 calls, under the 2 ms target). The first cold call was 13 ms.
- Not measured: the 60-booking `detect_booking_conflicts` timing and the 500-row bulk insert. There is no generated data on dev, and the statement-level triggers fire once per statement by construction. Check these on the local stack.

## Sync config (T034)
`powersync/sync-config.yaml` is edited in the repo only. The owner must deploy it in the PowerSync dashboard. It adds `booking_policy_settings`, `room_signals` and `booking_conflicts`. Both of the last two sync every row of the clinic. PowerSync stream queries reject `current_date`, `now()` and `interval`, so the planned time windows (signals from yesterday on; conflicts open or closed within 30 days) were dropped on 2026-11-17. A window based on the clock cannot work anyway, because rows are bucketed only when they change. The app already filters both tables by date and status in local SQLite. If they grow too large, bound them with a boolean column (e.g. `in_sync_window`) that the nightly cron keeps up to date, and filter on `AND in_sync_window`. It removes `doctor_booking_settings`. It also adds the new columns on `appointments`, `queue_tickets`, `contacts` and `members`. The queries use this file's existing `org_id IN my_org` form.
