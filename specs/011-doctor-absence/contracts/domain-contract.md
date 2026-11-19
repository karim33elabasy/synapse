# Domain contract: Doctor Absence (pure Dart, `lib/features/doctor_day/domain`)

Each rule is a pure function with no Flutter, PowerSync or Supabase. Each is tested against a shared JSON case file;
the SQL guard uses the same cases where a server copy exists.

## AbsenceRules.validate(draft, clinicToday) → List<AbsenceProblem>

- **Problems:** `inPast`, `toBeforeFrom`, `tooLong` (more than 90 days), `windowOnRange` (a window on several days),
  `windowOrder`, `reasonNoteMissing` (reason `other` without a note), `substituteIsSelf`.
- **Server:** the same rules as `merge_row` on `doctor_absences`.

## AffectedFinder.find(absence, dayRows, appointments, tickets, inRoom) → List<AffectedRow>

**Lists:**
- appointments that are `booked` or `confirmed`, and on the day also `arrived`, for `coalesce(covered_for,
  doctor_id) == absence.doctor`;
- in a covered branch;
- whose date is in the range and whose time is in the window. A period booking counts when its period overlaps the
  window.

**Also lists:** walk-in tickets that are `waiting` or `called` today for that doctor.

**Never lists:** cancelled, done or no-show bookings, or the patient in the room.

**Order:**
1. Here now first.
2. Then by date, then by time or period start, then by booking number.

**Cases:** `contracts/affected-cases.json` (all five booking policies, a window, all branches, two overlapping
absences: a booking is never listed twice).

## SubstituteFit.rank(row, doctors, services, schedules, dayStatuses, load) → List<SubstituteOption>

**A doctor qualifies when:**
- they offer the row's service, or are in the same department when the row has no service;
- they work at the row's branch;
- they are not absent at that time.

**Groups, in order:**
1. `onShiftSameDept`
2. `onShift`
3. `notOnShift`

Inside each group: least busy first, then by name.

**Default substitute:** marked `suggested` when they qualify.

**Cases:** `contracts/substitute-cases.json`.

## DecisionPlan

- **`applySameForAll(rows, choice)`** → `(fits, doesNotFit with reason)`. The reasons are `substituteNoService`,
  `substituteAway`, `noFreePlace`, `notForWalkIn`.
- **`liveDecision(decisions)`** → the latest decision not reversed, or none.
- **`rowState(row, decision, callGroup)`** → `needsDecision | decided | told`.

## LatePlanner (extended)

| Situation | Result |
|---|---|
| Fixed time, arrives late | Push: each booking from the start moves later by the delay, keeping order. Bookings past the end are listed for a decision. |
| Period or booking order, arrives late | Bookings are unchanged. One `starts_later` call item per patient. |
| Leaves early, fixed time | Bookings after `ends_min` are listed. |
| Leaves early, period or booking order | The period's capacity is cut to the new end. Bookings beyond it are listed, last numbers first. |

**Cases:** `contracts/late-cases.json`.

## CallGrouping

- **`group(items)`:** groups items by `group_key`.
- **`changeText(group, lang)`:** the plain change words.
- **`script(group, lang)`:** one line to read.
- **`whatsappText(group, lang)`:** the same text as the change and the script.

**Outcome order:** `told` beats `no_answer`. After three `no_answer` attempts the group shows `couldNotReach`.
