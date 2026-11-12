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
