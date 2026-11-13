# Feature Specification: Visit, Invoice and Collection

**Feature Branch**: `claude/keen-cray-0nswum` (spec directory `005-visit-invoice-collection`)

**Created**: 2026-11-13

**Status**: Draft

**Input**: User description: "004 depending on our docs and foundation let's start a new spec" (read as the next
slice, 005, in the Master Plan's build order: "Visit, invoice and collection — visit slip, visit recording,
pricing, discount within the limit, part payment, deposit, void and refund by reversal, PDF receipt, events,
'To review' flags. Done when: a visit is recorded, invoiced and collected in under a minute, offline"). It also
carries the owner's request of 2026-11-13: "the owner sets when the visit fee becomes a due on the patient, and
reception can change the visit's service or add others".

## Why this slice

Today the clinic books, checks in and calls patients (slice 004), but the money still lives in a paper book.
This slice closes the loop the receptionist runs dozens of times a day: the patient leaves the doctor's room,
reception records what was done from the doctor's slip, the system prices it from the clinic's own price list
(slice 003), and the patient pays in full, in part, or later. Every pound is recorded once, never edited, and
is traceable to who took it, when and why; mistakes are fixed by a visible reversal, not by changing history.

## Clarifications

### Session 2026-11-13

- Q: Should a discount apply to the whole invoice, to single service lines, or to both? → A: Both: a discount per
  line and an extra discount on the whole invoice; the role limit applies to their combined total.
- Q: When a service has no price in the price list, who may type a price for that visit? → A: Anyone who records
  visits, logged only; and reception can always change the price of any service line when picking it for the
  patient (also logged, list price kept beside it).
- Q: Which paper should receipts and visit slips print on? → A: Office paper only (A5 or A4); no thermal rolls in
  this slice.
- Q: Who should be able to void invoices and refund payments by default? → A: Reception can void unpaid invoices;
  refunds are Owner only until the owner grants them; every void and refund needs a reason and is logged.
- Q: When the fee is due on arrival and a walk-in arrives with no service chosen, what should check-in do? → A: No
  invoice at check-in; the walk-in is billed when the visit is recorded. For booked patients, reception chooses at
  check-in whether the fee is collected now or not yet.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Record the visit and collect (Priority: P1) 🎯 MVP

After the patient leaves the doctor, the receptionist opens the patient's visit (from the queue's "Done" list,
the patient's profile or the Today line), ticks the services the doctor wrote on the slip, sees the total
priced from the clinic's price list for that doctor and branch, and collects: amount, payment method and an
optional reference. The patient gets a printed receipt. If they pay less than the total, the rest stays on
their account as a balance.

**Why this priority**: This is the slice's whole reason to exist and the most frequent money action in a
clinic. Alone, it already replaces the paper money book for visits.

**Independent Test**: Book and check in a patient (slice 004), mark them done, record the visit with two
services, collect part of the total in cash, print the receipt; the patient's profile shows the visit, the
invoice, the payment and the remaining balance, with the PC offline throughout.

**Acceptance Scenarios**:

1. **Given** a patient marked "Done" with Dr. Hala, **When** the receptionist opens "Record visit", **Then**
   the doctor's usual services are listed first with their prices for that doctor and branch, and the booked
   service is already ticked.
2. **Given** two services ticked (Consultation 300, Scaling 500), **When** she presses Collect, **Then** the
   invoice shows a total of 800 and the collect step is filled with 800 in cash.
3. **Given** the collect step, **When** she changes the amount to 500 and saves, **Then** a payment of 500 is
   recorded, the invoice is "partly paid", the patient's balance is 300, and a receipt is ready to print.
4. **Given** no internet, **When** the whole flow above is done, **Then** it completes without a single
   message about the connection and reaches the clinic's other PCs once online.
5. **Given** a service with no price in the price list, **When** it is ticked, **Then** the receptionist must
   type a price for this visit before collecting, and the line shows that the price was typed by hand.
6. **Given** a ticked service priced 500 from the list, **When** the receptionist changes its price to 450,
   **Then** the line charges 450, shows "edited (list 500)", and the change is logged with who made it.

---

### User Story 2 - The visit fee becomes a due at the owner's chosen moment (Priority: P1)

The owner decides, once for the clinic, when the fee of a booked visit becomes money the patient owes: when
the visit is recorded (default), or as soon as the patient arrives. With "on arrival", checking a patient in
creates their invoice for the booked service at once, so reception can collect before the patient goes in;
after the visit, reception can change that service or add others, and the invoice follows.

**Why this priority**: Many Egyptian and Gulf clinics collect the consultation fee at the desk before the
doctor; others collect after. The owner asked for this choice explicitly.

**Independent Test**: Set "on arrival", check in a booked patient, collect the consultation fee, then after
the visit add a second service and collect the difference; the patient owes nothing and the history shows
both payments and how the invoice changed.

**Acceptance Scenarios**:

1. **Given** the clinic setting "Fee due: on arrival", **When** a booked patient is checked in, **Then** an
   invoice for the booked service at its price is created, and the arrival step offers "Collect now".
2. **Given** that invoice is unpaid, **When** reception changes the service in "Record visit", **Then** the
   first invoice is cancelled with the reason "services changed" and a new one replaces it; nothing about the
   first one is lost.
3. **Given** that invoice is already paid (in part or in full), **When** reception adds a second service,
   **Then** the extra service is billed on its own invoice for the difference, and the payment already taken
   stays where it is.
4. **Given** "Fee due: when the visit is recorded" (default), **When** a patient is checked in, **Then** no
   money is due until the visit is recorded.
5. **Given** a walk-in without a booked service, **When** they arrive under "on arrival", **Then** no invoice is
   created and they are billed when the visit is recorded.
6. **Given** a booked patient under "on arrival", **When** reception checks them in, **Then** she chooses "Collect
   now" or "Not yet"; with "Not yet" the invoice stays open and the patient shows as owing it until paid.

---

### User Story 3 - Discount within the limit (Priority: P2)

Reception can lower a visit's price by an amount or a percent, always with a reason (from the clinic's list or
typed). Each role has a maximum discount set by the owner; a discount above it is refused on the spot with the
limit shown.

