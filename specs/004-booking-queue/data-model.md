# Data model: Booking and Queue (slice 004)

Conventions from slices 002 and 003 apply to every synced table: `id uuid` made on the PC, `org_id`,
`created_at`, `updated_at`, `created_by`, `updated_by`, `device_id`, `deleted_at` (soft delete),
`server_received_at`, and server-only `field_times` for the mergeable tables. Row security: a member
reads and writes only their clinic's rows (`my_org_ids()`); writes to mergeable tables go through
`merge_row` only; insert-only tables have an insert policy and the `forbid_change` trigger.

Times follow research R2: a clinic day (`date`) and wall-clock `HH:MM` for planned times; instants
(`timestamptz`) for things that happened.

## 1. Clinic rules (existing `organizations.settings`, new keys)

```jsonc
{
  "country": "EG",            // existing (slice 003); EG, SA, AE, KW, QA, BH, OM, or other ISO code
  "week_start": 6,            // existing; 1 = Monday … 7 = Sunday
  "idle_lock_minutes": 5,     // existing (slice 002)
  "clock": "12h",             // new: "12h" | "24h"
  "booking": {                // new: clinic-wide defaults for doctors without their own row
    "mode": "fixed_time",     // "fixed_time" | "walk_in" | "mixed"
    "queue_rule": "first_due", // "first_due" | "booked_when_due" | "booked_always" (research R3)
    "default_minutes": 30,    // 5–480, step 5
    "max_per_period": null,   // null = no maximum, else 1–500
    "allow_over": false,
    "late_after_min": 15,     // 0–240
    "follow_up_days": 14      // 0–365
  },
  "reasons": {                // new: owner-edited lists; absent = the starting lists
    "move":   [{ "code": "urgent", "hidden": false }, { "code": "c_7f3a", "text": { "ar": "جاي يشوف التحاليل", "en": "Came for results" } }],
    "cancel": [{ "code": "patient_called" }]
  }
}
```

- Starting codes: move `urgent`, `elderly`, `child`, `doctor_request`, `back_from_test`; cancel
  `patient_called`, `doctor_away`, `booked_by_mistake`. Their texts are glossary keys
  (`booking.reasons.move.<code>`, `booking.reasons.cancel.<code>`). Owner-added codes start with `c_`
  and carry their own `text` per language. `other` (typed text) is always offered and is not in the
  list.
- `organizations.timezone` and `organizations.currency` stay columns (slice 003). Currency is
  changeable only while the clinic has no `catalog_items.default_price_minor`, no `item_prices` and
  no money rows (FR-040).
- Written only through `set_clinic_rules` (server contract), which validates every key.

## 2. `doctor_booking_settings` (new, mergeable)

One row per doctor; id `DeterministicId.of(org, 'booking:<doctor id>')`, so two PCs that set it make
the same row.

| Column | Type | Rule |
| --- | --- | --- |
| `doctor_id` | uuid | unique per clinic; same-clinic FK to `doctors` |
| `mode` | text | `fixed_time` \| `walk_in` \| `mixed` |
| `queue_rule` | text | `first_due` \| `booked_when_due` \| `booked_always` (research R3) |
| `default_minutes` | smallint | 5–480, multiple of 5 |
| `max_per_period` | smallint null | null or 1–500 |
| `allow_over` | boolean | |
| `late_after_min` | smallint | 0–240 |
| `follow_up_days` | smallint | 0–365 |

A doctor without a row uses `settings.booking`. Changing a value never changes existing appointments
(FR-031).

## 3. `appointments` (new, mergeable)

| Column | Type | Rule |
| --- | --- | --- |
| `branch_id` | uuid | same-clinic FK |
| `doctor_id` | uuid | same-clinic FK |
| `contact_id` | uuid | same-clinic FK to `contacts` (the patient) |
| `item_id` | uuid null | the service; null allowed for walk-ins |
| `kind` | text | `new` \| `follow_up` \| `walk_in` \| `urgent` |
| `source` | text | `desk` \| `phone` (later: `landing_page`, `whatsapp`) |
| `date` | date | the clinic day; for an overnight period, the day it started |
| `starts`, `ends` | text null | `HH:MM`, 5-minute steps; both null for `walk_in`, both set otherwise; length 5–480 minutes (an end before the start means after midnight) |
| `status` | text | `booked` \| `confirmed` \| `arrived` \| `in_room` \| `done` \| `no_show` \| `cancelled` |
| `cancel_reason_code` | text null | set with `cancelled` |
| `cancel_reason_text` | text null | the reason's words at the time, ≤ 200 |
| `confirm_state` | text | `none` \| `confirmed` \| `no_answer` |
| `confirm_at` | timestamptz null | last confirmation call |
| `confirm_by` | uuid null | member who called |
| `notes` | text null | ≤ 500 |

Indexes: `(org_id, branch_id, date)`, `(org_id, doctor_id, date)`, `(org_id, contact_id, date)`.

**Status machine** (`AppointmentStatusRules`):

