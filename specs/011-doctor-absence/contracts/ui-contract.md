# UI contract: Doctor Absence

All text goes through `tool/add_strings.py` (ar-EG, ar-EG-male, ar-SA, ar, en). Every screen works in RTL and LTR, on
desktop and tablet. Only `App*` widgets are used.

## Entry points

- **Doctors › Dr X › "Away…"**, and on the desk card menu "Away…" and "Late / leaves early…". Both need
  `doctors.absence`; otherwise the items are hidden.
- **Desk "Do now":**
  - "N patients need a decision about Dr X's absence" → absence screen, filtered to undecided rows;
  - "Call N patients about Dr X's absence" → call list.

## Absence form sheet (`absence_form_sheet.dart`)

**Fields:**
- **When:** One day / Several days / Part of a day.
  - Part of a day shows the doctor's periods as chips, plus "From–to".
- **Branches:** This branch / All Dr X's branches / pick. A branch outside the member's reach is shown disabled, with
  a hint.
- **Reason:** sick, travel, conference, personal, emergency, other. The note is required for "other".
- **Default substitute:** optional. The picker uses `SubstituteFit`.

**Save:**
- Disabled with the reason when `AbsenceRules` finds a problem.
- On save it shows "8 patients are affected" and opens the absence screen, or "No patients are affected".

## Absence screen (`absence_screen.dart`)

**Header:**
- Dr X · dates · reason · state chip.
- Actions: "Change dates", "End absence".

**List:**
- Rows are grouped by day, with a count per day. "Here now" comes first.
- **Each row shows:**
  - name, phone, time or period and number, service, branch (when several), paid amount;
  - state chip: Needs a decision / Decided: … / Patient told.
- **Row choices (2 taps at most):**
  - **Substitute:** a list of `SubstituteOption`, with the suggestion pre-selected ("Accept").
  - **New time:** next free places; "Another doctor…" first switches the doctor.
  - **Cancel.**
  - **Send home:** waiting patients only.
  - **Change choice:** shown when decided and not told.
- **Multi-select:** row checkboxes and "Select day". "Same for all" then shows the result: "6 done, 2 not possible:
  Dr Mona does not do 'Laser'".
- **Price:** "300 → 350 EGP" chip when the price differs.
- **Footer:** "Call these patients (N)", enabled when at least one row is decided.

## Call list (call items sheet, existing, extended)

**One row per patient:**
- name, phones (tap: copy on desktop, `tel:` on tablet and phone);
- change text, script line, new price.

**Buttons:**
- **Told**
- **No answer:** shows the attempt count. After three: "Could not reach".
- **Wrong number:** a confirmation, then the patient profile shows the "Check phone" flag.
- **WhatsApp:** only when the clinic number is set.

## Everywhere a booking or ticket shows a doctor

`CoveredForLabel(doctor, coveredFor)` shows "Dr Mona (for Dr Hany)" on:
- the calendar
- the queue
- the desk card
- the room screen
- the visit
- the receipt
- the patient timeline

## Booking

- Inside an absence: no times or periods are offered.
- The message: "Dr X is away on Tuesday. Next working day: Thursday 21 Nov".
- The calendar and the doctor's week view show "Away · reason" blocks.

## Room screen

- "You are marked away" inside the window. "Next in" is hidden and "Ready" is disabled (already built for whole days).
