# Feature Specification: Doctor Absence

**Feature Branch**: `011-doctor-absence`

**Created**: 2026-11-18

**Status**: Draft

**Input**: User description: "Let's start building of spec 011." This is the next slice in the Master Plan's build
order, **011 Doctor absence** (Release 1A+): "Absence, substitute, reschedule, call list; late or leaving early. Done
when: marking a doctor absent lists every affected patient with a choice for each."

Sources:
- Master Plan §7.4 Doctors, shifts and absence: "record that a doctor is away for a day or a period. The system lists
  every affected appointment and for each offers: a substitute doctor (the appointment keeps the original doctor's name
  beside the substitute's), a new time, or cancel. It then creates a call list for reception; in Phase 2 the patients
  are also messaged automatically. Late or leaving early: the same screen shifts or shortens one day's shift."
- Master Plan §7.2 colleague row: "A doctor will be absent · 8 patients are affected · For each: move, replace doctor
  or cancel · Call these patients (list)".
- Master Plan §6.4 data: `doctor_absences` (doctor, branch or all branches, from, to, reason, substitute) and `tasks`
  (type `call`, source `absence`, status open/done/skipped, outcome).
- Decision log §5.2 "اعتذار الدكتور": reception or the owner records that the doctor is away for a day or a period;
  each affected booking gets a choice (substitute, postpone, cancel), then a "call these patients" list.
- Slice 003 (doctors, regular and dated schedules), 004 (booking and queue), 007 (roles and approvals), 010 (five
  booking policies, the reception desk and "Do now", the Conflicts screen, the Doctor role and room screen).

## Why this slice

Doctors in private clinics cancel often: a surgery runs over, a conference, illness, a family matter. Today the app
has no way to say so. Reception finds out by phone, then scrolls the calendar, writes names on paper, rings patients
from memory and moves bookings one by one. Patients get missed, come to a closed room and leave angry; the clinic
loses them.

This slice lets reception or the owner record, in one place, that a doctor is away (a whole day, several days, or one
period) or will be late or leave early. The app then lists every patient affected, gives each one a clear choice, and
turns the result into a call list that reception works through and ticks off.

## What matters most

1. **No patient is forgotten.** Every booking touched by the absence is listed, including bookings that arrive later
   from another PC, and stays on the list until a person has decided for it.
2. **One choice per patient, in one tap.** Substitute doctor, new time, or cancel; with a quick "same for all" when the
   whole day goes the same way.
3. **Then the phone calls.** The decisions become a call list with what to tell each patient, worked through and
   ticked off on any PC.
4. **Nothing changes by itself.** The app never moves or cancels a booking on its own because a doctor is away.

## Clarifications

### Session 2026-11-18

- Q: Which visit fee applies when a substitute sees the patient? → A: The substitute's own price. Reception sees the old
  and new price when deciding and tells the patient the new price on the call.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Record an absence and see every affected patient (Priority: P1)

At 9 am Dr. Hany's assistant calls: he cannot come on Tuesday. Sara opens Dr. Hany, taps "Away…", picks Tuesday
(whole day), picks the reason "Sick", and saves. The app immediately shows "8 patients are affected" and lists them:
name, phone, booking time (or period and number), what was booked, and whether they have already paid anything. Each
row waits for a choice.

**Why this priority**: This is the slice's "done when". Without the list, nothing else in the slice has anything to
work on.

**Independent Test**: Give one doctor eight bookings on Tuesday across two periods, plus one walk-in ticket today and
one cancelled booking on Tuesday. Record a whole-day absence for Tuesday and confirm the list shows exactly the eight
active bookings, each with its details and "Needs a decision". Record a second absence covering only Tuesday evening
for another doctor and confirm only evening bookings are listed.

**Acceptance Scenarios**:

1. **Given** a user allowed to record absences, **When** they open a doctor and choose "Away…", **Then** they can
   choose: one day, several days (from–to), or part of a day (one of the doctor's periods, or a from–to time on one
   day); the branch (one branch, or all the doctor's branches); a reason from a short list (sick, travel, conference,
   personal, other) with an optional note.
2. **Given** the absence is saved, **When** the result opens, **Then** it shows the count ("8 patients are affected")
   and one row per active booking (booked or confirmed, and on the day also arrived or waiting) of that doctor inside
   the absence, in date and time (or period and number) order.
3. **Given** a booking was already cancelled, done or marked no-show, **When** the list is built, **Then** it is not
   listed.
4. **Given** the absence covers no bookings, **When** it is saved, **Then** the app says "No patients are affected"
   and the absence is simply recorded.
5. **Given** an absence is recorded, **When** anyone opens booking for that doctor inside the absence, **Then** the
   app does not offer those times or periods and says "Dr. Hany is away on Tuesday" with the next day he works.
6. **Given** the absence is recorded, **When** the day calendar, the doctor's week and the desk are opened, **Then**
   the absent time is shown as "Away" with the reason, and the doctor's desk card for that day says "Away".
7. **Given** the absence is saved, **Then** it writes one audit row (who, when, reason) and one history event.

---

### User Story 2 - Decide for each patient: substitute, new time or cancel (Priority: P1)

Sara looks at the eight rows. Dr. Mona, the other dermatologist, will cover the morning, so Sara picks "Substitute →
Dr. Mona" for the five morning patients in one go. For the three evening patients she picks "New time": the app shows
Dr. Hany's next free options in his own booking policy (times, periods or numbers) and she picks Thursday for each.
One patient said earlier she would not wait, so Sara picks "Cancel".

**Why this priority**: The choice per patient is the heart of the slice and what the Master Plan's "done when" asks
for.

**Independent Test**: With the list from Story 1, give each of the three choices to at least one booking, using both
the one-by-one choice and "same for all" for a selection. Confirm each booking ends in the right state, the
substitute's booking shows both doctors' names, and the list shows "All decided" once every row has a choice.

**Acceptance Scenarios**:

1. **Given** an affected booking, **When** reception picks "Substitute", **Then** the app lists doctors who can take
   it: same branch, offering the booked service, and working at that time; each with how busy they are then. Doctors
   who are not working then are shown below, marked "Not on shift".
2. **Given** a substitute is chosen, **When** it is saved, **Then** the booking keeps its date, time, period and
   number, is now seen by the substitute, and everywhere it appears (calendar, queue, desk, room screen, receipt) it
   reads "Dr. Mona (for Dr. Hany)", and the visit fee is the substitute's own price for that service, with the old and
   new price shown when they differ.
3. **Given** the absence was recorded with a default substitute, **When** the list opens, **Then** each booking the
   substitute can take shows that substitute as the suggested choice, still needing one tap ("Accept") or a change.
4. **Given** an affected booking, **When** reception picks "New time", **Then** the app offers the same doctor's next
   free options outside any absence, in that doctor's booking policy (slice 010); picking one moves the booking with a
   reason "Doctor away", as a normal reschedule.
5. **Given** "New time", **When** reception would rather book another doctor at another time, **Then** they can switch
   the doctor first and see that doctor's free options.
6. **Given** an affected booking, **When** reception picks "Cancel", **Then** it is cancelled with the reason "Doctor
   away" and the absence's reason in the note.
7. **Given** several rows are selected, **When** reception picks "Same for all" with one choice, **Then** the choice is
   applied to every selected row it fits, and rows it does not fit (for example a substitute who does not offer that
   service) stay undecided and are shown as such with the reason.
8. **Given** a choice was made by mistake, **When** reception changes it before the patient was called, **Then** the
   earlier change is reversed and the new one applied, both recorded in history.
9. **Given** every row has a choice, **Then** the absence shows "All decided", and the next step "Call these
   patients" is offered.

---

### User Story 3 - The call list (Priority: P1)

After deciding, Sara taps "Call these patients". She sees eight rows: name, phone (tap to call or copy), and what to
tell them, in plain words: "Tuesday 10:30 with Dr. Mona instead of Dr. Hany, fee 350 EGP", "Moved to Thursday evening, number 4",
"Cancelled — Dr. Hany is away". She calls each and marks "Told", "No answer" or "Wrong number". Her colleague on the
second PC sees the same list and takes the bottom half.

**Why this priority**: The decisions are worthless until the patients know. The call list is what reception actually
works from.

**Independent Test**: Decide all rows of an absence, open the call list on two PCs, mark some rows on each PC (one of
them offline), reconnect, and confirm both PCs show the same outcomes and the remaining count.

**Acceptance Scenarios**:

1. **Given** decisions are made, **When** the call list is opened, **Then** there is one call item per patient (a
   patient with two affected bookings gets one item listing both), each with the phone number(s), the change in plain
   words in the clinic's language, and a short script line to read.
2. **Given** a call item, **When** reception marks "Told", **Then** the item is done, records who and when, and the
   booking shows "Patient told".
3. **Given** "No answer", **When** it is marked, **Then** the item stays open with the attempt count and time, moves to
   the bottom, and is offered again later; after the third "No answer" it is shown as "Could not reach".
4. **Given** "Wrong number", **When** it is marked, **Then** the item is closed as not reached and the patient's
   profile shows a flag to check the phone number.
5. **Given** a row is decided after the call list was made (for example a booking that arrived later), **When** it is
   decided, **Then** its call item is added to the same list.
6. **Given** the call list has open items, **Then** the desk's "Do now" shows "Call 5 patients about Dr. Hany's
   absence" with one button that opens the list, until every item is done.
7. **Given** the clinic has a WhatsApp number set for patient messages, **When** reception opens a call item, **Then**
   they can also open a prepared message with the same text to send from the clinic's own WhatsApp; this does not mark
   the item as told by itself.
8. **Given** two PCs mark the same item differently at the same time, **When** they sync, **Then** "Told" wins over
   "No answer", and both attempts stay in the item's history.

---

### User Story 4 - Late arrival or leaving early (Priority: P2)

At 5:45 pm Dr. Hany's assistant calls: he will arrive at 7 instead of 6. Sara opens his card, taps "Late…", sets "Arrives
7:00 pm". The app shows the four patients booked between 6 and 7 and offers, for all at once, "Push everyone later by
the delay" or the usual per-patient choices. Another day he must leave at 9 instead of 10; Sara taps "Leaves early",
sets 9:00 pm, and the patients after 9 are listed the same way.

**Why this priority**: Lateness happens far more often than a full absence, but each case touches fewer patients, and
it reuses the same list, choices and call list built in Stories 1–3.

**Independent Test**: For a fixed-time doctor, record "arrives 1 hour late" with four bookings in the first hour and
confirm "Push later" moves all following bookings of that session by one hour in order. For a period doctor, record
"leaves early" and confirm the period's hours and remaining capacity change and the bookings beyond the new capacity
are listed.

**Acceptance Scenarios**:

1. **Given** a doctor working today or on a future day, **When** reception records "Late" with an arrival time or
   "Leaves early" with a leaving time, **Then** only that day's shift is changed (start later or end earlier); the
   regular schedule is untouched.
2. **Given** a fixed-time doctor arrives late, **When** reception picks "Push everyone later", **Then** every booking
   in that session from the start onward is moved later by the delay, keeping order, and bookings pushed past the end of
   the shift are listed for a choice.
3. **Given** a period or booking-order doctor arrives late, **When** it is saved, **Then** the bookings keep their
   period and number, the period's shown hours change ("from 7 pm"), and each patient gets a call item "Dr. Hany will
   start at 7 pm" (no decision needed).
4. **Given** a doctor leaves early, **When** it is saved, **Then** bookings after the new end (fixed time) or beyond
   the shortened period's capacity (period and booking order, last numbers first) are listed for a choice as in
   Story 2.
5. **Given** patients are already waiting in the queue, **When** lateness is recorded, **Then** the desk card shows
   "Dr. Hany arrives 7:00 pm" so reception can tell those present.
6. **Given** lateness is recorded, **Then** it writes an audit row with the reason, like any schedule change.

---

### User Story 5 - An absence on the day, with patients already here (Priority: P2)

At 11 am Dr. Hany has to leave for an emergency. Two patients are in the waiting room, one has paid the visit fee, and
four more are booked for the afternoon. Sara records "Away from now until the end of the day". The list shows the
waiting patients first, marked "Here now", then the rest.

**Why this priority**: The hardest case for reception, because people are standing at the desk, but less frequent than
an absence known in advance.

**Independent Test**: With two checked-in patients (one paid) and four later bookings, record an absence from now.
Move one waiting patient to a substitute's queue, give the paid one a new time, and confirm the queue, the paid fee and
the reminder behave as below.

**Acceptance Scenarios**:

1. **Given** an absence starting now, **When** the list is built, **Then** patients already checked in are listed first,
   marked "Here now", and the patient currently in the room (if any) is not affected.
2. **Given** a waiting patient gets a substitute, **When** it is saved, **Then** their queue ticket moves to the
   substitute's queue today in the substitute's queue order, keeping their arrival time, and shows "for Dr. Hany".
3. **Given** a patient who paid the visit fee gets a new time or is cancelled, **When** it is saved, **Then** the app
   says "This patient paid 300 EGP today" and offers to keep it as credit for the new visit or to refund it through the
   normal refund (slice 005), by a user allowed to refund. The app never refunds by itself.
4. **Given** the doctor was absent from now, **Then** "Ready for next" and "Next in" are no longer offered for that
   doctor until the absence ends.

---

### User Story 6 - Bookings that arrive later, and changing or ending an absence (Priority: P2)

On Monday, PC 1 records Dr. Hany away on Tuesday while the internet is down. At the same time PC 2, also offline,
books a phone caller for Dr. Hany on Tuesday. When the internet returns, the new booking appears on the absence's list
as "Booked after the absence — needs a decision", and "Do now" shows it on both PCs. On Tuesday morning Dr. Hany says
he can come after all; the owner ends the absence.

**Why this priority**: Without it, the slice's promise ("no patient is forgotten") breaks in exactly the offline case
the product is built for.

**Independent Test**: Run the two-PC offline case above and confirm the late booking joins the list on both PCs.
Then shorten the absence and end it, and confirm already decided bookings stay as decided and undecided ones simply
go back to normal.

**Acceptance Scenarios**:

1. **Given** a booking for the absent doctor inside the absence reaches a PC after the absence was recorded, **When**
   it syncs, **Then** it joins the absence's list as "Needs a decision", the absence goes back to "Decisions needed", and
   one "Do now" item appears on every PC in the branch.
2. **Given** an absence, **When** it is extended or shortened, **Then** newly covered bookings join the list and
   bookings no longer covered leave it if they have no decision yet; decided ones keep their decision.
3. **Given** an absence, **When** it is ended or deleted with a reason, **Then** undecided bookings go back to normal,
   decided bookings stay as decided (they are real changes the patient may have been told), and open call items for
   patients who were not yet told are closed as "Not needed — absence ended".
4. **Given** two absences of the same doctor overlap, **When** the second is saved, **Then** the app offers to join them
   into one, and a booking is never listed twice.
5. **Given** the substitute chosen for some bookings records an absence of their own over the same time, **When** it is
   saved, **Then** those bookings appear on the substitute's absence list like any other affected booking.

---

### Edge Cases

- **Walk-in tickets** for the absent doctor taken today are listed under "Here now" like checked-in bookings; there are
  no future walk-ins to list.
- **Absence across branches**: "All branches" lists the doctor's bookings in every branch; each branch's reception sees
  and decides only its own rows and call items.
- **Absence in the past** cannot be recorded; an absence that has started can only be extended, shortened or ended.
- **A very long absence** (for example a month of travel): the list groups rows by day with a count per day, and "Same
  for all" can be applied per day.
- **Substitute offers the service at a different price**: the patient pays the substitute's price; the decision row and
  the call item show the old and new price (FR-016).
- **The substitute has their own patients at the same time**: the app warns "Dr. Mona also has 3 patients at that time"
  and lets reception go ahead; both lists are then served by her.
- **Booking-order numbers when moving to a new time**: the moved booking gets the next free number in the new period
  (slice 010 rule); its old number is left empty.
- **A booking under a conflict** (slice 010) that is also affected: it shows on both screens; deciding it here closes
  the conflict if the decision removes the problem.
- **The absent doctor uses the room screen**: their room screen shows "You are marked away" for the absent time and
  offers nothing else.
- **A patient with no phone number**: the call item says "No phone — tell the patient when they come" and stays open
  until marked.
- **Absence recorded while the doctor's dated schedule (slice 003) already has no shift that day**: no shift, no
  bookings — the app says so and records nothing.

## Requirements *(mandatory)*

### Functional Requirements

#### Recording an absence or a shift change

- **FR-001**: A user with the "Record doctor absence" permission MUST be able to record that a doctor is away for one
  day, a date range, one of the doctor's periods on one day, or a from–to time on one day.
- **FR-002**: An absence MUST record: the doctor, one branch or all the doctor's branches, from and to, a reason from a
  fixed list (sick, travel, conference, personal, other) with an optional note, an optional default substitute, who
  recorded it and when.
- **FR-003**: The same screen MUST let the user record, for one day, that the doctor arrives late (a new start time) or
  leaves early (a new end time). This changes only that day's shift, never the regular or dated schedule.
- **FR-004**: The system MUST refuse an absence or shift change that starts in the past, and an absence whose to is
  before its from, saying why in plain words.
- **FR-005**: Recording, changing, ending or deleting an absence or a shift change MUST require a reason and write one
  audit row and one history event (Principle V).
- **FR-006**: Booking MUST NOT offer times, periods or numbers inside an absence or outside a shortened shift, and MUST
  say the doctor is away and show the next working day.
- **FR-007**: The calendar, the doctor's week view and the desk card MUST show absences and late/early changes, with
  the reason.

#### The affected list

- **FR-008**: When an absence or shift change is saved, the system MUST list every active booking (booked, confirmed,
  and on the day arrived/waiting) and every waiting walk-in ticket of that doctor inside the affected time and
  branch(es). Cancelled, done and no-show bookings and the patient in the room MUST NOT be listed.
- **FR-009**: Each row MUST show the patient's name and phone, date, time or period and number, the booked service,
  whether the patient is here now, anything already paid, and its state: "Needs a decision", "Decided" (with the
  choice), "Patient told".
- **FR-010**: The list MUST be recomputed whenever bookings or the absence change, on every PC, so that bookings that
  arrive later by sync, or that the absence newly covers, join the list (FR-030).
- **FR-011**: The system MUST NEVER cancel, move or reassign a booking automatically because of an absence or shift
  change. Every change comes from a person's choice.

#### The choices

- **FR-012**: For each row the user MUST be able to choose: Substitute doctor, New time, or Cancel. Several rows MUST be
  selectable and given one choice at once ("Same for all"), with rows the choice does not fit left undecided and the
  reason shown.
- **FR-013**: "Substitute" MUST list doctors in the same branch who offer the booked service, working at that time
  first (with how busy they are) and others after, marked "Not on shift"; the default substitute, if set, is
  pre-suggested and needs one tap to accept.
- **FR-014**: A booking given a substitute MUST keep its date, time, period and number, MUST be served by the
  substitute (queue, room screen, visit), and MUST show both names ("Dr. Mona (for Dr. Hany)") wherever the booking,
  ticket, visit or receipt is shown.
- **FR-015**: A checked-in patient given a substitute MUST move to the substitute's queue today, keeping their arrival
  time and placed by the substitute's queue rule.
- **FR-016**: The visit fee for a booking given a substitute MUST be the substitute's own price for the booked service
  (slice 003 rules for that doctor and branch). When it differs from the absent doctor's price, the decision row MUST
  show both prices ("Dr. Hany 300 EGP → Dr. Mona 350 EGP"), and the patient's call item MUST state the new price so
  reception tells the patient. A fee already paid at the old price is settled through the normal collection or refund
  flow for the difference; the app never writes a money row by itself.
- **FR-017**: "New time" MUST offer the same doctor's next free options outside any absence in that doctor's booking
  policy, and allow switching to another doctor first. The move MUST follow the normal reschedule rules (slice 004 and
  010) with the reason "Doctor away".
- **FR-018**: "Cancel" MUST cancel the booking with the reason code "Doctor away" and the absence's reason in the note.
- **FR-019**: When a patient who paid today is moved or cancelled, the app MUST show the amount paid and offer to keep
  it as credit or to refund it through the existing refund flow, by a user allowed to refund. No money row is written
  automatically (Principle III).
- **FR-020**: A choice MUST be changeable until the patient is told; changing it reverses the earlier change and applies
  the new one, both recorded in history.
- **FR-021**: For a late arrival of a fixed-time doctor, the app MUST offer "Push everyone later by the delay", moving
  every booking of that session from the start onward by the delay in order; bookings pushed past the end of the shift
  MUST be listed for a choice.
- **FR-022**: For a late arrival of a period or booking-order doctor, bookings MUST keep their period and number, and
  each MUST get a call item with the new start time. For leaving early, bookings after the new end (fixed time) or beyond
  the shortened period's capacity, last numbers first (period and booking order), MUST be listed for a choice.

#### The call list

- **FR-023**: Once rows are decided, the system MUST create one call item per patient (grouping a patient's affected
  bookings), stored as a synced task of kind "call" from source "absence", so every PC in the branch sees it, offline
  included.
- **FR-024**: Each call item MUST show the phone number(s) (tap to call or copy), what changed in plain words in the
  clinic's language, and a short script line.
- **FR-025**: A call item MUST be markable "Told", "No answer" or "Wrong number". "No answer" keeps it open with an
  attempt count and moves it down; after three attempts it shows "Could not reach". "Wrong number" closes it and flags
  the patient's phone for checking.
- **FR-026**: When two PCs mark the same item at once, "Told" MUST win over "No answer"; all attempts stay in the
  item's history.
- **FR-027**: Where the clinic has set a WhatsApp number for patient messages, a call item MUST offer a prepared message
  with the same text to send from the clinic's own WhatsApp. Sending it MUST NOT mark the item told; automatic
  messages are Phase 2.
- **FR-028**: The desk's "Do now" MUST show, per absence: "N patients need a decision about Dr. X's absence" while rows
  are undecided, and "Call N patients about Dr. X's absence" while call items are open, each with one button. These
  are derived from the absence and its call items, not hand-made tasks.

#### Offline, changes and ending

- **FR-029**: Recording an absence, deciding rows and working the call list MUST work offline on one PC; other PCs see
  the result after sync (Principle II).
- **FR-030**: A booking for the absent doctor inside an absence that reaches a PC after the absence (from sync or a PC
  that did not yet know) MUST join the list as "Needs a decision" and raise one "Do now" item in the branch.
- **FR-031**: Extending or shortening an absence MUST add newly covered bookings and remove undecided ones no longer
  covered; decided ones keep their decision.
- **FR-032**: Ending or deleting an absence MUST return undecided bookings to normal, keep decided ones, and close open
  call items of untold patients as "Not needed — absence ended".
- **FR-033**: Two overlapping absences of the same doctor MUST NOT list a booking twice; the app MUST offer to join them.

#### Permissions and general

- **FR-034**: The system MUST add a "Record doctor absence" permission, granted by default to the Owner and Receptionist
  preset roles and not to the Doctor role; the server MUST check it again. Deciding rows MUST also need the existing
  permissions to reschedule or cancel appointments; working the call list needs only appointment view.
- **FR-035**: A user with the Doctor role who is marked away MUST see "You are marked away" on their room screen for
  the absent time; "Ready for next" and "Next in" MUST NOT be offered for an absent doctor.
- **FR-036**: Every new screen, label, reason, script line and message MUST exist in Arabic and English and work in RTL
  and LTR, on desktop and tablet.
- **FR-037**: Every choice, call outcome and absence change MUST write a history event, so Phase 2 can message patients
  from the same history.

### Key Entities

- **Doctor absence**: a doctor, one branch or all, from and to (whole days, a period, or a time range), reason and note,
  optional default substitute, state (decisions needed, all decided, ended), who recorded it and when.
- **Shift change for one day**: a doctor, a branch, a date, a new start (late) or new end (leaving early), reason, who
  and when. Changes only that day.
- **Affected booking**: the link between an absence (or shift change) and one booking or walk-in ticket, with its
  decision (none, substitute + who, new time + the new booking slot, cancel), who decided and when, and whether the
  patient was told. Derived again when bookings or the absence change.
- **Substitute on a booking**: the doctor who actually sees the patient, kept alongside the originally booked doctor.
- **Call item**: a synced task for one patient from one absence: phone(s), what changed, script line, status (open,
  done, skipped), outcome (told, no answer, wrong number, could not reach, not needed), attempts with who and when.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In tests, 100% of active bookings and waiting tickets inside an absence are listed, and 0 bookings outside
  it are listed, across all five booking policies.
- **SC-002**: Reception records a whole-day absence with 8 affected patients, decides all of them (using "Same for all"
  at least once) and opens the call list in under 3 minutes, without help.
- **SC-003**: Each single decision takes no more than 2 taps after opening the row.
- **SC-004**: In two-PC offline tests, 100% of bookings made inside an absence on a PC that did not know about it appear
  on the absence's list on both PCs within 1 minute of reconnecting.
- **SC-005**: 0 bookings are cancelled, moved or reassigned without a person's choice in any absence test.
- **SC-006**: After a call list is worked on two PCs, both show identical outcomes for 100% of items after sync.
- **SC-007**: A late arrival of 1 hour for a fixed-time doctor with 6 bookings is recorded and everyone pushed later in
  under 1 minute.
- **SC-008**: In the pilot clinic's first month of use, no patient arrives for an absent doctor without having been
  called or messaged, where the absence was recorded at least 2 hours before the booking.

## Assumptions

- **Who records**: reception and the owner record absences (decision log §5.2); doctors do not, since doctor data stays
  managed by the owner (constitution). A doctor's assistant tells reception.
- **Substitute means "covers in place"**: the substitute sees the patient at the same time, period and number, as the
  decision log says ("a substitute doctor comes in his place"). Moving the patient into another doctor's own session at
  another time is a "New time" with a different doctor.
- **The visit and its earnings belong to the doctor who sees the patient** (the substitute). Earnings themselves come in
  slice 015; this slice only records who saw the patient.
- **Credit for a paid fee** uses whatever credit or deposit handling slices 005/009 already provide; no new money type is
  added here.
- **Call attempts**: three "No answer" attempts before "Could not reach" is a sensible default for clinics, not a
  setting.
- **The guided-steps engine is slice 013.** This slice adds its absence prompts to the desk's "Do now" in the same
  derived way slice 010 did, without building the engine.
- **WhatsApp**: only a prepared message opened on the clinic's own WhatsApp (as for other booking messages); automatic
  sending is Phase 2 (slice 022+).
- **Absences are per doctor**; closing a whole branch for a holiday is out of scope (backlog).
- **Out of scope**: automatic patient messages, doctor leave balances or HR records, recurring absences (every Friday is
  a schedule, not an absence), a doctor recording their own absence from the room screen, and reports on absences
  (slice 019).
