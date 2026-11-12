# Feature Specification: Booking and Queue

**Feature Branch**: `claude/stoic-gates-nedwap` (spec directory `004-booking-queue`)

**Created**: 2026-11-12

**Status**: Draft

**Input**: User description: "Plan spec 004 well, in a way that helps our customers a lot and covers all their needs, and recommend which model to use at each step." The plan defines slice 004 as: "Fixed-time and walk-in (mixed) policies, calendar, statuses, check-in, tickets, call next, reorder with reason, urgent. Done when a patient is booked, checked in and called, and every queue move is logged."

**Governing documents**: `.specify/memory/constitution.md` (Principles I, II, V, VI, VII, XI, XIII) · `docs/Master Plan.md` (§6.4 scheduling and queue, §7.2 the reception colleague, §7.5 booking and queue, §12 row 004) · `docs/SYNAPSE — سجل القرارات والمتطلبات.md` (§2 the standing contract, §5.3 bookings and queue, §5.6 offline, §8.2 "1A uses two booking methods only") · `specs/001-app-shell-patients/` (patients, search, quick register) · `specs/002-signin-clinic-sync/` (branches, members, device codes, sync) · `specs/003-services-prices-doctors/` (services, durations, doctors, working hours).

**Model to use at each step**: see `specs/004-booking-queue/workflow-guide.md`.

## What matters most in this slice

A reception desk lives or dies by three moments: answering "when can I come?" on the phone, greeting a patient who walks in, and keeping a full waiting room calm. Today most of the pilot clinics do this with a paper notebook and a pen. This slice replaces the notebook.

1. **Booking in seconds, without thinking.** The receptionist finds the patient (or registers a new one in the same place), picks a doctor, and sees only times the doctor really works and that are free. The service decides the length. A booking takes under 30 seconds.
2. **Arrival is one action.** "Arrived" puts the patient in the doctor's queue and gives a ticket number she can say out loud. The system tells her the next step.
3. **The queue is fair and visible.** Booked patients go in by their time, walk-ins by arrival, urgent cases first. "Call next" always picks the right person. Moving someone up or down needs a reason and is recorded with her name.
4. **The day never stops.** Everything works with the internet down. Two PCs at the same desk never give the same ticket number. When both booked the same time while offline, the clash is shown, not lost.
5. **Fewer empty chairs.** The day before, reception gets a list of tomorrow's patients to call and confirm. Patients who do not come are marked, so the owner sees how many chairs went empty.

## Clarifications

### Session 2026-11-12

- Q: When a walk-in arrives before a booked patient's appointment time, who should "Call next" pick first? → A: The owner chooses the rule, as a clinic default and per doctor: "first due, first served" (the default), "booked patients first once their time comes", or "booked patients always first".
- Q: How should the owner set aside room for walk-ins on a doctor who takes both bookings and walk-ins? → A: Nothing is reserved. No fixed number of places and no share of time: the receptionist decides each walk-in as it comes, helped by seeing how busy the doctor is.

## User Scenarios & Testing *(mandatory)*

The people in this slice are the **receptionist** (books, checks in, runs the queue) and the **clinic owner** (sets how each doctor takes patients, sees what happened). The doctor does not sign in; the receptionist acts for the doctor.

### User Story 1 - Book a patient at a fixed time (Priority: P1)

A patient calls or stands at the desk and asks for an appointment. The receptionist finds the patient by name, phone or number, or registers a new one on the spot. She picks the service (for example "Scaling"), and the system offers the doctors who give that service. She picks a doctor and a day, and sees the free times of that day: only inside the doctor's working hours for that branch, never overlapping another booking, each as long as the service takes. She picks a time and saves. The appointment appears on the calendar and on the patient's profile.

**Why this priority**: Booking is the most frequent call at reception and the core of this slice. Without it nothing else here has data to work on.

**Independent Test**: With one doctor whose hours were entered in slice 003, book three patients on one day, then check that each shows on the calendar at its time, that no free time overlaps them, and that the patient profile lists the upcoming appointment.

**Acceptance Scenarios**:

