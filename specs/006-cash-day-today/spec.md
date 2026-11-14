# Feature Specification: Cash Day and Today Screen

**Feature Branch**: `claude/keen-cray-0nswum` (spec directory `006-cash-day-today`)

**Created**: 2026-11-14

**Status**: Draft

**Input**: User description: "let's start in the next spec depending on the docs files and the past specs fallbacks".
Read as the next slice of the Master Plan's build order, **006 Cash day and Today screen** ("Open, count, close
offline, transfers, late entries; Today screen with the five actions and the two fixed guided flows. Done when:
the day's expected cash equals the sum of its rows; a new receptionist completes a visit from the Today screen"),
plus the items slice 005 left for later (`specs/005-visit-invoice-collection/notes.md`, `docs/backlog.md`): the
clinic logo on receipts, the "patient owes" reminder in the history, and a way to manage the diagnosis list.

## Why this slice

Slice 005 lets reception take money, but nothing yet tells the owner how much cash should be in the drawer
tonight, or catches the difference when it is not. And a new receptionist still has to know where every screen
is. This slice closes both gaps: a **cash day** per drawer (open with a count, close with a count, explain any
difference, never change a closed day) and a **Today screen** that is reception's home, with the five most
frequent actions and two guided flows that walk a new receptionist through a patient's visit.

## Clarifications

### Session 2026-11-14

- Q: With two reception PCs, does each PC have its own drawer or do they share one per branch? → A: One drawer
  per PC; each PC opens and closes its own day.
- Q: When closing, does the receptionist see the expected cash before typing her count? → A: No: blind count.
  She types the counted amount first, then sees the expected amount and the difference.
- Q: Should a large closing difference go to the owner's "To review" automatically? → A: Yes, when it is above
  an amount the owner sets in Settings → Money and receipts (default 50.00 in the clinic currency), short or over.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Open the cash day with a count (Priority: P1) 🎯 MVP

At the start of the day the receptionist opens the drawer on her PC: she counts the cash and types the amount.
After she types it, the app shows the amount the drawer was closed with last time, so a difference is visible
at once. The working
date is chosen when the day is opened (normally today), so a clinic that works past midnight keeps one day.

**Why this priority**: Every cash payment from now on belongs to a cash day; without an open day the money has
nowhere to belong.

**Independent Test**: With the internet off, open the day on PC 1 with 500.00; the Today screen shows "Cash day
open since 09:02 · opening 500.00".

**Acceptance Scenarios**:

1. **Given** no open day on this PC, **When** the receptionist opens one with a counted 500.00, **Then** the day
   is open for today's date with that opening amount, and the last closing amount is shown beside it.
2. **Given** the counted amount differs from the last closing, **When** she opens the day, **Then** she is asked
   for a reason, and the difference and reason are kept.
3. **Given** the PC's clock is earlier than the last server time it has seen, **When** she tries to open a day,
   **Then** opening is refused with a message to fix the clock.
4. **Given** a day is already open on this PC, **When** she looks at the Today screen, **Then** she sees it and
   cannot open a second one.

---

### User Story 2 - Cash payments belong to the open day (Priority: P1)

Every cash payment, deposit and cash refund taken on this PC is attached to its open cash day. Non-cash
methods (card, InstaPay, wallets) are attached too, so the day can total them for checking against the bank.

