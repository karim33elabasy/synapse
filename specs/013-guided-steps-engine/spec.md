# Feature Specification: Guided Steps Engine

**Feature Branch**: `013-guided-steps-engine`

**Created**: 2026-11-19

**Status**: Draft

**Input**: User description: "013"

## Sources

- **Master Plan §12, slice 013.** "Guided steps engine: steps as data, all flows in 7.2, hints, help mode. Done when a
  new receptionist completes a full day using only the guided steps." This is the last slice of Release 1A+.
- **Master Plan §7.2, the reception colleague.** It is a panel of guided steps that watches what is happening and
  says the next thing to do. Each step is a short sentence with one button and a tick when done. The section lists
  six situations:

  | Situation | Steps it shows |
  |---|---|
  | A patient arrives | Confirm the phone number · Collect the fee (amount shown) · Patient is number 5 for Dr Ahmed |
  | A patient leaves the doctor | Enter what the doctor wrote on the slip · Collect the rest (amount shown) · Book the next visit? |
  | A doctor will be absent | 8 patients are affected · For each: move, replace doctor or cancel · Call these patients (list) |
  | Start of day | Open the cash day · Count the drawer · 3 patients to call from yesterday |
  | End of day | 2 patients still waiting · Count the drawer · Close the day |
  | Something needs attention | A booking clash to fix · A discount waiting for approval · This PC has been offline for 2 hours |

  §7.2 also says:
  - steps are defined as data (trigger, text key, action, done condition), so new flows are added without new screens;
  - every label has a "What is this?" hint, and a Help switch turns on fuller explanations for new staff;
  - mistakes are prevented, not explained afterwards: the Save button says what is missing in plain words.
- **Master Plan §2, principle 5.** The system behaves like a helpful colleague.
- **Decision log, risk "reception staff do not adopt it".** The answer to that risk is guided steps, plus our team
  sitting with the clinic in the first week.

## Baseline: what the app already does

| Already in the app | Gap this slice closes |
|---|---|
| **Slice 006.** A colleague panel on the desk with four fixed flows: patient arrived, patient left the doctor, start of day, end of day. The steps are hard-written in code, and ticks are kept on the PC. | The steps are code, not data. A new flow needs new code. There is no "doctor absent" flow and no "needs attention" flow in the panel. |
| **Slice 010.** A "Do now" list on the desk with 17 item kinds: doctor ready, to pay, long wait, conflict, approval, absence decisions and calls, tasks, cash not opened, and others. Each item has one button. | "Do now" and the colleague are two separate lists that sometimes say the same thing. Neither explains itself for a new person. |
| **Slice 011.** A doctor-absence screen with a decision for each patient and a call list. | It is reached from "Do now" only; there is no step-by-step walk through it. |
| **Slice 012.** A practice run with six fixed hint steps. It says the guided steps engine of slice 013 replaces them. | The six steps are hard-written. |
| An info icon ("What is this?") on many settings and setup fields. | There is no Help switch, and hints are missing on most daily screens (desk, booking, check-in, collect, queue, cash day). |
| Save buttons on most forms are disabled until the form is valid. | Several of them do not say what is missing. |

## Clarifications

### Session 2026-11-19

The owner said to decide what is right for polyclinics in Egypt and the Gulf, so these were decided without
questions. They follow earlier slices' choices:

- **Q: Can a clinic write its own flows?** → A: Not in this slice. Flows ship with the app as data. The owner can turn
  each flow, and each optional step inside it, on or off for the clinic and change a few numbers, for example the
  minutes before a long wait is flagged. Writing new flows by hand is in the backlog.
- **Q: Do "Do now" and the colleague stay two lists?** → A: They become one list on the desk, called "Next steps". A
  single item stays one line. A situation with several steps (a patient arrives, a doctor is absent, start of day)
  becomes one card with its steps. Nothing that "Do now" shows today is lost.
- **Q: Who sees which steps?** → A: Each member sees only the steps for work their role allows and for their own
  branches. A step they cannot do is shown greyed with "Ask {role}" only when nobody else on duty could do it. It
  never blocks the flow.
- **Q: Where is the Help switch kept?** → A: Per member, so it follows them to any PC (like their language). It is on
  for a new member until they turn it off, and it turns off by itself after their first 10 working days unless they
  turned it on again.
- **Q: Are ticks shared between PCs?** → A: A step whose done condition comes from the clinic's data (fee collected,
  visit recorded, day opened) is done on every PC as soon as the data syncs. A step that can only be ticked by hand
  ("Confirm the phone number") is kept with the visit, so the PC across the desk sees it too.