1. **Given** Dr. Hala works Monday 17:00–23:00 at the main branch and "Scaling" takes 45 minutes, **When** the receptionist books Scaling with Dr. Hala on Monday, **Then** she is offered 17:00, 17:45, 18:30 … and nothing that would end after 23:00.
2. **Given** 18:30 is already booked for 45 minutes, **When** she looks at Monday again, **Then** 18:30 is not offered and the times around it respect its length.
3. **Given** the phone number typed belongs to two family members, **When** she searches, **Then** she is asked "the same person or a family member?" and can choose or register a new one without leaving the booking.
4. **Given** a booking is saved, **When** she opens the patient's profile, **Then** the upcoming appointment shows with date, time, doctor, service and branch.
5. **Given** the clinic has more than one branch, **When** she books, **Then** only the doctor's hours at the chosen branch are offered, and the branch shows on the appointment.
6. **Given** a doctor has a dated schedule (for example Ramadan hours) for that day, **When** she books, **Then** the times come from the dated schedule, not the regular week.
7. **Given** the patient is coming back for a follow-up, **When** she books, **Then** she can mark it as a follow-up so it is visible on the calendar and on the patient's history.

---

### User Story 2 - Check in an arriving patient and give a ticket (Priority: P1)

A booked patient arrives. The receptionist finds them in "Today's arrivals" (or by search) and presses "Arrived". The patient enters that doctor's queue for today and gets a ticket number made of the PC's code and a running number (for example "A-12"). The screen shows the number large enough to tell the patient, and tells her the next step in one short line ("Ahmed is number A-12 with Dr. Hala — 3 before him").

**Why this priority**: Arrival is the second most frequent action at the desk and the start of the queue. It is half of the slice's "done" definition.

**Independent Test**: Book two patients, check them in, and check that each gets a different ticket number, that they appear in the doctor's queue in the right order, and that the next-step line is shown.

**Acceptance Scenarios**:

1. **Given** Ahmed is booked at 18:30 with Dr. Hala today, **When** the receptionist presses "Arrived", **Then** he gets a ticket number, his status becomes "Arrived", and he appears in Dr. Hala's queue.
2. **Given** two PCs check patients in at the same time while offline, **When** each gives a ticket, **Then** the two numbers are never the same (each carries its PC's code).
3. **Given** a booked patient arrives 40 minutes late and the clinic's lateness limit is 15 minutes, **When** she checks him in, **Then** he is placed after the patients already waiting, and the screen says so in plain words.
4. **Given** a patient arrives on the wrong day, **When** she searches today's arrivals, **Then** the patient is not listed, and from the patient's profile she can see the real date and move the booking to today if there is room.
5. **Given** check-in happened by mistake, **When** she undoes it within the same visit (before the patient is called), **Then** the patient leaves the queue and the ticket number is not given to anyone else.

---

### User Story 3 - Take a walk-in patient (Priority: P1)

A patient walks in without a booking. The receptionist picks the doctor and presses "Walk-in". The patient gets a ticket and joins that doctor's queue by arrival time. For a doctor who takes both bookings and walk-ins (the "mixed" way most Egyptian clinics work), nothing is reserved in advance: the receptionist decides each walk-in as it comes. To help her decide, the walk-in step shows how busy the doctor is right now: how many are waiting, the next free gap between bookings, and the patients still booked today.

**Why this priority**: Most clinics in Egypt mix booked and walk-in patients; the pilot dental clinic needs both from week one. Without walk-ins the queue does not match real life.

**Independent Test**: For a doctor set to "mixed" with three bookings tonight, add two walk-ins, and check that each gets a ticket in arrival order and that the walk-in step showed the waiting count and the next free gap.

**Acceptance Scenarios**:

1. **Given** Dr. Omar takes walk-ins only, **When** a patient walks in, **Then** they get a ticket straight away with no time to choose.
2. **Given** Dr. Hala is "mixed" with bookings at 18:30 and 19:15 and two patients waiting, **When** the receptionist starts a walk-in at 18:40, **Then** she sees "2 waiting · next free time 20:00 · 4 more booked tonight" and decides; the walk-in is added when she confirms.
3. **Given** a walk-in and a booked patient are both waiting, **When** the queue is ordered, **Then** they follow the doctor's queue rule, as described in User Story 4.
4. **Given** the walk-in is a new patient, **When** she adds them, **Then** she can register them with name and phone in the same step.
5. **Given** the owner set a maximum of 20 patients per period for Dr. Hala and 20 are booked or waiting, **When** the receptionist adds a walk-in, **Then** she is told the period is full and can add the patient only if the owner allowed going over.

---

### User Story 4 - Run the queue: call next, in the room, done (Priority: P1)

The receptionist opens the queue of a doctor (or of all doctors in the branch). She sees who is waiting, who was called, who is in the room and who is done today. "Call next" picks the right patient: urgent ones first, then the order the owner chose for that doctor. By default it is "first due, first served": a booked patient who came on time is due at the booked time, a walk-in or a late arrival is due when they arrived, and the order never reshuffles by itself. The owner can instead choose "booked patients first once their time comes" or "booked patients always first" (User Story 7). She marks "In the room" when the patient goes in and "Done" when they come out. The queue updates by itself on every PC at the desk.

**Why this priority**: Calling the next patient is the last part of the slice's "done" definition, and the moment where a calm waiting room is won or lost.

**Independent Test**: With four patients in a queue (one booked whose time has come, one booked for later, two walk-ins), press "Call next" four times and check the order each time; check that a second PC shows the same queue.

**Acceptance Scenarios**:

1. **Given** Dr. Hala uses "first due, first served" and at 18:35 the queue holds an urgent walk-in, a walk-in who arrived at 18:10 and a patient booked for 18:30 who came on time, **When** she presses "Call next" three times, **Then** the urgent patient is called first, then the 18:10 walk-in, then the 18:30 patient.
2. **Given** the same queue but Dr. Hala uses "booked patients first once their time comes", **When** she presses "Call next" three times at 18:35, **Then** the order is the urgent patient, the 18:30 patient, then the 18:10 walk-in.
3. **Given** Dr. Omar uses "booked patients always first" and a patient booked for 19:00 is already waiting at 18:35 with a walk-in who arrived at 18:10, **When** she presses "Call next", **Then** the booked patient is called before the walk-in.
4. **Given** a patient was called but did not answer, **When** she presses "Called again later", **Then** the patient goes back to waiting after the next person, and the move is recorded.
5. **Given** a patient left without being seen, **When** she marks "Left", **Then** they leave the queue and the day's counts show it.
6. **Given** the queue is open on two PCs, **When** one PC calls the next patient, **Then** the other shows the change within 5 seconds when online, and within one minute of reconnecting when not.
7. **Given** the doctor finishes, **When** she marks "Done", **Then** the appointment is completed and the patient leaves the active queue.

---

### User Story 5 - Move someone in the queue, with a reason (Priority: P2)

An elderly patient cannot wait long, or the doctor asks to see a child first. The receptionist moves the patient up or down. She must choose a reason from a short list (urgent case, elderly, child, doctor's request, came back from a test) or type one. The move is recorded with her name, the time and the reason. Marking a patient "urgent" puts them at the front with a visible mark.

**Why this priority**: Patients notice unfair order at once, and the owner needs to know why order changed. The standing contract requires every queue change to be recorded. It comes after the basic queue because the basic order must exist first.

**Independent Test**: Move one patient up two places with "Elderly", mark another urgent, then check the new order and that both moves are listed with name, time and reason.

**Acceptance Scenarios**:

1. **Given** five patients are waiting, **When** she moves the fourth to second place with the reason "Elderly", **Then** the order changes and the move is recorded with her name, time and reason.
2. **Given** she tries to move a patient without a reason, **When** she confirms, **Then** the move is not saved and she is told a reason is needed.
3. **Given** a patient is marked urgent, **When** the queue is shown, **Then** that patient is first and marked as urgent for everyone at the desk.
4. **Given** two PCs move different patients while offline, **When** they reconnect, **Then** both moves are kept and recorded, and the queue order on both PCs is the same.

---

### User Story 6 - See and change the day on the calendar (Priority: P2)

The receptionist and the owner see a day calendar: one column per doctor, filtered by branch and specialty, each appointment coloured by its status. She can move an appointment to another time or another doctor who gives the service (drag it, or use "Change time"), cancel it with a reason, or mark a patient who did not come as "Didn't come". She can switch days and see the week of one doctor.

**Why this priority**: The calendar answers "how full is today, who is free" at a glance and is where changes happen. Booking (Story 1) works without it, so it follows the P1 stories.

**Independent Test**: Book appointments for two doctors on one day, move one to another time, cancel one with a reason, mark one "Didn't come", and check the calendar, the patient's history and the day's counts.

**Acceptance Scenarios**:

1. **Given** a day with appointments for three doctors, **When** she opens the calendar for that branch, **Then** she sees one column per doctor, each appointment at its time, coloured by status, with a legend.
2. **Given** she drags an appointment to a free time of the same doctor, **When** she drops it, **Then** it moves, and the move is recorded on the patient's history.
3. **Given** she drops it on a time that is not free or outside the doctor's hours, **When** she drops it, **Then** it does not move and she is told why in plain words.
4. **Given** she cancels an appointment, **When** she confirms, **Then** she must choose a reason (patient called, doctor away, booked by mistake, or her own words), and the time becomes free.
5. **Given** a booked patient is past their time plus the clinic's no-show limit, **When** she looks at the day, **Then** the appointment is flagged "Late", and she can mark it "Didn't come" in one action; at the end of the day the remaining late ones are offered to her to mark together.

---

### User Story 7 - Set how each doctor takes patients, and the clinic's own rules (Priority: P2)

The owner chooses, for each doctor, how they take patients: by fixed time, walk-in only, or mixed (bookings and walk-ins, with no time reserved for walk-ins), and in which order the waiting patients are called (first due, first served; booked patients first once their time comes; or booked patients always first). She can also set the most patients per period, whether going over that is allowed, how many minutes late counts as "didn't come", and how many days after a visit a return counts as a follow-up. Clinics start with sensible defaults so nothing has to be set before the first booking.

The owner also sets the clinic's own rules, because clinics in Egypt and in the Gulf work differently: the country (which suggests the time zone, the first day of the week, the phone number format and the currency), a 12-hour or 24-hour clock, the clinic-wide defaults for new doctors, and the lists of reasons the receptionist picks from when she moves or cancels a patient.

**Why this priority**: The queue order and the free times depend on these settings, but defaults let the P1 stories work first. The owner tunes them in the first week.

**Independent Test**: Switch a doctor from "fixed time" to "mixed" and set a maximum of 10 per period, and check that walk-ins are now accepted and that the eleventh patient of a period is refused unless going over is allowed.

**Acceptance Scenarios**:

1. **Given** a new clinic, **When** a doctor is added, **Then** the doctor takes patients by fixed time with the service lengths, no maximum and a 15-minute lateness limit, without the owner setting anything.
2. **Given** the owner sets Dr. Hala to "mixed", **When** the receptionist books tonight, **Then** every free time can be booked ahead, and walk-ins can also be added for Dr. Hala.
3. **Given** a doctor has a maximum of 20 patients per period, **When** the 20th is booked or walked in, **Then** further patients are refused with a clear message unless the owner allowed going over.
4. **Given** the receptionist is not the owner, **When** she opens these settings, **Then** she can read them but not change them.
5. **Given** a setting changes, **When** it is saved, **Then** existing appointments keep their times; only new bookings follow the new setting.
6. **Given** a new clinic in Saudi Arabia, **When** the owner picks the country, **Then** the time zone, the first day of the week, the currency and the phone format follow it, and she can still change each one.
7. **Given** the clinic is in Saudi Arabia, **When** the receptionist types a patient's phone as 0501234567, **Then** it is accepted as a Saudi number; in an Egyptian clinic 01012345678 is accepted as an Egyptian one.
8. **Given** the owner chooses a 24-hour clock, **When** anyone opens the calendar, the queue or a booking, **Then** every time shows as 18:30 rather than 6:30 pm.
9. **Given** the owner adds "Came for results" to the reasons for moving a patient and hides "Child", **When** the receptionist moves a patient, **Then** she sees the clinic's list, in her language.
10. **Given** the owner changes the clinic-wide defaults, **When** she chooses "Apply to all doctors", **Then** every doctor's booking settings take the new values; otherwise only doctors added later do.

---

### User Story 8 - Confirm tomorrow's patients (Priority: P3)

Every afternoon the receptionist opens "Confirm tomorrow": a list of tomorrow's booked patients with their phone numbers. She calls each and marks "Confirmed", "No answer" or "Cancelled" (with a reason). Confirmed appointments show as confirmed on the calendar; cancelled ones free their time at once.

**Why this priority**: Empty chairs are lost income, and WhatsApp reminders only come in Phase 2. A call list is simple and works today, but booking and the queue matter first.

**Independent Test**: Book three patients for tomorrow, open the list, mark one of each outcome, and check the calendar and the freed time.

**Acceptance Scenarios**:

1. **Given** five patients are booked for tomorrow, **When** she opens "Confirm tomorrow", **Then** she sees the five with time, doctor and phone, the ones not yet called first.
2. **Given** she marks one "Cancelled — patient can't come", **When** she saves, **Then** the appointment is cancelled with that reason and its time is free for booking.
3. **Given** she marks "No answer", **When** she opens the list later, **Then** the patient is still there, marked "No answer" with the time of the call.

---

### User Story 9 - Two PCs booked the same time while offline (Priority: P3)

Two receptionists at different PCs book the same doctor at the same time while the internet is down. When the PCs reconnect, both appointments are kept. Both show on the calendar with a clear "Time clash" mark and a line saying who booked each and when. The receptionist moves one of them, and the mark goes away.

**Why this priority**: It is rare, but when it happens two patients arrive for one chair. The clinic must see it before the patients do. Full conflict handling for all booking methods comes in slice 010; this slice makes sure nothing is lost or hidden.

**Independent Test**: Put two PCs offline, book the same doctor at the same time on both, reconnect, and check that both PCs show the two appointments marked as a clash, then move one and check the mark clears on both.

**Acceptance Scenarios**:

1. **Given** two PCs booked Dr. Hala at 18:30 while offline, **When** they reconnect, **Then** both appointments exist, both are marked "Time clash", and the clash appears in the alerts list.
2. **Given** a clash is shown, **When** the receptionist moves one appointment to a free time, **Then** the mark disappears on both PCs.

---

### Edge Cases

- **A doctor has no working hours that day**: booking shows "Dr. Hala doesn't work on Friday" and offers the doctor's next working days; it never offers times outside the hours.
- **A service without a length**: the booking uses the doctor's default period length (set in Story 7), and the receptionist can change the end time.
- **A booking that crosses midnight** (a period that ends after midnight, entered in slice 003): times after midnight belong to that working period, and the appointment shows on the day the period started.
- **The PC's clock is wrong**: "today", lateness and the queue order use the clinic's own time zone and day; a PC whose clock is far off is warned (as in slice 002) and its tickets still never repeat.
- **A patient booked twice the same day with the same doctor**: the receptionist is warned "Ahmed already has 18:30 with Dr. Hala today" and can continue or open the existing one.
- **A doctor is turned off** ("no longer working") with future bookings: the doctor cannot get new bookings, and the owner sees the list of their future appointments to move (the full absence flow comes in slice 011).
- **A service is turned off** with future bookings: existing bookings stay; new bookings cannot pick it.
- **Ticket numbers on a new day** start again from 1 for each PC; numbers are never reused on the same day, even after a check-in is undone.
- **A patient checked in for two doctors on the same day** (for example a consultation then an X-ray): two tickets, one in each queue.
- **A walk-in when the doctor's period has ended**: the receptionist is told the doctor's hours are over and can still add the patient only if the owner allowed going over the limit.
- **Very busy day**: a doctor with 60 patients in one evening: the queue and the calendar stay readable and respond at once.
- **The internet drops in the middle of a busy evening**: nothing changes for the receptionist except the sync status.
- **Arabic and English**: names, times (12-hour with ص/م in Arabic), ticket numbers and all messages read correctly in both, right-to-left and left-to-right.

## Requirements *(mandatory)*

### Functional Requirements

**Booking**

- **FR-001**: Receptionists MUST be able to book an appointment by choosing a patient, a service, a doctor who gives that service, a branch, a day and a free time.
- **FR-002**: The system MUST offer only free times inside the doctor's working hours for that branch and day, taking dated schedules into account, and each time MUST be as long as the chosen service (or the doctor's default length when the service has none).
- **FR-003**: The system MUST NOT let one PC save two overlapping appointments for the same doctor, except when the doctor's settings allow going over.
- **FR-004**: The patient search inside booking MUST find patients by name, phone or patient number, ask "same person or family member" when a phone is shared, and allow registering a new patient without leaving the booking.
- **FR-005**: Each appointment MUST record its patient, doctor, service, branch, date, start and end time, kind (new, follow-up, walk-in, urgent), how it was made (at the desk or by phone), notes, and who made it and when.
- **FR-006**: The system MUST offer the patient's previous doctor first when booking a follow-up, and mark the appointment as a follow-up when the owner's follow-up window applies.
- **FR-007**: The system MUST warn, without blocking, when the same patient already has an appointment with the same doctor on the same day.
- **FR-008**: A patient's profile MUST list their upcoming and past appointments with date, time, doctor, service, branch and status.

**Arrival, walk-ins and tickets**

- **FR-009**: Receptionists MUST be able to mark a booked patient as arrived from today's arrivals list or from search, in one action.
- **FR-010**: Receptionists MUST be able to add a walk-in patient for a chosen doctor in one action, registering a new patient in the same step when needed.
- **FR-011**: Every arrival and walk-in MUST receive a ticket number made of the PC's code and a running number for that PC and day (for example "A-12"); two PCs MUST never produce the same number for the same day, online or offline, and a number MUST never be given twice.
- **FR-012**: After an arrival, the system MUST show the ticket number large and one plain line with the next step (the doctor and how many patients are before this one).
- **FR-013**: A booked patient who arrives later than the clinic's lateness limit MUST be placed after the patients already waiting, and the receptionist MUST be told so.
- **FR-014**: For doctors who take walk-ins, the system MUST NOT reserve places or time for walk-ins. When the receptionist adds a walk-in, the system MUST show how busy the doctor is (the number waiting, the next free time between bookings today, and the number still booked today), and MUST tell her when the period's maximum (FR-029) is reached.
- **FR-015**: Receptionists MUST be able to undo an arrival while the patient has not been called; the ticket number is then retired, not reused.

**Running the queue**

- **FR-016**: Receptionists MUST be able to see the queue of one doctor or of all doctors in the branch, in four groups: waiting, called, in the room, done.
- **FR-017**: "Call next" MUST pick urgent patients first, then follow the doctor's queue rule, chosen by the owner (FR-029):
  - **first due, first served** (default): everyone by when they are due — a booked patient who arrived within the lateness limit is due at the booked time; a walk-in or a late arrival is due at the arrival time. The order MUST NOT change by itself as time passes.
  - **booked first once their time comes**: booked patients whose time has come, by booked time; then everyone else by when they are due. The order may change as booked times arrive, and the screen MUST show each patient's current place.
  - **booked always first**: every booked patient present, by booked time; then walk-ins and late arrivals by arrival.
  Equal times go to the earlier ticket. Manual moves (FR-020) override the rule for the patients moved.
- **FR-018**: Receptionists MUST be able to mark a called patient as in the room, done, called again later (goes back after the next patient), or left.
- **FR-019**: The queue MUST update by itself on every PC of the branch when another PC changes it, within 5 seconds when online and within one minute of reconnecting when offline.

**Moving and urgent**

- **FR-020**: Receptionists MUST be able to move a waiting patient up or down the queue only after choosing a reason from a short list (urgent case, elderly, child, doctor's request, came back from a test) or typing one.
- **FR-021**: Receptionists MUST be able to mark a patient urgent; urgent patients go to the front and are marked for everyone.
- **FR-022**: Every queue move, urgent mark, "called again later", undo of arrival, cancellation, time change and no-show mark MUST be recorded with who, when and why, and MUST be visible to the owner.
- **FR-023**: When two PCs change the queue while offline, both changes MUST be kept and recorded, and both PCs MUST end with the same order.

**Calendar and changes**

- **FR-024**: The system MUST show a day calendar with one column per doctor, filtered by branch and specialty, with each appointment at its time and coloured by status, and a week view of one doctor.
- **FR-025**: Receptionists MUST be able to move an appointment to another free time or another doctor who gives the service, by dragging or by "Change time"; moves outside working hours or onto a booked time MUST be refused with a plain reason.
- **FR-026**: Receptionists MUST be able to cancel an appointment only with a reason from a short list or their own words; the time becomes free at once.
- **FR-027**: Appointments past their time plus the lateness limit MUST be flagged "Late"; receptionists MUST be able to mark them "Didn't come" one by one, and MUST be offered the remaining late ones together at the end of the day.
- **FR-028**: Appointment statuses MUST be: booked, confirmed, arrived, in the room, done, didn't come, cancelled. Every status change MUST move forward in the visit's life, except the recorded undo of an arrival (FR-015) and "called again later" (FR-018).

**Doctor booking settings**

- **FR-029**: The owner MUST be able to set, per doctor: how they take patients (fixed time, walk-in only, or mixed), the queue rule (FR-017), the default appointment length, the maximum patients per period, whether going over is allowed, the lateness limit in minutes, and the follow-up window in days.
- **FR-030**: A new doctor MUST start with the clinic's defaults, which start as: fixed time, "first due, first served", service lengths, 30-minute default length, no maximum, going over not allowed, 15-minute lateness limit, follow-up window 14 days — so booking works before anything is set.
- **FR-031**: Only the owner MUST be able to change these settings; receptionists MUST be able to read them. A change MUST apply to new bookings only.

**Clinic rules (owner)**

- **FR-040**: The owner MUST be able to set the clinic's country. The country MUST suggest the time zone, the first day of the week, the phone number format and the currency, and each of these MUST stay changeable by the owner. At least Egypt, Saudi Arabia, the United Arab Emirates, Kuwait, Qatar, Bahrain and Oman MUST be offered. The currency MUST only be changeable while the clinic has no prices and no money recorded.
- **FR-041**: The owner MUST be able to choose a 12-hour or a 24-hour clock for the whole clinic.
- **FR-042**: The owner MUST be able to set clinic-wide defaults for the booking settings of FR-029 and apply them to all doctors at once or only to doctors added later.
- **FR-043**: The owner MUST be able to add, rename, reorder and hide the reasons offered for moving a patient in the queue and for cancelling an appointment. The starting lists MUST come in Arabic and English; a reason the owner adds MUST be entered in each language the clinic uses.
- **FR-044**: A phone number typed without a country code MUST be read in the format of the clinic's country.

**Confirm tomorrow**

- **FR-032**: Receptionists MUST be able to open a list of the next working day's booked patients with time, doctor and phone, uncalled ones first, and mark each as confirmed, no answer (with the call time), or cancelled (with a reason).

**Time clash after offline work**

- **FR-033**: When appointments made on different PCs overlap for the same doctor after sync, the system MUST keep both, mark both "Time clash" on every PC, add an item to the alerts list, and clear the mark on every PC as soon as one of them is moved or cancelled.

**Across the slice**

- **FR-034**: All booking, arrival and queue work MUST work fully without internet, and MUST reach the other PCs and the server when the connection returns.
- **FR-035**: Every booking, arrival, call, completion, cancellation and no-show MUST add a row to the patient's history of events, so the later marketing phase starts with real history.
- **FR-036**: Times, dates and ticket numbers MUST be shown in the clinic's time zone and day, in the language of the screen (12-hour clock with ص/م in Arabic).
- **FR-037**: Booking, arrival, walk-in and "call next" MUST be the largest actions on their screens, each with a keyboard shortcut, and every screen MUST be usable without a mouse.
- **FR-038**: Every visible word MUST come from the approved glossary in Arabic and English, and every screen MUST work right-to-left and left-to-right.
- **FR-039**: A receptionist and an owner MUST see only their own clinic's appointments and queues; a receptionist MUST see the branches her role allows.

### Key Entities

- **Clinic rules**: country, time zone, first day of the week, clock (12 or 24 hours), currency, the clinic-wide booking defaults, and the reason lists for moves and cancellations. One set per clinic, owned by the owner.
- **Booking settings (per doctor)**: how the doctor takes patients (fixed time, walk-in only, mixed), the queue rule, default length, maximum per period, going over allowed, lateness limit, follow-up window. Belongs to one doctor; defaults apply until set.
- **Appointment**: one patient's planned or walk-in visit with one doctor at one branch on one day: service, start and end time (none for walk-in only), kind, how it was made, status, cancel reason, notes, the clash mark, who made it and when. Belongs to a patient, a doctor and a branch.
- **Queue ticket**: a patient's place in one doctor's queue on one day: ticket number (PC code and running number), arrival time, urgent mark, position, called, in-room and done times, status (waiting, called, in the room, done, left). Belongs to one appointment.
- **Queue move**: one recorded change of a ticket's place: from where to where, reason chosen or typed, who and when.
- **Confirmation call**: one call made from "Confirm tomorrow": the appointment, the outcome (confirmed, no answer, cancelled), who and when.
- **Recorded action**: who did a sensitive action (move, urgent, undo, cancel, time change, no-show), when and why. Shown to the owner.
- **History event**: one entry in a patient's history for each booking, arrival, call, completion, cancellation and no-show.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A receptionist books a known patient at a fixed time in under 30 seconds, and a new patient (registered in the same step) in under 60 seconds.
- **SC-002**: Checking in a booked patient and telling them their ticket number takes under 10 seconds from the moment they give their name.
- **SC-003**: A person who has never used the system books, checks in and calls one patient without help on the first try (the reception acceptance test).
- **SC-004**: "Call next" picks the patient the clinic's rule says is next in 100 % of a 30-case test day mixing booked, late, walk-in and urgent patients.
- **SC-005**: In a full evening (one doctor, 60 patients in the queue, 6 doctors on the calendar) every booking, arrival, call and move shows its result on screen in under 1 second.
- **SC-006**: Two PCs working offline for a whole evening produce no repeated ticket number, and after reconnecting both show the same queue order and the same appointments within one minute.
- **SC-007**: 100 % of queue moves, urgent marks, cancellations, time changes and no-shows are listed with who, when and why.
- **SC-008**: 100 % of time clashes made by two offline PCs are visible on both PCs after reconnecting; none are lost.
- **SC-009**: The pilot dental clinic runs a full week of bookings and walk-ins on the system instead of its paper book, without going back to paper.
- **SC-010**: Within four weeks of using "Confirm tomorrow", the pilot clinic's share of booked patients who did not come is lower than in the four weeks before (measured from the paper book, then from the system).

## Assumptions

- **Two booking methods in this slice**: fixed time and walk-in, and their mix. "Book a period, first come first served" and "booking order" come in slice 010, as decided for the first version ("1A uses two booking methods only").
- **Two roles**: owner and receptionist, as set in slice 002. Approval of queue moves by a second person comes with the role editor in slice 007; in this slice a reason is required, not an approval.
- **Doctors do not sign in**; the receptionist marks "in the room" and "done" for them.
- **Working hours, services and their lengths, doctors and branches** come from slice 003; this slice does not change them.
- **Payment is not part of arrival in this slice.** Collecting the consultation fee at arrival, deposits, and the free or reduced follow-up price come with the visit and invoice in slice 005. The follow-up mark made here is what slice 005 will price.
- **The Today screen and the full guided steps** come in slice 006. This slice shows the next step in one line after each action, as the standing contract asks.
- **Doctor absence** (moving or cancelling all of a doctor's bookings for a day, with a call list) comes in slice 011. This slice only lists a turned-off doctor's future bookings.
- **Full conflict handling** for all booking methods comes in slice 010. This slice keeps clashing bookings, marks them and alerts reception.
- **No printed tickets yet.** Ticket numbers are shown on screen and said out loud; printing tickets and receipts is in the backlog ("after 1B").
- **No messages to patients.** Reminders and confirmations by WhatsApp are Phase 2; this slice gives reception a call list instead.
- **No online booking by patients.** Booking from a landing page or WhatsApp comes in Phase 2; the "how it was made" field already allows for it.
- **No waiting-room display screen.** A TV screen showing the called number goes to the backlog.
- **Defaults** (FR-030) are reasonable for an Egyptian clinic and are confirmed with the pilot dental clinic in its first week.
- **"Today" and lateness** use the clinic's time zone and the day it sets, as in slice 003.
- **Digits** stay Western (0–9) in both languages, as the design system decided; a choice of Arabic-Indic digits is not a clinic setting in this slice.
- **Gulf specifics left for later**: value-added tax on invoices (slice 005), Hijri dates beside Gregorian ones, and a Gulf Arabic wording of the interface (one more translation file) are in the backlog.