**Why this priority**: This is what makes "expected cash" exact (the slice's "done when").

**Independent Test**: Open the day with 500.00; collect 300.00 cash, 200.00 card, refund 50.00 cash; the day
shows expected cash 750.00 and card 200.00.

**Acceptance Scenarios**:

1. **Given** an open day, **When** reception collects in cash, **Then** the payment carries that day.
2. **Given** no open day on this PC, **When** reception tries to collect in cash, **Then** she is asked to open
   the day first (one click opens it), and nothing is lost of what she typed.
3. **Given** an open day, **When** she collects by card, **Then** the payment is counted in the day's card total,
   not in the expected cash.

---

### User Story 3 - Close the day: count, difference, reason (Priority: P1)

At the end of the day the receptionist counts the drawer and closes the day. The closing shows the expected cash
(opening + cash in − cash out), the counted amount, and the difference; a difference needs a reason. Non-cash
totals are shown per method. A closed day can never be changed.

**Why this priority**: The owner's main daily check of the reception; the slice's "done when".

**Independent Test**: Close the day above with a counted 740.00; the closing shows expected 750.00, counted
740.00, difference −10.00 with the reason typed, and the totals per method; a closing report can be printed.

**Acceptance Scenarios**:

1. **Given** an open day, **When** she starts closing, **Then** she types the counted amount before the expected
   cash is shown; **When** it equals the expected cash, **Then** the day is closed with no reason asked.
2. **Given** a counted amount different from the expected cash, **When** she closes, **Then** a reason is
   required and kept with the difference; **When** the difference is above the owner's threshold, **Then** a
   "To review" item is raised for the owner.
3. **Given** a closed day, **When** anyone tries to add money to it or change it, **Then** it is refused; a
   correction is a new entry on a later day.
4. **Given** no internet, **When** she opens and closes the day, **Then** both work and reach the clinic later.
5. **Given** a closed day, **When** she prints the closing, **Then** a one-page report shows the opening, every
   total by method, transfers, expected, counted, difference and reason, and who closed it.

---

### User Story 4 - Transfers: drawer to bank, drawer to owner (Priority: P2)

During or at the end of the day, cash leaves the drawer: deposited at the bank, or handed to the owner. Each
transfer is recorded with the amount, where it went and an optional note, and lowers the expected cash.

**Why this priority**: Without transfers, the expected cash of a busy clinic is wrong by every bank trip.

**Independent Test**: With expected cash 750.00, record a transfer of 500.00 to the owner; expected cash becomes
250.00 and the closing lists the transfer.

**Acceptance Scenarios**:

1. **Given** an open day, **When** she records a transfer of 500.00 to the owner, **Then** the expected cash
   drops by 500.00 and the transfer appears on the day.
2. **Given** a transfer larger than the expected cash, **When** she saves it, **Then** she is warned and must
   confirm.
3. **Given** a transfer saved by mistake, **When** the owner reverses it with a reason, **Then** a reversing
   entry is added; nothing is deleted.

---

### User Story 5 - Late entries (Priority: P2)

A payment taken offline can reach the clinic after its day was closed (on another PC, or after a long outage).
It is kept, listed as a late entry on that day's closing, and shown to the owner under "To review".

**Why this priority**: Required by "the server never discards money"; it protects the owner's trust in the
closing.

**Independent Test**: PC 2, offline, takes a cash payment and then closes its day; the closing reaches the clinic
before the payment (a slow upload). The owner sees the payment as a late entry on that closing and under "To
review".

**Acceptance Scenarios**:

1. **Given** a closed day, **When** a payment of that day reaches the clinic afterwards, **Then** it is kept, the
   closing lists it as a late entry, and a "To review" item names it.
2. **Given** a late entry, **When** the owner accepts it, **Then** it stays on that day as accepted; **When** the
   owner reverses it, **Then** a reversing entry is made on the current day.

---

### User Story 6 - The Today screen: reception's home (Priority: P1)

The receptionist's first screen shows today: the cash day state, the money collected so far (by method), today's
appointments (next ones first), the waiting queue per doctor, and five large actions with shortcuts: **New
patient**, **Book**, **Check in**, **Collect**, **Queue**.

**Why this priority**: The constitution's reception contract ("the most frequent actions are the most visible");
the slice's "done when" (a new receptionist completes a visit from here).

**Independent Test**: Open the app as a receptionist; the Today screen opens, each of the five actions works from
a button and from its shortcut, and the numbers on screen match the queue and the cash day.

**Acceptance Scenarios**:

1. **Given** a receptionist signs in, **When** the app opens, **Then** it shows the Today screen.
2. **Given** the Today screen, **When** she presses one of the five actions (or its shortcut), **Then** that
   action opens directly (register, book, arrivals, collect for a found patient, the queue).
3. **Given** collections today, **When** she looks at the money card, **Then** it shows the total collected today
   on this PC's open day, split by method.
4. **Given** no open cash day, **When** she opens the Today screen, **Then** the first card says "Open the cash
   day" with a button.

---

### User Story 7 - Two guided flows for a patient's visit (Priority: P2)

A panel on the Today screen (the "colleague") shows short steps with one button each and a tick when done:

- **A patient arrives**: Confirm the phone number · Collect the fee (amount shown) · Patient is number 5 for Dr X.
- **A patient leaves the doctor**: Enter what the doctor wrote on the slip · Collect the rest (amount shown) ·
  Book the next visit?

**Why this priority**: The "done when" is that a new receptionist completes a visit using only the Today screen.
Release 1A ships these two flows as fixed steps; the data-driven engine comes in slice 013.

**Independent Test**: A person who has never used the app checks a booked patient in, records the visit and
collects, following only the colleague's steps, in under 3 minutes.

**Acceptance Scenarios**:

1. **Given** a patient was just checked in, **When** the colleague shows "A patient arrives", **Then** each step
   has a button that does it (edit phone, collect, open the queue) and is ticked when done.
2. **Given** a patient was marked done by the queue, **When** the colleague shows "A patient leaves the doctor",
   **Then** "Enter what the doctor wrote" opens the record-visit sheet for that patient, "Collect the rest" shows
   what is owed, and "Book the next visit" opens booking for that patient.
3. **Given** all steps of a flow are ticked or skipped, **Then** the flow disappears from the panel.

---

### User Story 8 - Start and end of day reminders (Priority: P3)

At the start of the day the colleague says "Open the cash day"; at the end it says "N patients still waiting ·
Count the drawer · Close the day".

**Why this priority**: Prevents a forgotten closing; the fuller flows come with the engine (slice 013).

**Independent Test**: With the day open after the clinic's last working hour, the panel shows the end-of-day
steps.

**Acceptance Scenarios**:

1. **Given** no open day, **When** the Today screen opens, **Then** "Open the cash day" is the first step.
2. **Given** an open day and the last doctor's period has ended, **Then** the end-of-day steps appear.

---

### User Story 9 - Carried over from slice 005 (Priority: P3)

- **Clinic logo on receipts**: the owner uploads a logo in Settings → Money and receipts; it prints on receipts,
  slips and closings, also offline once it reached this PC.
- **"Owes" reminder in the history**: when the arrival shows that a patient owes money, the patient's history
  records it (for follow-up and Phase 2).
- **Diagnosis list**: the owner adds, renames and turns off diagnoses, so reception can tick them on a visit.

**Why this priority**: Small gaps of slice 005 that the pilot clinic will notice; none blocks the cash day.

**Independent Test**: Upload a logo and print a receipt with the internet off; add a diagnosis "Caries" and tick
it on a visit; check in a patient who owes money and see "Reminded of 300.00 owed" in the history.

**Acceptance Scenarios**:

1. **Given** a logo is uploaded, **When** a receipt prints on any PC that synced it, **Then** the logo is on it.
2. **Given** a patient owes money, **When** the arrival prompt shows it, **Then** one history entry records it.
3. **Given** the owner adds a diagnosis, **When** reception records a visit, **Then** it is in the diagnoses list.

---

### Edge Cases

- **A PC is replaced in the middle of an open day**: the day belongs to the old PC; the owner closes it from the
  owner's PC with a reason ("closed for another PC"), using the rows that reached the clinic.
- **Two PCs share one drawer**: not allowed; each drawer belongs to one PC (the second PC must open its own).
- **Working past midnight**: payments after midnight belong to the open day, whose date was set when opened.
- **The day was never closed and a new day starts**: the app asks to close yesterday's day first (count and
  reason), then open today's.