- **Q: What about clinic kinds?** → A: Steps read the clinic's own settings (slice 012), so a dental clinic is not
  asked for a fee at arrival, a clinic with a cashier sends "Collect" to the cashier PC, and a charity clinic has no
  "Book the next visit" step.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A patient's visit, step by step (Priority: P1)

A receptionist sees one card per patient who needs something from her. "Ahmed Mahmoud arrived · Confirm the phone
number · Collect the 300 fee · He is number 5 for Dr Hany". Each step has one button that does it. The step ticks by
itself when the data shows it is done. When the patient leaves the doctor, a new card says "Enter what the doctor
wrote · Collect the rest (150) · Book the next visit?". The card goes away when every step is done or skipped.

**Why this priority**: This is most of a receptionist's day. A new receptionist who follows these cards does the
visit right without being told.

**Independent Test**: A person who has never used the app checks in, collects and checks out three patients using
only the cards. They finish with no wrong amount and no step missed.

**Acceptance Scenarios**:

1. **Given** a patient with a booking arrives at a clinic that takes the fee on arrival, **When** the receptionist
   marks the arrival, **Then** a card appears with the steps phone, fee (with the amount) and queue position, in that
   order. Pressing "Collect" opens the collect screen with the amount filled in.
2. **Given** a dental clinic that takes the fee at the visit, **When** a patient arrives, **Then** the card has no fee
   step.
3. **Given** a clinic with a cashier, **When** a patient arrives, **Then** the reception PC shows "Send to the cashier
   (300)", and the cashier PC shows "Collect 300 from Ahmed Mahmoud".
4. **Given** the fee was collected on another PC, **When** that payment syncs, **Then** the fee step is ticked on
   every PC within the sync time and the card moves to the next step.
5. **Given** a patient left the doctor with two services recorded, **When** the doctor marks the visit ready, **Then**
   a "Patient left" card shows the rest to collect. If the clinic gives a free follow-up, the card offers "Book the
   follow-up (free until {date})".
6. **Given** the receptionist presses "Skip" on an optional step, **When** she skips, **Then** it is marked skipped
   with who and when, and the card goes on. Required money steps cannot be skipped. They can only be sent to someone
   else.

---

### User Story 2 - Start and end of the day (Priority: P1)

When the first member signs in on a PC with no open cash day, a "Start of day" card says "Open the cash day · Count
the drawer · 3 patients to call from yesterday · 2 bookings to confirm for today". At closing time an "End of day"
card says "2 patients still waiting · 1 visit not collected · Count the drawer · Close the day".

**Why this priority**: Without a correct start and end, the cash day and the next day's calls go wrong. A new
receptionist does not know this order.

**Independent Test**: A new receptionist opens the day, works, and closes the day using only the two cards. The
expected cash equals the counted cash, or the difference is recorded with a reason.

**Acceptance Scenarios**:

1. **Given** a PC with no open cash day, **When** a member who may open the cash day signs in, **Then** the Start of
   day card is the first card. "Open the cash day" opens the open-day screen.
2. **Given** a member who may not open the cash day, **When** she signs in, **Then** the step reads "Ask {role} to
   open the cash day" and her other steps (calls, confirmations) still show.
3. **Given** the clinic's closing hour is 30 minutes away (from the doctors' last periods, or a closing time the owner
   set), **When** that time comes, **Then** the End of day card appears with what is still open.
4. **Given** one patient is still waiting at close, **When** the receptionist presses "Close the day", **Then** the
   app says plainly that the patient is still waiting and offers "Move to tomorrow", "Mark not seen" or "Close
   anyway". It does not refuse.

---

### User Story 3 - Doctor absent, walked through (Priority: P2)

When a doctor is marked absent, a card says "Dr Mona is absent today · 8 patients are affected · Decide for each ·
Call these patients". "Decide for each" opens the slice 011 decisions one patient at a time, with progress. The call
step lists the patients to call with their phone numbers, and ticks each one as the call is logged.

**Why this priority**: This happens a few times a month and is where patients get angry. It is already built, but it
is hard to find and easy to leave half done.

**Independent Test**: A doctor with eight bookings is marked absent. A new receptionist reaches "every patient
decided and called" from the card alone.

**Acceptance Scenarios**:

1. **Given** a doctor marked absent with eight bookings, **When** the desk opens, **Then** one card shows the count,
   and its progress reads "0 of 8 decided".
2. **Given** five patients are decided on PC 1, **When** PC 2 opens the card, **Then** it reads "5 of 8 decided".
3. **Given** every patient is decided and called, **When** the last call is logged, **Then** the card closes by
   itself.

---

