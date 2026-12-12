# 032 — Accounts UX (money workstream, rounds 1–3)

Owner's first priority: money in the clinic app, walked as owner, accountant, cashier, receptionist and doctor.
Round 1 (pushed earlier): expense scope (clinic / branch / doctor-chargeable), vendors & labs with bills on account and
statements, shared image compression, checkout pre-ticks the doctor's services, Desk "To pay" keeps 7 days, doctor's
server-computed "still to come", "Owed to vendors" on the month page.

## Round 2 — what was built

| # | Story | Where |
|---|-------|-------|
| A1 | A one-off expense can name a vendor: "Pays their bills" (lowers what is owed) or "Paid on the spot"; what is owed is shown; their usual item and name are filled. Paying a vendor's bills never names a doctor or a patient's service (the bill on account already charged the lab cost to the doctor — it would be charged twice). | Expense form |
| A2 | **Visits not invoiced**: every patient who left the room, and every visit recorded without a queue ticket, with no live invoice (a voided invoice counts as none), for a date range and branch; value at list prices; **Bill now** per row opens the checkout with the doctor's services ticked. Linked from the Desk's "To pay" block (which keeps only 7 days) and from Reports › Money. Open to reports.view, billing.issue, billing.collect. | `/reports/not-invoiced` |
| A3 | The vendor statement PDF carries the clinic logo. | Vendor › Print / Save PDF |
| A4 | Widget tests: vendor bill sheet (amount to the piastre, doctor field only for doctor-chargeable items), vendor statement screen (owed, Pay offers exactly that). | `test/features/vendors/` |
| C | **Money at a glance** (owner's 30-second view): today / this week / this month / last month, per branch or all; collected, billed, patients owe, expenses, doctors' share, net, owed to vendors; collected per doctor and per service (they add up to "collected"); **Money slipping away**: unpaid invoices oldest first with **Collect** per patient, visits not invoiced (→ list), operations waiting for a decision incl. held ones (→ review, billing.review only), cash-day differences (→ cash days report). Same rows and rules as the reports (IncomeParts, DoctorShares), so figures agree. | `/reports/money`, first entry in Reports › Money |
| B-fix | "Bank transfer" is a starting payment method (code `c_bank`, kind transfer, needs a reference) for new and existing clinics. | migration 20270520020000 |

Role visibility (C): only `reports.view`. Those roles' PCs receive every payment (readiness D1), so the figures are never
built from part of the rows; a PC without payments never sees the page (no wrong figure is possible). The not-invoiced
list reads visits, queue tickets and invoices only, which reception's PCs hold.

## Round 2 — money walkthrough (code + targeted tests)

Legend: **OK** works and is right to the piastre; **Fixed** fixed this round; **Open** found, not fixed (severity).
Evidence: existing pgTAP (`supabase/tests/*`), Dart tests (`test/features/billing|cash|doctor_pay|expenses`), and code reading.

| Story | Role | Result | Piastre-exact? | First-time clarity | Offline | Double click / empty value | Status |
|---|---|---|---|---|---|---|---|
| Invoice without discount | cashier, receptionist | Record-visit sheet issues one invoice; services from catalogue | yes (integers, `DiscountMath`) | clear | saves locally, syncs later | Save is `isLoading`/busy-guarded; no service ticked → Save disabled with reason | OK |
| Invoice with discount (amount / %) | cashier | `DiscountMath`: % rounds the remainder down in the patient's favour; line + invoice discounts spread by largest remainder | yes | discount dialog shows % and limit | yes | empty discount = none | OK |
| Discount above the role's cap | cashier | sheet shows "above your limit", asks approval; server `record_money` refuses without approval | yes | clear | approval needs the server (stays pending until online) | — | OK |
| Collect full / partial | cashier | collect dialog prefilled with what is owed; partial pays oldest invoice first (`MoneyRules.oldestFirst`), surplus becomes credit | yes | clear | yes | dialog route ignores taps while closing; 0 / empty amount → button disabled | OK |
| Deposit before service | receptionist | arrival money prompt; payment without invoice, later used as credit | yes | clear | yes | — | OK |
| Refund | cashier | refund dialog capped by `maxRefund` (payment minus earlier refunds) | yes | clear | yes | cap enforced on server too | OK |
| Void an invoice with payments | accountant | void with reason; payments become patient credit (not lost); review flag raised | yes | reason required | yes | reason empty → disabled | OK |
| Patient balance & old dues | cashier | `PatientMoney` (open invoices oldest first, credit); hidden for roles without payments (`seesPayments`) | yes | clear | yes | — | OK |
| Family payer | receptionist | balances follow the contact root (`ContactRoot.ids`), merged/family records roll up | yes | payer named on the card | yes | — | OK |
| Cash day open → transactions → close with a difference | cashier | expected = opening + cash in − transfers; difference chip none/small/large; closing report prints | yes | clear | yes; clock guard refuses a set-back PC clock | close sheet busy-guarded | OK |
| "Reopen" / next day | cashier | a closed day is never reopened; a new day can be opened the same date; money arriving late into a closed day is counted as "late" in the Cash days report | yes | "Open day" offered from the expense form and Desk | yes | one open day per PC | OK (by design) |
| Transfers between accounts, cash-ins | cashier, accountant | transfer / cash-in dialogs; reversal adds back | yes | clear | yes | busy-guarded | OK |
| Expense with bill photo | cashier | photo compressed (shared utility), kept on the PC, uploaded later; PDF untouched | n/a | clear | yes (upload queue) | photo discarded when the form closes unsaved | OK |
| Recurring expenses (rent, salaries) | accountant | supported as **templates** with a "due this month" strip (`template_due`, `due_strip`); "Record" opens the form prefilled; never auto-posted | yes | clear | yes | "use this amount from now on" only when ticked | OK (already present) |
| Expense linked to a vendor (one-off) | accountant | was only possible from the vendor's Pay button | — | — | — | — | **Fixed** (A1) |
| Paying a lab's bills while naming a doctor/service | accountant | would add a second `cost_link` (doctor charged twice) | **no** | — | — | — | **Fixed** (A1: cleared in form and on save; test) |
| Doctor pay plans / rules / earnings | owner | plans, rules, earnings hook at billing time; statement builder shared with reports | yes (statement fixtures) | plan preview | yes | — | OK |
| Lab deductions via vendor bills | owner | a lab bill on account linked to a patient's service corrects the doctor's share (`cost_link`) on the bill's day; reversal takes it back | yes | lab bill sheet links the service | yes | — | OK |
| Payout / month-end | owner, accountant | payout limited by what is owed (`payout_limit` pgTAP); month-end dialog | yes | clear | payout needs open day / account like expenses | busy-guarded | OK |
| Doctor's own statement | doctor | own rows only; "still to come" from the server on a PC without payments; hidden offline rather than wrong | yes | clear | hidden offline | — | OK (round 1) |
| Review queue, held operations accept / reject | owner, accountant | held rows outside every total until accepted; reject needs a reason; nobody decides their own operation except the owner (`ReviewRules.mayDecide` + server `decide_review_flag`) | yes | "held" note on the row | decisions need the server | reason required | OK |
| Payment methods per cash account | owner | cash → drawer; each non-cash method has a destination account (`payment_destinations`) | yes | "Where does this money go?" | yes | — | OK |
| Bank transfer as a method | owner | had to be added by hand as a custom method | — | — | — | — | **Fixed** (seeded `c_bank`) |
| Visits not invoiced beyond 7 days | receptionist, owner | only via reports, no action | — | — | — | — | **Fixed** (A2) |
| Owner's 30-second view | owner | spread across daily summary, debts, cash days, review, vendors | — | — | — | — | **Fixed** (C) |
| Leak counts on a PC without payments | doctor, assistant | money view not reachable (reports.view only) | n/a | n/a | n/a | — | OK |
| Instalment plans for long treatments | receptionist, owner | agreement on invoice/plan, allocation from ordinary payments | yes (server trigger + same Dart rule) | editor says what is left to place | yes (one row syncs whole) | Save busy-guarded and disabled until rows add up | **Fixed** (§D) |
| Server guard: an expense with `pays_vendor` and an `invoice_line_id` / doctor | — | refused by a server trigger | yes | — | — | — | **Fixed** (round 3) |
| Money view: vendors and review are clinic-wide | owner | marked "Whole clinic" on the tile and the review line when a branch is chosen | — | stated | — | — | **Fixed** (explicit scope) |
| Browser walkthrough on app.bondxtech.com | — | not done this round (cost); covered by code reading + widget/SQL tests | — | — | — | — | — |

## D — Instalment plans (round 3: built)

For long treatments (orthodontics, implants): an **agreement** to pay an agreed total as a down payment and N
instalments. Never a second ledger: every collection is an ordinary payment (`record_money`), so cash days, receipts,
holds, reports and balances are unchanged. QA2 F53: a collection carries the agreement and the instalment it pays
(`payments.schedule_id` / `schedule_seq`); on a plan with no invoice it is a deposit LINKED to the agreement (never put on
another invoice), a server trigger refuses an instalment already collected, and a linked deposit counts as paid until it
is spent as credit.

**How an ortho case is invoiced (decision).** Recommended: **one invoice for the agreed total**, issued when the
treatment starts (the normal checkout with the plan's services; a discount brings it to the agreed price), then
**Split into instalments** on the patient's money. Every collection is a payment on that invoice and pays the oldest
instalment first. Still possible: **an invoice per visit** — the agreement is then attached to the treatment plan only,
and what is paid on the invoices of the plan's visits counts (a visit counts once the plan's step names it,
`treatment_plan_items.visit_id`; see 031 F-07). A plan-only agreement can be linked to the invoice later ("Link an
invoice"; its rows are kept when the totals match).

| Piece | Where |
|---|---|
| `payment_schedules` (one row = the agreement and its instalments, `instalments` jsonb `[{seq, due_on, amount_minor}]`, seq 0 = down payment; `invoice_id` and/or `treatment_plan_id`; `active`/`cancelled`). One row so a PC never holds a header without its rows: the totals rule cannot be half-synced. | migration `20270520030000_acct_instalments` |
| Server rules (trigger on every write): rows add up to `total_minor` to the piastre, whole piastres, unique seq, 1–120 rows; on an invoice, `total_minor` = the invoice total and the person is the invoice's; a voided invoice takes no new/relinked agreement; one live agreement per invoice. Written only by `save_payment_schedule` (billing.collect or billing.issue; owner always; author = caller; licence); a PATCH is laid over the stored row. Read like invoices (D1 map). | same |
| Allocation: `payment_schedule_lines(id, on)` — net paid on the agreement's live invoices (payments + credit used − refunds; a held payment is not in `payments`), oldest due first → `paid / partly_paid / due / overdue` (past its day, not fully paid) / `stopped` (cancelled or invoice voided). A refund lowers what is paid and re-opens from the latest back; a void stops the agreement (its payments became credit as before). Dart `InstalmentRules.allocate` is the same rule for the PC. | SQL + `lib/features/instalments/domain` |
| Editor: down payment (today), number of monthly instalments, first date (same day each month, the 31st → month end), **Split equally** in whole pounds with the last row taking the rest; every date and amount editable; the sum line says what is left to place; Save only when the rows add up. | `InstalmentEditorSheet` |
| Treatment plan: **"اتفقنا على السعر والأقساط"** on a proposed/accepted plan (agreed price editable, starts at the estimate; saving keeps a proposed plan Proposed unless "The patient agreed" is ticked, which accepts it in the same step; then the plan shows its agreement (paid of total, overdue, next, Collect, Link an invoice, Print). | plan card |
| Person profile: **Instalments** section — "Instalment overdue X" / "Next instalment X on D", each plan with its rows and states, **Collect** (one tap: the collect dialog on the plan's invoice, prefilled with what is overdue or the next instalment), Edit, Link an invoice, Print agreement, Cancel; **Split into instalments** for an unpaid invoice. | `PatientInstalmentsSection` |
| Desk: arriving patients show **"عليه قسط مستحق"** (overdue or due today; tap collects). The arrival money prompt no longer asks for later instalments (only what is due). | `ArrivingNow`, `promptArrivalMoney` |
| Money at a glance: **Instalments overdue** (amount, due this week, patients most behind with Collect, open the list), per branch (the plan's branch). | `InstalmentsLeak` |
| **أقساط مستحقة** list (`/reports/instalments`, Reports › Money): Overdue / Due this week / All; totals overdue, this week, still to collect; per row Collect, Call (`tel:`), **WhatsApp reminder** (opens WhatsApp Web with the prepared text for the person to send by hand — nothing is sent by the app — and notes `balance_reminded` on the history, the event the flows already know). | `InstalmentsDueScreen` |
| Documents: **instalment agreement** PDF (rows, states, paid, left, terms, two signature lines); every **receipt** of a patient with a live plan carries "Instalments: X left, next Y on D". | `InstalmentAgreementPdf`, `ReceiptPdf` |
| Who: see figures with billing.collect, billing.review or reports.view (those PCs hold the payments); make/edit with billing.collect or billing.issue; Collect with billing.collect. | `instalments_wiring.dart` |
| Tests: pgTAP `acct_instalments.test.sql` (24: totals, invoice total, whole piastres, permissions doctor/accountant/not author, allocation, overdue, refund re-open, re-split, RLS other clinic, void stops, pays-vendor guard); Dart `instalments_test.dart` (split, month ends, allocation, digest), widget `instalment_editor_sheet_test.dart`. | |

Round 2 Low findings closed: a server trigger refuses an expense that both pays a vendor's bills and names a doctor or
a patient's service line (`bad_row` / `pays_vendor_with_service`); Money at a glance marks "Owed to vendors" and the
review line **"Whole clinic"** when a branch is chosen (vendors are billed and paid across branches, so a per-branch
figure would be wrong).

## E — When the doctor earns on long treatments (round 4: built)

Owner decision: *"For orthodontics and implants the doctor by default earns from what the patient has actually
PAID; the owner can change it: the doctor takes his full share at once (the clinic finances the instalments), an
outside doctor settled with by a fixed fee, or a pay per step (e.g. implant placement)."* The existing share rules
(percent / amount, service / category / branch rules, discount rule, lab deduction, vendor-bill corrections) are
unchanged; the **earning mode** says only **when** the share is earned.

| Mode | When the doctor earns | Refund / void | Agreement or plan cancelled mid-way | Lab cost |
|---|---|---|---|---|
| `on_collection` — "من كل دفعة يدفعها المريض" (**default for every instalment agreement**) | proportionally as the patient pays the case's invoice: target = share of what is paid, booked on the payment's day; a fully paid case = the full share exactly | a refund takes back proportionally; a void takes back everything earned on the invoice | keeps what was earned; unpaid instalments earn nothing ("still to come" drops to 0 for a cancelled agreement); if the patient later pays the balance anyway, it earns | **up-front**: the whole lab cost comes off the first collections (40% × (paid − lab)), so the doctor never earns on money that only covered the lab; vendor-bill corrections (`cost_link`) unchanged |
| `on_invoice` — "نصيبه كله مرة واحدة" (clinic finances) | the whole share at once (from the invoice, or from the moment the mode is set) | refund: nothing changes (the clinic financed); void: taken back | keeps the full share (the clinic bears non-payment) | in the share, as today |
| `on_step` — "عن كل خطوة تخلص" | when a treatment-plan step is marked done: the step's price × the doctor's rate (service → category → branch → plan rule), independent of payments. **Capped**: when the agreed price is below the plan's estimate every step is scaled by agreed ÷ estimate, so the steps never exceed the doctor's share of the agreed price. Payments earn nothing on the case's invoice lines | a step set back to "not done" (or deleted) is taken back; refunds/voids of the invoice change nothing | keeps the steps done; nothing for steps not done | catalogue lab estimate of the step's service comes off when the plan deducts lab |
| `fixed_fee` — outside / visiting doctor | a fixed amount per step (set on the step, with the step's doctor) when the step is done; and/or a fixed fee per case (on the plan) when the plan is marked done. No percentage | step undone: taken back; refunds/voids: nothing | steps done stay; a per-case fee is earned only when the plan is done (otherwise the owner adds an adjustment) | none (a fixed fee) |

**Where it is set (most specific wins), and shown in plain Arabic where it is set:**
a fixed fee on one of the doctor's steps of the case (he is then paid by fees only in that case) → the agreement
(`payment_schedules.earning_mode`, at agreement time in the instalment editor) → the treatment plan
(`treatment_plans.earning_mode`, "أجر الدكتور في الخطة دي" on the plan card) → the doctor's service/category rule
(`doctor_pay_rules.earning_mode`; editor: Settings › Doctors › Pay › Advanced › "Different shares" › the rule dialog, for a service or a specialty) → the doctor (`doctor_pay_plans.long_mode`, Settings ›
Doctors › Pay › Advanced) → the clinic (`organizations.settings.doctor_long_mode`, same screen, `set_doctor_long_mode`)
→ `on_collection`. Ordinary invoices (no agreement, no plan terms) keep the pay plan's basis exactly as before.
Each place shows the mode in force in one sentence: "د. أحمد بياخد 40% من كل دفعة يدفعها المريض." and where it comes
from. Only the owner or doctors.manage may set modes and fees (server trigger `earning_terms_guard`; reception still
makes agreements).

**Who computes (money correctness).** The server books the earnings of **case invoices** (an invoice with an agreement,
or an invoice of a treatment plan with an agreement or earning terms): for every line and earner it replays the events
(invoice, payments, refunds, mode changes, void) into a cumulative target and books the difference to what is already
booked as one `doctor_earnings` row (`accrual = 'case'`; steps `step` / `step_fee`; per case `case_fee`). Hence:
to the piastre; idempotent (a re-sync or a second PC books nothing); a PC that wrote a row before it saw the agreement
is corrected; held payments (`money_holds`) earn nothing until accepted (accepting inserts the payment and books its
share then); partial payments are just less paid. PCs leave case invoices to the server (`EarningsHook.isCase`).
**A mode change** applies to later events only (`earning_mode_changes` is the audit and the history); switching to
`on_invoice` books the rest at once; a mode set when the agreement is made applies from the case's start (this is how
the default takes back a production-basis doctor's invoice share when the invoice is split into instalments).
**Payouts never exceed earned**: case rows are ordinary earnings, so the existing payout limit counts them.
**Outside doctor**: a doctor record with no login (no member) — nothing new; reports and statements stay per doctor.

**Statement and month-end**: shares (incl. instalment shares), "for treatment steps", "fixed fees" are separate totals;
"still to come" = unpaid ordinary invoices + unpaid instalments (shown "of which from unpaid instalments"), plus
"steps still to do" and "fixed fees still to come" (server `doctor_case_dues`; `doctor_owed_lines` now leaves case
invoices out so nothing is counted twice; hidden offline rather than wrong).

| Piece | Where |
|---|---|
| Migration (applied) | `20270520040000_acct_earning_modes` (columns, `earning_mode_changes`, guards, engine, triggers, `doctor_case_dues`, `set_doctor_long_mode`, `save_payment_schedule` + `merge_row` learn the new columns) |
| pgTAP | `supabase/tests/acct_earning_modes.test.sql` 30/30: ortho 12 instalments with a refund and the production-basis takeback, implant on_step (placement + crown, cap, undo, steps to come), outside doctor fixed fee + case fee, clinic-financed on_invoice with non-payment, mode change mid-plan (audited), held payment, idempotent re-sync, permissions. `acct_instalments` 24/24, `015_doctor_pay` 22/22 still pass |
| Dart | `EarningMode`/`EarningModes` (resolve, preview), `Earning.accrual`, statement kinds `stepPay`/`fixedFee` and the to-come figures, `EarningModePicker`, `PlanEarningSlot`; tests `earning_modes_test.dart`, `earning_mode_picker_test.dart` |
| PowerSync | new columns in `sync-config.yaml` (doctor_earnings.accrual, doctor_pay_plans.long_mode, doctor_pay_rules.earning_mode, payment_schedules.earning_mode, treatment_plans.earning_mode/doctor_fee_minor, treatment_plan_items.doctor_id/doctor_fee_minor) — **deploy pending** |

Decisions to confirm (round 4): lab cost up-front on `on_collection`; card fees not deducted on case invoices;
`on_step` capped by scaling to the agreed price; a doctor with any fixed step fee in a case is paid by fees only in
that case; a per-case fee is earned only when the plan is marked done; a cancelled agreement shows nothing still to
come; card fees are NOT deducted on case invoices (see round 5).

### E.5 — round 5: the service / specialty mode editor and two follow-ups
- **Editor (one home).** The mode of a service or a specialty lives in the doctor's pay rule: Settings › Doctors › Pay ›
  Advanced › "Different shares" › add / open a rule for a service or a specialty. The dialog has the same picker as the
  doctor and clinic levels (as the doctor's setting / from each payment / whole share at once / per step done / fixed fee),
  the plain sentence ("د. أحمد بياخد 40% من كل دفعة يدفعها المريض"; the rate is the rule's own), and the line "المصدر:
  محدد لهذه الخدمة" (or where the inherited mode comes from). The rules table has a "When earned" column. A branch rule
  has no mode. Only the owner or `doctors.manage` sees the picker enabled. `fixed_fee` here means the doctor of that service
  is paid by the fees typed on the plan's steps (or the plan's case fee): no percentage on the long treatment; the dialog
  says so. No catalogue-side editor (one home on purpose: the rule is per doctor, which is where the money is decided).
- **Switch books at once.** Switching the clinic default (`set_doctor_long_mode`), a doctor's `long_mode`, or a rule's
  `earning_mode` now re-syncs the clinic's open cases immediately (migration `20270520050000_acct_mode_switch_books_now`,
  `_case_resync_org`; idempotent, books only the difference). Previously only agreement / plan switches did. pgTAP
  `acct_earning_modes` is 33/33 (doctor-level and clinic-level switch to on_invoice book the rest at once).
- **Card fees on instalment cases: decision = not deducted.** A card fee is per payment method and per payment; the case
  engine replays proportional shares from payment amounts, and a per-payment deduction would make a refund, a re-sync and
  a mode switch depend on the method of each payment. Ordinary invoices keep deducting the fee as the doctor's pay plan
  says; on a case invoice the clinic bears the processor fee (the owner can raise the doctor's percent instead).
- Tests: `test/features/doctor_pay/rule_mode_test.dart` (service level in the resolution, rule copyWith/equality, the rule
  dialog picks a mode, shows the sentence and the source and returns it).

## Decisions for the owner to confirm
- Money at a glance is for `reports.view` only (never a partial figure on a PC without payments).
- Visits not invoiced counts an arrival-fee invoice of the appointment as "invoiced" (same rule as the Desk).
- Paying a vendor's bills never carries a doctor or patient service; buy-on-the-spot from a lab still can.
- "Bank transfer" added as an owner-renamable starting method rather than a new system code.
- Ortho/implant cases: one invoice for the agreed total + instalments is the recommended path; invoice-per-visit
  stays possible (plan-only agreement). Note: a whole-treatment invoice earns the doctor's share on the invoice day
  (pay rules as today); clinics that pay doctors per visit should bill per visit.
- Equal split rounds to whole pounds; the last instalment takes the rest. Default 6 monthly instalments, no down payment.
- The arrival prompt asks only for what is due: later instalments of a plan are left out.
- A WhatsApp instalment reminder is sent by hand (WhatsApp Web opens with the text) and noted as `balance_reminded`.
