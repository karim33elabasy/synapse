# Server contract: Doctor Absence

All writes come from devices through PowerSync uploads:
- `merge_row` for mutable tables;
- `insert_ignoring_duplicates` for insert-only tables.

The actor is always the session member (Principle IV). Error codes are `P0001` with the message key below; the app maps
each one to a plain sentence and a "Needs attention" entry.

## merge_row: `doctor_absences`

- **Permission:** `doctors.absence`.
- **Branches:** every branch in `branch_ids`, or every branch of the doctor when null, must be in the member's reach.
  Otherwise `absence_branch_scope`.
- **Insert:**
  - `from_date >= clinic_today(org)`, otherwise `absence_in_past`;
  - `to_date >= from_date`, otherwise `absence_dates`;
  - at most 90 days, otherwise `absence_too_long`;
  - the window rules from data-model, otherwise `absence_window`.
- **Update:** allowed for `to_date` (shorten or extend, never before today), `reason_text`, `default_substitute_id`,
  `state` (`open` → `ended` only), `ended_at` and `ended_reason`. `from_date` may move later only while it is still in
  the future.
- **Audit:** `doctor_absence_set` on insert, `doctor_absence_changed` on update, `doctor_absence_ended` on ending.

## merge_row: `doctor_day_status` (changed)

- **Permission:**
  - writing a row with `status = 'absent'` or `absence_id` set needs `doctors.absence`;
  - other day statuses keep `appointments.manage`.
- **New columns:** `absence_id`, `from_min`, `to_min`, `start_min` and `ends_min` are accepted. A window is only valid
  on `absent`.
- **Booking guard** (`_appointment_doctor_day_guard`): refuses a new appointment inside an `absent` window, or outside
  `start_min`/`ends_min`. The existing exceptions stay (`late_offline`, `blocked_since`).
- **Refusal message:** `doctor_away` with detail `{doctor_id, date, next_working_date}`, so the app can say "Dr X is
  away on Tuesday — next working day Thursday".
- **Arrivals guard** (`_arrivals_stopped`): also refuses a new arrival or ticket for a doctor `absent` at that time,
  except on a ticket that already exists.

## insert_ignoring_duplicates: `absence_decisions`

- **Permission:** `appointments.manage`. Branch `branch_id` must be in reach, otherwise `decision_branch_scope`.
- **Deterministic id:** a second identical insert is ignored.
- **Check:** `reverses_id`, when set, must point to a decision of the same absence and booking with `round - 1`;
  otherwise `stale_decision`.
- **Events:** `absence_decision` / `absence_decision_reversed`.

## merge_row: `appointments` / `queue_tickets` (changed)

- **Substitute in place:**
  - `doctor_id` may change on a booked or confirmed appointment (or a waiting or called ticket) only when the same
    write sets `covered_for_doctor_id`, or clears both back to the covered doctor;
  - otherwise the existing rules apply, as a reschedule or move.
- **Period and number uniqueness:** the key is `coalesce(covered_for_doctor_id, doctor_id)` (slice 010 detection
  updated the same way).

## merge_row: `call_items` (changed)

- **Permission:** `appointments.view`, with the branch in reach.
- **New columns:** `absence_id`, `group_key`, `outcome`, `old_price_minor` and `new_price_minor`. `change` gains
  `substitute` and `starts_later`.
- **Outcome rules:**
  - `told` wins over `no_answer` (an item that is already closed stays closed: the existing trigger).
  - `wrong_number` closes the item, and the device also writes `contact_flags(check_phone)`.

## Permission migration

- `doctors.absence` is added to the preset roles `owner` and `receptionist`, and to every existing role whose
  permissions contain `appointments.manage`.
- It is not added to `doctor`.

## Clinic rules

- `set_clinic_rules` accepts `settings.patient_whatsapp`: an E.164 phone number, or null.

## pgTAP

- **Without `doctors.absence`:**
  - a member cannot insert an absence;
  - a member cannot write an `absent` day row.
- **Branch scope:** a receptionist of branch A cannot insert a decision for branch B.
- **Dates:** an absence starting yesterday is refused.
- **Substitute in place:**
  - it keeps `booking_no`;
  - a duplicate number check against the substitute's own period does not fire.