### User Story 4 - Something needs attention (Priority: P2)

Things that are not part of a visit appear as single-line steps in the same list, most urgent first: a booking clash,
a discount waiting for approval, a change the server set aside, this PC offline for 2 hours, a licence about to
expire, a task given to this member.

**Why this priority**: These are already shown in different places (the Do now list, the sync status, the licence
strip, the alerts). One list ordered by urgency means a new person misses nothing.

**Independent Test**: Make each of the six situations happen on a test clinic. Each appears once in "Next steps", in
the right order, and its button opens the right screen.

**Acceptance Scenarios**:

1. **Given** a booking clash and a long wait at the same time, **When** the desk opens, **Then** the clash is above
   the long wait.
2. **Given** this PC has not reached the server for 2 hours, **When** the time passes, **Then** a step "This PC has
   been offline for 2 hours · Check the internet" appears. It clears itself when sync works again.
3. **Given** every item kind that "Do now" shows today, **When** the same situation happens, **Then** it appears in
   "Next steps" with the same button.

---

### User Story 5 - "What is this?" and the Help switch (Priority: P2)

Every field and button on the daily screens (desk, new patient, booking, check-in, collect, queue, visit, cash day,
next steps) has a small "What is this?" hint. The Help switch, in the member's own panel and on the desk header,
makes each step and each screen show a fuller line under its title. Examples: "The fee is what the patient pays
before seeing the doctor. Your clinic takes it on arrival." "Count the drawer means counting the cash in the drawer
now, before the day starts."

**Why this priority**: The Master Plan's done-when is "a new receptionist completes a full day using only the guided
steps". Short steps are not enough for someone on their first day.

**Independent Test**: A new member signs in. Help is on. Every step and every field on the daily screens shows its
explanation. She turns Help off on PC 1 and signs in on PC 2: it is off there too.

**Acceptance Scenarios**:

1. **Given** a new member signing in for the first time, **When** the desk opens, **Then** Help is on, and each step
   has a second line explaining it.
2. **Given** Help is off, **When** she taps the "What is this?" icon on a field, **Then** the explanation shows for
   that field only.
3. **Given** a member who has worked 10 days with Help on, **When** she signs in on the 11th, **Then** Help is off,
   and a one-time note says how to turn it back on.
4. **Given** any form on the daily screens with a missing required field, **When** she looks at the Save button,
   **Then** the button names the missing field ("Add the phone number to save").

---

### User Story 6 - The owner shapes the steps for the clinic (Priority: P3)

In Settings, a "Guided steps" page lists each flow with its steps, in plain words. The owner turns a flow or an
optional step on or off ("We do not book follow-ups at the desk"). They also set a few numbers: minutes before "long
wait", minutes before closing for the End of day card, and hours offline before the PC warns. The page shows what a
card will look like for this clinic.

**Why this priority**: Egyptian and Gulf polyclinics differ (cashier or not, fee on arrival or at the visit, follow-ups
or not). Most of this is already read from the clinic's settings. This page covers what is left.

**Independent Test**: The owner turns off "Book the next visit". The Patient left card no longer shows it on any PC
after sync.

**Acceptance Scenarios**:

1. **Given** the owner turns off the "Confirm the phone number" step, **When** a patient arrives, **Then** the card
   starts at the fee step on every PC.
2. **Given** a required step (collect money, close the day), **When** the owner opens it, **Then** it shows as always
   on, with a line saying why.
3. **Given** a member without permission to change clinic settings, **When** she opens Settings, **Then** the page
   is read-only or hidden.

---

### User Story 7 - The practice run uses the engine (Priority: P3)

The six practice steps of slice 012 (register, book, check in, call, record the visit, collect) become a flow like the
others. They show in "Next steps" during practice, and they are ticked by the same done conditions.

**Why this priority**: One way of guiding, not two. It also proves a new flow can be added as data.

**Independent Test**: Start practice from the setup guide. The six steps appear as a card in "Next steps", tick as
the pretend patient moves on, and the card offers "Start for real" when done.

**Acceptance Scenarios**:

1. **Given** practice has started, **When** the desk opens, **Then** a "Practice" card is first, with six steps, and
   no other card refers to real patients.
2. **Given** the pretend patient is checked in, **When** the arrival is saved, **Then** the check-in step ticks.

---

### Edge Cases

- **Two receptionists press the same step's button at once** (both open "Collect" for the same patient). The second
  one sees that the fee is already collected before saving and is told so. The step does not cause a double payment.
- **A patient arrives with no booking (walk-in).** The arrival card is the same, without a booking number.
- **A patient leaves without paying.** The "Collect the rest" step stays on the card until the end of the day. It then
  moves to the End of day card as "1 visit not collected", and the next day's Start of day card as "1 balance to
  follow up".
