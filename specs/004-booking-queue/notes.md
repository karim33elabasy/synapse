# Slice 004 notes

## Phase 1 and the server part of Phase 2 (T001–T012)

Written: the route constants, the folders, the two empty strings classes, and eight new migration
files plus four sync queries.

Decisions:
- `calendar` and `queue` stay in `AppRoutes.soonSections` until their screens exist (T043, T054), so
  the rail links keep working between phases.
- `contacts` had no `(id, org_id)` unique constraint, so `20261113100100_create_appointments.sql`
  adds one (`contacts_id_org_key`) for the same-clinic foreign key from appointments.
- Bug found in slice 003 and fixed in `20261113100600_extend_audit_log_booking.sql`: `audit_log`
  refused the entity `doctor_schedules` and the action `schedule_changed`, which the dated-schedule
  save writes. They are now allowed, together with the new booking entities and actions.
- `queue.manage` may change an appointment's status to anything except `cancelled` (the queue sets
  arrived, in the room, done, left, and undo), and may add a walk-in. Everything else needs
  `appointments.manage` (`20261113100400_extend_merge_row_booking.sql`).
- `set_clinic_rules` is `20261113100800_create_set_clinic_rules.sql`.

## T013: applying to the dev project (cusbnavrvygblecvqlcj)

Applied from their files, same SQL: create_doctor_booking_settings, create_appointments,
create_queue_tickets, create_queue_moves, extend_merge_row_booking, extend_permissions_booking,
publication_booking.

**FAILED (twice): `extend_audit_log_booking`.** Both attempts timed out after 230 s: the Supabase tool
said it asked the user a question (most likely a confirmation for dropping the audit constraints and
the policy) and got no answer. Nothing reached the database (checked with `list_migrations`). Per the
owner's rule (two failures: mark failed, move on) it is marked failed here and the work continued.
Until it is applied: the audit rows for queue moves, cancellations and the other new actions, and the
slice 003 dated-schedule audit row, will be refused by the server and show in "Needs attention".

**Blocked by the same tool limit: `create_set_clinic_rules`** (the tool must not be called again in the
same turn). Apply it in a new turn, together with a retry of `extend_audit_log_booking`, then run the
advisors and the sixth pgTAP check.

## T014 pgTAP

`supabase/tests/booking_security.test.sql` written; 11 checks passed on the dev project (isolation, permission split, moves insert-only, same-clinic FK, ticket key, walk-in times). The `set_clinic_rules` check is added after that migration is applied.

## Summary (T066, 2026-11-13)

**Built (app):** clinic rules (country presets for Egypt and the Gulf, time zone, week start,
12/24-hour clock, currency, owner-edited reason lists) with phone numbers and the clock following
the clinic; booking (free times, Book sheet with Ctrl+B, patient appointments on the profile,
follow-up detection); the queue (arrivals with ticket numbers like `A-12`, walk-ins with the
"how busy" line and Ctrl+Shift+W, call next, in the room, done, called again later, left, moves and
urgent with a reason, today's changes); the calendar (day columns per doctor with status, clash
and late marks, change time, cancel, didn't come, a doctor's week, Confirm tomorrow); the doctor
profile's Booking tab; Settings > Clinic › Region and calendar, Booking and queue; one alert per
time clash between two PCs.

**Also fixed this session:** Settings › Services and prices froze on first run (the choose screen
sat in a scroll view that gave its `Expanded` body an unbounded height); the stale goldens were
regenerated (lock components, clinic settings) and the profile golden kept by not adding space for
a hidden section.

**Gate:** `dart format` clean, `flutter analyze` no issues, UI rules OK, no stubs, `flutter test`
640 passed, 0 failed (the 8 known golden failures are gone). Code review (high) found 10 items;
8 correctness items fixed, 1 cleanup done, 1 cosmetic skipped.

**Still open:**
- T013: apply `extend_audit_log_booking` and `create_set_clinic_rules` to dev (both need the owner
  to answer the Supabase confirmation), then the advisors and the `set_clinic_rules` pgTAP checks.
  Until then the server refuses the new audit rows (shown in Needs attention) and saving clinic
  rules fails.
- Changing the currency is refused by the server once prices exist; the screen shows the server's
  message rather than locking the field in advance.
- A member whose role has only `queue.manage` cannot undo an arrival or mark "left" on the server
  (those change the appointment's status beyond what `merge_row` allows that role); the Owner and
  Receptionist templates have both keys.
- Not built: drag-to-move on the calendar (use "Change time"), the time-grid layout with period
  bands, day chips with free-time counts in the Book sheet.
- Owner manual checks: `quickstart.md` scenarios 1–5, including the two-PC offline test and a real
  week at the pilot clinic.
