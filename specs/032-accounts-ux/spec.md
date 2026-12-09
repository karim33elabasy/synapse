# 032 — Accounts UX (money workstream, rounds 1–2)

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
| Instalment plans for long treatments | receptionist, owner | not built | — | — | — | — | **Open (Medium)** — design below |
| Server guard: an expense with `pays_vendor` and an `invoice_line_id` | — | the client now never sends one; the server still accepts it | — | — | — | — | **Open (Low)**: add a BEFORE INSERT trigger on `expenses` that nulls `invoice_line_id`/`doctor_id` when `pays_vendor` |
| Money view: vendors and review are clinic-wide | owner | per-branch view shows them for the whole clinic (said in the branch help) | — | stated | — | — | Open (Low) |
| Browser walkthrough on app.bondxtech.com | — | not done this round (cost); covered by code reading + widget/SQL tests | — | — | — | — | — |

## D — Instalment plans (design; not built this round)

Not built: it did not fit the remaining effort, and a half-built schedule that reception trusts would be worse than none.

- Table `invoice_instalments` (migration in the 2027052… range): `id, org_id, invoice_id, treatment_plan_id uuid null`
  (link for agent `core`'s treatment plans, `lib/features/treatment_plans`, migrations 2027056002*), `due_on date`,
  `amount_minor bigint > 0`, `sort`, `note`, standard audit columns, `deleted_at`. RLS and sync like `invoices`
  (roles with billing.collect / billing.review / reports.view). Sum of amounts must equal the invoice total (checked in
  the save RPC); a plan on a voided invoice is ignored.
- Collections stay ordinary payments. A pure rule allocates the invoice's paid-net to instalments in due order
  (oldest due first) → each instalment is paid / part-paid / due / overdue. No payment row changes.
- Making a plan: on the invoice in the patient's money section, "Split into instalments" (equal monthly by default,
  editable amounts and dates, last one takes the rounding remainder).
- Reminders: Desk "Instalments due" (today and overdue, with Collect), the person card shows "next instalment
  {amount} on {date}" / "overdue {amount}"; Money at a glance adds "Instalments overdue" as a leak. Optional follow-up
  task / WhatsApp reminder through the existing automation events (`instalment_due`).

## Decisions for the owner to confirm
- Money at a glance is for `reports.view` only (never a partial figure on a PC without payments).
- Visits not invoiced counts an arrival-fee invoice of the appointment as "invoiced" (same rule as the Desk).
- Paying a vendor's bills never carries a doctor or patient service; buy-on-the-spot from a lab still can.
- "Bank transfer" added as an owner-renamable starting method rather than a new system code.