- **A step's data is removed** (the booking is cancelled after arrival). The card closes and keeps a one-line note for
  10 minutes: "Card closed: the booking was cancelled".
- **Hundreds of steps in a busy evening.** "Next steps" shows the 30 most urgent and a count of the rest. Long-wait
  steps for the same doctor are grouped into one line.
- **An app version with an older flow set syncs with a newer one.** A PC shows only steps its version knows. A step
  done on a newer PC still counts as done on the older one, because done comes from data.
- **The member changes branch on the same PC.** Steps change to the new branch at once.
- **Offline.** Every step, hint and the Help switch work offline. The Help switch change is sent when the PC is back
  online. The owner's settings page needs the internet to save, like other clinic settings, and says so.
- **Arabic and English, male and female address.** Every step text and hint exists in Egyptian Arabic (female and
  male address), Gulf Arabic, Modern Standard Arabic and English.

## Requirements *(mandatory)*

### Functional Requirements

**Steps as data**

- **FR-001**: Each flow MUST be described as data, with:
  - its trigger (what makes it appear);
  - its title;
  - its steps, in order.
- **FR-002**: Each step MUST have:
  - a text key;
  - the values shown in the text (amount, name, number);
  - an action (the screen its button opens, with what to fill in);
  - a done condition read from the clinic's data, or "ticked by hand";
  - whether it is required or optional;
  - the permission its action needs;
  - a "What is this?" hint key.
- **FR-003**: The flows MUST ship with the app as a versioned definition. A new flow, or a new step in an existing flow,
  MUST be addable by changing that definition and its texts only, with no new screen.
- **FR-004**: A step MUST tick by itself as soon as its done condition holds in the local data, whether the change
  came from this PC or from sync.
- **FR-005**: A step ticked by hand, or skipped, MUST be saved with the record it belongs to (visit, cash day,
  absence), with who and when. It MUST sync, so every PC sees the same state.

**Flows**

- **FR-006**: The app MUST ship these flows:
  - patient arrived;
  - patient left the doctor;
  - doctor absent;
  - start of day;
  - end of day;
  - needs attention (single-line items);
  - practice run.
- **FR-007**: The flows MUST read the clinic's own settings to choose their steps:
  - when the fee is due (on arrival or at the visit);
  - who collects (reception or a cashier);
  - follow-up rules (free, paid or none);
  - work mode (reception records the visit, or the doctor does);
  - booking style.
  For example, a clinic that takes the fee at the visit MUST NOT show a fee step at arrival.
- **FR-008**: Every item kind that the desk's "Do now" list shows today MUST appear in "Next steps" with the same
  button, so nothing is lost when the two lists are joined.
- **FR-009**: "Needs attention" MUST also include:
  - "This PC has been offline for {n} hours" (the hours set by the owner, default 2);
  - a change the server set aside;
  - a licence that expires within 7 days, for members who manage the licence.

**Who sees what**

- **FR-010**: A member MUST see only steps for their own branches, and for work their role allows.
- **FR-011**: When a step's action needs a permission the member lacks, the step MUST read "Ask {role}" and stay
  greyed. It MUST NOT block the next steps.
- **FR-012**: In a clinic with a cashier, money steps MUST show on PCs used by members who can collect. Reception PCs
  MUST show "Send to the cashier" instead.

**The list**

- **FR-013**: The desk MUST show one list, "Next steps", that replaces the separate colleague panel and "Do now" list.
- **FR-014**: The list MUST be ordered by urgency first and then by time. Urgency goes, from most to least urgent:
  1. money and clashes;
  2. patients waiting;
  3. calls;
  4. tasks;
  5. information.
- **FR-015**: A flow MUST show as one card with its steps and a progress line, for example "2 of 3". A single-line
  item MUST show as one line.
- **FR-016**: Each step MUST have one main button that does it. Optional steps MUST also have "Skip". Required money
  steps (collect, give back, close the day) MUST NOT be skippable.
- **FR-017**: Under load, the list MUST show the 30 most urgent items and a count of the rest. Long-wait items for the
  same doctor MUST be grouped into one line.
- **FR-018**: Keyboard: the first step MUST be reachable without the mouse, and Enter MUST press the focused step's
  button.

**Hints and Help**

- **FR-019**: Every field, button and step on the daily screens MUST have a "What is this?" hint in plain words. The
  daily screens are:
  - desk;
  - new patient;
  - booking;
  - check-in;
  - collect;
  - queue;
  - visit;
  - cash day;
  - next steps.