**Why this priority**: Discounts are where money leaks; the owner needs a hard limit and a reason on every one.
Approvals for going over the limit come in slice 007.

**Independent Test**: With the receptionist's limit at 10%, give 10% on an 800 invoice with the reason
"family"; then try 15% and see it refused with "Your limit is 10%".

**Acceptance Scenarios**:

1. **Given** a receptionist with a 10% limit, **When** she gives 80 off an 800 invoice with a reason, **Then**
   the invoice total is 720 and the discount and its reason are on the invoice and the receipt.
2. **Given** the same limit, **When** she enters 15%, **Then** saving is refused with the limit shown, and
   nothing is recorded.
3. **Given** no reason, **When** she enters any discount, **Then** saving asks for the reason first.
4. **Given** the owner, **When** they give any discount, **Then** only the owner's own limit applies (no
   limit by default).

---

### User Story 4 - Pay a balance, take a deposit, and see what a patient owes (Priority: P2)

A patient who owes money can pay all or part of it later; the payment settles their oldest unpaid invoices
first. A patient can also leave a deposit before treatment; reception uses it on a later invoice. Every
patient's balance (owed or in credit) is visible on their profile and is flagged when they next check in.

**Why this priority**: Part payments and deposits are daily reality (treatment courses, families paying
later). Without them, balances go back to paper.

**Independent Test**: A patient owes 300 from one visit and 200 from another; they pay 400 and the oldest
invoice is paid, the newer one owes 100. A second patient leaves a 1,000 deposit and later uses 800 of it on an
invoice, keeping 200 in credit.

**Acceptance Scenarios**:

1. **Given** a patient owing 500 across two invoices, **When** reception collects 400 from the profile,
   **Then** the oldest invoice is paid in full and the newer one keeps 100 owed.
2. **Given** a patient with no invoice, **When** reception takes a deposit of 1,000, **Then** the profile shows
   "In credit 1,000" and a receipt is printed.
3. **Given** a patient in credit, **When** an invoice is collected, **Then** the collect step offers "Use
   credit (1,000)" and applies up to the invoice's amount.
4. **Given** a patient who owes money, **When** they are checked in (slice 004 arrival), **Then** the arrival
   shows "Owes 300" with a Collect button.

---

### User Story 5 - Fix a mistake: void and refund by reversal (Priority: P2)

A wrong invoice is voided with a reason; a wrong or returned payment is refunded by a new, negative payment that
points to the original, with a reason. Nothing is ever edited or deleted. Only members with the right
permission can void or refund.

**Why this priority**: Constitution III ("money is append-only") and the owner's trust depend on it; mistakes
happen daily and must be fixable without hiding them.

**Independent Test**: Void an unpaid invoice with a reason; refund 200 of a 500 payment with a reason; the
patient's balance and the day's totals reflect both, and the history shows the original rows, the reversals,
who did them and why.

**Acceptance Scenarios**:

1. **Given** an unpaid invoice, **When** a member with the void permission voids it with a reason, **Then** it
   shows as void with the reason and who voided it, and the patient no longer owes it.
