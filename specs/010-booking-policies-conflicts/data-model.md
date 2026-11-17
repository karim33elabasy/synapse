# Data model: All booking policies and conflicts

All new tables follow the project pattern: `id uuid primary key`, `org_id`, `created_at`, `updated_at`,
`created_by`, `updated_by`, `device_id`, `deleted_at`, `server_received_at`, `field_times jsonb`, the
`stamp_server_received_at` trigger, `unique (id, org_id)`, composite FKs `(x_id, org_id)`, RLS enabled with one
select policy `org_id in (select public.my_org_ids())`, and no write policies (writes via RPC / `merge_row`).
Each new table also needs: a sync rule, `schema.dart`, and the tables/cols constants.

## 1. `booking_policy_settings` (new)

| Column | Type | Rules |
|--------|------|-------|
| `level` | text | `institution` \| `branch` \| `department` \| `doctor` |
| `branch_id` | uuid null | required for `branch`; null otherwise |
| `department_id` | uuid null | required for `department`; null otherwise |
| `doctor_id` | uuid null | required for `doctor`; null otherwise |
| `key` | text | one of the 11 keys in research R1; `work_mode` not at `department`; `wait_limit_min` only institution/branch |
| `value` | jsonb | `{"v": <value>}`; validated per key by `_booking_policy_value_ok(key, value)` |

- Check `booking_policy_settings_scope`: exactly the scope column for the level is set.
- Id: `_uuid_v5(org_id || ':' || level || ':' || coalesce(scope id,'') || ':' || key)`.
- Unique live: `(org_id, level, coalesce(branch_id, department_id, doctor_id), key) where deleted_at is null`.
- Index: `(org_id, key, level) where deleted_at is null`.
- A soft-deleted row = "follow the level above".

**Department vs specialty**: the spec's "specialty" is the existing `departments` table.

## 2. `appointments` (changed)

| New column | Type | Rules |
|------------|------|-------|
| `booking_mode` | text not null default `'fixed_time'` | `fixed_time` \| `period` \| `booking_order` \| `walk_in` |
| `period_id` | uuid null | FK `doctor_periods (id, org_id)`; required for `period`, `booking_order` |
| `booking_no` | smallint null | 1–999; required for `booking_order`, null otherwise |
| `policy_snapshot` | jsonb not null default `'{}'` | keys `policy, slot_minutes, period_max, late_after_min, queue_rule` |
| `is_extra` | boolean not null default false | |
| `extra_reason_code` | text null | `vip`, `emergency`, `doctor_asked`, `follow_up`, `other` |
| `extra_reason_text` | text null | ≤ 200; required when code = `other` |
| `extra_by` | uuid null | FK members |
| `extra_approved_by` | uuid null | FK members; null when `extra_by` holds `appointments.overbook` |
| `extra_approval_id` | uuid null | FK approvals |

- `appointments_times` replaced: times required iff `booking_mode = 'fixed_time'`; `kind = 'walk_in'` ⇒
  `booking_mode = 'walk_in'`.
- `appointments_extra`: `is_extra` ⇒ `extra_reason_code` and `extra_by` not null.
- New indexes (partial, `deleted_at is null`):
  - `(org_id, doctor_id, branch_id, date, period_id)`
  - `(org_id, doctor_id, branch_id, date, period_id, booking_no) where booking_no is not null`
- **No** unique index on `booking_no` (offline duplicates must survive, FR-040).
- `merge_row` whitelist adds the new columns; `booking_mode`, `period_id`, `policy_snapshot` are insert-only
  except via a "move" patch that also sets a new `booking_no`.

## 3. `contacts` (changed)

| New column | Type | Rules |
|------------|------|-------|
| `needs_completion` | boolean not null default false | set by "Phone booking" with name + phone only; cleared when the profile's required fields are filled at arrival |

Partial index `(org_id) where needs_completion and deleted_at is null`.

## 4. `queue_tickets` (changed)

| New column | Type | Rules |
|------------|------|-------|
| `late_reason` | text null | `arrived_late` |
| `booking_no` | smallint null | copied from the appointment for fast ordering and display |

## 5. `members` (changed)

| New column | Type | Rules |
|------------|------|-------|
| `doctor_id` | uuid null | FK `doctors (id, org_id)`; unique `(org_id, doctor_id) where doctor_id is not null` |

Roles: key check becomes `('owner','receptionist','accountant','branch_manager','doctor')`; preset `doctor` role seeded
per org with `room.use, visits.record, patients.view, patients.alerts.view`.

## 6. `room_signals` (new)

| Column | Type | Rules |
|--------|------|-------|
| `branch_id` | uuid | FK branches |
| `doctor_id` | uuid | FK doctors |
| `date` | date | |
| `ready_at` | timestamptz null | |
| `ready_by` | uuid null | FK members |
| `cleared_at` | timestamptz null | |

Id `_uuid_v5(org || branch || doctor || date)`. Index `(org_id, branch_id, date)`.
State: **idle** (`ready_at` null or `cleared_at ≥ ready_at`) → Ready → **ready** → Next in → **idle**.

## 7. `booking_conflicts` (new)

| Column | Type | Rules |
|--------|------|-------|
| `kind` | text | `time_clash` \| `same_number` \| `over_limit` \| `patient_twice` \| `period_gone` |
| `branch_id`, `doctor_id` | uuid | FKs |
| `date` | date | |
| `period_id` | uuid null | |
| `appointment_ids` | uuid[] | sorted, ≥ 1 |
| `detail` | jsonb | e.g. `{"booking_no": 12}`, `{"count": 27, "max": 25}` |
| `status` | text | `open` \| `closed` |
| `opened_at` | timestamptz | |
| `closed_at` | timestamptz null | |
| `closed_reason` | text null | `resolved` \| `day_passed` |
| `resolved_by` | uuid null | the member whose change made it disappear, when known |

Id `_uuid_v5(org || kind || doctor || branch || date || array_to_string(sorted ids, ','))`.
Indexes `(org_id, branch_id, status, date)`, `(org_id, doctor_id, date)`.
Written only by `detect_booking_conflicts()` and the cron job — not in the `merge_row` whitelist.
State: **open** → bookings no longer conflict → **closed/resolved**; **open** → date < today → **closed/day_passed**.
A changed set of appointments is a **new** id (old closes, new opens).

## 8. `approvals` (changed)

Kind check adds `overbook`. `subject_id` = the appointment id; `amount_minor` and `pct` null.

## 9. Permission keys (changed)

`+ appointments.overbook`, `+ booking.settings`, `+ room.use` → 25 keys in `supabase/tests/fixtures/permission_keys.txt`.
Owner has all; Receptionist gets none of the three; Branch manager gets `booking.settings` for own branches.

## 10. Removed

`doctor_booking_settings` — dropped with its sync rule and `schema.dart` entry; its fields map to policy keys
(`mode` → `policy`, `default_minutes` → `slot_minutes`, `max_per_period` → `period_max`, `allow_over`,
`late_after_min`, `follow_up_days`, `queue_rule`).

## Appointment states (unchanged, plus extra)

`booked → confirmed → arrived → in_room → done`, and `→ no_show` / `→ cancelled`. Extra bookings follow the same
states; cancelled and no-show bookings do not count toward `period_max` and are not in any conflict.

## Derived (not stored)

- **Policy in effect**: `PolicyResolver` result per (branch, doctor).
- **To pay**: visits with items and invoice missing or balance > 0.
- **Do now**: 11 item kinds (research R11).
- **Period load**: active bookings in a period vs resolved `period_max`.