- **A refund in cash from a payment taken on an earlier, closed day**: it belongs to today's open day.
- **Credit use** moves no cash and is not part of the expected cash.
- **A cash payment taken before slice 006** (no day): it stays outside any day and appears only in reports by
  date.
- **Clock set back on the PC**: opening and closing refuse while the clock is earlier than the last server time.
- **Opening amount negative or not a number**: refused; amounts are in the clinic's currency, whole minor units.

## Requirements *(mandatory)*

### Functional Requirements

**Cash day**

- **FR-001**: Each PC MUST have its own cash drawer and at most one open cash day at a time; PCs never share a
  drawer.
- **FR-002**: Opening MUST record the working date (default today, changeable), the counted opening amount, who
  opened it and when, and MUST show the previous closing amount of this drawer; a difference from it MUST have a
  reason.
- **FR-003**: Opening and closing MUST work offline and MUST be refused when the PC's clock is earlier than the
  last server time it has seen.
- **FR-004**: Every payment, deposit and refund taken on a PC with an open day MUST carry that day; credit use MUST
  NOT carry it.
- **FR-005**: Collecting in cash without an open day MUST ask to open one first, keeping what was typed.
- **FR-006**: Expected cash MUST equal the opening amount + cash payments and deposits − cash refunds − transfers
  out of the drawer, computed from the rows, never typed or stored.
- **FR-007**: Closing MUST be a blind count: the counted amount is typed before the expected amount is shown
  (the opening count works the same way for the last closing amount). Closing MUST record the counted amount, the expected amount at closing, the difference, a reason
  when the difference is not zero, who closed it and when.
- **FR-007a**: A closing difference larger than the owner's threshold (Settings → Money and receipts, default
  50.00 in the clinic currency) MUST raise a "To review" item with the difference and the reason.
- **FR-008**: A closed day MUST NOT be changed; new money on this PC MUST go to a new open day.
- **FR-009**: The closing MUST show non-cash totals per payment method and the count of payments.
- **FR-010**: A printable closing report MUST show all of the above in the screen's language, on the clinic's
  paper size.