2. **Given** an invoice with payments on it, **When** someone tries to void it, **Then** they are told to
   refund the payments first.
3. **Given** a payment of 500, **When** a member with the refund permission refunds 200 with a reason, **Then**
   a refund of -200 linked to the payment is recorded, the invoice owes 200 again (or the money is returned to
   the patient's credit, as chosen), and a refund receipt can be printed.
4. **Given** a receptionist with the default permissions, **When** she opens an unpaid invoice, **Then** Void is
   offered and Refund is not; **When** she opens a paid one, **Then** neither is offered.

---

### User Story 6 - Visit slip at check-in (Priority: P3)

At check-in the receptionist can print a slip for the doctor: the patient, the doctor, the date, and a tick
list of that doctor's common services and diagnoses. The doctor ticks it during the visit and the receptionist
copies it into "Record visit".

**Why this priority**: Doctors do not use the system yet; the slip is the bridge. Useful but the clinic can
work without it on day one.

**Independent Test**: Check in a patient, print the slip, and see the doctor's top services and diagnoses as
tick boxes in the screen's language.

**Acceptance Scenarios**:

1. **Given** a checked-in patient, **When** reception presses "Print slip", **Then** a one-page slip opens
   with the patient's name and number, the doctor, the date and time, the ticket number, and the doctor's most
   used services and diagnoses as tick boxes.
2. **Given** the clinic setting "Print the slip on arrival", **When** a patient is checked in, **Then** the
   slip opens for printing without an extra step.

---

### User Story 7 - Diagnoses and tooth or body part (Priority: P3)

While recording the visit, reception can also tick diagnoses (optional) and note a tooth number or body part on
a service. Diagnoses are kept on the patient's history for later (Phase 2 marketing); they never change the
price.

**Why this priority**: Required data for later phases and for dental clinics, but not for collecting money.

**Independent Test**: Record a visit with "Filling — tooth 36" and the diagnosis "Caries"; the patient's
history shows both.

**Acceptance Scenarios**:

1. **Given** a dental service, **When** reception adds "tooth 36", **Then** the line and the receipt show it.
2. **Given** diagnoses ticked, **When** the visit is saved, **Then** they appear on the patient's history
   and not on the invoice.

---

### User Story 8 - Money that broke a rule goes to "To review" (Priority: P3)

Money can be taken offline before anyone could check it. When such a money row reaches the clinic and turns out
to break a rule (discount above the limit, a member without the permission, a member turned off), it is kept,
never thrown away, and listed for the owner under "To review", where the owner accepts it or reverses it with a
reason.

**Why this priority**: Required by the Master Plan's "the server never discards money"; rare in a clinic that
runs the app normally.

**Independent Test**: A payment recorded offline by a member who was turned off meanwhile reaches the clinic;
the owner sees it in "To review", with who, when, how much and why it was flagged, and accepts it.

**Acceptance Scenarios**:

1. **Given** a payment that broke a rule, **When** it reaches the clinic, **Then** it is recorded (the patient's
   balance counts it) and a "To review" item names the rule.
2. **Given** a "To review" item, **When** the owner accepts it, **Then** it leaves the list and the acceptance is
   logged; **When** the owner reverses it instead, **Then** a reversing row with the owner's reason is recorded.

---

### Edge Cases

- **Two PCs collect the same invoice offline**: both payments are kept; the invoice shows as overpaid and the
  extra becomes the patient's credit, which reception can refund. Nothing is lost or merged silently.
- **Price changed between booking and the visit**: the invoice uses the price in force when the invoice is
  created; the booking never fixes a price.
- **A service is turned off after it was booked**: it can still be billed on that visit; it is not offered for
  new visits.
- **Receipt and invoice numbers offline**: each PC numbers its own (branch code, PC code, serial), so two PCs
  never repeat a number, as with patient numbers and tickets.
- **Zero-price service** (free follow-up): billed at 0, no payment needed, the invoice is "paid".
- **Patient leaves without paying**: the invoice stays open and the balance shows at the next arrival.
- **Overpayment**: paying more than owed puts the extra in the patient's credit, shown before saving.
- **Refund larger than what was paid**: refused.
- **Void after the cash day was closed** (slice 006): allowed as a new entry on the current day; the closed day
  is never changed.
- **Currency**: always the clinic's currency; amounts are whole minor units with no rounding drift.
- **A recorded visit is changed later** (a service was wrong): handled as in User Story 2 (replace an unpaid
  invoice; bill the difference or refund for a paid one).

## Requirements *(mandatory)*

### Functional Requirements

**Visit recording**

- **FR-001**: Reception MUST be able to record a visit for a checked-in or done patient, and for a patient
  without an appointment (a visit straight from the profile).
- **FR-002**: The visit MUST list the doctor's offered services (slice 003) with the doctor's most used services
  first, and MUST pre-tick the booked service.
- **FR-003**: At least one service MUST be chosen to save a visit; diagnoses MUST be optional; each service line
  MAY carry a quantity, a tooth number or body part, and a note.
- **FR-004**: Saving a visit MUST also record the visit events on the patient's history (visit recorded,
  services, diagnoses) and mark the appointment done when it was not.