- **FR-020**: A Help switch MUST be available in the member's own panel and on the desk header. When it is on:
  - every step shows a second explanatory line;
  - every screen in FR-019 shows a one-line explanation under its title.
- **FR-021**: The Help switch MUST be kept per member and follow them to any PC.
  - It is on for a new member.
  - It turns off by itself after the member's first 10 working days, unless the member turned it on again after day
    1. A one-time note then says how to turn it back on.
- **FR-022**: On every form in the daily screens, a disabled Save button MUST name what is missing ("Add the phone
  number to save").

**Owner settings**

- **FR-023**: A "Guided steps" settings page MUST let a member with clinic-settings permission:
  - turn each flow and each optional step on or off;
  - set the long-wait minutes;
  - set the minutes before closing for the End of day card;
  - set the offline hours before the PC warns.
- **FR-024**: Required steps MUST show as always on, with a short reason.
- **FR-025**: The settings page MUST show a preview card for this clinic.
- **FR-026**: These settings MUST be clinic-wide and synced. They MUST be checked again on the server, like other
  clinic rules.

**Offline and safety**

- **FR-027**: Every flow, step, hint and the Help switch MUST work with no internet. Only saving the owner's settings
  needs the internet, and the page says so.
- **FR-028**: A step's action MUST NOT create a duplicate. If the work was already done on another PC, the screen
  MUST say so before saving.
- **FR-029**: Removing a step's data (a cancelled booking) MUST close its card and show a one-line note for 10
  minutes.
- **FR-030**: Every step text and hint MUST exist in:
  - Egyptian Arabic, female and male address;
  - Gulf Arabic;
  - Modern Standard Arabic;
  - English.

### Key Entities

- **Flow definition.** It ships with the app and has a version. It holds:
  - a key (`patient_arrived`, `patient_left`, `doctor_absent`, `day_start`, `day_end`, `attention`, `practice`);
  - its trigger;
  - its title key;
  - an ordered list of step definitions.
- **Step definition.** It holds:
  - a key and a text key with values;
  - an action and the permission it needs;
  - a done condition;
  - whether it is required or optional;
  - a hint key;
  - an urgency.
- **Step state.** A step ticked by hand or skipped: on which record, which step, ticked or skipped, who, when. It is
  synced. Steps done by data need no state row.
- **Guided steps settings (per clinic).** Flows and optional steps turned off, and the three numbers. They are part of
  the clinic's rules and synced.
- **Help preference (per member).** On or off, when it last changed, and when the member first signed in (for the 10
  working days).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A receptionist who has never used the app completes a full clinic day using only "Next steps" and
  hints, with no help from a person. The day has at least 15 patients, two walk-ins, one absence and the cash day
  opened and closed. Pass mark: at least 4 of 5 test receptionists.
- **SC-002**: In that day, 0 money mistakes (wrong amount, missed payment) and 0 patients left without a visit
  record.
- **SC-003**: A step ticks on every PC within 10 seconds of the data syncing, and within 1 second on the PC where the
  work was done.
- **SC-004**: 100% of the item kinds shown by "Do now" before this slice appear in "Next steps" with the same button.
- **SC-005**: 100% of fields, buttons and steps on the daily screens have a hint, in all five language variants.
- **SC-006**: A new flow or step is added by changing only the definition and its texts. The practice run is moved to
  the engine this way.
- **SC-007**: "Next steps" opens in under 300 ms with 200 open items on a pilot PC, and stays responsive while items
  change.
- **SC-008**: Every flow works for each clinic kind of slice 012 (solo, polyclinic, dental, sessions, with cashier,
  charity) without showing a step that does not apply to that kind.

## Assumptions

- **Clinic settings.** The clinic's settings from slices 004–012 (fee due, collector, follow-up, work mode, booking
  style, closing hour) are the source the flows read. No new clinic setting is added except those in FR-023.
- **Closing time.** "Closing time" for the End of day card is the end of the last doctor period of the day in the
  branch, unless the owner sets a fixed time.
- **Working days for Help.** A working day for the Help switch is a day the member signed in at least once.
- **Owner-written flows.** Owners writing their own flows, and per-branch flow settings, are out of scope and recorded
  in the backlog.
- **Notifications.** Operating-system notifications for steps are out of scope. Steps are in-app and synced, as the
  constitution requires.
- **The doctor's room screen.** It keeps its own simple layout. It shows only the steps for the doctor's own room
  (ready for next), not the reception list.
- **Data reused.** The slice 011 absence screens and the slice 006 cash day screens are reused as the actions. This
  slice adds the steps around them, not new versions of them.
