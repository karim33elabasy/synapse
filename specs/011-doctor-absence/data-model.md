# Data model: Doctor Absence (slice 011)

Every table has `org_id`, row-level security through `(select my_org_ids())`, `created_by/at`, `updated_by/at`,
`device_id`, `server_received_at` and soft delete, like the rest of the app. Writes go through `merge_row` (or
`insert_ignoring_duplicates` for insert-only tables). The local mirrors are PowerSync tables of the same name.

## New: `doctor_absences` (one row per absence)

| Column | Type | Rule |
|---|---|---|
| id | uuid | Created on the device. |
| doctor_id | uuid → doctors | Required. |
| branch_ids | jsonb array of uuid, or null | Null means all of the doctor's branches. |
| from_date, to_date | date | `to_date >= from_date`. `from_date >= clinic today` when created (R3). At most 90 days. |
| from_min, to_min | smallint, or null | Part of a day only when `from_date = to_date`. `0 <= from_min < to_min <= 1440`. |
| period_id | uuid → doctor_periods, or null | Set when the window is one of the doctor's periods (for display). |
| reason_code | text | `sick | travel | conference | personal | emergency | other`. |
| reason_text | text ≤ 200 | Required when the reason is `other`. |
| default_substitute_id | uuid → doctors, or null | Must not be `doctor_id`. |
| state | text | `open | ended`. "Decisions needed" and "All decided" are derived (below). |
| ended_at, ended_reason | timestamptz, text | Set when ended. |

**Derived state:**
- **Decisions needed:** at least one affected row has no live decision.
- **All decided:** every affected row has a live decision.
- **Ended:** `state = ended`.

## Changed: `doctor_day_status` (one row per branch, doctor and date, kept as the guard)

| New column | Type | Rule |
|---|---|---|
| absence_id | uuid → doctor_absences, or null | Set on the rows an absence writes. |
| from_min, to_min | smallint, or null | Window of an `absent` row. Null means the whole day. |
| start_min | smallint, or null | Late: the new start of the day's shift. |
| ends_min | smallint, or null | Leaving early: the new end of the day's shift. Replaces the `leaves_at` status, which is migrated to `available` + `ends_min`. |

`late_min` stays, read only, for rows written before this slice.

## New: `absence_decisions` (insert-only ledger)

| Column | Type | Rule |
|---|---|---|
| id | uuid | `uuid_v5(org, 'absence_decision|<absence>|<appointment or ticket>|<round>')`. |
| absence_id | uuid → doctor_absences | Required. |
| branch_id | uuid | The booking's branch, used for scope (R12). |
| appointment_id | uuid, or null | Exactly one of `appointment_id` and `ticket_id` is set. |
| ticket_id | uuid, or null | For a walk-in with no booking. |
| contact_id | uuid | Required. |
| kind | text | `substitute | new_time | cancel | send_home | keep`. |
| substitute_doctor_id | uuid, or null | Required when `kind = substitute`. |
| new_appointment_id, new_doctor_id, new_date, new_starts_min, new_period_id, new_booking_no | | Set when `kind = new_time`. |
| old_price_minor, new_price_minor | bigint, or null | In piastres. |
| reverses_id | uuid → absence_decisions, or null | A reversal names the decision it undoes. |
| round | smallint | Goes up by one with each reversal. |
| decided_at | timestamptz | The device time. |

**Which decision is live:** for an (absence, booking) pair, the latest row that no later row reverses. A
`reverses_id` row with `kind = keep` means "back to needs a decision".

## Changed: `appointments`, `queue_tickets`

| New column | Rule |
|---|---|
| covered_for_doctor_id | uuid → doctors, or null. Set together with `doctor_id` when a substitute covers in place (R5). Cleared together when the decision is reversed. |

Period and number uniqueness (slice 010) uses `coalesce(covered_for_doctor_id, doctor_id)`.

## Changed: `call_items`

| New column | Rule |
|---|---|
| absence_id | uuid, or null. |
| group_key | text: `<absence>|<contact>` (or `<source>|<contact>` for a late call). One call per patient. |
| outcome | `told | no_answer | wrong_number | could_not_reach | not_needed`, or null while open. |
| old_price_minor, new_price_minor | Copied from the decision. |
| change | Adds `substitute` and `starts_later` to the existing list. |

`status` stays `open | closed`. A closed item never reopens: the `_call_items_keep_closed` trigger already enforces
this.

## Changed: `contact_flags`

Adds the built-in flag key `check_phone`, written by "Wrong number".

## Permissions (`roles.permissions`)

- **`doctors.absence`** (new): seeded to the owner and receptionist presets, and added to every existing role that has
  `appointments.manage`.
- **Working the call list:** needs `appointments.view`.
- **Deciding:** needs `appointments.manage` (reschedule and cancel), as today.

## Events (`events.type_key`)

Each of these is written for every affected contact:
- `doctor_absence_set`, `doctor_absence_changed`, `doctor_absence_ended`;
- `absence_decision`, `absence_decision_reversed`;
- `absence_call_outcome`.

## Audit (`audit_log.action`)

- `doctor_absence_set`, `doctor_absence_changed`, `doctor_absence_ended`;
- `absence_decision_reversed`;
- `doctor_shift_changed` (late or leaving early).

## Local-only (Dart)

| Entity | Role |
|---|---|
| `AbsenceEntity` | Mirrors the row, plus the derived state and counts. |
| `AffectedRow` | Booking or ticket, patient, phone, service, time, period and number, paid amount, here now, live decision, told. Built by `AffectedFinder` from local tables. |
| `AbsenceDecision` | Mirrors the row. |
| `SubstituteOption` | Doctor, fit (on shift, other department, not on shift), how busy, price. |
| `CallGroup` | `group_key`, the patient, phones, the items, the change text, the script, the prices, the attempts, the outcome. |
