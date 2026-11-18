# Visit flow: what was built

Plan: `specs/visit-flow/plan.md`. Branch `claude/keen-cray-0nswum`.

## Built

| Phase | What |
| --- | --- |
| 0 | Today no longer crashes on text ticket numbers (`A-12`). |
| 1 | `FollowUpPolicy` (mode, days, fee, max free) resolved doctor → specialty → clinic; `VisitKindAdvisor` returns the type and the reason. |
| 2 | Booking without a service: specialty chips or doctor, entry service chosen by the app, advice line, override kept as `visit_kind_overridden`. Walk-in has the same advice and a new/follow-up switch. A free follow-up has no `item_id`, so arrival makes no invoice. |
| 3 | Checkout sheet: diagnosis tags (specialty first, search, add, doctor's words), services, payment, follow-up decision saved to `visits.follow_up_until/fee`, "book the next visit". Patient profile shows past diagnoses. |
| 4 | Settings: follow-up rule in the clinic's booking defaults, per specialty (Services → specialty → Follow-up rule) and per doctor (Booking tab, may inherit); Settings → Clinic → Visit flow (booking start, diagnosis rule, next-visit offer). |
| 5 | Strings in all five files, Master Plan §7.3–7.6, backlog, test clinic. |

## Decisions taken as the plan's defaults

1. Treatment plan = several services on one invoice with part payment; sessions wait for slice 017.
2. A free follow-up makes no invoice.
3. Anyone with `visits.record` records the doctor's follow-up decision.
4. A required diagnosis is met by a tag **or** the doctor's words.
5. Adding a diagnosis at checkout needs `catalog.manage`; without it the typed text goes to the doctor's words.
6. "Apply to all doctors" leaves each doctor's follow-up rule on inherit.

## Server (dev)

- `20261117100000_visit_flow_columns.sql`: applied.
- `20261117100100_visit_flow_functions.sql`: the policy check, the specialty constraint, `merge_row` and
  `set_clinic_rules` are applied (as exact patches of the functions on dev, checked afterwards).
- **Not applied:** the audit action `visit_kind_overridden`. Paste `specs/visit-flow/apply-audit.sql` into the SQL
  editor. Until then, an override row made on a PC is refused by the server (the booking itself syncs).
- PowerSync: deploy `powersync/sync-config.yaml` (new columns on departments, doctor_booking_settings,
  appointments, visits).

## Not verified

The owner asked to stop test runs. `flutter analyze`, the UI rules check and the no-stubs check pass. The test
suite was not run after Phase 1; the planned extra cases (booking offline, required diagnosis, pgTAP) are not written.
`book_arrive_call_test.dart` (second case) hangs; it also hangs on the commit before this work (`156d019`), so it
is not caused by the visit flow. The cause was not found.

## Who will see the patient (specialty first)

One picker, `DoctorPickerField`, is used by the Book sheet and the walk-in sheet. The rules are pure Dart in
`lib/features/booking/domain/rules/doctor_choice.dart` (`DoctorPicker`, `DoctorOption`).

| Situation at the desk | What reception does |
| --- | --- |
| The patient wants a specialty | Taps the specialty chip. The app chooses the first available doctor and marks the row "First free". |
| The patient wants a certain doctor | Taps that doctor's row, or types the name in the search field (it searches every specialty). |
| "Book him with today's doctor" | Taps "Today's doctors": only doctors working today, of every specialty; the day goes to today. |
| "What does Dr X have today?" | The chosen doctor's bookings of the chosen day are listed in the sheet (closed when more than 4). |

- First available, booking: the soonest free time from the day in view. When that doctor is full or off on that day,
  the day moves to the first free day, unless reception or the caller chose the day.
- First available, walk-in: on shift today, then the fewest waiting, then the soonest free time. Doctors off today
  are last and marked; nobody is chosen when none of the specialty is on shift.
- One specialty in the clinic: no chips, the doctor is chosen as the sheet opens.
- `visit.book_by`: `specialty` lists no doctor until a specialty, the shortcut or a name is given; `both` lists every
  doctor until then; `doctor` hides the chips and the app never chooses.
- Once reception taps a doctor herself, the app stops choosing.
- Save and Add stay enabled and say what is missing in one sentence.
- Each doctor of the branch is watched for 14 days (`WatchDayChoicesUsecase`), plus one queue watch
  (`WatchWaitingCountsUsecase`). Not measured on a branch with dozens of doctors.
## Beta feedback: checkout with nothing extra, follow-up fee, old dues (2026-11-18)

- **Checkout entry line.** What the appointment already has billed (arrival invoice, earlier checkout) shows read-only
  ("Consultation – already paid" / "billed at arrival, not paid yet") and is sent again with the visit as it is, with
  `RecordVisitParams.keepBilled`, so `VisitBillingDiff` never voids or re-bills it; extras go on an extra invoice. A free
  follow-up shows "Follow-up – free" and bills nothing. Otherwise the entry service (booked one, else the doctor's
  consultation, or the follow-up service for a reduced-fee follow-up) is ticked with its price. A visit with no lines
  never voids anything and makes no invoice (a visit row, its items and events only).
- **Follow-up fee model.** `FollowUpFee` = `free` | `paid` (wire value kept; means the *reduced* fee = the price of the
  specialty's `service_type = follow_up` service) | `full` (new; charged as the consultation). Resolved doctor →
  specialty → clinic. The doctor level is back as `doctors.follow_up` (doctor_booking_settings was dropped in slice 010).
  Editors: Settings → Clinic → Follow-up visits; Services → specialty → Follow-up rule (shows the follow-up and
  consultation prices, and sets the follow-up price or adds the follow-up service); Doctor → Details → follow-up rule.
- **Old dues at checkout.** The sheet loads `PatientMoney`; open bills of earlier visits show in a strip with "Add to
  today's payment" (default from `money.old_dues_at_checkout`, on); the payment then goes over every open bill, oldest
  first (`CollectPart.includeOldDues`). Money paid ahead is used for today by default. The receipt lists earlier bills
  paid apart from today's lines.
- Server: `20261122110000_follow_up_fee_full.sql` must be applied before `full` or the money setting can be saved.
