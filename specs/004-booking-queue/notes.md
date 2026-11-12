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

**Not applied yet:** `extend_audit_log_booking` and `create_set_clinic_rules`. The first call for
`extend_audit_log_booking` timed out: the Supabase tool said it asked the user a question (most likely
a confirmation for the drop of the audit constraints and policy) and got no answer. Nothing from that
file reached the database (checked with `list_migrations`). It must be applied with the owner's
confirmation, then `create_set_clinic_rules`, then the advisors, then T014 (pgTAP).
