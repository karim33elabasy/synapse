# Feature Specification: All Booking Policies and Conflicts

**Feature Branch**: `010-booking-policies-conflicts`

**Created**: 2026-11-17

**Status**: Draft

**Input**: User description: "Let's start spec 010 depending on our docs folder and plan".
This is the next slice in the Master Plan's build order, **010 All booking policies and conflicts** (Release 1A+):
"Period first-come, booking order, walk-in only; overbooking; offline double booking. Done when: each of the five
policies books correctly; an offline double booking shows as a conflict."

Sources:
- Master Plan §7.5 Booking policies (the five policies and their settings).
- Master Plan §7.2 Today screen and the reception colleague.
- Master Plan §6.4 Scheduling (`doctor_booking_settings`, `doctor_periods`, `appointments`, `queue_tickets`).
- Master Plan §7 permissions list: "Appointments and queue: view, book, reschedule, cancel, overbook, reorder the
  queue, mark urgent".
- Decision log §5.3: appointments booked twice while offline appear on a **Conflicts** (تعارضات) screen for reception
  to resolve.
- Decision log §8.2: 1A used two booking methods (fixed time and walk-in); 1A+ adds the rest.
- Slice 004 spec (booking and queue), especially User Story 9 and FR-033 (time clash after sync); slice 006 (Today
  screen and colleague); slice 007 (roles, "Ask for approval").

## Why this slice

Slice 004 gave the clinic fixed-time booking, walk-ins and the Mixed policy. That covers dental and dermatology
clinics. It does not fit how most Egyptian and Gulf clinics in other specialties actually work:

- **Internal medicine and paediatrics book a period, not a time.** The patient is told "come in the evening" and is
  seen in the order they arrive. Forcing these clinics to pick an exact time creates fake times nobody follows.
- **Consultants give a number.** The patient books "number 7 on Tuesday evening" and enters by number. The app has
  no way to hand out or honour that number.
- **One setting per doctor is too much work for a group.** A medical group with several branches wants one rule for
  the whole institution, a different one for a branch, and its own for a specialty, with each doctor following
  unless set otherwise.
- **Overbooking happens every day, but silently.** Today a doctor either allows going over or not. Nobody can see
  who squeezed in an extra patient, or why.
- **Offline double booking is only half handled.** Slice 004 catches two fixed-time bookings at the same minute. It
  does not catch a period booked over its limit, or the same number given to two patients by two PCs while the
  internet was down. Clashes appear as alerts, but there is no single place to work through and resolve them.
- **The desk still needs thinking.** With five policies side by side, reception cannot be expected to remember how
  each doctor works. The first screen must let them take a walk-in, book a caller and move the queue without
  thinking, and must tell them what to do next, like a supervisor standing beside them.

This slice makes all five policies work side by side, set at four levels, makes overbooking a deliberate, recorded
act, gives reception one **Conflicts** screen for every kind of offline double booking, and turns the Today screen into
a **reception desk** that runs the day.

## What matters most

1. **No thinking at the desk.** Reception picks the patient, and the app knows the doctor's policy and offers the
   right next step. The common jobs — walk-in, phone booking, "next in", "out" — are one big button each, on the
   first screen.
2. **The app supervises, reception follows.** The desk always shows what needs doing now, most urgent first, with
   one button to do it.
3. **Nothing is lost.** An offline double booking never deletes or silently moves a booking. Both stay until a
   person decides.
4. **Every PC agrees.** After syncing, every PC in the branch shows the same conflicts and the same queue order.

## Clarifications

### Session 2026-11-17

- Q: Where is the booking policy set? → A: At four levels, in this order: institution, then branch, then specialty,
  then doctor. Each lower level follows the one above unless it has its own setting. When a higher level is edited,
  the app asks whether to apply the change to the lower levels that have their own settings.
- Q: Must existing clinics' behaviour and data be preserved? → A: No. The existing clinics are demos and will be
  removed; current data is not important. Defaults are chosen for new clinics, with no compatibility rules for old
  data.
- Q: What is the app's first screen for reception? → A: A reception desk for the routine jobs that need no thinking:
  take a walk-in, take a phone booking, mark who is next in and who came out, and a quick dashboard of the day. The
  app acts as a supervisor the receptionists follow, and it must be easy for them to handle.
- Q: When does the patient pay? → A: The visit fee is paid on arrival, before seeing the doctor: a walk-in pays when
  registered, and a phone or WhatsApp booking pays when the patient arrives at the clinic. After coming out, the
  patient pays for any medical services done (as in a dental clinic), if there are any.
- Q: Who signals that the doctor is ready for the next patient? → A: The doctor (or their assistant) taps "Ready for
  next" on their own device in the room; it shows on the desk, and reception presses "Next in". The system gains a
  Doctor role: the doctor records the services done for the patient (what the patient should pay), and sees their own
  patients and money for the day; reception collects. Some clinics' doctors will have no device, so the owner picks
  the way of working: "Reception does everything" or "Doctors use the room screen".
- Q: When a lower level changes one booking setting, does it take over only that setting or the whole policy? → A:
  Only that setting. Each setting (the policy itself, slot length, maximum per period, overbooking, and so on) is
  either "following above" or "set here" on its own; changes at a higher level still reach every setting a lower
  level has not set.
- Q: What is the least reception must enter to phone-book a new caller? → A: Name and phone number. The new record is
  marked "Complete on arrival", the phone number is checked for existing patients before saving, and the missing
  details (age or date of birth, gender) are asked for when the patient is marked "Arrived".
- Q: On the room screen, how much of the patient's past does the doctor see? → A: Today's details plus a read-only
  list of past visits: date, doctor, services done, and amount still owed. No clinical notes or charts.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Book a period, first come first served (Priority: P1)