```text
booked ──confirm──▶ confirmed
booked | confirmed ──arrive──▶ arrived ──call/in room──▶ in_room ──done──▶ done
arrived ──undo arrival (reason)──▶ booked | confirmed (previous)
booked | confirmed ──no-show (late)──▶ no_show
booked | confirmed ──cancel (reason)──▶ cancelled
walk-in: created as arrived
```

Any other change is refused locally. The server accepts what `merge_row` permits; a status sent by an
old or modified app that the machine does not allow is still stored (it is not money), and the
sync-issues list explains it if the server refuses a column.

## 4. `queue_tickets` (new, mergeable)

One live ticket per arrived appointment.

| Column | Type | Rule |
| --- | --- | --- |
| `appointment_id` | uuid | same-clinic FK; one live ticket per appointment |
| `branch_id`, `doctor_id`, `contact_id` | uuid | copied from the appointment for fast queue reads |
| `date` | date | clinic day |
| `ticket_no` | text | `<device code>-<serial>` (research R4); unique per clinic, branch and day |
| `due_key` | double precision | minutes of the clinic day; sets the order (research R3) |
| `urgent` | boolean | urgent tickets come first |
| `booked_on_time` | boolean | the patient had a booking and came within the lateness limit |
| `pinned` | boolean | moved by hand; ordered by `due_key` alone under every rule |
| `status` | text | `waiting` \| `called` \| `in_room` \| `done` \| `left` \| `undone` |
| `arrived_at`, `called_at`, `in_room_at`, `done_at` | timestamptz null | |

Order: `QueueOrder.of(tickets, rule, clinicNow)` (research R3). Urgent first; then the doctor's
`queue_rule`; ties by `ticket_no`. A new ticket's `due_key` is the booked start when the patient came
within `late_after_min`, otherwise the arrival minute.

## 5. `queue_moves` (new, insert-only, synced and readable)

| Column | Type | Rule |
| --- | --- | --- |
| `ticket_id`, `appointment_id` | uuid | same-clinic FKs |
| `action` | text | `move` \| `urgent` \| `not_urgent` \| `called_later` \| `undo_arrival` |
| `from_key`, `to_key` | double precision null | `due_key` before and after |
| `reason_code` | text | required for `move`, `urgent`, `undo_arrival` |
| `reason_text` | text | the reason's words at the time, ≤ 200 |
| `moved_by` | uuid | the member |
| `at` | timestamptz | device time; `server_received_at` as usual |

Each row also writes one `audit_log` row (constitution V).

## 6. `events` (existing, insert-only): new event types

`appointment_booked`, `appointment_rescheduled`, `appointment_cancelled`, `appointment_confirm_call`,
`patient_arrived`, `patient_called`, `visit_in_room`, `visit_done`, `appointment_no_show`,
`walk_in_added`. Each carries `contact_id`, `branch_id` and a small `data` object (appointment id,
doctor id, and for calls the outcome).

## 7. `audit_log` (existing): new actions

`queue_moved`, `queue_urgent`, `queue_arrival_undone`, `appointment_cancelled`,
`appointment_rescheduled`, `appointment_no_show`, `booking_settings_changed`, `clinic_rules_changed`.

## 8. Local only

- `local_counters` row `ticket:<device code>:<date>` for the ticket serial (research R4).
- No stored clash flag: `ClashFinder` computes clashes from synced appointments (research R9).

## 9. Domain rules (pure, tested)

| Rule | Input | Output |
| --- | --- | --- |
| `FreeTimes.of` | day, periods in force, live appointments, service minutes, booking settings | free start times, each with "over the limit" when `allow_over` |
| `QueueOrder.of` | tickets, queue rule, clinic minute | ordered waiting tickets; `next` |
| `DoctorBusy.of` | a doctor's day (bookings, tickets), clinic minute | waiting count, next free time, still booked today |
| `QueueOrder.keyBetween` | two neighbour keys | the moved ticket's new `due_key` |
| `DueKey.at` | appointment, arrival instant, clinic time zone, `late_after_min` | `due_key` |
| `TicketNumber.format` / `.next` | device code, serial | `A-12` |
| `ClashFinder.of` | a day's appointments | pairs that overlap, made on different PCs |
| `AppointmentStatusRules.can` | from, action | allowed or a reason key |
| `FollowUp.isFollowUp` | patient's last done visit with that doctor, `follow_up_days`, day | true or false |
| `NextWorkingDay.of` | today, branch's booked days | the day for "Confirm tomorrow" |
| `ClinicRules.fromSettings` | `settings` object | typed rules with country defaults filled in |
| `RegionDefaults.forCountry` | country code | time zone, week start, currency, phone region |

## 10. Server migrations (in order)

1. `create_doctor_booking_settings`
2. `create_appointments`
3. `create_queue_tickets`
4. `create_queue_moves`
5. `extend_merge_row_booking` (whitelist the three mergeable tables; add `contacts` and
   `appointments` to the same-clinic FK checks)
6. `extend_permissions_booking` (`appointments.manage`, `queue.manage` on the owner and receptionist
   templates and existing roles)
7. `create_set_clinic_rules` (validates and writes `settings`, `timezone`, `currency`)
8. `extend_audit_log_booking` (the new actions)
9. `publication_booking` (the four tables in the PowerSync publication, and the sync rules)