- **FR-011**: A day left open from an earlier date MUST be closed (with count and reason) before a new day opens
  on that PC.

**Transfers**

- **FR-012**: Reception MUST be able to record a transfer from the drawer to the bank or to the owner, with amount
  and note; it MUST lower the expected cash of the open day.
- **FR-013**: A transfer larger than the expected cash MUST ask for confirmation.
- **FR-014**: Only the owner MUST be able to reverse a transfer, with a reason, as a new entry.

**Late entries and review**

- **FR-015**: A money row that reaches the clinic after its day was closed MUST be kept, listed as a late entry on
  that closing, and raised under "To review" for the owner (accept, or reverse on the current day).

**Today screen**

- **FR-016**: The Today screen MUST be the receptionist's first screen after unlocking, and MUST show: the cash day
  state, today's collections by method on this PC, today's appointments (next ones first), the waiting queue per
  doctor, and the five actions New patient, Book, Check in, Collect, Queue, each with a keyboard shortcut.
- **FR-017**: Every number on the Today screen MUST follow the data live (a payment or arrival on another PC
  appears once synced).

**Guided flows**

- **FR-018**: The colleague panel MUST show the two fixed flows "A patient arrives" and "A patient leaves the
  doctor", one per patient, with one button per step and a tick when done; a flow disappears when its steps are
  done or skipped.
- **FR-019**: The colleague MUST show "Open the cash day" when no day is open, and the end-of-day steps after the
  last working period of the day.
- **FR-020**: Every step MUST say what to do in one short sentence and MUST do it with one button.

**Carried over from slice 005**

- **FR-021**: The owner MUST be able to upload a clinic logo (PNG or JPEG, up to 512 KB); it MUST print on receipts,
  visit slips and closing reports, also offline once it reached the PC.
- **FR-022**: Showing what a patient owes at arrival MUST record one history entry for that arrival.
- **FR-023**: The owner MUST be able to add, rename (both languages) and turn off diagnoses.

**Permissions**

- **FR-024**: New permissions MUST control: opening and closing the cash day and recording transfers (Owner and
  Receptionist by default), and reversing transfers and closing another PC's day (Owner only).

### Key Entities

- **Cash drawer**: a place cash is kept at a branch, used by one PC.
- **Cash day**: one working date of one drawer: date, opening amount, who and when opened, the difference from
  the last closing and its reason.
- **Cash day closing**: the end of a cash day: expected, counted, difference, reason, who and when; a day is
  closed when it has one.
- **Transfer**: cash out of the drawer to the bank or the owner, with amount, note, who and when; reversed by a new
  entry.
- **Late entry**: a money row whose day was closed before it reached the clinic (a "To review" item).
- **Guided flow**: a fixed list of steps for one patient (arrives, leaves the doctor) with each step's state.
- **Diagnosis**: an item of the clinic's list, ticked on a visit, never priced.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: For every closed day, the expected cash equals the opening amount plus the sum of its cash rows minus
  its transfers, to the last piastre, on every PC and on the server (the slice's "done when").
- **SC-002**: A person who never used the app checks a booked patient in, records the visit and collects, using
  only the Today screen and its steps, in under 3 minutes (the slice's "done when").
- **SC-003**: Opening or closing a cash day takes under 30 seconds, offline.
- **SC-004**: 100% of money rows that arrive after their day was closed appear as late entries and under "To
  review" within one minute of reaching the clinic.
- **SC-005**: The Today screen shows a payment or arrival made on another PC within 5 seconds when both are online.
- **SC-006**: No closed day is ever changed: every correction is a separate, attributed entry with a reason.

## Assumptions

- **One drawer per PC**: a clinic with two reception PCs has two drawers; one shared drawer per branch is not
  supported in 1A.
- **Expenses and doctor payouts** (slice 1B) are out of scope; the expected cash formula keeps a place for them.
- **Approvals** (slice 007) and licence enforcement (008) are out of scope; the owner-only actions are permissions.
- **The data-driven steps engine** and the other colleague flows (absences, attention items) come in slice 013.
- **Bank and owner** are the two transfer destinations in 1A; other cash accounts come with expenses.
- **Card, InstaPay and wallet totals** are for checking against the bank; no bank reconciliation in this slice.
- **Payments taken before this slice** have no cash day and stay outside the cash days.
- **The Today screen is the first screen for receptionists**; the owner keeps the same home and can open Today from
  the rail.

## Dependencies

- Slice 005: payments, payment methods (`kind = cash`), receipts, "To review", money settings, `record_money`.
- Slice 004: appointments, arrival, queue, the clinic's working hours (end of day).
- Slice 002: members, roles, permissions, server time ("last server time seen"), sync.
