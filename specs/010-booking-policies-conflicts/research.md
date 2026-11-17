# Research: All booking policies and conflicts

Each decision gives **Decision**, **Rationale** and **Alternatives considered**. Numbers match the R bullets in
[plan.md](plan.md).

## R1 · Sparse policy rows

**Decision**: one table `booking_policy_settings` with one row per (org, level, scope ids, key) holding a jsonb
`value`. Levels: `institution`, `branch`, `department`, `doctor`. A missing row means "follow the level above".
Keys (fixed list, checked in SQL and Dart):

| Key | Type | Allowed levels | Default (institution) |
|-----|------|----------------|------------------------|
| `policy` | `fixed_time` \| `mixed` \| `period` \| `booking_order` \| `walk_in` | all | `fixed_time` |
| `slot_minutes` | int 5–480, step 5 | all | 30 |
| `period_max` | int 1–500 or null (no limit) | all | null |
| `allow_over` | bool | all | false |
| `over_max` | int 1–50 | all | 3 |
| `late_after_min` | int 0–240 | all | 15 |
| `follow_up_days` | int 0–365 | all | 14 |
| `queue_rule` | `first_due` \| `booked_when_due` \| `booked_always` | all | `first_due` |
| `walk_ins_between` | bool (mixed only) | all | true |
| `work_mode` | `reception_all` \| `doctor_records` | institution, branch, doctor | `reception_all` |
| `wait_limit_min` | int 5–180 | institution, branch | 30 |

Row id = `_uuid_v5(org || level || scope || key)`, so two PCs setting the same thing offline converge on one row
and `field_times` last-writer-wins applies.

**Rationale**: Clarification 6 says each setting follows the level above on its own. With sparse rows,
"follow" is the absence of a row and "Go back to following" (FR-005) is a soft delete. A wide row per level
would need a null-means-follow convention for every column and could not tell "set to null (no limit)" from
"follow"; jsonb `value` with an explicit row solves that (`{"v": null}` = no limit).

**Alternatives considered**: (a) a wide row per scope with nullable columns — ambiguous nulls, migrations for every
new key; (b) one jsonb document per scope — concurrent offline edits of different keys would overwrite each other;
(c) keep `doctor_booking_settings` and add three more tables — four copies of the same columns.

## R2 · One resolver, written twice

