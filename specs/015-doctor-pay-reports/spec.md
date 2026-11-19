# Feature Specification: Doctor Pay and Reports

**Feature Branch**: `015-doctor-pay-reports`

**Created**: 2026-11-19

**Status**: Draft

**Input**: User description: "015 doctor accounts and reports: the rail's "money" and "reports" tabs (now "coming
soon"). Doctor pay with every model used by Egyptian (and Gulf) polyclinics: fixed amount per shift, more than one
shift a day, percentage of the total collected, percentage after deducting lab/material costs, per-service fixed fee,
mixed (fixed + percentage, guaranteed minimum), different rules per service or per branch, settlements and payouts to
doctors from the drawer or bank, advances. Reports for the owner and reception: daily summary, income, expenses,
doctor shares, per doctor/service/branch, month view. Research the pay models well and cover them all and more. Easy
for the receptionist, dependable, customizable."

## Sources

- **Master Plan §12.** Slice 015 "Doctor accounts: four share models, earnings at collection, statements, payouts.
  Done when statements match a hand-calculated month for each model." Slice 019 "Reports and daily summary: all
  reports in 7.13, PDF and Excel export, owner summary." The owner asked for both tabs now, so this slice covers the
  doctor accounts in full and the reports that need no later slice. The reports that depend on insurance (016) or on
  treatment plans (017) get their part when those slices land.
- **Master Plan §7.10 Doctor accounts.** "A doctor earns when the patient pays, not when the work is done." Models:
  percent (default plus per service), fixed per service, salary, percent after costs. A part payment earns a
  proportional share; a refund takes it back. Statement for any period, payout reduces the balance, unpaid patient
  balances per doctor are shown.
- **Master Plan §7.13 Reports.** Income, expenses and net, patients, appointments, debts, doctors, cash days,
  activity log; PDF and Excel; the owner's daily summary after each branch closes.
