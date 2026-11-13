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

## Owner feedback round (2026-11-13)

**Root cause of most reports.** The doctors' branch list queried `branches.deleted_at`, a column the
local table does not have. Every screen that needed the branches failed: the error bar "We could not
save or read the data on this device", the Doctors tab loading forever, and the Book sheet without a
branch. Fixed in `local_doctors_datasource.dart`. A probe ran every local watch query and the
book → arrive → call → walk-in path on a real local database; all pass now.

**Empty clinic.** Test Clinic A has no specialties, services or doctors (Services and prices froze, so
none were added). The pickers were empty with no guidance. Now:
- the doctor form is a side sheet (like the patient form) and its specialty field has "+ Add
  specialty";
- the Book sheet says what is missing ("No services yet", "No doctors yet") with a button to the
  right screen, and "This doctor has no working hours at this branch yet".

**Services and prices redesign (plan, built).**
- Two panes: specialties on the start side (All services, Needs a price, then each specialty with
  its colour; "+" to add one; "Add from the ready list"; show turned off), the chosen specialty's
  services on the other side.
- Each service row: name, specialty and length, the **price typed straight into the row** (Enter
  saves, toast "Price saved"), edit, and "Prices per branch and doctor" for the detail sheet.
- The specialty header: rename (both languages) and turn off or on.
- "Add service": name, specialty (preselected, "+ Add specialty" inside), length as chips (15, 20,
  30, 45, 60, Other) and an optional price, all on one sheet; the other-language name, type and code
  under "More details".
- First run: "Set up your services" with "Use a ready list" or "Add my own specialty".
- The separate price-entry page stays for typing many prices in a row; the main screen no longer
  needs it.

**Service sheet opened and closed at once.** Adding a specialty from inside the service sheet reused
the sheet's own cubit: its "saved" state closed the service sheet, and closing the specialty dialog
shut the cubit down. The specialty dialog now always has its own cubit.

**Day picker.** 14 day cards per doctor (weekday, date, "N free", "Full" or "Off"; off days cannot be
chosen), plus a date field for later days.

**Supabase.** The owner's steps are in `supabase-steps.md`. PowerSync and the test clinic were
checked and marked done in `docs/SUPABASE.md` §1.
