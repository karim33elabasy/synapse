# Quickstart: validating Doctor Absence

## Prerequisites

- The app is built from this branch, and the Supabase migrations from [supabase-steps.md](supabase-steps.md) are
  applied on the dev project.
- `powersync/sync-config.yaml` is deployed.
- Two devices (PC 1, PC 2), signed in as a receptionist of branch B1.
- An owner account for the money and permission checks.
- The test clinic is set up with these doctors and services:
  - **Dr Hany:** dermatology, fixed time, branches B1 and B2.
  - **Dr Mona:** dermatology, period booking, B1.
  - **Dr Omar:** aesthetics, offers "Laser", B1.
  - **Dr Dina:** dental, B1.

  The Design gallery's "Fill test clinic" button sets this up in a debug build.

## Rule checks (no app needed)

```bash
flutter test test/features/doctor_day test/features/call_items
```

These run the shared cases in `contracts/*.json` through `AbsenceRules`, `AffectedFinder`, `SubstituteFit`,
`LatePlanner` and `CallGrouping`. The pgTAP tests in `supabase/tests/011_*.sql` cover the permission, branch scope and
refusal of past dates.

## Scenarios in the app

| # | Do | Expect |
|---|---|---|
| Q1 | Monday: Doctors › Dr Hany › Away… › One day = Tuesday, reason Sick, this branch. Give Hany 8 bookings on Tuesday, 1 cancelled. | "8 patients are affected". Each row has its phone, service and paid amount. On Tuesday's calendar and Hany's week the time shows as "Away · Sick". Booking on Tuesday says "Dr Hany is away on Tuesday. Next working day: …". |
| Q2 | Part of a day: Mona, evening period only. | Only evening bookings are listed. Morning booking still works. |
| Q3 | Select the 5 morning rows › Same for all › Substitute. | Mona is suggested for derm "Consult". Omar is offered only for "Laser" rows. Dina is never offered. Rows that don't fit say why. After saving, each booking keeps its time and number and reads "Dr Mona (for Dr Hany)" in the calendar, queue, desk, room screen and receipt. The price chip shows old → new where they differ. |
| Q4 | Give 2 rows New time and 1 row Cancel, then Change choice on one substitute row. | The moves follow Hany's booking policy. The cancel has the reason "Doctor away". The changed row returns to its original doctor and asks for a new decision. History shows both. |
| Q5 | Call these patients. Mark Told, No answer ×3, Wrong number. Open WhatsApp on one (with a clinic number set). | One row per patient. Three no-answers show "Could not reach". Wrong number closes the row and the profile shows "Check phone". WhatsApp opens with the same text and does not mark the row told. |
| Q6 | Offline: PC 1 records Hany away Wednesday. PC 2 (also offline) books Hany Wednesday 11:00. Reconnect both. | Within 1 minute both PCs show the booking on the absence as "Needs a decision", and "Do now" shows "1 patient needs a decision about Dr Hany's absence". |
| Q7 | Late: Hany (fixed) arrives 1 h late with 4 bookings in the first hour. Push later. Then Mona (period) is late 30 min. | Hany's bookings move by 1 h in order, and those past the end are listed. Mona's bookings keep their numbers and each patient gets a "starts at …" call. |
| Q8 | Today, 2 patients waiting (1 paid) + 4 booked: record Away from now. | "Here now" is first. Moving the waiting patient to Mona keeps their arrival time. The paid patient shows the amount and the money step. A booked patient of Hany cannot be marked arrived. "Next in" is hidden for Hany. |
| Q9 | End the absence (several days, 2 branches) in one step. | Undecided rows go back to normal, decided rows stay, and untold call rows close as "Not needed — absence ended". |

## Sign-off

- `flutter analyze lib test` shows no new issues.
- `dart run tool/check_ui_rules.dart` passes.
- `bash tool/check_no_stubs.sh` passes.
- `python3 tool/make_male_arabic.py --check` passes.
- Q1–Q9 pass in Arabic and English, on desktop and tablet widths.
