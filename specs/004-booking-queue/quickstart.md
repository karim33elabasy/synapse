# Quickstart: validating Booking and Queue (slice 004)

How to prove the slice works, end to end. Details of tables and rules are in
[data-model.md](data-model.md) and [contracts/](contracts/); the decisions are in
[research.md](research.md).

## Prerequisites

- Slices 001–003 working: a clinic with two branches, an owner and a receptionist, the dental preset
  with prices, and two doctors with working hours (one evening period that ends after midnight).
- The dev Supabase project with this slice's migrations applied and pgTAP passing.
- For the offline scenario: two Windows PCs registered to the same branch (device codes A and B) and
  slice 002's PowerSync instance.

## Automated checks

```bash
dart format --set-exit-if-changed .
```

```bash
flutter analyze
```

```bash
dart run tool/check_ui_rules.dart
```

```bash
bash tool/check_no_stubs.sh
```

```bash
flutter test
```

Expected: everything passes except the golden tests already known to be stale (recorded in
`specs/003-services-prices-doctors/notes.md`). The rule tests cover `FreeTimes`, `QueueOrder`,
`DueKey`, `ClashFinder`, `AppointmentStatusRules`, `NextWorkingDay`, `ClinicRules` and
`RegionDefaults`; the locator test builds every new use case.

The server checks are the pgTAP file `supabase/tests/booking_security.test.sql`, run through the
rollback wrapper as in slice 003. Expected: every check `ok`, and advisors with no new ERROR.

## Scenario 1 — an evening at an Egyptian clinic (US1–US5)

1. Settings › Clinic › Region and calendar shows Egypt, Africa/Cairo, Saturday, 12-hour clock, EGP.
2. Ctrl+B, find a patient by phone `01012345678`, Scaling (45 minutes), Dr. Hala, Monday:
   the times start at the period start in 45-minute steps and stop before the period ends.
3. Book 18:30. Book a second patient: 18:30 is gone.
4. Monday evening: Queue › Arrivals, Enter on the first patient: ticket `A-1`, the next-step line.
5. Ctrl+Shift+W, a new walk-in for Dr. Hala: ticket `A-2`.
6. Mark another patient urgent with the reason "Elderly": they go first, with the mark.
7. Call next four times: the order is urgent, then by due time (booked at the booked time, walk-ins at
   arrival).
8. Move a patient up with "Doctor's request". "Changes today" lists both changes with name, time and
   reason.

## Scenario 2 — a Saudi clinic (US7, FR-040–FR-044)

1. As the owner, set the country to Saudi Arabia: the screen shows what will change (Asia/Riyadh,
   Sunday, SAR) before applying. Currency is read-only if prices already exist.
2. Register a patient with `0501234567`: accepted, stored as `+966501234567`.
3. Switch the clock to 24 hours: the calendar, the queue and the book sheet show `18:30`.
4. Add the move reason "Came for results" in Arabic and English and hide "Child": the receptionist
   sees the clinic's list in her language.
5. Thursday afternoon, open Calendar › Confirm tomorrow: the list is for Sunday.

## Scenario 3 — the calendar and confirmations (US6, US8)

1. Drag an appointment to a free time: it moves and the patient's history shows it. Drop it on a
   booked time: refused with the reason.
2. Cancel one with "Patient called": the time is free.
3. Leave a patient late past the limit: "Late" shows; at the end of the evening the bar offers
   "Mark as didn't come".
4. Confirm tomorrow: mark Confirmed, No answer and Cancel; the calendar shows each.

## Scenario 4 — two PCs offline (US2, US5, US9; SC-006, SC-008)

1. Disconnect both PCs.
2. On A and B, check in patients and add walk-ins: tickets `A-…` and `B-…`, never the same.
3. On both, book Dr. Hala at 19:15 for different patients.
4. On A move a patient up; on B mark another urgent.
5. Reconnect both. Within one minute both show the same queue order, both moves in "Changes today",
   and both 19:15 appointments marked "Time clash" with an alert.
6. On A move one of them: the mark clears on both.

## Scenario 5 — the reception acceptance test (SC-003)

A person who has not used the app books a patient, checks them in and calls them, without help, in
Arabic and then in English.

## Done when

All five scenarios pass, the automated checks pass, and the pilot dental clinic has run one real
week on the system (SC-009). Record each result with its date in `notes.md`.