**Decision**: precedence doctor → department → branch → institution → built-in default, per key. The doctor's
department is `doctors.department_id`; the branch is the booking's branch. SQL `resolve_booking_policy(p_org,
p_branch, p_doctor) returns jsonb` (stable, security definer, `search_path = ''`) and Dart
`PolicyResolver.resolve(rows, branchId, doctorId, departmentId)` return the same map plus, for each key, the
level it came from (shown in the editor as "from Branch").

**Rationale**: the editor must show where each value comes from; the booking and queue code need only the values.
Both sides read `contracts/policy-resolver-cases.json` so they cannot drift.

**Alternatives considered**: server-only resolution (breaks offline booking); a materialised "effective policy"
table (must be recomputed on every change at any level, and would sync many rows).

## R3 · "Apply to lower levels" in one RPC

**Decision**: `set_booking_policy(p_org uuid, p_level text, p_branch uuid, p_department uuid, p_doctor uuid,
p_key text, p_value jsonb, p_apply_down text default 'none', p_apply_ids uuid[] default null)`.

- `p_apply_down = 'all'` soft-deletes every lower row for that key in scope (they now follow).
- `'choose'` soft-deletes only rows whose scope id is in `p_apply_ids`.
- `'none'` keeps lower rows.
- `p_value = null` soft-deletes the row at this level ("Go back to following").

One audit row per changed row, with before/after, in the same transaction. Requires `booking.settings`.
Offline: the client applies the same change to local rows and queues the RPC (pattern of `set_clinic_rules`).

**Rationale**: the question "apply to lower levels?" must be all-or-nothing, and audited (FR-004, FR-009).

**Alternatives considered**: several `merge_row` calls from the client — not atomic, and audits split.

## R4 · Bookings remember their rules

**Decision**: `appointments.booking_mode` (`fixed_time` | `period` | `booking_order` | `walk_in`) and
`policy_snapshot jsonb` (`policy`, `slot_minutes`, `period_max`, `late_after_min`, `queue_rule`) written at booking
time and never changed by policy edits.

**Rationale**: FR-008. The queue, conflicts and "late" rules read the snapshot, not the live policy, so a policy
change in the middle of the day does not reorder today's queue.

**Alternatives considered**: versioned policy rows referenced by id — heavier, and still needs the snapshot to work
offline before the version syncs.

## R5 · Periods and numbers on the appointment

**Decision**: add `period_id uuid` (FK to `doctor_periods`), `booking_no smallint`, and relax
`appointments_times`: times are required only when `booking_mode = 'fixed_time'`. Period bookings keep `starts`
null; the period's own start is shown.

**Rationale**: periods already exist (slice 004 `doctor_periods`); a booking belongs to one period.

**Alternatives considered**: storing the period's start time as `starts` — breaks clash finding and lies to the
patient.

## R6 · Booking numbers

**Decision**: `next = 1 + max(booking_no)` over **all** rows (cancelled included, deleted included) for the same
(org, doctor, branch, date, period). Computed locally in the same SQLite transaction as the insert. The server does
not renumber; a unique index is **not** used (offline duplicates must be kept, FR-040); duplicates are conflicts
(R8). Moving a booking (FR-015) gives it the next free number in the target period; the old number stays unused.

**Rationale**: "never reused" means a number told to a patient identifies one booking forever.

**Alternatives considered**: server-assigned numbers (no number offline, breaks FR-048); gap filling (a cancelled
number 3 re-given to a new patient while the old patient still arrives with "3").

## R7 · Queue order

**Decision**: extend `QueueOrder` in `queue_rules.dart`:

- `period`: `due_key` = arrival time (like walk-ins).
- `booking_order`: `due_key` = `booking_no`, except a latecomer — one whose number is below the number of the
  patient now in the room or already done — gets `keyBetween(current, next)` and `late_reason = 'arrived_late'`.
- Urgent, pinned and manual moves keep their slice 004 behaviour (FR-023).

**Rationale**: matches how the doctor's assistant calls numbers in Egypt; reusing `DueKey`/`keyBetween` keeps one
ordering engine.

**Alternatives considered**: strict number order (a latecomer would jump ahead of present patients — unfair and
the most common complaint).

## R8 · Conflicts

**Decision**: five kinds — `time_clash`, `same_number`, `over_limit`, `patient_twice`, `period_gone`. Detection is a
pure function of active bookings (status not in cancelled/no_show, `deleted_at is null`) for one
(doctor, branch, date) plus that doctor's periods and the resolved `period_max`.

- **Id**: `_uuid_v5(org || kind || doctor || branch || date || sorted appointment ids)` — same on every PC (FR-039).
- **Server**: `detect_booking_conflicts(p_org, p_doctor, p_branch, p_date)` upserts open conflicts and closes the
  ones no longer found (`closed_reason = 'resolved'`). Called by an `AFTER INSERT OR UPDATE` **statement-level**
  trigger on `appointments` with a transition table, once per distinct changed key; also after `doctor_periods`
  changes.
- **PC**: `ConflictDetector` runs over local rows on each relevant watch tick and merges with synced
  `booking_conflicts` by id, so a conflict made on this PC offline shows at once.
- **Alerts**: insert into the existing alerts table on first open, one per conflict id (`on conflict do nothing`).
- **Past days**: pg_cron at 00:30 clinic time closes conflicts for dates before today (`closed_reason = 'day_passed'`).

**Rationale**: deterministic ids make the same conflict one row whoever detects it; statement-level triggers avoid
re-running detection per row during bulk sync uploads.

**Alternatives considered**: client-only (no single alert, no history); unique constraints (would reject the
second PC's booking — data loss); row-level trigger (N detections for N rows of one upload).

## R9 · Overbooking

**Decision**: permission `appointments.overbook` (Owner by default). Columns `is_extra`, `extra_reason_code`,
`extra_reason_text`, `extra_by`, `extra_approved_by`, `extra_approval_id`. Approval kind `overbook`, decided by PIN
on the same PC (slice 007 flow) or remotely. `merge_row` re-checks: an insert with `is_extra = true` needs the
permission or an approved `overbook` approval for that appointment id; the resolved `allow_over` must be true and
`over_max` not exceeded at the time of booking (exceeding it offline becomes an `over_limit` conflict, not a refusal).

**Rationale**: FR-033–037; keeps the approval system in one place.

**Alternatives considered**: a separate "extra bookings" table — splits the day view and the queue.

## R10 · The desk reads local SQLite only

**Decision**: `DeskRepository` exposes five watch streams scoped to (branch, today): doctors working now with
their periods, queue tickets, appointments, unpaid visits, room signals. `DeskCubit` combines them into one
`DeskSnapshot` (debounced 50 ms). Writes go through existing use cases (check-in, queue, billing). The desk never
awaits the network.

**Rationale**: SC-002/SC-003 and "very easy for her": every tap must feel instant even on a slow line.

**Alternatives considered**: Supabase Realtime (not used in this project, and fails offline); one giant SQL view
(hard to test, re-runs everything on any change).

## R11 · "Do now" and "To pay" are derived

**Decision**: `DoNow.build(snapshot, now, settings)` returns ordered items of 11 kinds:

1. `doctor_ready` — a doctor tapped Ready and the queue has someone waiting.
2. `room_empty` — doctor working, room empty, patients waiting.
3. `to_pay` — patient out with services not yet paid.
4. `long_wait` — waiting > `wait_limit_min`.
5. `late_arrival` — booked, not arrived, past `late_after_min`.
6. `complete_on_arrival` — arrived with `contacts.needs_completion`.
7. `conflict_open` — open conflict today.
8. `approval_pending` — waiting for this user's decision or reply.
9. `confirm_tomorrow` — unconfirmed bookings for tomorrow (after 12:00).
10. `sync_issue` — rejected upload needing a choice.
11. `cash_not_opened` — branch drawer not open and a fee is due.

Ordered by kind rank, then age. "To pay" = visits with `visit_items` whose invoice is missing or has a balance > 0.

**Rationale**: the app supervises — it notices and proposes, she taps. Being derived, an item disappears the
moment its cause is gone (SC-005).

**Alternatives considered**: a stored task table — needs creation and closing logic for every cause, drifts.

## R12 · Guarded "Next in" and "Out"

**Decision**: `NextIn(doctor)` in one local transaction: read the in-room ticket and the head of the queue; if the
in-room ticket is not the one shown on the card (another PC moved it), abort with "Already changed — refreshed";
else mark it `done`, mark the head `in_room`, stamp times. `Out` does only the first half. A 5-second Undo restores
both rows' previous status and times. On the server, `merge_row` for `queue_tickets` accepts status changes per
field LWW (unchanged) and rejects transitions out of `done`/`left` unless the patch carries `undo_of`.

**Rationale**: two receptionists tapping the same card must not skip a patient.

**Alternatives considered**: a server RPC per tap (not offline); no guard (double advance).

## R13 · Doctor role

**Decision**: `members.doctor_id uuid null` (FK, unique per org when not null); preset role key `doctor` added to
the roles key check; new permission `room.use`. Preset Doctor permissions: `room.use`, `visits.record`,
`patients.view`, `patients.alerts.view`. In `merge_row`, when the caller's role has `room.use` but not
`appointments.manage`, writes to `visits`, `visit_items` and `room_signals` require `doctor_id` = the caller's
`members.doctor_id`. Router: a member whose only home is `room.use` lands on `/room`.

**Rationale**: reuse the permission system from slice 007; the scope check is one comparison.

**Alternatives considered**: a separate doctor auth table (two identity systems); RLS write policies (the project
writes only through security-definer functions).

## R14 · Ready signal

**Decision**: `room_signals` (org, branch, doctor, date, `ready_at`, `ready_by`, `cleared_at`), id =
`_uuid_v5(org || branch || doctor || date)`. "Ready for next" sets `ready_at = now`, `cleared_at = null`; "Next in"
on the desk sets `cleared_at`. Written via `merge_row`.

**Rationale**: one small row per doctor per day; any desk sees it on the next sync tick.

**Alternatives considered**: a column on `queue_tickets` (no ticket when the room is empty); a broadcast channel
(not offline, not used).

## R15 · Way of working

**Decision**: key `work_mode` in `booking_policy_settings`, allowed at institution, branch and doctor. In
`doctor_records`, the desk shows "Waiting for doctor's services" instead of the record button; in `reception_all`,
reception records from the desk (FR-058). Either way the doctor may record if they have a user.

**Alternatives considered**: a column on `branches` and `doctors` — a second resolution path to maintain.

## R16 · Supabase performance and implementation

**Decision**:

- Indexes: `appointments (org_id, doctor_id, branch_id, date, period_id) where deleted_at is null`;
  `appointments (org_id, doctor_id, branch_id, date, period_id, booking_no) where deleted_at is null and booking_no
  is not null`; `booking_policy_settings (org_id, key, level) where deleted_at is null`;
  `booking_conflicts (org_id, branch_id, status, date)`; `room_signals (org_id, branch_id, date)`;
  `members (org_id, doctor_id) where doctor_id is not null`. Every FK column indexed.
- RLS select policies use `org_id in (select public.my_org_ids())` (init-plan cached).
- Functions `security definer set search_path = ''`, `stable` where read-only.
- Detection is statement-level, keyed by distinct (doctor, branch, date) from the transition table.
- `booking_conflicts` sync rule: open, or closed in the last 30 days, to keep local DBs small.
- After each migration: `get_advisors` (security and performance) must be clean; `EXPLAIN (ANALYZE, BUFFERS)` on
  the detection query with 500 seeded bookings stays an index scan under 20 ms.
- pg_cron is already enabled (slice 007); one job only.

**Alternatives considered**: Realtime for the desk (not used, not offline); materialised views (refresh cost,
not synced by PowerSync).