The internal medicine doctor works "Evening 6–10 pm" on Sundays and Tuesdays, with at most 25 patients. A patient
calls. Reception picks the patient and the doctor, sees the next evenings with how full each is ("Tue evening — 18 of
25"), and books Tuesday evening. No time is chosen. On Tuesday, patients join the queue in the order they arrive.

**Why this priority**: This is the most common policy outside dentistry and dermatology. Without it the pilot
clinic's medicine and paediatrics doctors cannot use the app at all.

**Independent Test**: Set one doctor to "Book a period". Book three patients into Tuesday evening, check them in in
the order 3, 1, 2, and confirm the queue shows them in that arrival order. Fill the period to its limit and confirm
the next booking is refused with a clear message.

**Acceptance Scenarios**:

1. **Given** a doctor on "Book a period" with an evening period of max 25 and 18 booked, **When** reception opens
   booking for that doctor, **Then** they see upcoming periods (day, label, hours) with "18 of 25" and no time slots.
2. **Given** the period is chosen, **When** reception saves, **Then** the booking is made for that date and period
   with no exact time, and the confirmation/reminder message says the period and its hours ("Tuesday evening, from
   6 pm").
3. **Given** three patients booked into the same period, **When** they arrive in the order C, A, B, **Then** the
   queue lists them C, A, B, regardless of when they booked.
4. **Given** a period at its maximum and the doctor does not allow overbooking, **When** reception tries to book
   another patient, **Then** the app refuses with "The period is full" and offers the next period that has space.
5. **Given** the period has ended, **When** a booked patient never arrived, **Then** the booking is marked "No-show"
   by the same end-of-day rules as fixed-time bookings.

---

### User Story 2 - Booking order: a number at booking (Priority: P1)

A consultant sees patients by number. When reception books a patient into Tuesday evening, the app gives the next
number ("No. 9") and shows it big, so reception can tell the patient on the phone. On Tuesday, patients who are
present enter by number. A patient who arrives after their turn has passed goes after those already waiting.

**Why this priority**: Consultants are a large share of private clinics in Egypt and the Gulf, and the number is the
promise the clinic made to the patient. Getting it wrong at the desk causes arguments in the waiting room.

**Independent Test**: Set one doctor to "Booking order". Book patients 1–4. Check in 3, 1 and 4. Confirm the queue
order is 1, 3, 4. Send 1 and 3 into the room, then check in 2, and confirm 2 is placed after 4.

**Acceptance Scenarios**:

1. **Given** a doctor on "Booking order" with 8 numbers given for Tuesday evening, **When** reception books another
   patient, **Then** the booking gets number 9, shown on the confirmation and in the booking message.
2. **Given** number 5 is cancelled, **When** the next patient is booked, **Then** they get the next unused number
   (not 5), and nobody else's number changes.
3. **Given** patients 3, 1 and 4 have arrived and none has gone in, **When** the queue is shown, **Then** the order is
   1, 3, 4.
4. **Given** patients 1 and 3 have already gone into the room and 4 is waiting, **When** patient 2 arrives, **Then**
   patient 2 is placed after everyone already waiting (after 4), and the queue shows the reason "Arrived late".
5. **Given** patient 2 arrives before any later number has gone in, **When** they check in, **Then** they take their
   normal place by number.
6. **Given** a booking is moved to another day or period, **When** it is saved, **Then** it gets the next free
   number in the new period and the patient's old number is left empty.

---

### User Story 3 - Five policies, set at four levels (Priority: P1)

A medical group sets "Fixed time, 20 minutes" for the whole institution. Its downtown branch is mostly walk-ins, so
the branch is set to "Mixed". In that branch, paediatrics is set to "Book a period, max 25". One consultant
paediatrician is set to "Booking order". Every other doctor simply follows the level above. Reception books for all
of them from the same screen, and the booking screen fits each doctor without reception thinking about it.

**Why this priority**: This is the slice's "done when", and a group cannot set dozens of doctors one by one.

**Independent Test**: Set the four levels as in the example, plus one doctor on walk-in only. Make one booking (or
walk-in) for a doctor at each level and confirm each behaves by the policy it inherits or overrides. Then change the
institution level and confirm the "apply to lower levels?" question and both answers.

**Acceptance Scenarios**:

1. **Given** a doctor with no settings of their own, **When** the owner opens the doctor's booking settings, **Then**
   every setting shows its value in effect and where it comes from ("Following: Paediatrics in Downtown branch"),
   and each can be changed here on its own.
2. **Given** the owner edits the institution's maximum per period and two branches, one specialty and three doctors
   below it have set their own maximum per period, **When** they save, **Then** the app asks "Apply this change to
   the 6 that set this themselves too?", listing them, with "Apply to all", "Choose" and "No, only those that
   follow". Levels following this setting change either way.
3. **Given** the owner answers "Apply to all", **When** it is saved, **Then** those lower levels drop their own value
   for that setting and follow the edited level; their other own settings are untouched. **Given** they answer "No",
   **Then** they keep their own value.
4. **Given** a doctor who set only the slot length, **When** the branch later changes its maximum per period,
   **Then** the doctor takes the new maximum and keeps their own slot length; and **When** the owner taps "Go back to
   following" on the slot length, **Then** the doctor uses the inherited slot length for new bookings.
5. **Given** a doctor on "Walk-in only", **When** reception picks that doctor to book, **Then** the app does not offer a
   booking and goes straight to "Add walk-in", which gives a queue ticket.
6. **Given** a doctor on "Fixed time" or "Mixed", **When** reception books, **Then** it behaves as in slice 004.
7. **Given** a policy changes at any level, **When** it is saved, **Then** existing future bookings keep what they were
   booked with, and the owner is told how many future bookings stay on the old policy.
8. **Given** the day calendar, **When** it shows doctors on different policies, **Then** fixed-time bookings appear at
   their times and period/booking-order bookings appear in a band for their period with a count and their order.

---

### User Story 4 - The reception desk: the first screen runs the day (Priority: P1)

Sara starts her shift and unlocks the PC. The first screen shows a card for each doctor working now: who is in the
room, who is next, how many are waiting and how many are still to come. At the top are two big buttons, "Walk-in"
and "Phone booking". A patient walks in: Sara presses Walk-in, types three letters of the name, picks the doctor the
app suggests, and hands over the ticket number. The phone rings: she presses Phone booking, types the caller's
number, and the app offers the next free option for the doctor in that doctor's own policy (a time, a period or a
number). When the doctor's door opens, she presses "Next in" on the doctor's card: the patient in the room is marked
out and the next one goes in. Beside the cards, a "Do now" list tells her what needs her attention, most urgent first.
A strip at the top shows the day at a glance.

**Why this priority**: This is how reception will spend most of the day. With five policies, the desk must carry the
rules so the receptionist doesn't have to.

**Independent Test**: With doctors on three different policies, a receptionist who has never seen the screen takes a
walk-in, a phone booking, checks in a booked patient and moves two patients through each doctor's room using only the
desk, without help and without opening another screen.

**Acceptance Scenarios**:

1. **Given** a receptionist unlocks the PC, **When** the app opens, **Then** the reception desk is the first screen.
2. **Given** the desk, **When** it shows doctors working now in the branch, **Then** each doctor card shows: the
   patient in the room (and for how long), the next patient (with their number or ticket and the reason they are
   next), the number waiting, the number still booked to come, and a "Next in" button.
3. **Given** a patient in the room and others waiting, **When** reception presses "Next in", **Then** the patient in
   the room is marked done (out) and the next patient goes in, in one tap, with an "Undo" shown for a few seconds.
   If services were recorded for the patient who came out, they move to the desk's "To pay" list; if not, their
   visit simply closes.
4. **Given** the doctor finishes and no one should go in yet, **When** reception presses "Out", **Then** only the
   patient in the room is marked done.
5. **Given** reception presses "Walk-in", **When** they find or quickly register the patient, **Then** the app
   suggests the doctor (the same specialty with the shortest wait, or the patient's usual doctor), shows how busy
   they are, takes the visit fee in the same step, and gives the ticket. For a doctor who takes no walk-ins, the app says so and offers the
   doctor's next booking instead.
6. **Given** reception presses "Phone booking", **When** they type the caller's phone, **Then** the matching
   patient(s) appear (or, for a new caller, a quick register needing only the name, since the phone is already typed),
   and after choosing the doctor or specialty the app offers the next free
   option in that doctor's policy, ready to confirm, and shows what to tell the caller ("Tuesday evening, number 9,
   come from 6 pm").
7. **Given** a booked patient is expected now, **When** the desk shows "Arriving now", **Then** reception marks them
   arrived in one tap, and the app asks for the visit fee right away (already filled in from the doctor's fee). If the
   patient's record is marked "Complete on arrival", the same step also asks for the missing details (age or date of
   birth, gender).
8. **Given** the desk, **When** something needs doing, **Then** the "Do now" list shows it with one button, most urgent
   first, including at least: a doctor's room is free while patients wait; a patient has waited longer than the
   clinic's limit; a booked patient is late; a period is almost full; an open conflict; an approval waiting; the cash
   day is not open; a patient who came out with services still to pay; a patient who went in without paying the visit
   fee. Each item disappears by itself once done.
9. **Given** the desk, **When** reception looks at the day strip, **Then** it shows: waiting now, in rooms, seen today,
   still to come, to pay, no-shows, collected today and open conflicts; tapping any number opens the matching list.
10. **Given** a patient on the "To pay" list, **When** reception presses "Collect" on them, **Then** the services
    recorded for the visit are shown ready to collect (full, part or later, as in slice 006), and the patient leaves
    the list once settled or marked "pay later" with a reason.
11. **Given** a change made on another PC (an arrival, "Next in", a booking), **When** both PCs are online, **Then**
    the desk on every PC shows it without being refreshed.
12. **Given** the internet is down, **When** reception uses the desk, **Then** every action still works on this PC.

---

### User Story 5 - Overbooking as a deliberate, recorded act (Priority: P2)

A regular patient begs to be seen today, and the doctor's evening is full. Reception presses "Book as extra". If
their role can overbook, the booking is saved and marked "Extra". If it cannot, they use "Ask for approval" and the
manager approves with their PIN on the same PC. Later the owner can see every extra booking, who made it and why.

**Why this priority**: Overbooking is real and frequent, but it must not happen by accident or without a trace. It
depends on the policies in stories 1–3.

**Independent Test**: Fill a period. Try to book as a role without "Overbook" and confirm the approval path. Book as
a role with it and confirm the booking is marked "Extra" with a reason and shows in the history.

**Acceptance Scenarios**:

1. **Given** a full period, or a fixed time already taken, **When** reception tries to book, **Then** the app explains
   why it is full and offers the next free option and, if the policy allows overbooking, "Book as extra".
2. **Given** the user's role has "Overbook", **When** they choose "Book as extra" and pick or type a reason, **Then**
   the booking is saved and marked "Extra" everywhere it appears.
3. **Given** the user's role lacks "Overbook", **When** they choose "Book as extra", **Then** they can "Ask for
   approval" (an approver's PIN on this PC, or a request to the approver's alerts) as set up in slice 007.
4. **Given** the policy does not allow overbooking, **When** anyone tries, **Then** "Book as extra" is not offered,
   and the message says the owner can change this in the booking settings.
5. **Given** extra bookings exist, **When** the owner views a doctor's day or the activity history, **Then** each extra
   booking shows who made it, who approved it (if anyone) and the reason.

---

### User Story 6 - Offline double bookings show as conflicts (Priority: P2)

The internet drops for an hour. Two reception PCs keep booking. PC 1 gives consultant number 9 to Mona; PC 2 gives
number 9 to Ahmed. PC 1 also books the last two places in the paediatric evening while PC 2 books one more. When the
internet returns, both desks show the conflicts in "Do now" and a **Conflicts** badge. Reception opens the Conflicts
screen, sees each problem with the bookings involved, and fixes it in a couple of taps. Both patients' bookings are
still there until they decide.

**Why this priority**: This is the second half of the slice's "done when", and it upholds "nothing is lost". It
needs the new policies to exist first.

**Independent Test**: With two PCs offline, create each conflict kind below. Reconnect and confirm both PCs list the
same conflicts, no booking is missing, and each resolution action clears the conflict on both PCs.

**Acceptance Scenarios**:

1. **Given** two PCs offline give the same booking number for the same doctor and period, **When** they sync,
   **Then** both bookings are kept with their numbers and a "Same number given twice" conflict appears on every PC.
2. **Given** offline bookings push a period over its maximum and overbooking is not allowed, **When** they sync,
   **Then** all bookings are kept and a "Period over its limit" conflict appears listing the bookings beyond the
   limit (the latest ones made).
3. **Given** two fixed-time bookings overlap after sync (slice 004's time clash), **When** reception opens Conflicts,
   **Then** the clash is listed there too, in addition to its mark on the calendar.
4. **Given** the same patient was booked with the same doctor on the same day by two PCs, **When** they sync, **Then**
   a "Patient booked twice" conflict appears.
5. **Given** a conflict, **When** reception chooses one of: move one booking (another time, period or day), give it the
   next free number, cancel one (with the usual cancel reason), or keep both as extra (needs "Overbook" or approval),
   **Then** the conflict disappears from every PC and the history records who resolved it and how.
6. **Given** a conflict is open, **When** any user looks at the affected bookings in the calendar, queue or desk,
   **Then** they are marked with a conflict sign that opens the conflict.
7. **Given** a new conflict is found, **When** it first appears, **Then** one alert is raised for users who manage
   appointments (not one per PC and not repeated).
8. **Given** a booking in conflict is changed in a way that removes the problem (for example, it is cancelled from the
   calendar), **When** that change syncs, **Then** the conflict closes on its own.

---

### User Story 7 - The doctor in the room (Priority: P2)

Dr. Hany has a tablet on his desk. He signs in with his own PIN and sees his room screen: the patient in front of him,
who is next, and how many are waiting. When he finishes with a patient, he ticks the services he did (with their
prices from the price list) and taps "Ready for next". At the desk, his card lights up and "Dr. Hany is ready" appears
at the top of "Do now"; Sara presses "Next in". The patient who came out appears on "To pay" with exactly the
services the doctor recorded, and Sara collects. At the end of the day Dr. Hany sees how many patients he saw and the
money billed and collected for his patients. In the clinic next door, the doctors have no devices, so the owner has
chosen "Reception does everything", and reception records the services from the doctor's slip as before.

**Why this priority**: It removes shouting and walking between the room and the desk and stops services being lost
between the doctor's slip and the bill. The desk (User Story 4) works without it, so it comes after the desk.

**Independent Test**: In a branch set to "Doctors use the room screen", sign in as a doctor on a second device, record
two services for the patient in the room and tap "Ready for next". Confirm the desk shows the signal, "Next in" moves
the queue, and "To pay" lists exactly those two services. Switch the branch to "Reception does everything" and confirm
the desk works with no room signal and reception records the services.

**Acceptance Scenarios**:

1. **Given** the owner opens the way-of-working setting, **When** they choose for the branch, **Then** they can pick
   "Reception does everything" or "Doctors use the room screen", and can set a different choice for single doctors
   (for example one doctor without a device).
2. **Given** a user with the Doctor role linked to a doctor profile, **When** they sign in, **Then** they see only
   their room screen: the patient in the room (name, age, alerts, reason for visit, the visit fee status), the next
   patient, the number waiting, and their own day. A "Past visits" list shows, read-only, each earlier visit's date,
   doctor and services done, and the amount the patient still owes.
3. **Given** a patient in the room, **When** the doctor ticks services from their price list (and may change the
   quantity or tooth/area where the service needs it), **Then** the services are added to the patient's visit at the
   listed prices, and the desk sees them.
4. **Given** the doctor taps "Ready for next", **When** the desk is online, **Then** the doctor's card is marked
   "Ready" and "Dr. X is ready for the next patient" is the top "Do now" item until reception presses "Next in" or
   "Out".
5. **Given** the doctor's way of working is "Reception does everything", **When** reception uses the desk, **Then** no
   room signal is expected, and reception records the services for the visit from the desk.
6. **Given** the doctor opens "My day", **When** it shows, **Then** it lists the patients they saw today, the services
   recorded, and the money billed, collected and still owed for those visits. It does not show the doctor's share
   (slice 015).
7. **Given** the doctor role, **When** the doctor tries anything outside their room screen (booking, cash, other
   doctors' patients, discounts, collecting money), **Then** it is not available unless the owner grants it in the
   role editor.

### Edge Cases

- **Walk-in tickets across PCs**: ticket numbers already include the PC code (slice 004), so two PCs never give the
  same ticket. Walk-ins never create a conflict, and they do not count toward a period's maximum.
- **Numbers given while offline**: the number shown offline is the number the patient is told. If it later turns
  out to be a duplicate, the conflict screen suggests the next free number and reminds reception to tell the patient
  (with the patient's phone shown).
- **Both copies of a number given to the same patient** (booked twice by mistake): shown as "Patient booked twice",
  not as two conflicts.
- **A doctor working in two branches**: the doctor's policy is resolved separately in each branch (doctor in this
  branch → specialty in this branch → branch → institution), so the same doctor can work by number in one branch and
  by fixed time in another.
- **A level with only some settings of its own**: each setting is resolved on its own, so a doctor can set their own
  maximum per period while following the policy and everything else from above.
- **A setting that does not fit the policy in effect** (for example a doctor's own slot length when the branch
  changes to "Booking order"): it is kept but shown as "Not used by this policy" and has no effect until the policy
  uses it again.
- **A specialty with no own setting in a branch** simply passes the branch's policy through.
- **Editing a higher level while another PC is offline**: bookings made offline under the old policy are kept as made.
  They are not conflicts just because the policy changed.
- **A doctor's periods change** after bookings exist (for example, evening moved from 6 pm to 7 pm): existing period
  bookings stay in that period with its new hours; bookings whose period no longer exists on that weekday are listed
  as conflicts ("Period no longer exists") rather than dropped.
- **Max per period lowered** below the number already booked: existing bookings stay; no new ones are allowed; no
  conflict is raised for bookings made before the change.
- **Max per period not set**: a period with no maximum can never be full and never raises "Period over its limit".
- **Booking order and urgent patients**: marking a patient urgent still puts them first (slice 004), and the queue
  shows "Urgent" as the reason. Their number is not changed.
- **Manual queue moves** (slice 004 / 007 approval) still work on top of the arrival or number order, and are kept
  when new patients arrive.
- **"Next in" pressed twice by mistake**, or on two PCs at once: only one patient moves in; the second press is
  ignored, and Undo restores the previous state.
- **Patient can't pay the visit fee on arrival** (forgot the money, or the clinic agrees to wait): reception marks it
  "pay later" with a reason; the patient still joins the queue, and "Do now" keeps the unpaid fee until it is settled.
- **Patient leaves without paying for services**: they stay on "To pay" until the end of the day, then the amount is
  recorded as owed on the patient (slice 006 rules) and leaves the desk.
- **Room device offline** (internet down): the room screen keeps working on its device, but its signals and services
  cannot reach the desk until it reconnects. The room screen MUST say "Reception can't see this right now — tell them
  directly", and reception can still press "Next in" and record services from the desk. When the room device
  reconnects, its services join the visit; if reception also recorded the same service, both stay and the visit is
  flagged "Check services" on "To pay" instead of being merged silently.
- **Two people share one phone number** (a family): the phone check lists all of them; reception picks one or adds a
  new name on the same number, and no duplicate warning blocks it.
- **Doctor taps "Ready for next" with nobody waiting**: the desk shows "Dr. X is free" instead of a "Do now" item.
- **Services recorded after the patient has paid and left**: the extra amount is added to the visit as still owed and
  shown on "To pay" (or as owed on the patient after the day ends), never taken from what was already collected.
- **Doctor's services changed after collection**: removing a service that was already paid needs the usual refund by
  reversal (slice 005) by a user allowed to do it; the doctor cannot do it from the room screen.
- **Way of working changed mid-day**: it applies from the next patient; visits already in progress keep their
  recorded services, and any "Ready" mark is cleared.
- **"Next in" with nobody waiting**: the patient in the room is marked out and the card says "No one waiting".
- **A doctor not working now** but with patients still in the queue (ran late): the card stays on the desk until their
  queue is empty.
- **Many doctors** (more than fit on screen): cards for doctors with patients waiting come first; the rest can be
  scrolled or filtered by specialty.
- **Walk-in when the suggested doctor is on "Booking order" or "Book a period"**: the walk-in joins that doctor's queue
  as in slice 004 (period: by arrival; booking order: after those present), and the desk says where they will be.
- **A conflict resolved on two PCs at the same time** in different ways (for example, one moves booking A while the
  other cancels booking B): both changes are kept; the conflict closes; neither change is undone.
- **Mixed policy**: still reserves nothing for walk-ins (decided in slice 004).
- **A doctor with no periods set** on "Book a period" or "Booking order": the booking screen says the doctor has no
  working periods yet and points the owner to the doctor's schedule.
- **Days the clinic is closed** are not offered as periods.

## Requirements *(mandatory)*

### Functional Requirements

#### Policies and the four levels

- **FR-001**: The system MUST support five booking policies: Fixed time, Mixed (fixed time plus walk-ins), Book a
  period (first come first served), Booking order (number at booking) and Walk-in only.
- **FR-002**: A policy and its settings MUST be settable at four levels: institution, branch, specialty (within a
  branch) and doctor (within a branch). The institution level MUST always have a value for every setting; at every
  lower level each setting, including the policy itself, is separately either "following above" or "set here".
- **FR-003**: Each setting in effect for a doctor in a branch MUST be resolved on its own, as the first value set in
  the order doctor → specialty → branch → institution. Every settings screen MUST show, for each setting, the value
  in effect and where it comes from.
- **FR-004**: When a setting is edited at a level and lower levels below it have set that same setting themselves,
  the app MUST ask before saving whether to apply the change to them, listing them, with the choices "Apply to all",
  "Choose" (pick which) and "No, only those that follow". Lower levels that are applied to MUST drop their own value
  for that setting and follow; the others MUST keep theirs. Levels following that setting MUST take the change in
  every case. Other settings MUST NOT be affected.
- **FR-005**: Any lower level MUST be able to set one setting back to "Go back to following" in one action, and all
  its settings at once with "Follow everything above".
- **FR-006**: Only the owner (or a role with the booking-settings permission) MUST be able to change policies at any
  level. A branch manager role MAY be given this for its own branch only.
- **FR-007**: The settings screen MUST show only the settings that apply to the chosen policy: slot length for fixed
  time and Mixed; which working periods are bookable and the maximum per period for a period and booking order; and,
  for all bookable policies, whether overbooking is allowed, minutes late before no-show (fixed time only) and
  follow-up days.
- **FR-008**: A policy change at any level MUST apply to new bookings only. Existing bookings MUST keep the way they
  were booked, and the owner MUST be told how many future bookings stay on the old policy before saving.
- **FR-009**: Every policy change, and every "apply to lower levels" answer, MUST be recorded in the activity history.
- **FR-010**: A new institution MUST start with "Fixed time" at the institution level with the slice 004 defaults, and
  no own settings below it.

#### Booking by policy

- **FR-011**: The booking screen MUST adapt to the doctor's policy in effect without reception choosing a policy:
  time slots for fixed time and Mixed; periods with their fill ("18 of 25") for a period and booking order; and no
  booking, only "Add walk-in", for walk-in only.
- **FR-012**: A period booking MUST record the date and the period, with no exact time. Messages and confirmations
  MUST say the period's name and hours.
- **FR-013**: A booking-order booking MUST get the next unused number for that doctor, branch, date and period.
  Numbers MUST start at 1 for each period, MUST NOT be reused after a cancellation or move, and MUST NOT change when
  other bookings change.
- **FR-014**: The booking number MUST be shown prominently at the moment of booking, and on the booking, the day
  list, the queue, the desk and the confirmation and reminder messages.
- **FR-015**: Moving a booking-order booking to another date or period MUST give it the next free number there.
- **FR-016**: The system MUST refuse a booking into a full period (booked count, excluding cancelled bookings and
  walk-ins, has reached the maximum) unless it is made as an extra (FR-033). The refusal MUST offer the next period
  with space.
- **FR-017**: Only the doctor's working periods on open days MUST be offered for period and booking-order booking.
- **FR-018**: Period and booking-order bookings MUST follow the same statuses, confirmations, reminders, cancel
  reasons and no-show rules as fixed-time bookings. A booking not arrived when its period ends MUST become a no-show
  at the same point fixed-time no-shows are set.
- **FR-019**: The walk-in "how busy" line (slice 004) MUST also count period and booking-order patients waiting for
  that doctor.

#### Queue order on the day

- **FR-020**: For a doctor on a period policy, booked patients MUST be queued in the order they check in.
- **FR-021**: For a doctor on booking order, patients who have checked in MUST be queued by booking number.
- **FR-022**: For booking order, a patient who checks in after a patient with a higher number has already gone into
  the room MUST be placed after everyone already waiting, and the queue MUST show "Arrived late" as the reason.
- **FR-023**: Urgent marking, walk-ins and manual queue moves (with approval where the role requires it) MUST keep
  working as in slices 004 and 007 on top of these orders, and every PC MUST show the same order.

#### The reception desk

- **FR-024**: The reception desk MUST be the first screen after unlocking for reception roles, replacing the layout of
  the slice 006 Today screen while keeping its cash-day card, its keyboard shortcuts and its guided flows.
- **FR-025**: The desk MUST show, for each doctor working now in the branch (or still with patients in the queue): the
  patient in the room and for how long; the next patient with their number or ticket and the reason they are next;
  the number waiting; the number still booked to come; whether the doctor has signalled "Ready" (room-screen
  doctors only); and the buttons "Next in" and "Out".
- **FR-026**: "Next in" MUST, in one tap, mark the patient in the room as done and move the next patient in. "Out" MUST
  mark only the patient in the room as done. Both MUST offer Undo for at least 5 seconds and MUST be safe against
  double presses and presses on two PCs at once.
- **FR-027**: The desk MUST have two large actions, "Walk-in" and "Phone booking", each reachable by a keyboard
  shortcut. Walk-in MUST suggest a doctor (the patient's usual doctor if working now, else the doctor of the chosen
  specialty with the shortest wait) and give a ticket with one more tap. Phone booking MUST start from the caller's
  phone number and offer the next free option in the doctor's policy, ready to confirm, with the sentence to tell the
  caller (including the visit fee to bring). A new caller MUST be bookable with only a name and phone number; before
  the new record is saved, the app MUST show any existing patients with that phone number so reception can pick one
  instead. Such a record MUST be marked "Complete on arrival". A walk-in MUST pay the visit fee in the same step that gives the ticket.
- **FR-028**: The desk MUST show an "Arriving now" list of booked patients due now or late, each with a one-tap
  "Arrived". Marking a booked patient arrived MUST ask for the visit fee at once, filled in from the doctor's fee.
  The visit fee MUST NOT be asked for when the visit is free (for example a follow-up within the doctor's follow-up
  days). For a record marked "Complete on arrival", "Arrived" MUST also ask for the missing details (age or date of
  birth, gender); reception may skip them, in which case the mark stays and the patient is not blocked from seeing
  the doctor.
- **FR-028a**: When a patient is marked out ("Next in" or "Out") and services were recorded for the visit, the patient
  MUST move to a "To pay" list on the desk with a one-tap "Collect"; when no services were recorded, the visit MUST
  close with nothing more to do. Collecting MUST reuse the slice 006 payment rules (full, part, pay later with
  reason).
- **FR-029**: The desk MUST show a "Do now" list, ordered by urgency, each item with one button that does it or opens
  the place to do it, and each item disappearing by itself once done. It MUST include at least: a doctor signalled "Ready for next" (always first); room free while
  patients wait; patient went in without paying the visit fee; patient came out with services unpaid; patient waiting
  longer than the clinic's limit (default 30 minutes, settable by the owner); booked
  patient late; period almost full (90%); open conflict; approval waiting; cash day not open; patients still waiting
  near the end of the day. The app MUST NOT carry out these actions by itself.
- **FR-030**: The desk MUST show a day strip with: waiting now, in rooms, seen today, still to come, to pay, no-shows,
  collected today and open conflicts. Each number MUST open the matching list.
- **FR-031**: The desk MUST update live from changes on this PC and, when online, from other PCs, without a refresh.
- **FR-032**: The owner and managers MUST be able to open the same desk for any branch they have access to.

#### Overbooking

- **FR-033**: When a booking is refused for being full (period at maximum) or taken (fixed time already booked), and
  the policy in effect allows overbooking, the app MUST offer "Book as extra".
- **FR-034**: A new permission, "Overbook", MUST control who can book as extra. By default the Owner role has it and
  the Receptionist role does not; the owner can change this in the role editor.
- **FR-035**: A user without "Overbook" MUST be able to use "Ask for approval" (approver's PIN on the same PC, or a
  request to the approver's alerts) for an extra booking, as defined in slice 007.
- **FR-036**: Every extra booking MUST record a reason (picked from a short list or typed), who made it and who
  approved it, and MUST be marked "Extra" wherever it is shown.
- **FR-037**: When the policy in effect does not allow overbooking, "Book as extra" MUST NOT be offered, and the
  message MUST say the setting can be changed in the booking settings.

#### Conflicts

- **FR-038**: After bookings sync, the system MUST detect these conflicts among active bookings for the same doctor and
  branch:
  - **Time clash**: two fixed-time bookings overlap (slice 004 FR-033), unless either is an extra.
  - **Same number given twice**: two booking-order bookings have the same number in the same period.
  - **Period over its limit**: a period holds more bookings than its maximum, excluding extras; the bookings beyond
    the limit (the most recently made) are the ones flagged.
  - **Patient booked twice**: the same patient has two active bookings with the same doctor on the same day.
  - **Period no longer exists**: a period booking's period was removed from the doctor's schedule.
- **FR-039**: Conflict detection MUST give the same result on every PC from the same data, so all PCs show the same
  conflicts.
- **FR-040**: The system MUST NEVER delete, cancel, move or renumber a booking automatically because of a conflict.
  Both bookings MUST stay visible and usable until a person acts.
- **FR-041**: There MUST be a Conflicts screen, available to users who can manage appointments, listing open
  conflicts for the branch, newest first, each with its kind, doctor, date, period or time, and the bookings involved
  (patient name, phone, who booked it, from which PC, and when).
- **FR-042**: The number of open conflicts MUST show as a badge in the navigation and on the desk, and bookings in
  conflict MUST carry a conflict sign in the calendar, day list, queue and desk that opens the conflict.
- **FR-043**: From a conflict, reception MUST be able to: move one booking; give one booking the next free number;
  cancel one booking (with the usual cancel reason); or keep both as extra (needs "Overbook" or approval). The
  screen MUST suggest the most likely fix (next free number for duplicated numbers; next free period for an
  over-limit period).
- **FR-044**: When a renumbering or move changes what the patient was told, the app MUST remind reception to tell the
  patient and offer to send the usual "booking changed" message.
- **FR-045**: A conflict MUST close by itself once its bookings no longer conflict, however that came about, and the
  history MUST record who resolved it and how.
- **FR-046**: Each new conflict MUST raise one alert to users who manage appointments in that branch, once across all
  PCs, extending slice 004's time-clash alert.
- **FR-047**: Conflicts MUST cover today and future dates. Past-day conflicts MUST close automatically when the day
  ends, keeping their record in the history.

#### The doctor in the room

- **FR-051**: The system MUST offer a way-of-working setting, chosen by the owner per branch with a per-doctor
  override: "Reception does everything" (default) or "Doctors use the room screen".
- **FR-052**: The system MUST add a preset Doctor role (alongside Owner and Receptionist from slice 007). A user with
  it MUST be linked to one doctor profile and sign in with their own PIN like any member.
- **FR-053**: The Doctor role MUST by default allow only: viewing their own room screen and "My day"; viewing basic
  details of patients in their own queue today (name, age, alerts, reason, visit-fee status) and, read-only, the past
  visits of the patient in their room (date, doctor, services done) and the amount that patient still owes; recording services for
  the visit of the patient in their room; and "Ready for next". Anything more MUST be granted by the owner in the role
  editor. The doctor MUST NOT collect money.
- **FR-054**: The doctor MUST be able to add services from their own price list (the services they are linked to in
  slice 003) to the current visit, with quantity and tooth/area when the service needs it, at the listed price. The
  doctor MUST NOT change prices or give discounts unless granted.
- **FR-055**: "Ready for next" MUST mark the doctor's card on every desk in the branch and add a top "Do now" item;
  it MUST clear when reception presses "Next in" or "Out", or the doctor taps it again to cancel.
- **FR-056**: Services the doctor records MUST appear on the desk's "To pay" for that patient as soon as they sync,
  and MUST be recorded in the activity history with the doctor as the user.
- **FR-057**: "My day" MUST show, for the doctor's own visits today: patients seen, services recorded, and amounts
  billed, collected and still owed. It MUST NOT calculate the doctor's share or earnings (slice 015).
- **FR-058**: In "Reception does everything" mode, reception MUST be able to record a visit's services from the desk
  ("Collect" on "To pay" or the patient in the room), from the doctor's slip.
- **FR-059**: The room screen MUST work on a tablet, a laptop or a PC, in Arabic and English, and offline on its own
  device, showing clearly when it cannot reach the desk.

#### General

- **FR-048**: Everything in this slice MUST work offline on a single PC, including booking, numbering, overbooking,
  queue order and the desk; only cross-PC conflict detection and updates from other PCs wait for sync.
- **FR-049**: Every new screen, label, message and booking-message template MUST be available in Arabic and English,
  with correct right-to-left layout and Arabic-Indic or Western digits per the user's setting.
- **FR-050**: Every booking, extra booking, renumbering, "Next in"/"Out", policy change and conflict resolution MUST be
  recorded in the activity history with user, PC and time.

### Key Entities

- **Booking policy setting**: a policy with its settings (slot length, bookable periods, maximum per period,
  overbooking allowed, late minutes, follow-up days), attached to one level: the institution, a branch, a specialty in
  a branch, or a doctor in a branch. A missing setting at a lower level means "follow the level above".
- **Policy in effect**: the result for a doctor in a branch, with the level it came from. Derived, never typed in.
- **Working period**: a block of a doctor's weekly schedule (weekday, start, end, label such as "Evening") that
  period and booking-order bookings are made into. Already exists from the doctor schedule.
- **Appointment**: gains a period (for period and booking-order bookings, with no exact time), a booking number (for
  booking order), an "extra" mark with its reason and approver, and the policy it was booked under.
- **"Complete on arrival" mark**: on a patient created from a phone booking with only name and phone; cleared when
  the missing details are entered.
- **Queue ticket**: unchanged in shape; its order now follows the policy (arrival, number, or due time) and can carry
  the reason "Arrived late".
- **Conflict**: a detected problem between bookings: kind, doctor, branch, date, period or time, the bookings
  involved, when it was found, and, once closed, how and by whom it was resolved.
- **"To pay" entry**: a patient who came out with services still to collect for the visit. Derived from the visit and its
  payments, not stored separately.
- **"Do now" item**: a prompt on the desk: kind, urgency, the doctor or patient it concerns, its one action, and the
  condition that clears it. Derived from the day's data, not stored as a task.
- **Permission "Overbook"**: a new entry in the role permission list.
- **Doctor role and doctor link**: a preset role for doctors; the member is linked to one doctor profile, which
  decides whose room screen and patients they see.
- **Way of working**: per branch, with per-doctor override: "Reception does everything" or "Doctors use the room
  screen".
- **Ready signal**: the doctor's "Ready for next" mark, with who set it and when; cleared by "Next in", "Out" or the
  doctor.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In acceptance testing, a booking for each of the five policies is completed correctly, with 0 errors
  across at least 10 bookings per policy, including doctors whose policy comes from each of the four levels.
- **SC-002**: From the desk, reception takes a walk-in for a known patient, including taking the visit fee, in 20
  seconds or less, and a phone booking
  for a known caller in 20 seconds or less, for any policy.
- **SC-003**: Moving the next patient in takes 1 tap from the desk.
- **SC-004**: A receptionist who has never used the desk completes a scripted hour of desk work (5 walk-ins, 5 phone
  bookings, 10 arrivals, 15 "Next in") across three policies without asking for help and without leaving the desk.
- **SC-005**: Every "Do now" item in the scripted hour appears within 1 minute of its cause and disappears within 1
  minute of being done.
- **SC-006**: Changing the institution's policy with the "apply to lower levels" question takes under 1 minute, and the
  policy in effect for every doctor matches the expected result in 100% of test cases.
- **SC-007**: In two-PC offline tests, 100% of offline double bookings of every kind in FR-038 appear as conflicts on
  every PC within 1 minute of both PCs reconnecting.
- **SC-008**: 0 bookings are lost, cancelled or changed automatically in any conflict test.
- **SC-009**: Reception resolves a typical conflict (duplicated number or over-limit period) in 3 taps or fewer and
  under 30 seconds using the suggested fix.
- **SC-010**: For booking order, the queue matches the "by number, latecomers after those present" rule in 100% of
  scripted arrival sequences, and every PC shows the same order.
- **SC-011**: 100% of extra bookings in the history show who made them, the reason and the approver when there was
  one.
- **SC-012**: All new screens pass the Arabic and English checks (layout, text fit, digits) with no untranslated text.
- **SC-013**: A doctor records the services for a typical visit and signals "Ready for next" in 30 seconds or less,
  and the signal appears on the desk within 5 seconds when both devices are online.
- **SC-014**: In room-screen tests, "To pay" matches the services the doctor recorded in 100% of visits, with 0
  services lost between room and desk.

## Assumptions

- **Existing clinics and data are demos** and will be removed, so this slice needs no compatibility rules or data
  migration for them. Defaults are chosen for new clinics.
- **Specialty and doctor settings are per branch**, so the same specialty or doctor can work differently in two
  branches.
- **Settings follow the level above one by one** (clarified): the screen answers "where does this come from" per
  setting, so the simplicity is kept without forcing a level to copy settings it doesn't want to change.
- **Offline numbers are told to the patient as given.** Duplicates are fixed afterwards on the Conflicts screen with
  the next free number, rather than holding numbers back as "provisional". Numbers are per doctor, branch, date and
  period, not prefixed by PC, because patients expect plain numbers (1, 2, 3).
- **"Period over its limit" flags the most recently made bookings** as the ones beyond the limit, so earlier promises
  are kept.
- **Overbooking needs approval for receptionists by default** (FR-034), matching the "app as supervisor" principle;
  the owner can grant "Overbook" to any role.
- **Overbooking in fixed time** means a second booking at a taken time; it needs the permission and records a reason.
- **Walk-ins do not count toward a period's maximum** and never create conflicts.
- **Mixed reserves nothing for walk-ins**, as decided in slice 004.
- **The desk replaces the Today screen's layout** from slice 006. Its "Do now" prompts for booking, queue, conflicts,
  approvals and the cash day are fixed in this slice; the data-driven steps engine, help mode and other flows (for
  example doctor absence) stay in slice 013.
- **The room screen shows past visits but no clinical record**: the doctor sees past visits' dates, doctors and
  services, but no clinical notes, charts, files or full profile tabs; those come with the doctor workspace.
- **The Doctor role is brought forward from the doctor workspace (Master Plan 028+)** at the user's request, which
  changes the Master Plan's "doctors do not use the system yet", but only for the room screen: ready signal, recording
  services, and "My day". Clinical notes, dental charts, prescriptions and consent stay in the doctor workspace; doctor
  shares, earnings and payouts stay in slice 015.
- **"Reception does everything" is the default**, because most clinics start with no device in the room, and it keeps
  today's way of working (reception records services from the doctor's slip).
- **Conflicts across branches** are not detected: a doctor's bookings are per branch, and a doctor working two
  branches at the same time is handled by the doctor schedule, not here.
- **Out of scope**: doctor absence and moving a whole day's bookings (slice 011), the setup wizard's policy step
  (slice 012), printed queue tickets and the waiting-room screen (backlog), online patient self-booking, and
  deposits (the deposit setting from §7.5 is left for the payments slices).
- **Reused from earlier slices**: queue rules, urgent marking, manual queue moves, cancel reasons, reminders and
  confirmations (004); the Today screen's cash card, shortcuts and two guided flows (006); roles, permissions and "Ask
  for approval" (007); activity history and alerts (earlier slices).
