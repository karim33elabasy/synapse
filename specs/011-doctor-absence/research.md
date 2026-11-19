# Research: Doctor Absence (slice 011)

Date: 2026-11-19. The plan is based on the code at `claude/magical-bohr-1puzrr` @ `ececb10`.

## §0 What already exists: gap map

The beta rounds of 2026-11-18/19 built a first version of absence as a **per-day, per-branch override**
(`doctor_day_status`) plus the "Dr X today" sheet, which applies each patient's choice as soon as reception presses
Apply.

There is no absence record with a date range, no saved decision, and no "substitute on a booking".

The tables below cover the 34 requirements this plan changes or relies on; FR-026, FR-029 and FR-033 are done and need
no work. Abbreviations: DDS = `lib/features/doctor_day`, cubit = `DoctorTodayCubit`, sheet = `doctor_today_sheet.dart`.

### Recording an absence or a shift change

| FR | Status | Where it is | What is missing |
|---|---|---|---|
| 001 | Partial | cubit `openAbsence`, `setUntil`, `daysAway` (60 days at most) | The absence always starts today. No part of a day. Uses the `appointments.manage` permission. |
| 002 | Partial | `doctor_day_status` (one row per branch and day) | Reasons are only emergency, sick and other. No default substitute. No from–to. "All branches" is not stored as such. |
| 003 | Partial | `late_min`; the `leaves_at` status | Late is today only. `leaves_at` is a kind of day, so it cannot be combined with closed or limited. |
| 004 | Partial | The UI keeps dates between today and 60 days ahead | Neither the server nor the use cases refuse a start in the past, or an end before the start. |
| 005 | Partial | `_write` adds an audit row `doctor_day_status_set` | No history event. No reason asked when ending or for lateness. |
| 006 | Partial | Server guard `_appointment_doctor_day_guard`; app `DayStatusRules.refuseNew` | The message is generic: it does not say "away on Tuesday" or give the next working day. No part of a day. |
| 007 | Partial | Desk card chip | No reason shown. The calendar and the doctor's week view do not show the absence. |

### The affected list

| FR | Status | Where it is | What is missing |
|---|---|---|---|
| 008 | Partial | `watchAffected` | Whole days only. |
| 009 | Partial | Sheet `_PatientRow` | No phone, service or amount paid. No saved state. |
| 010 | Partial | Live list, but only while the sheet is open | Nothing is saved, so other PCs do not see the list. |
| 011 | Done | A person must press Apply | — |

### The choices