**Pricing and invoices**

- **FR-005**: Each line's price MUST come from the clinic's price rules in force at invoicing time (doctor and
  branch, doctor, branch, clinic; slice 003) and MUST show where it came from.
- **FR-006**: A service without a price MUST require a price typed for this visit before collecting. Anyone who
  records visits MUST also be able to change the price of any line when picking the service for the patient, with
  no limit or approval; the line MUST keep the list price beside the charged price and record that the price was
  typed or edited and by whom. An edited price is not a discount and does not count toward the discount limit.
- **FR-007**: An invoice MUST hold its lines, subtotal, discount, total, the patient, the doctor, the branch, the
  visit (when any), its number and its time, and MUST NOT be edited after it is issued; corrections MUST be new
  rows (void, replacement, extra invoice, refund).
- **FR-008**: The owner MUST be able to choose when a booked visit's fee becomes due: "when the visit is
  recorded" (default) or "on arrival".
- **FR-009**: Under "on arrival", checking in a patient with a booked service MUST create an invoice for that
  service, and reception MUST choose whether to collect it now or not yet; a walk-in without a booked service MUST
  get no invoice at check-in and is billed when the visit is recorded.
- **FR-010**: Changing the services of a visit MUST: replace an unpaid invoice (the old one void with reason
  "services changed"); bill added services on an extra invoice when the first is paid in part or in full;
  require a refund (FR-021) to remove a paid service.

**Discounts**

- **FR-011**: Reception MUST be able to discount any service line and also the whole invoice, each by amount or
  percent, each with a required reason from the clinic's list or typed. The invoice discount MUST be spread across
  the lines in proportion to their amounts after line discounts, so every line keeps its net amount (for doctor
  shares in slice 015).
- **FR-012**: The owner MUST be able to set a maximum discount percent per role; the limit applies to the
  combined line and invoice discounts as a share of the subtotal, and a total above the acting member's limit MUST
  be refused on the PC, showing the limit.
- **FR-013**: Discount reasons MUST be an owner-edited list in both languages, like the move and cancel reasons
  of slice 004.

**Collection**

- **FR-014**: Collecting MUST take an amount, a payment method and an optional reference, in one step,
  defaulting to the full amount owed in cash.
- **FR-015**: The clinic MUST start with the methods Cash, Card, InstaPay and Mobile wallet; the owner MUST be
  able to add, rename, reorder and turn off methods.
- **FR-016**: A payment smaller than what is owed MUST leave the rest as the patient's balance; a larger one MUST
  put the extra in the patient's credit, shown before saving.
- **FR-017**: A payment made from the patient's profile MUST settle the oldest unpaid invoices first.
- **FR-018**: Reception MUST be able to take a deposit without an invoice; credit MUST be offered on later
  invoices and applied only when reception confirms.
- **FR-019**: Every payment, refund and deposit MUST record who took it, when, on which PC, the method, and the
  invoice or patient it belongs to; amounts MUST be whole minor units of the clinic's currency.

**Corrections**

- **FR-020**: A member with the void permission MUST be able to void an invoice with no payments, with a reason;
  an invoice with payments MUST require refunds first.
- **FR-021**: A member with the refund permission MUST be able to refund all or part of a payment with a reason,
  as a new negative payment linked to the original, either back to the patient (cash out) or into the
  patient's credit; a refund MUST NOT exceed what remains of the payment.
- **FR-022**: Voids, refunds, discounts and typed prices MUST each write an audit entry with the reason and the
  actor.

**Receipts and slips**

- **FR-023**: Every payment, deposit and refund MUST be able to print a receipt (clinic name and logo, branch,
  receipt number, date and time, patient, lines, discount, total, paid, method, balance after, the receptionist),
  in the screen's language, as a printable document on A5 or A4 office paper (owner's choice, A5 by default).
