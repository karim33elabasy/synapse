# Research: Doctor Pay and Reports (slice 015)

The owner asked for a plan that fits every polyclinic in Egypt and the Gulf, matches or beats what competing clinic
software offers, and stays simple and easy to customise.

## Part A. The market

### A1. How polyclinics pay doctors

| Arrangement | Where it is common | Notes |
|---|---|---|
| Fixed amount per shift (بالشيفت / النبطشية) | Egyptian polyclinics: GP, paediatrics, internal medicine, evening shifts | Two shifts a day are paid twice. A shift with no patients is still paid if the doctor came. |
| Percent of what is collected (نسبة من التوتال) | Egypt, all specialties; 30–60% | Collected, not invoiced: the clinic carries no risk on unpaid bills. |
| Percent after lab / materials (بعد خصم المعمل) | Dentistry, ophthalmology (lenses), physiotherapy (devices) | Associates abroad: 30–35% of collections with lab deducted first; 35% after lab ≈ 31.5% of gross ([Dental Economics](https://www.dentaleconomics.com/practice/article/14074431/options-for-associate-compensation), [ADA](https://www.ada.org/resources/careers/compensation-as-an-employee-or-associate-dentist)). Arab payroll tools attach the lab bill to the deduction: "an unexplained deduction costs more trust than it saves" ([Dentolize](https://dentolize.com/ar/payroll/)). |
| Fixed amount per check-up (بالكشف) | Egypt, consultants who come for a few hours | Follow-ups (إعادة) are often free to the patient and earn nothing, or a smaller amount. |
| Different percent per kind of work | Dentistry, dermatology, surgery | For example 60% on check-ups and 40% on procedures. |
| Salary + percent | Egypt (resident doctors), the Gulf (most doctors) | Saudi consultants: salary plus about 10–14% after the clinic's direct costs ([expat.com forum](https://www.expat.com/en/forum/middle-east/saudi-arabia/1031206-doctor-salary-in-private-hospital.html); anecdotal). |
| Guarantee (the higher of a minimum or the percent) | New doctors, slow branches | A guarantee with no link to work removes the reason to produce, so it is "the higher of", never both ([Bulletproof Dental Practice](https://www.bulletproofdentalpractice.com/associate-dentist-pay-structure/)). |
| Doctor carries part of the discount | Egypt | Usually the discount is shared, so the percent is worked out on the price after the discount. |
| Card fee deducted | Some clinics | The bank's fee on card payments comes off before the percent. |
| Withholding on payouts | Doctors paid as outside professionals | The clinic types the rate. The app does not advise on tax. |
| Advance (سلفة) and recovery | Egypt, very common | Recovered from later earnings, all at once or in instalments. |
| Cash settlement at the end of the shift | Egypt, very common | Paid from the drawer, so the drawer's closing must include it. |
| Monthly settlement by bank | The Gulf, larger clinics | A statement with every line, then one transfer. |

### A2. What competitors offer

| Product (market) | Doctor pay | Reports | Gap we close |
|---|---|---|---|
| Easy Clinic, Pioneers (Egypt) | Salary only, percent only, or both. Final account per period ([pioneers-solutions.com](https://pioneers-solutions.com/programs-clinics-management-program)). | Services and check-up counts. | No shifts, no lab deduction, no guarantee, no advance recovery. |
| Tabib Soft (Egypt) | Doctors' percents and dues ([tabibsoft.com](https://tabibsoft.com/)). | Unified financial reports for a multi-branch complex, per room. | Not offline, no settlement from the drawer tied to the closing. |
| MedPro, Yolo, Medicakare (Egypt) | A "doctor percent" report ([medpro](https://medpro.easy-dev.net/), [yolo](https://yolo.clinic/ar/%D8%A8%D8%B1%D9%86%D8%A7%D9%85%D8%AC-%D8%A7%D8%AF%D8%A7%D8%B1%D8%A9-%D8%A7%D9%84%D9%85%D8%B1%D8%A7%D9%83%D8%B2-%D8%A7%D9%84%D8%B7%D8%A8%D9%8A%D8%A9/), [medicakare](https://medicakare.com/ar/%D8%A8%D8%B1%D9%86%D8%A7%D9%85%D8%AC-%D8%A7%D8%AF%D8%A7%D8%B1%D8%A9-%D8%B9%D9%8A%D8%A7%D8%AF%D8%A9-%D8%B9%D8%A8%D8%B1-%D8%A7%D9%84%D8%A7%D9%86%D8%AA%D8%B1%D9%86%D8%AA-%D9%85%D8%AC%D8%A7%D9%86%D8%A7)). | Income, expenses, services. | One flat percent; no versions, no statement a doctor can trust line by line. |
| Clinit, AxoOne, Medinous, Insta (Gulf) | Little or nothing public on commissions ([clinit.app](https://clinit.app/blog/best-clinic-management-software-saudi-arabia-2026), [axoone](https://axoone.net/clinic-management-software.html)). | MIS and financial reports; NPHIES and ZATCA e-invoicing. | Doctor pay is left to the accountant's spreadsheet. |
| CareStack (US dental) | Provider payroll counting lab case costs, daily minimum guarantees, production adjustments, additions and deductions ([carestack](https://carestack.com/dental-software/features/provider-payroll)). | Provider production and collection. | The model we follow for depth, made simple and Arabic-first. |
| Open Dental, Dentrix (US dental) | Pay on production or on collection via provider reports ([Open Dental](https://opendental.com/manual/productionincome.html)). | Production and income, A/R totals. | They report; they do not settle or keep a balance. |

**Our position.** Every arrangement above is one of seven ready presets, adjustable in a few fields. Every share is
explained line by line. Settlement happens at the desk in one tap and joins the cash day. Everything works offline.

### A3. What owners and reception need from reports

- **Owner, every evening:** did today make money? Income, expenses, doctors' shares, net, patients seen, no-shows,
  the cash difference. One screen, on the phone.
- **Owner, every month:** the net after doctors; which doctor, service and branch earns; who owes us; how the cash
  days went; who changed what.
- **Reception:** the day's own figures and what to pay each doctor tonight, nothing more.
- **Accountant:** the same numbers in Excel, matching the screen, for the bookkeeping program.

## Part B. Decisions

### R1. Earnings are stored at collection, with the rule used

- **Decision.** When a payment, refund or credit use is saved on the PC, the same local transaction inserts one
  `doctor_earnings` row per invoice line and earner. Each row carries a snapshot of the rule it used: the plan
  version, the rule's source (service, category, branch or plan), the rate, the base, and each deduction.
  - The id is uuid v5 of `payment|line|earner`. Two uploads, or two PCs, make one row.
  - Rows are insert-only. A refund makes negative rows. On the production basis, an invoice makes the rows and a void
    reverses them.
  - A linked lab bill and a shift attended each make their own row on their own day.
  - Period amounts are worked out from the stored rows and the shift marks when a statement is shown: the fixed
    month or day, the guarantee top-up, and advance recovery. They are deterministic once the period has ended.
  - Balances are computed queries (constitution III), never stored columns.
- **Rationale.**
  - Constitution III: "A doctor's earning is created when money is collected, with a snapshot of the rule used."
  - A later change to a plan, a category or a price never changes what was earned, so the statement a doctor was
    paid on stays true.
  - One Dart calculator (`DoctorPayCalculator`) writes the rows and draws the preview, so the preview and the real
    shares agree.
- **Late set-up.** A doctor without a plan earns nothing. When a plan is saved with an earlier date, "Apply to work
  since …" writes the missing rows for payments since that date that have none, never before the last payout.
- **Alternatives.** Working earnings out on the fly from payments and plans with no stored rows. Rejected: a moved
  service or an edited category would quietly change paid statements, and it breaks constitution III.

### R2. Paid periods are frozen

- **Decision.**
  - A plan version may not start on or before the doctor's last payout date (`merge_row`), and "Apply to work since"
    stops at that date.
  - A cost or a refund that arrives after a payout is a new row on its own day, so it shows in the next statement.
- **Rationale.** What the doctor was paid never changes under them.

### R3. One plan, four parts, seven presets

- **Decision.** `doctor_pay_plans` (versioned by `valid_from`) holds four parts:
  1. **Fixed part:** none, per shift, per day attended, or per month.
  2. **Share part:** none, percent (in basis points), or an amount per line; plus `doctor_pay_rules` overrides per
     service, category or branch. The most specific rule wins.
  3. **Deductions:** lab and external cost (on or off), card fee percent (on or off), and who carries a discount
     (shared, clinic or doctor).
  4. **Guarantee:** none, per shift, per day or per month, as the higher of the guarantee and the earnings.

  The presets fill these parts:

  | Preset | Fixed | Share | Deductions | Guarantee |
  |---|---|---|---|---|
  | Per shift | per shift | none | – | – |
  | Percent of collected | – | percent | discount shared | – |
  | Percent after lab | – | percent | lab on | – |
  | Per check-up | – | amount per line, follow-ups 0 by category rule | – | – |
  | Salary + percent | per month | percent | – | – |
  | Higher of guarantee or percent | – | percent | – | per day |
  | No pay | – | – | – | – |
- **Rationale.** The owner chooses words, not a formula. The advanced section reaches every other combination.
- **Alternatives.** A formula editor. Rejected: owners cannot check it and reception cannot explain it.

### R4. Collection basis by default; production per doctor

- **Decision.**
  - **Collection basis (default).** A payment on an invoice is spread over the invoice's lines in proportion to what
    each line still owes, by the same rule the invoice uses for an invoice-level discount. Each line's doctor earns
    their share of that part. A refund takes back the share of the payment it reverses. A `credit_use` counts as a
    payment on that day. A deposit earns nothing until it is used on an invoice.
  - **Production basis.** The share is earned on the invoice's date and taken back by a void.
- **Rationale.** This is Master Plan §7.10 and the clinic's protection against unpaid bills.

### R5. Lab and material costs

- **Decision.**
  - `catalog_items` gains `cost_kind` (none, fixed, percent) and `cost_value`. When a line is added, the PC fills
    the existing `invoice_lines.external_cost_minor` from it: fixed × qty, or percent of the line.
  - `expenses` gains `invoice_line_id` (optional). A "Lab" expense linked to a line makes an adjustment row in the
    calculation, dated on the expense's day: −(bill − line's external cost) × the doctor's share. The bill is shown
    beside it.
- **Rationale.** The estimate is known at the desk at once. The real bill corrects it openly, with its photo
  (slice 014).

### R6. Shifts attended

- **Decision.** A new table `doctor_shifts_worked`. Its id is uuid v5 of
  `org|shift_worked|doctor|date|period_id`, so two PCs marking the same shift write one row. A row is written when:
  - the doctor's first patient goes in during a shift period (`doctor_periods`) on that day, or
  - reception presses "Doctor arrived" on the doctor's card.

  An absent day (`doctor_day_status`, slice 011) blocks the mark. A day-attended fixed amount counts days with at
  least one mark.
- **Rationale.** No extra clicks on a normal day, a manual mark for the no-patient shift, and no duplicates.

### R7. Payouts, advances and adjustments as one money table

- **Decision.** `doctor_money`, insert-only, written only by a new `record_doctor_money(p_row)`:
  - **Kinds:** `payout`, `advance` and `adjustment`.
  - **Fields:** the amount, `withholding_minor`, the account, the cash day (when the account is a drawer), the
    reason, `instalments` (for an advance) and `reverses_id`.
  - **Server checks:**
    - permissions: `doctors.pay` for a payout; `doctors.manage` for an advance or an adjustment, or an approved
      `doctor_advance` approval;
    - the account: a drawer of this device, or `cash.oversee`;
    - the cash day must be open (else it is flagged as a late entry);
    - the reason is required for an adjustment and a reversal.
  - **Never refused:** like `record_expense`, a well-formed row that breaks a rule is kept and flagged in
    "To review".
  - **Balance:** the server does not recompute a balance (R1). When a payout exceeds the balance the PC shows, the PC
    writes two rows in one go: a `payout` up to the balance and an `advance` for the rest. The advance needs
    `doctors.manage` or an approval, so the server's permission check covers it.
  - **Cash:** `v_cash_day` and the PC's `cash_sql` subtract drawer payouts net of withholding (the cash that left
    the drawer).
- **Rationale.** This follows slice 014 exactly. It keeps one place for money rules and keeps closings right.
- **Advance recovery** is worked out (R1): each statement month takes the instalment, or less when earnings are
  short; the rest carries forward.

### R8. Reports run on the PC from synced data

- **Decision.** Reports are SQL over the local database plus the R1 calculator. Each report is a `ReportSpec`:
  - its filters;
  - its columns;
  - a query;
  - a `toRows()`.

  One page widget renders any spec. Print and PDF use the existing `pdf` package. Excel is a small `.xlsx` writer
  (SpreadsheetML in a zip) on the `archive` package already in the app, so no new dependency.
- **Rationale.**
  - Works offline.
  - The screen and the exports share `toRows()`, so the numbers are identical (FR-024).
  - 50,000 payments a year is small for SQLite with the right indexes (the payments date index exists; we add
    `invoice_lines(doctor_id)`).
- **Alternatives.** Server views over RPC. Rejected: they need the internet, and every report would be written twice.

### R9. The daily summary and the owner's notice

- **Decision.**
  - The summary is a report spec (`daily_summary`) per branch and day.
  - When the PC sees, through sync, the last cash day of a branch for a date closed, it adds an alert to the bell for
    members with `reports.view`: "The day closed at Main: net 12,400". The alert opens the summary.
  - Phone and OS notifications wait for Phase 2.
- **Rationale.** No server push is needed: every PC already syncs closings.

### R10. Permissions and role presets

- **Decision.** Three new permissions:

  | Permission | Group | Requires | Sensitive |
  |---|---|---|---|
  | `doctors.manage` | doctors | – | yes |
  | `doctors.pay` | cash | `cash.manage` | no |
  | `reports.view` | reports | – | yes |

  Presets:
  - owner: all;
  - accountant: all three;
  - branch manager: `doctors.pay` and `reports.view`;
  - receptionist and cashier: `doctors.pay`.

  Approval kind `doctor_advance`. Role limit `max_doctor_payout_minor` (0 = none), for clinics that cap what
  reception may hand over.
- **Rationale.** This matches the slice 007 and 014 pattern.

### R11. The rail and screens

- **Decision.**
  - **Money** opens the doctors' accounts: a list of doctors, each with today's due, balance and plan, plus "Pay".
  - **Reports** opens the day's summary with the report list beside it.
  - The desk's doctor card shows "Due today: 1,450 · Pay" after the doctor's last shift (or when the doctor leaves).
  - Settings › Doctors › Pay sets the plan, with a preview.
- **Rationale.** Two places, each for one job. Reception meets doctor pay only on the desk card.

### R12. Rounding and currency

- **Decision.**
  - All amounts are integers in minor units.
  - A percent is in basis points (40% = 4000).
  - Each line's share is rounded half up once; sums are exact.
  - Proportional spreading uses the largest-remainder method, so the parts always add up to the payment.
- **Rationale.** Statements must add up to the unit (SC-001).

### R13. Second earner (assistant, anaesthetist)

- **Decision.** `invoice_lines` gains `assistant_id` (a doctor, optional). The plan's share part has `assist_kind` and
  `assist_value` for when this doctor is the assistant. This is a P3 story: the invoice line editor gains an optional
  "Assisted by".
- **Rationale.** Dental and surgical clinics ask for it. It is optional, so it adds nothing for others.

### R14. Privacy of statements

- **Decision.** `show_statement` on the plan lets a doctor open their own statement in the room (the slice 010
  doctor scope). Other doctors' figures are never shown to a doctor.

### R15. What is left for later

- Insurer payments feeding shares: slice 016. They are just payments, so this works with no changes.
- Plan-instalment reports: slice 017.
- Email and WhatsApp delivery of the summary: Phase 2.
- An inventory-based materials cost: a later inventory module.
- Payroll for non-doctor staff: the backlog.