| FR | Status | Where it is | What is missing |
|---|---|---|---|
| 012 | Partial | `AbsencePlanner` | No multi-select. "Same for all" cannot be applied to one day. Undecided rows do not say why. |
| 013 | Partial | `_loadCandidates` | Not filtered by the booked service. No default substitute or "Accept". |
| 014 | **Missing** | `_toOtherDoctor` reschedules the booking | The booking does not keep its time, period and number. The original doctor's name is not kept. |
| 015 | Done | `moveTicketToDoctor` | — |
| 016 | Partial | `_loadMoney`, `MoneyChoice` | Old and new price appear only after Apply, and only for waiting patients who paid. |
| 017 | Partial | `NextFreePlacesUsecase` | Cannot pick another doctor first. No reason saved on the reschedule. Current branch only. |
| 018 | Done | `doctor_absent` reason | — |
| 019 | Done+ | `SettleMoneyUsecase`, `money_tasks`, collect approval | Waiting patients only. |
| 020 | **Missing** | — | A decision cannot be undone for booked patients (flows.md gap #9). |
| 021 | Partial | `LatePlanner` | Today only. No alternative per patient. |
| 022 | **Missing** | — | Late period or booking-order doctors get no call items. Leaving early lists nobody. |

### The call list

| FR | Status | Where it is | What is missing |
|---|---|---|---|
| 023 | Partial | `call_items`, one per booking | Not grouped per patient. Undecided rows get no call item. |
| 024 | Partial | `showCallDialog`, `call_item_text.dart` | No script line. No new price. |
| 025 | Partial | `reminder_calls` attempts, 3 tries | No "Wrong number" or phone flag. "Could not reach" not shown. |
| 027 | **Missing** | — | No WhatsApp message. |
| 028 | Partial | One "Do now" line per call item | No summary line per absence. |

### Offline, changes and ending

| FR | Status | Where it is | What is missing |
|---|---|---|---|
| 030 | Partial | The guard accepts bookings made offline | No saved "Needs a decision" and no "Do now" line. |
| 031 | Partial | An absence can be extended | It cannot be shortened. |
| 032 | Partial | "Back today" for this branch only | Cannot end several days or branches at once. No delete. No "Not needed" outcome. |

### Permissions and general

| FR | Status | Where it is | What is missing |
|---|---|---|---|
| 034 | **Missing** | `appointments.manage` is used everywhere | No "Record doctor absence" permission. The call list should need only appointment view. |
| 035 | Done | Room screen and `canTakeNext` | Whole day only. |
| 036 | Done | Strings in all five files | — |
| 037 | Partial | Normal use cases write their events | No event when an absence is set or ended, or for a call attempt. |

**Built beyond the spec, and kept:**
- **Paid patients:** a patient who already paid gets a money step that can wait for a manager's approval
  (`money_tasks`, collect approval).
- **"Send home"** is a choice for waiting patients.
- **The "when closed" clinic rule** has three options: `keep_booked`, `finish_waiting`, `stop`.
- **Offline bookings:** a booking made offline before the day was closed is accepted (`late_offline`,
  `blocked_since`).

**Bugs found:**
- **Arrival of an absent doctor's patient:** it can apparently still be marked arrived, because `_arrivals_stopped` and
  `canAddArrival` check only `closed`. This was read from the code and not tested.
- **Call items of a multi-day absence:** they hang off *today's* day row, so ending the absence on another branch does
  not close them.
- **Branch scope:** nothing limits a receptionist to her own branch's rows. The server checks branch only for tasks.

## Decisions

### R1 · Keep the day rows; add a thin absence record above them

- **Decision:** new table `doctor_absences`. It holds the doctor, the branches (`branch_ids` jsonb array, or null for
  all of the doctor's branches), `from_date`, `to_date`, optional `from_min`/`to_min` for part of a day, reason, note,
  `default_substitute_id`, state, and `ended_at`/`ended_reason`.
- Recording writes the absence **and** its `doctor_day_status` rows (status `absent`, new column `absence_id`, plus
  `from_min`/`to_min` when part of a day) in one local transaction.
- **Rationale:** the day rows are already the merge unit (deterministic id per org, branch, doctor and date) and the
  input of the booking guard, `blocked_since`, the when-closed rule and the room and queue guards. Keeping them means
  none of those are rewritten. The parent gives the spec its range, state, default substitute and one place to end or
  shorten.
- **Alternatives:** (a) a range-only table, which would mean rewriting every guard as a range check and losing
  field-level merge of day rows; (b) day rows only, with a "group id", which gives no place for state, default
  substitute or ending.

### R2 · Part of a day is a window on the day row

- **Decision:** `doctor_day_status.from_min` and `to_min` (minutes after midnight, both null for the whole day).
- **Where it applies:**
  - The booking guard refuses only inside the window.
  - Periods overlapping the window are hidden.
  - `canTakeNext` is false only inside the window.
- "One of the doctor's periods" is stored as that period's start and end, plus `period_id` for display.
- **Alternatives:** separate rows per period, rejected because periods can be edited later and the window keeps the
  original meaning.

### R3 · Starting in the future and refusing the past

- **Decision:** the form allows any start from now, up to 90 days ahead; a longer absence belongs in the schedule.
- **Server:**
  - The guard refuses `from_date < clinic today`, unless the row is being ended or shortened.
  - A check enforces `to_date >= from_date`, and `to_min > from_min` when both are set.
- The Dart side uses the same rules (`AbsenceRules.validate`) and the same case file.
- **Rationale:** FR-001 and FR-004; "away on Tuesday" must be recordable on Monday.

### R4 · Saved decisions with deterministic ids

- **Decision:** new table `absence_decisions`, insert-only.
- **Columns:**
  - `absence_id`, `appointment_id` (or `ticket_id` for a walk-in), `branch_id`, `contact_id`;
  - `kind`: `substitute | new_time | cancel | send_home | keep`;
  - `substitute_doctor_id`, `new_appointment_id`, `new_date`, `new_starts_min`, `new_period_id`, `new_booking_no`;
  - `old_price_minor`, `new_price_minor`;
  - `reverses_id`, `decided_by`, `decided_at`.
- **Id:** `uuid_v5(org, 'absence_decision|absence|appointment|round')`. "round" goes up by one with each reversal, so
  two PCs deciding the same row offline produce one id. The server keeps the first one and the second is a no-op.
- **State of a row (derived):**
  - **Needs a decision:** an affected booking with no live decision.
  - **Decided:** a live decision exists and no told call item exists.
  - **Patient told:** a told call item exists.
- **Rationale:** FR-009, FR-010, FR-020 and FR-030 need the state on every PC, and an insert-only ledger keeps history
  (Principle V). The existing `AbsencePlanner` becomes the "proposal" that pre-fills choices.
- **Alternatives:** a status column on `appointments`, rejected because one booking can be affected by several
  absences over time and the history would be lost.

### R5 · Substitute covers in place

- **Decision:** new columns `appointments.covered_for_doctor_id` and `queue_tickets.covered_for_doctor_id`.
- A substitute decision sets `doctor_id` to the substitute and `covered_for_doctor_id` to the absent doctor, and keeps
  `date`, `starts_min`, `period_id` and `booking_no`.
- **How the rest of the app treats it:**
  - Queue, room screen, visit and receipt follow `doctor_id`.
  - Every display uses the shared `CoveredForLabel` ("Dr Mona (for Dr Hany)").
  - Conflict detection (slice 010) keys period/number uniqueness on the *covered* doctor when set, so a covered
    booking never clashes with the substitute's own numbers.
- **Server:** `merge_row` allows `doctor_id` to change on an appointment only when the same write sets
  `covered_for_doctor_id`, or clears both back.
- **Price:** follows the substitute (FR-016, from the spec's clarification) via `ResolveListPriceUsecase` for the
  substitute and branch.
- **Rationale:** the spec's decision ("a substitute comes in his place"), and the decision log §5.2.
- **What happens to today's "another doctor" choice:** it stays, renamed **"Another doctor, another time"**, under New
  time (FR-017's "switch the doctor first").

### R6 · Who can cover (poly-clinic fit)

- **Decision:** `SubstituteFit.rank(booking, doctors, schedules, services, dayStatuses)` (pure Dart, shared cases).
- **A doctor qualifies when:**
  - they offer the booked service (`doctor_services`), or, when the booking has no service, they are in the same
    department;
  - they work at that branch;
  - they are not absent at that time.
- **Order:**
  1. On shift at that time, same department, least busy (bookings in the same hour or period).
  2. On shift, other department.
  3. Not on shift, marked "Not on shift".
- The default substitute is pre-suggested only when they qualify.
- **Rationale:** a dermatology booking must not be offered a dentist (FR-013), which matters most in polyclinics with
  many specialties.

### R7 · Price before the choice

- **Decision:** every decision row computes `old_price_minor` (absent doctor) and `new_price_minor` (substitute, or the
  doctor of the new time) with the existing resolver, and shows "300 → 350 EGP" when they differ.
- The values are saved on the decision and copied into the call item, so the script says the new fee.
- Paid amounts appear on the row: the `PaidForUsecase` result for any affected booking, not only for waiting patients.
- **Rationale:** FR-016 and FR-019; Egyptian patients ask about the fee first.

### R8 · Undo a decision

- **Decision:** "Change choice" writes the inverse through the normal use cases, then a new decision row with
  `reverses_id`:
  - Substitute → restore `doctor_id` and clear `covered_for`.
  - New time → move back if the old place is still free; otherwise the row returns to "Needs a decision" with "Old time
    taken".
  - Cancel → restore the previous status.
- Allowed only while no told call item exists for that booking.
- **Rationale:** FR-020, and flows.md gap #9. Waiting patients keep "Undo last step" from the queue.

### R9 · Call items per patient

- **Decision:** keep one `call_items` row per booking, because the existing code, retries and trigger depend on it. Add
  `group_key = absence_id|contact_id`.
- The list and "Do now" show one row per `group_key`, listing every booking and change for that patient.
- Marking an outcome writes one `reminder_calls` attempt per item in the group, in one transaction.
- **New `call_items` columns:**
  - `absence_id`, `group_key`;
  - `outcome`: `told | no_answer | wrong_number | could_not_reach | not_needed`;
  - `old_price_minor`, `new_price_minor`.
- `source_id` stays for the day row.
- **"Wrong number":** closes the group and writes a patient flag "Check phone" (the existing `contact_flags`, built-in
  flag key `check_phone`).
- **"Could not reach":** shown after three no-answer attempts. The item stays open until someone marks it.
- **Alternatives:** one row per patient, rejected because it would break the per-booking `told` logic and the
  keep-closed trigger.

### R10 · WhatsApp prepared message

- **Decision:** when the clinic setting `settings.patient_whatsapp` (a clinic number) is set, the call item offers
  "WhatsApp" with the same text. It opens `https://wa.me/<patient>?text=<urlencoded>` through `url_launcher`.
- It does not mark the item told (FR-027).
- If the setting does not exist yet, add it to `set_clinic_rules` (one key). Reading it is local.

### R11 · Shorten and end in one step

- **Decision:** `EndAbsenceUsecase` / `ChangeAbsenceUsecase` work on the parent:
  - **Shorten:** sets the removed day rows to `available` (`ended_by_absence`).
  - **End:** sets every future and today row to `available`.
  - **Both:** close open, not-told call items of the removed days as `not_needed`, and leave decided bookings as they
    are.
- All in one local transaction (rows for many branches and days), with one audit row and one event.
- **Rationale:** FR-031 and FR-032. Today's "Back today" becomes "End absence" or "Back today only".
- No server RPC is needed: each row goes through `merge_row` like today. M7 is reserved in case a pilot shows partial
  uploads.

### R12 · Branch scope

- **Decision:** reception sees and decides only rows of branches in their role's `limits.branches`. The owner sees all.
- **Server:** `merge_row` checks the branch of `absence_decisions` and `call_items` against the member's reach, using
  the same helper as `_task_branch_guard`.
- The absence itself, which spans branches, needs `doctors.absence` and reach over *all* its branches, or it is saved
  for the reachable branches only and the form says so.
- **Rationale:** poly-clinic chains in Egypt run one reception per branch.

### R13 · Permission

- **Decision:** new permission `doctors.absence` ("Record doctor absence").
- **Seeded:** to the owner and receptionist presets, not the doctor preset.
- **Checked:**
  - **Recording, changing or ending:** `doctors.absence`, in `merge_row` for `doctor_absences` and absent
    `doctor_day_status` rows.
  - **Deciding:** the existing appointment reschedule and cancel permissions.
  - **Working the call list:** `appointments.view` (lowered from manage).
- Existing members keep working: the migration adds the permission to every role that has `appointments.manage`.

### R14 · Late and leaving early on any day

- **Decision:** `doctor_day_status.start_min` (late: new start) and `ends_min` (leaving early: new end).
  - Both live beside `status`, so they combine with closed or limited.
  - `late_min` stays as a derived value for old rows.
  - The `leaves_at` status is migrated to `available` + `ends_min`.
- `LatePlanner` is extended:
  - **Period and booking-order doctors:** call items "starts at 7 pm", with the change `starts_later` and no decision
    needed.
  - **Leaving early:** lists bookings after `ends_min` (fixed time), or beyond the shortened capacity, last numbers
    first (period and booking order), for a decision as in US2.
- **Rationale:** FR-003, FR-021 and FR-022. Today's code is today-only and kind-based.

### R15 · History events

- **Decision:** `events` rows with these type keys:
  - `doctor_absence_set`, `doctor_absence_changed`, `doctor_absence_ended`;
  - `absence_decision`, `absence_decision_reversed`;
  - `absence_call_outcome`.
- Each is written per affected contact, so the patient timeline shows them and Phase 2 can message from them.
- **Rationale:** FR-005 and FR-037.

### R16 · "Do now" per absence

- **Decision:** two derived lines per absence in the branch, replacing today's one line per call item for absence
  calls:
  - "N patients need a decision about Dr X's absence": affected rows without a live decision.
  - "Call N patients about Dr X's absence": open call groups.
- Both are computed in `DeskSnapshot` from local tables, so they need no stored tasks.
- **Rationale:** FR-028 and FR-030; on a busy day a long list of one line per call is noise.

## Poly-clinic checklist (Egypt)

| Need | Covered by |
|---|---|
| Several specialties under one roof: never offer the wrong specialist | R6 |
| Several branches, one reception each | R12, branch-filtered list and "Do now" |
| A doctor who works in two branches is away from one only | R1 `branch_ids` |
| Substitute charges a different fee (consultant vs specialist) | R7, FR-016 |
| Patients who paid a deposit or the fee | Existing money steps; R7 shows the amount on the row |
| Doctor arrives late, which is daily reality | R14 |
| Phone-first patients, many with wrong or old numbers | R9 "Wrong number" with a phone flag |
| WhatsApp is how clinics talk to patients | R10 |
| Owner wants control over who can cancel a doctor's day | R13 |
| Booking styles differ per doctor (time, period, number, walk-in) | `contracts/affected-cases.json` covers all five |