- **Master Plan §2, principle 4.** Money is never edited. A mistake is fixed by a reversing entry with a reason.
- **Slice 014.** Expenses and the month page (income − expenses = net, with "Doctors' shares: coming with doctor
  accounts").
- **Research on pay arrangements** (Egypt, the Gulf, and dental-practice literature):
  - Clinic payroll tools sold to Arab dental clinics list the arrangements as a percent of production or of
    collections, an amount per procedure, and a base salary plus percent with a guaranteed minimum. They deduct lab
    fees, refunds, discounts and materials from the case that caused them, and attach the lab bill to the deduction:
    "an unexplained deduction costs more trust than it saves"
    ([Dentolize, payroll and commissions](https://dentolize.com/ar/payroll/)).
  - Associate dentists are most often paid 30–35% of collections. Lab fees are either deducted before the percent or
    built into a lower percent: 35% after lab is about 31.5% of the gross
    ([Dental Economics](https://www.dentaleconomics.com/practice/article/14074431/options-for-associate-compensation),
    [ADA](https://www.ada.org/resources/careers/compensation-as-an-employee-or-associate-dentist),
    [Bulletproof Dental Practice](https://www.bulletproofdentalpractice.com/associate-dentist-pay-structure/)).
  - A daily guarantee is one of the three common models; commentators warn that a guarantee with no link to work
    gives no reason to produce, which is why guarantees are usually "the higher of the guarantee and the percent".
  - In Saudi private clinics doctors are mostly salaried, with a commission of about 10–14% "after deducting the
    direct expenses of his clinic" for consultants
    ([expat.com forum](https://www.expat.com/en/forum/middle-east/saudi-arabia/1031206-doctor-salary-in-private-hospital.html)).
    This is anecdotal.
  - In Egyptian polyclinics the owner describes, and the decision log records, these arrangements: an amount per
    shift (النبطشية / الشيفت), sometimes two shifts a day; a percent of what was collected (نسبة من التوتال); a percent
    after the lab is taken off (بعد خصم المعمل); a fixed amount per check-up (كشف) with free follow-ups (إعادة); and
    mixes of these.

## Baseline: what the app already has

| Already in the app | Gap this slice closes |
|---|---|
| Doctors with schedules: regular and dated shifts (slice 003, 011). | No pay arrangement, no shift attendance, no shares. |
| Invoices with lines carrying the doctor who did the work, line and invoice discounts, voids (slice 005). | No share is worked out for a line. |
| Payments, part payments, deposits, refunds, all tied to a cash day and an account (slices 005, 006, 012). | Collected money is not passed on to the doctor's account. |
| Expenses with items, including "Lab" and "Medical materials" (slice 014). | A lab bill is not linked to the case, so it cannot be taken off the doctor's share. |
| The month page: income − expenses = net (slice 014). | It says "Doctors' shares: coming with doctor accounts". |
| Rail tabs "Money" and "Reports". | Both open "Coming soon". |
| Roles, limits, approvals, "To review" (slice 007). | No permission for doctor pay or reports. |

## Clarifications

### Session 2026-11-19

The owner asked that the slice suit every polyclinic in Egypt and the Gulf, be customisable, dependable and easy for
the receptionist. These were decided on that basis and on the research above:

- **Q: When does a doctor earn?** → A: When the patient pays, as Master Plan §7.10 says (cash basis). A clinic can
  switch one doctor to "when the work is done" (production basis), for clinics that pay on the invoice whether the
  patient paid or not. Collection basis is the default.
- **Q: How are the models combined?** → A: Each doctor has one **pay arrangement** made of parts that add up:
  1. a **fixed part**: per shift attended, per day attended, or per month;
  2. a **share part**: per service line, a percent or a fixed amount, with a default for the doctor and overrides per
     service, per service category and per branch;
  3. **deductions** taken off before the percent: lab cost, materials cost, card fee, the clinic's part of a
     discount;
  4. an optional **guarantee**: per shift, day or month, the doctor gets the higher of the guarantee and what the
     parts above earned (never both).
  
  Every common arrangement is one of these: "200 a shift", "two shifts at 200", "50% of the total", "50% after the
  lab", "100 per check-up, follow-ups free", "salary 8,000 + 20%", "the higher of 300 a day or 40%", "40% on
  procedures and 60% on check-ups".
- **Q: Who pays for a discount?** → A: The clinic chooses per doctor: shared (the share is worked out on the price
  after the discount; the default), the clinic carries it (the share is worked out on the price before the discount),
  or the doctor carries it (the whole discount comes off the doctor's share).
- **Q: How is the lab cost known?** → A: Three ways, the clinic picks per service:
  - a fixed cost written on the service (for example a crown's usual lab price);
  - a lab bill recorded as an expense under "Lab" and linked to the patient's case;
  - a percent of the price.
  
  When a linked lab bill arrives after the share was already paid out, the difference goes on the doctor's next
  statement as an adjustment with the bill attached. It is never taken quietly.
- **Q: How is a shift known?** → A: From the doctor's schedule and real attendance. The doctor's first patient in or
  the receptionist pressing "Doctor arrived" marks the shift attended. A shift the doctor did not come to (absence,
  slice 011) earns nothing. A shift with no patients still earns the fixed amount when the doctor was there. Two
  shifts the same day are two shifts.
- **Q: Who settles with the doctor, and from where?** → A: A member with the new permission `doctors.pay` pays a
  doctor from the drawer of their PC (it goes into today's cash day, like an expense), the safe, the bank or a
  wallet. Many Egyptian clinics pay the doctor in cash at the end of the shift, so "Pay now" sits on the doctor's
  card at the end of the day. A payout above the doctor's balance is an advance and needs `doctors.manage`.
- **Q: Advances and other adjustments?** → A: An **advance** (سلفة) is a payout before the share is earned; it shows
  as a negative balance and is taken back from the following earnings, all at once or in instalments the clinic sets.
  A **manual adjustment** (a bonus, a penalty, a correction) needs `doctors.manage` and a written reason.
- **Q: What about taxes?** → A: The clinic can set a withholding percent per doctor (for example for doctors paid as
  outside professionals), taken off each payout and shown on the statement. The app does not decide tax rates; it
  applies the percent the clinic types. VAT on services stays out of this slice.
- **Q: Who sees what?** → A: The doctor's own statement can be shown to the doctor on the room screen (slice 010
  doctor scope) when the clinic allows it. Reception sees only "to pay today" per doctor and can pay out only what
  the arrangement allows today. The owner, `doctors.manage` and `reports.view` see everything.
- **Q: Which reports are in this slice?** → A: Daily summary; income; expenses and net (with doctors' shares);
  doctors (earned, paid, balance); services; cash days; patients and appointments; debts (patients who owe, by age);
  activity log. Insurance claims wait for slice 016, plan progress for slice 017. Each report filters by period,
  branch and doctor where it applies, and prints or exports to PDF and Excel.
- **Q: How does the owner get the daily summary?** → A: On the Reports tab and, once a branch closes its last cash
  day, as a notification on the owner's devices. Email and WhatsApp delivery wait for Phase 2 messaging; this slice
  makes the summary a page the owner can open and share.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Set a doctor's pay arrangement in a minute (Priority: P1)

The owner opens Money → Doctors, picks a doctor and chooses one of the ready arrangements ("Per shift", "Percent of
what is collected", "Percent after lab", "Per check-up", "Salary + percent", "The higher of a guarantee or a
percent"). Each one asks only for its few numbers. A preview shows, in words and with a worked example, what the
doctor would earn for a sample day ("A day with 6 check-ups at 300 and one crown at 2,000 with lab 600: 1,580").
Advanced settings (overrides per service, category or branch, who carries discounts, deductions, withholding,
guarantee) are one tap further. The arrangement has a start date; changing it later starts a new version from a date,
so earlier months keep the rules they were earned under.

**Why this priority**: Nothing can be worked out without the arrangement, and the owner must trust it.

**Independent Test**: Set each of the six ready arrangements on six doctors and check that each preview matches a
hand calculation.

**Acceptance Scenarios**:

1. **Given** a new doctor, **When** the owner picks "Percent after lab" and types 50%, **Then** the preview for a
   2,000 crown with lab 600 shows 700.
2. **Given** a doctor on "Per shift 250", **When** the owner adds "Morning and evening" shifts on Thursday, **Then**
   the preview for Thursday shows 500.
3. **Given** a doctor on 40%, **When** the owner sets 60% for the "Check-up" category, **Then** check-ups earn 60%
   and everything else 40%.
4. **Given** an arrangement in use since 1 October, **When** the owner changes the percent from 1 November, **Then**
   October statements keep the old percent and November uses the new one.
5. **Given** "the higher of 300 a day or 40%", **When** a day's 40% comes to 220, **Then** the day earns 300; **When**
   it comes to 450, **Then** it earns 450.

---

### User Story 2 - Shares worked out by themselves as patients pay (Priority: P1)

The receptionist works as usual: invoices, payments, part payments, refunds. Each payment passes the right share to
the doctor of each line, worked out by the arrangement in force on the day of the service. Nobody types a share.

**Why this priority**: The doctor's balance must be right without extra work at the desk.

**Independent Test**: Run a test month (check-ups, procedures, a part payment, a refund, a discount, a lab bill
linked after payment) and compare every doctor's statement with a hand calculation, for each model.

**Acceptance Scenarios**:

1. **Given** a 50% doctor and a 1,000 invoice, **When** the patient pays 400 today and 600 next week, **Then** the
   doctor earns 200 today and 300 next week.
2. **Given** a share already earned, **When** part of the payment is refunded, **Then** the matching share is taken
   back on the day of the refund, with the reason.
3. **Given** a line with two doctors (one did the work, one assisted), **When** the clinic's arrangement gives the
   assistant a fixed 50, **Then** both shares appear on the right statements.
4. **Given** a doctor on "per shift" only, **When** patients pay, **Then** nothing is added per line; the shift amount
   is earned once the shift is attended.
5. **Given** a production-basis doctor, **When** the invoice is issued, **Then** the share is earned at once, and a
   later void takes it back.
6. **Given** a lab bill of 600 recorded and linked to a case after the share was paid out, **When** the statement is
   opened, **Then** an adjustment of −300 (at 50%) appears with the bill.

---

### User Story 3 - Pay the doctor at the end of the shift (Priority: P1)

At the end of a shift the receptionist sees on the desk "Dr Hany: 1,450 to pay" with the lines behind it. She presses
"Pay", picks the drawer (default) or another account, and prints or shows the slip. The drawer's expected cash goes
down by the payout. The doctor's balance becomes zero.

**Why this priority**: Most Egyptian polyclinics settle in cash at the end of the shift; it must be one tap and must
keep the closing correct.

**Independent Test**: Pay a doctor from the drawer and close the day: the expected cash includes the payout.

**Acceptance Scenarios**:

1. **Given** a doctor with 1,450 due, **When** the receptionist pays from the drawer, **Then** the drawer's expected
   cash is 1,450 lower and the slip prints.
2. **Given** a doctor with 1,450 due, **When** someone tries to pay 2,000, **Then** the extra 550 is an advance and
   needs `doctors.manage` or an approval.
3. **Given** a withholding of 5% on that doctor, **When** 1,000 is paid, **Then** 950 goes out and 50 is shown as
   withheld on the slip and the statement.
4. **Given** a clinic that pays doctors monthly from the bank, **When** the owner pays the month, **Then** one payout
   covers the month and the drawer is untouched.

---

### User Story 4 - The doctor's statement (Priority: P2)

For any period the owner (or the doctor, when allowed) opens a statement: each line (date, patient, service, price,
collected, deductions, share), each shift and fixed amount, guarantees applied, adjustments with reasons, advances,
payouts, withholding, and the balance at the start and the end. It prints as a PDF and exports to Excel. It also
shows "still to come": what patients owe on this doctor's work.

**Acceptance Scenarios**:

1. **Given** a month with every kind of row, **When** the statement is printed, **Then** start balance + earned −
   paid ± adjustments = end balance, line by line.
2. **Given** an unpaid invoice of 800 on a 50% doctor, **When** the statement is opened, **Then** "Still to come: 400"
   shows.

---

### User Story 5 - Advances and corrections (Priority: P2)

The owner gives a doctor an advance of 3,000 to be taken back over three months. Each month 1,000 is taken from the
earnings automatically and shown on the statement. A wrong share is never edited: the owner adds an adjustment with
a reason.

**Acceptance Scenarios**:

1. **Given** an advance of 3,000 over 3 months, **When** each month's statement is opened, **Then** 1,000 is taken
   back and the remaining advance is shown.
2. **Given** a doctor who earned less than the instalment, **When** the month ends, **Then** only what was earned is
   taken and the rest moves to the next month.

---

### User Story 6 - The Reports tab and the daily summary (Priority: P2)

The owner opens Reports and sees today's summary first: income by method, expenses, doctors' shares, net, patients
seen, no-shows, the cash difference of each closed drawer. Below are the reports, each a page with the same filters
(period, branch, doctor) and Print / PDF / Excel. When the last drawer of a branch closes, the owner's devices show "The
day closed at Main: net 12,400" and the summary opens with one tap.

**Acceptance Scenarios**:

1. **Given** a closed day, **When** the owner opens the summary, **Then** its totals equal the closing reports and the
   doctors' statements of that day.
2. **Given** the income report for a month, **When** it is grouped by doctor, by service and by branch, **Then** each
   grouping adds up to the same total.
3. **Given** any report, **When** it is exported to Excel, **Then** the numbers in the file equal the screen.

---

### User Story 7 - The month page shows the doctors' part (Priority: P3)

The month page of slice 014 shows "Doctors' shares" as a real number, so income − expenses − doctors' shares = net,
compared with last month.

---

### Edge Cases

- A payment that covers lines of two doctors: the payment is split over the lines in proportion to what each line
  still owes, and each doctor earns on their part.
- A refund larger than the last payment, or of a line already paid out to the doctor: the share taken back may make
  the balance negative; it is shown, not hidden.
- A void of an invoice whose share was paid out: the share becomes a negative adjustment on the next statement.
- A discount above the price of one line spread over the invoice: shared in proportion to the lines.
- A guarantee and a shift amount on the same day: the guarantee compares against the total of that day, shift amount
  included.
- A doctor working at two branches with different arrangements: the branch of the visit decides.
- A doctor who is also the owner: the arrangement can be "no pay"; the doctor still has a statement of work done.
- A change of arrangement in the middle of an unpaid invoice: the service date decides the rule, not the payment
  date.
- Two PCs recording payments offline for the same doctor: each share is worked out from its own payment; nothing is
  lost or counted twice when they sync.
- A payout recorded offline from the drawer: it waits like any money row and joins its cash day.
- Currency: one currency per clinic (EGP or a Gulf currency); amounts are rounded once, at the line, half up, and the
  rounding difference stays with the clinic.
- An arrangement with nothing set: the doctor earns nothing and a "Set pay" step appears in the guide (slice 013).
- Reports over a long period (a year) open in a few seconds and print without cutting rows.

## Requirements *(mandatory)*

### Functional Requirements

**Pay arrangements**

- **FR-001**: The system MUST let a member with `doctors.manage` (and the owner) give each doctor a pay arrangement
  made of: a fixed part (per shift, per day attended, or per month), a share part (percent or fixed amount per
  service line), deductions taken off before the percent, and an optional guarantee.
- **FR-002**: The system MUST offer ready arrangements: per shift, percent of collected, percent after lab, per
  check-up, salary + percent, higher of a guarantee or a percent, and no pay. Each asks only for its own numbers.
- **FR-003**: The share part MUST allow a default for the doctor and overrides per service category, per service and
  per branch; the most specific rule wins (service, then category, then branch, then the doctor's default).
- **FR-004**: The system MUST let the clinic set, per doctor, who carries a discount (shared, clinic, doctor), the
  earning basis (collection by default, or production), a withholding percent on payouts, and whether the doctor may
  see their own statement.
- **FR-005**: Lab and materials costs MUST come from a fixed cost on the service, a percent of the price, or a lab
  expense linked to the case, as the clinic sets per service. A linked cost that arrives after payout MUST appear as
  an adjustment with the bill, never change past rows.
- **FR-006**: Changing an arrangement MUST create a new version from a date; shares are always worked out by the
  version in force on the service date.
- **FR-007**: Each arrangement MUST show a plain-language preview with a worked example before it is saved.

**Earnings**

- **FR-008**: On the collection basis a payment MUST pass to each line's doctor a share in proportion to the part of
  the line it pays; a refund MUST take back the matching share on the refund's date, with its reason.
- **FR-009**: On the production basis the share MUST be earned when the invoice is issued and taken back on void.
- **FR-010**: Shift amounts MUST be earned per shift attended (first patient in, or "Doctor arrived" pressed), two or
  more shifts a day counting separately; an absent shift earns nothing.
- **FR-011**: A guarantee MUST pay the higher of the guarantee and what the period earned, never both, per shift, day
  or month as set.
- **FR-012**: A line MAY carry a second earner (assistant, anaesthetist) with their own fixed amount or percent.
- **FR-013**: Earnings MUST be worked out the same way on every PC and on the server, so offline work and sync never
  change a number. Every earning is an insert-only row that keeps the rule it was worked out under; corrections are new rows with a reason.

**Payouts, advances, adjustments**

- **FR-014**: A member with `doctors.pay` MUST be able to pay a doctor from their drawer (it joins the open cash day
  and lowers expected cash), or, with `cash.oversee`, from the safe, the bank or a wallet.
- **FR-015**: A payout above the doctor's balance MUST be recorded as an advance and need `doctors.manage` or an
  approval (slice 007).
- **FR-016**: An advance MUST be taken back from later earnings, all at once or in instalments set when it is given;
  a short month carries the rest forward.
- **FR-017**: A manual adjustment (bonus, penalty, correction) MUST need `doctors.manage` and a written reason.
- **FR-018**: Withholding MUST be taken off each payout at the doctor's percent and shown on the slip and statement.
- **FR-019**: The desk MUST show, at the end of a doctor's shift, the amount due with "Pay"; the slip prints in Arabic
  or English.

**Statements**

- **FR-020**: A statement for any period MUST list every earning line, shift, guarantee, deduction, adjustment,
  advance, payout and withholding, with start and end balances that add up, and "still to come" from unpaid
  invoices.
- **FR-021**: Statements MUST print (A4 and receipt width) and export to PDF and Excel.

**Reports**

- **FR-022**: The Reports tab MUST open on the day's summary: income by method, expenses, doctors' shares, net,
  patients seen, new patients, no-shows, each drawer's difference.
- **FR-023**: The system MUST provide these reports, each with period, branch and (where it applies) doctor filters:
  income (by day, method, doctor, service, category, branch), expenses and net, doctors (earned, paid, balance),
  services (count, income, average price), cash days, patients (new, returning, source), appointments (booked,
  attended, no-show, cancelled, busiest hours), debts (who owes, by age), activity log.
- **FR-024**: Every report MUST print and export to PDF and Excel, with numbers identical to the screen.
- **FR-025**: When the last drawer of a branch closes, the owner's devices MUST show a notice that opens that day's
  summary.
- **FR-026**: The month page (slice 014) MUST show doctors' shares and net after them.

**Access, rules, safety**

- **FR-027**: New permissions: `doctors.manage` (arrangements, adjustments, advances), `doctors.pay` (payouts within
  the balance), `reports.view` (the Reports tab). Reception presets get `doctors.pay`; the accountant gets all three.
- **FR-028**: The server MUST check every payout, advance and adjustment again and keep a rule-breaking one flagged in
  "To review", like other money rows.
- **FR-029**: Every screen MUST work in Arabic (Egyptian and Gulf wording) and English, right-to-left and
  left-to-right, with the clinic's currency.
- **FR-030**: The guided steps (slice 013) MUST include "Set each doctor's pay" in setup and "Pay the doctors" at the
  end of the day.

### Key Entities *(include if feature involves data)*

- **Pay arrangement (version)**: a doctor, a start date, the fixed part, the default share, the discount rule, the
  earning basis, withholding, guarantee, and whether the doctor sees the statement.
- **Share rule**: an override of the share for a service, a category or a branch within one arrangement version.
- **Service cost**: how a service's lab or materials cost is known (fixed, percent, linked bill).
- **Shift attendance**: a doctor, a date, a shift of the schedule, how it was marked.
- **Doctor earning**: one insert-only row: the doctor, the source (payment, refund, shift, guarantee, linked cost),
  amounts before and after deductions, the arrangement version used.
- **Doctor payout**: an amount, the account, the cash day when from a drawer, withholding, the member who paid.
- **Advance**: an amount, its instalments, what is left.
- **Adjustment**: an amount with a reason, the member who made it.
- **Report**: a saved view of a report with its filters (optional), and the day's summary per branch.

## Success Criteria *(mandatory)*

- **SC-001**: For a test month, each doctor's statement matches a hand calculation exactly for each of the seven
  ready arrangements, including part payments, refunds, discounts, linked lab bills and an advance.
- **SC-002**: The owner sets a doctor's arrangement in under 1 minute with a ready arrangement, and the preview is
  right first time in a usability test with three owners.
- **SC-003**: A receptionist pays a doctor at the end of a shift in under 15 seconds, and the day's closing comes out
  right with the payout in it.
- **SC-004**: The day's summary, the closing reports, the month page and the doctors' statements show the same totals
  for the same period, every time.
- **SC-005**: A report for a full year of a busy clinic (50,000 payments) opens in under 5 seconds on a typical
  reception PC and exports with the same numbers.
- **SC-006**: Work done offline on two PCs gives the same doctor balances after sync as the same work done online.
- **SC-007**: No earning, payout or adjustment row is ever changed or deleted; every correction has a reason and a
  name.

## Assumptions

- Collection basis is the default because the Master Plan sets it and it protects the clinic from unpaid invoices.
- Rates in the presets are empty: the owner types them. Examples in the app use 50% (Egypt) and per-shift amounts in
  the clinic's currency; they are examples only.
- Insurance shares (slice 016) and treatment plan instalments (slice 017) feed the same earnings when they land: an
  insurer's payment is a payment.
- The app applies the withholding percent the clinic types and does not give tax advice.
- Email and WhatsApp delivery of the daily summary wait for Phase 2 messaging.
- Inventory-based material costs wait for an inventory module; until then materials come from a fixed or percent
  cost on the service or a linked expense.