- **FR-024**: Reception MUST be able to print a visit slip at check-in (patient, doctor, date and time, ticket,
  the doctor's most used services and diagnoses as tick boxes); the owner MAY turn on printing it on every
  arrival.
- **FR-025**: Invoice and receipt numbers MUST be made on the PC and never repeat across PCs (branch code, PC
  code and a serial), as patient numbers and tickets are.

**Balances and flags**

- **FR-026**: A patient's balance (owed or in credit) MUST be derived from their invoices and payments, never
  typed or stored on its own, and MUST be shown on the profile and at arrival.
- **FR-027**: Money MUST work fully offline: recording, collecting, discounting within the limit, voiding,
  refunding and printing.
- **FR-028**: A money row that reaches the clinic and breaks a rule (above the discount limit, no permission,
  member turned off) MUST be kept and listed under "To review" for the owner, who accepts it or reverses it with
  a reason; both choices MUST be logged.

**Permissions**

- **FR-029**: New permissions MUST control: recording visits and collecting (Owner and Receptionist), voiding
  unpaid invoices (Owner and Receptionist by default), refunding (Owner only by default), and the money settings
  (Owner).

### Key Entities

- **Visit**: what happened in one encounter: patient, doctor, branch, the appointment when any, time, notes.
- **Visit line**: one service or diagnosis on a visit, with quantity, tooth or body part, note.
- **Invoice**: the bill for one visit (or for added services): number, lines, subtotal, line discounts, invoice discount and its reason,
  total, status (open, partly paid, paid, void), the patient, the doctor, the branch; never edited after issue.
- **Invoice line**: service, description, quantity, unit price, list price, price source (rule, typed or edited), line discount and
  its reason, its share of the invoice discount, net line total.
- **Payment**: money in (positive) or out (negative refund), kind (payment, deposit, refund), method,
  reference, the invoice or patient it applies to, who took it, when, which PC; a refund points to the payment
  it reverses.
- **Payment method**: the clinic's list (Cash, Card, InstaPay, Mobile wallet, and its own), with order and an
  on/off state.
- **Discount reason**: the owner's list, in both languages.
- **Review item**: a money row the clinic kept although it broke a rule, with the rule, and the owner's decision.
- **Patient balance**: derived (invoices minus payments), never stored.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A visit with up to three services is recorded, invoiced and collected in under one minute by a
  trained receptionist, offline (the slice's "done when").
- **SC-002**: For any patient, the balance shown equals the sum of their invoices minus their payments, to the
  last piastre, on every PC after sync.
- **SC-003**: No invoice or payment can be changed or deleted after it is saved; 100% of corrections appear as
  separate, reasoned, attributed entries.
- **SC-004**: Two PCs collecting offline for the same day never produce the same invoice or receipt number.
- **SC-005**: A discount above the acting member's limit is refused on the PC in 100% of attempts; any such row
  arriving from elsewhere appears under "To review" within one minute of reaching the clinic.
- **SC-006**: A receipt prints within 3 seconds of saving a payment.
- **SC-007**: The owner can answer "who collected this, when, how, and was anything reversed?" for any payment in
  under 30 seconds from the patient's profile.

## Assumptions

- **Cash drawer and cash day come in slice 006.** In this slice, payments record the method and the PC; slice
  006 adds opening and closing the drawer and attaches payments to the day. Cash taken before slice 006 is
  reported by date.
- **Doctor shares (slice 015), insurance and payer shares (slice 016), treatment plans and instalments (017) are
  out of scope.** Invoices are written so those can be added later (payer share is zero here).
- **Approvals above the limit (slice 007)** are out of scope; above the limit is refused, not sent for approval.
- **VAT and tax receipts** (Saudi Arabia, UAE) are out of scope for this slice; prices are final amounts.
- **The patient pays in the clinic's currency only.** No foreign currency or exchange.
- **Default permissions**: Owner can do everything; Receptionist can record visits, discount within her limit
  (owner's default 10%), collect and take deposits; void unpaid invoices with a reason; refunds are Owner only until the owner grants them.
- **"Most used" services and diagnoses** are counted from the doctor's past visits; for a new doctor, the
  doctor's offered services in catalog order.
- **The receipt is a printable document** on A5 or A4 office paper, opened in the system's print dialog; thermal
  receipt rolls and direct printer drivers are out of scope for this slice.
- **Events** (visit recorded, invoice issued, payment received, refund, void) go to the patient's history,
  feeding the Phase 2 engine later.

## Dependencies

- Slice 003: catalog, price rules (`effective price`), doctors' offered services.
- Slice 004: appointments, arrival, queue "Done", walk-ins, the clinic rules (reason lists pattern, currency).
- Slice 002: members, roles, permissions, sync, "Needs attention".
