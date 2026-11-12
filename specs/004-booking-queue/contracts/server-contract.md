# Server contract: Booking and Queue (slice 004)

Everything here is written migration-first, applied to the dev project from the same file, followed
by the advisors and the pgTAP run (as in slices 002 and 003). `docs/SUPABASE.md` gets the slice 004
entry in the same change.

## Migrations (in order)

| # | File (timestamp prefix) | What it does |
| --- | --- | --- |
| 1 | `create_doctor_booking_settings` | table, unique `(org_id, doctor_id)`, checks of data-model §2, RLS select policy, stamp trigger |
| 2 | `create_appointments` | table, checks of data-model §3 (status, kind, source, `HH:MM`, walk-in has no times), same-clinic FKs, indexes, RLS select policy |
| 3 | `create_queue_tickets` | table, unique live `(org_id, branch_id, date, ticket_no)` and live `(org_id, appointment_id)`, checks, RLS select policy |
| 4 | `create_queue_moves` | insert-only table, insert policy needs `queue.manage` and `moved_by = my_member_id(org_id)`, `forbid_change` trigger |
| 5 | `extend_merge_row_booking` | `merge_row` whitelist for `doctor_booking_settings`, `appointments`, `queue_tickets`; FK checks for `contact_id` → `contacts` and `appointment_id` → `appointments` |
| 6 | `extend_permissions_booking` | adds `appointments.manage` and `queue.manage` to the owner and receptionist templates and to existing roles of those keys |
| 7 | `create_set_clinic_rules` | the clinic-rules function below |
| 8 | `extend_audit_log_booking` | adds the data-model §7 actions to `audit_log_action_check` |
| 9 | `publication_booking` | adds the four tables to the PowerSync publication |

## `merge_row` whitelist (additions)

| Table | Writable columns | Permission |
| --- | --- | --- |
| `doctor_booking_settings` | `doctor_id`, `mode`, `queue_rule`, `default_minutes`, `max_per_period`, `allow_over`, `late_after_min`, `follow_up_days`, `deleted_at`, `updated_at`, `device_id` | `doctors.manage` |
| `appointments` | `branch_id`, `doctor_id`, `contact_id`, `item_id`, `kind`, `source`, `date`, `starts`, `ends`, `status`, `cancel_reason_code`, `cancel_reason_text`, `confirm_state`, `confirm_at`, `confirm_by`, `notes`, `deleted_at`, `updated_at`, `device_id` | `appointments.manage`, or `queue.manage` when only `status` changes to `arrived`, `in_room` or `done` (walk-ins are created with `queue.manage`) |
| `queue_tickets` | `appointment_id`, `branch_id`, `doctor_id`, `contact_id`, `date`, `ticket_no`, `due_key`, `urgent`, `booked_on_time`, `pinned`, `status`, `arrived_at`, `called_at`, `in_room_at`, `done_at`, `deleted_at`, `updated_at`, `device_id` | `queue.manage` |

Field-level last-writer-wins as in slice 003: two PCs that change different fields of a ticket both
win; the same field goes to the later device time (capped at server time).

## `set_clinic_rules(p_org uuid, p_patch jsonb) returns jsonb`

- `security definer`, `set search_path = ''`; needs `has_permission(p_org, 'settings.clinic')`.
- Accepts only the keys `country`, `week_start`, `clock`, `booking`, `reasons`, `timezone`,
  `currency`. Each is validated (`country` is two capital letters; `week_start` 1–7; `clock` `12h` or
  `24h`; `booking` values within data-model §1; `reasons` items have a code and, for `c_` codes,
  a text per language of ≤ 60 characters; `timezone` is a name in `pg_timezone_names`).
- `currency` is refused with `currency_locked` when the clinic has any price or money row.
- Merges the patch into `settings` (unknown keys refused with `invalid_value`), writes `timezone` and
  `currency` columns, and inserts one `audit_log` row `clinic_rules_changed` with the old and new
  values.
- Returns the stored settings. The PC calls it directly, like `set_idle_lock_minutes` (slice 002):
  owner settings are not daily reception work, so they need the internet, and offline the screen says
  so (`NeedsInternetFailure`). The synced `organizations` row then brings the change to every PC.

## Sync (`powersync/sync-config.yaml`, clinic stream)

Four new queries, columns listed explicitly, `field_times` never sent:

- `doctor_booking_settings`: every column of data-model §2 plus the common columns
- `appointments`: every column of data-model §3 plus the common columns
- `queue_tickets`: every column of data-model §4 plus the common columns
- `queue_moves`: every column of data-model §5 plus the common columns

Every clinic PC receives the whole history. A busy clinic adds about 36,000 appointments a year,
well within what a PC handles. A date window can be added later if a clinic outgrows it.

## Errors the app shows

| Server code | When | Message key |
| --- | --- | --- |
| `not_allowed` | missing permission | `sync.reasons.not_allowed` (slice 003) |
| `invalid_value` (23514) | a check failed (a time not on a 5-minute step, an unknown queue rule) | `sync.reasons.invalid_value` (slice 003) |
| `currency_locked` | currency change after prices exist | `settings.clinic.currency_locked` |
| `duplicate_ticket` (23505 on the ticket key) | two PCs with the same device code (should not happen) | `sync.reasons.duplicate_ticket` |

## pgTAP tests (`supabase/tests/booking_security.test.sql`)

1. Isolation: clinic B reads none of clinic A's rows in the four tables.
2. A member without `appointments.manage` cannot book (`merge_row` → `not_allowed`).
3. A member with only `queue.manage` can mark arrived, in the room and done, and cannot change `starts`.
4. A receptionist cannot change a doctor's booking settings.
5. `queue_moves` cannot be updated or deleted; an insert for another member's `moved_by` is refused.
6. Same-clinic FKs: an appointment pointing at another clinic's patient or doctor is refused.
7. Ticket key: a second live ticket with the same branch, day and number is refused.
8. Field merge: two `due_key` writes keep the later one; a `status` and a `due_key` written by two PCs both survive.
9. `set_clinic_rules`: an owner sets `clock` and `country`; a receptionist is refused; `currency` is refused once a price exists; an unknown key is refused.
10. Walk-in check: a `walk_in` with `starts` set is refused; a fixed-time appointment without `starts` is refused.
