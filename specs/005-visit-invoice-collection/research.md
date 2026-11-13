# Research and decisions: Visit, Invoice and Collection (slice 005)

Each decision gives the choice, why, and what was rejected. They follow the constitution (III money is
append-only, II offline-first, IV the database is the authority) and the Master Plan (§4 sync rules,
§6.5–6.7 schema, §7.6–7.7 modules). The owner's direction for this plan: *"help our customers a lot,
cover all their needs, make it customizable through app settings, and do the Supabase part and the
admin control part."*

## R1 · Nothing about money is ever updated, not even the status

- **Decision**: `invoices`, `invoice_lines`, `payments` and the new `invoice_voids` are insert-only
  (trigger `forbid_change`). An invoice's status (open, partly paid, paid, overpaid, void) is
  **derived** from its payments and its void row, never stored. A void is its own row in
  `invoice_voids` (one per invoice, unique), with the reason and who voided it.
- **Why**: the constitution allows status columns to change, but a status column written on two PCs
  offline needs a merge rule, and a derived status cannot disagree with the money it describes. With no
  updates at all, money tables have no sync conflicts by construction (Master Plan §4).
- **Rejected**: `invoices.status` and `void_reason` columns updated in place (Master Plan §6.5 wording):
  needs `merge_row`, field times, and a rule for "PC A voided, PC B collected" at the same moment.

## R2 · Money reaches the server through one function that never refuses a rule breach

- **Decision**: the PC uploads money rows through `record_money(p_table text, p_row jsonb)`, a security
  definer function, not through table inserts. It:
  1. checks the row is well formed (columns, types, same-clinic references, amounts in range) and that
     its author (`created_by`) is the caller's own member row **in that clinic, active or not**;
     anything malformed is refused, and the PC parks it in "Needs attention" as today;
  2. inserts it with `on conflict (id) do nothing` (uploading twice has no effect);
  3. checks the business rules and writes a `review_flags` row for each one broken (R9).
  Money tables have select policies only; there is no insert policy, so nothing bypasses the function.
- **Why**: RLS insert policies can only accept or refuse. A refused money row would be parked on the
  PC, which is exactly the "discarded money" the constitution forbids. `my_org_ids()` also excludes
  turned-off members, so a payment taken just before the owner turned a member off would be refused;
  the function looks the member up directly instead.
- **Rejected**: an insert policy plus an after-insert flag trigger (refuses turned-off members, and
  permission checks would refuse instead of flag); Edge Function (needs the network path PowerSync
  already has, and duplicates auth).

## R3 · Numbers made on the PC, per kind

- **Decision**: invoices `CAI-A-I000123`, receipts `CAI-A-R000123` (branch code, PC code, kind letter,
  six-digit serial), using the existing `NumberingService` and `local_counters`, each kind with its own
  counter, taken in the same transaction as the row, and reconciled at start like patient numbers.
  One receipt number can cover several payment rows saved together (a payment split over invoices, or
  a payment plus the extra put in credit).
- **Why**: offline PCs never repeat a number (SC-004) and the pattern is the one reception already
  knows from patient numbers. The kind letter tells an invoice from a receipt when read aloud.
- **Rejected**: a server sequence (needs the network); one counter for both kinds (receipt numbers
  would jump).

## R4 · The price is a snapshot on the line

- **Decision**: when a line is added, the PC resolves the price with the existing `PriceResolver`
  (slice 003: doctor and branch, doctor, branch, clinic) and stores on the invoice line the
  `list_price_minor` (what the price list said, or null), the charged `unit_price_minor`, and
  `price_source` = `rule` | `typed` (no list price) | `edited` (changed from the list price). A
  typed or edited price writes an audit row. Later price changes never touch existing invoices.
- **Why**: FR-005, FR-006 and the clarification "reception can always edit the service cost". Keeping
  the list price beside the charged price lets the owner see every edited price in reports, since an
  edited price is not a discount (clarification 2).
- **Rejected**: storing only the charged price (the owner loses sight of price edits).

## R5 · Discounts: per line and per invoice, exact to the piastre, rounded the clinic's way

- **Decision**:
  - Each line may carry a discount (amount or percent, with a reason); the invoice may carry one more
    (amount or percent, with a reason) (clarification 1).
  - The invoice discount is spread over the lines in proportion to their amount after line discounts,
    using the largest-remainder method, so the shares add up exactly to the invoice discount. Each
    line stores `discount_minor` (its own), `invoice_discount_share_minor` and `total_minor` (net).
  - Percent discounts are rounded to the clinic's **rounding step** (setting `money.round_minor`:
    1 piastre, 50 piastres, 1 pound (default for EGP), 5 pounds), always in the patient's favour
    (the discount rounds up, so the total rounds down). Amount discounts are never rounded.
  - The limit check: (sum of line discounts + invoice discount) ÷ subtotal × 100 ≤ the member's
    `max_discount_pct`. Subtotal = sum of qty × charged unit price.
- **Why**: Egyptian desks do not handle piastres in cash; a 7% discount on 350 must give a total
  the receptionist can collect. Exact allocation keeps doctor shares (slice 015) correct.
- **Rejected**: floating point percent maths (forbidden by constitution III); rounding each line
  separately (the total drifts).

## R6 · Every money behaviour is a clinic setting (the owner's "make it customizable")

- **Decision**: a new `money` object in `organizations.settings`, edited through `set_clinic_rules`
  (extended), and a new **Settings → Money and receipts** screen with these sections:

  | Setting | Values | Default |
  | --- | --- | --- |
  | When the visit fee becomes due | `on_visit` (when the visit is recorded) / `on_arrival` | `on_visit` |
  | Ask "collect now?" at arrival | on / off (only with `on_arrival`) | on |
  | Print the visit slip on arrival | on / off | off |
  | Rounding step for percent discounts | 1, 50, 100, 500 minor units | 100 (EGP), 1 (other currencies with 3 decimals use 1) |
  | Receipt paper | `A5` / `A4` | `A5` |
  | Receipt header and footer text | free text in each language, ≤ 200 | empty |
  | Show the patient's balance on receipts | on / off | on |
  | Show the list price beside edited prices on receipts | on / off | off |
  | Copies to print | 1 or 2 (patient and clinic) | 1 |
  | Payment methods | add, rename (both languages), reorder by dragging, turn off, "needs a reference" | Cash, Card, InstaPay, Mobile wallet |
  | Discount reasons | owner-edited list, both languages (same pattern as slice 004) | family, staff, follow-up, loyal patient, doctor's request |
  | Void reasons | owner-edited list | wrong patient, wrong service, entered twice |
  | Refund reasons | owner-edited list | patient returned, overcharged, service not done |
  | Discount limit per role | percent 0–100, or "no limit" | Owner: no limit; Receptionist: 10% |
  | Who may void unpaid invoices / refund | per role (permissions) | Owner and Receptionist / Owner only |

  The clinic logo, name, address and phone on receipts come from `organizations.brand` (Master Plan
  §6.1), edited in the same screen.
- **Why**: Egyptian and Gulf clinics differ on exactly these points (fee at the desk or after, cash
  rounding, a carbon copy for the clinic, InstaPay vs. Mada/Benefit/K-Net names). All of them are data,
  not code branches (constitution IX).
- **Rejected**: per-branch money settings (no clinic asked; branches share one owner and one policy);
  a free-form receipt designer (scope).

## R7 · Payment methods are a synced table, not a settings list

- **Decision**: `payment_methods` (mergeable through `merge_row`): `code`, `kind`
  (`cash` | `card` | `transfer` | `wallet` | `other`), `name_i18n`, `needs_reference`, `sort`,
  `is_active`. The four starting rows are created per clinic with deterministic ids
  (`DeterministicId.of(org, 'pm:<code>')`) by `create_clinic` and by the migration for existing clinics.
  A method is never deleted, only turned off, because payments point to it.
- **Why**: payments reference a method by id (Master Plan §6.5); slice 006 totals by `kind`
  (cash vs. everything else) for closing the drawer. Gulf clinics rename the methods (Mada, Apple Pay,
  K-Net, Benefit Pay); the `kind` keeps cash logic correct whatever the name.
- **Rejected**: methods as a JSON list in settings (no stable id to reference, no `kind`).

## R8 · Balances, credit, deposits, overpayment, refunds: one ledger, derived views

- **Decision**: the patient's balance = sum of `total_minor` of their non-void invoices − sum of their
  payment rows' `amount_minor`. Positive = owes; negative = in credit. Computed locally in SQL on the PC
  (same query as the server view `v_contact_balance`), never stored.
  `payments.kind`:
  - `payment`: money in against an invoice (`invoice_id` set);
  - `deposit`: money in with no invoice (credit);
  - `refund`: money out (negative), `reverses_payment_id` set, method = how it was paid back;
  - `credit_use`: moves credit onto an invoice without moving cash: two rows saved together, one
    `-X` with no invoice and one `+X` on the invoice, sharing `group_id`; their method is null and
    cash reports skip them;
  - `opening_balance`: reserved for imports (Master Plan), not offered in this slice.
  Rules on the PC:
  - Paying from the profile splits the amount over open invoices oldest first, one `payment` row each,
    one receipt number for all (FR-017).
  - Paying more than owed saves the extra as a `deposit` row under the same receipt (FR-016).
  - "Refund into credit" = a `refund` row (−X, method null) + a `deposit` row (+X), same group.
  - A refund never exceeds the payment minus earlier refunds of it (FR-021).
  - Two PCs paying the same invoice offline: both rows are kept; the invoice is "overpaid" and the
    extra shows as the patient's credit, which reception can refund (spec edge case).
- **Why**: one ledger keeps "balance = invoices − payments" true to the piastre (SC-002) with only
  inserts, and slice 006 can attach cash rows to a cash day without reshaping anything.
- **Rejected**: a separate `credits` table (two ledgers to reconcile); payment allocation tables
  (more rows, no benefit while one payment row belongs to one invoice).

## R9 · "To review": what the server flags, and how the owner decides

- **Decision**: `review_flags` (Master Plan §6.1), created only by `record_money`, synced to the
  clinic's PCs (read-only there). Rules checked on arrival:
  - `over_discount_limit`: line + invoice discounts above the author's role limit at upload time;
  - `no_permission`: the author's role lacks `billing.collect`, `billing.void` or `billing.refund`
    for that row;
  - `member_disabled`: the author was turned off when the row arrived;
  - `over_refund`: refunds of a payment exceed it (two PCs refunding offline);
  - `licence_expired`: the clinic's latest licence row (admin console, `subscriptions`) ended before the
    row's time and is not in grace. Recorded now so the owner and the admin see it; enforcement on the
    PC is slice 008.
  - `void_with_payments`, `totals_mismatch`: see data-model §8 and §11.
  The owner decides through `decide_review_flag(p_id, p_decision, p_reason)`: `accepted` closes it;
  `reversed` requires the reversing row id (a void or refund the owner just saved on the PC), so the
  money effect is always a visible row, never a silent change. Both write `audit_log`.
  Deciding needs the network (it is the owner checking the server's verdict); seeing the list works
  offline.
- **Why**: constitution III and Master Plan §4 ("the server never discards money").
- **Rejected**: flags made on the PC (a PC cannot know a member was turned off meanwhile); deciding
  offline through `merge_row` (a status on a server-made row; not worth the merge rules now).

## R10 · Visits are clinical records, mergeable; invoices are the money truth

- **Decision**: `visits` and `visit_items` are mergeable (`merge_row`, soft delete, field times), like
  appointments. A visit links its appointment (`appointment_id`) when any. Visit items are the services
  and diagnoses ticked (Master Plan §6.4). Removing an item is a soft delete with an audit row.
  Invoices carry `visit_id` and `appointment_id` (both nullable, never updated).
- **Why**: a visit's notes, diagnoses or tooth number can be corrected later without touching money;
  the invoice is what is owed and is corrected only by R1/R11 rows.

## R11 · "Fee due on arrival" and changing services later

- **Decision**:
  - With `money.fee_due = on_arrival`, the arrival use case (slice 004) also creates the invoice for the
    booked service, in the same transaction, with `appointment_id` set and no `visit_id`; the arrival
    step then offers **Collect now** / **Not yet** (clarification 5). Walk-ins with no service get no
    invoice; they are billed when the visit is recorded.
  - Recording the visit finds the appointment's invoices and compares their lines with the ticked
    services:
    - same services → nothing new is billed; the visit is linked;
    - invoice unpaid and services differ → `invoice_voids` row (reason code `services_changed`) and a
      new invoice with all ticked services;
    - invoice paid in part or full → added services go on an extra invoice; a removed paid service
      needs a refund by someone with `billing.refund` (the screen says so).
  - Undoing an arrival (slice 004) voids the unpaid arrival invoice with reason `arrival_undone`; a
    paid one stays and the screen offers a refund.
- **Why**: FR-008–FR-010 with insert-only money.

## R12 · The flow is built for speed: one screen, keyboard first

- **Decision**: "Record visit and collect" is one side sheet (like the patient sheet): services on the
  left (the doctor's most used first, search, quick add), the bill on the right (lines, price edit
  in place, discount, total), collect at the bottom (amount pre-filled with what is owed, method chips,
  reference only when the method needs one, "Use credit" when the patient has credit). `Enter` saves and
  prints; `F8` opens it from the queue's selected patient. "Most used" = count of the doctor's
  `visit_items` in the last 90 days on this PC's data; new doctors use catalog order.
- **Why**: SC-001 (under a minute) and constitution VI (reception UX contract).

## R13 · Receipts and slips: PDF made on the PC

- **Decision**: add the `pdf` and `printing` packages (both pure Dart + platform print dialog, maintained,
  Windows supported). Documents are built from local data, so they work offline; IBM Plex Sans Arabic and
  IBM Plex Sans are embedded from `assets/fonts`, right-to-left for Arabic. Paper A5 or A4 (clarification 3),
  one or two copies. The receipt can also be saved as a PDF file. Reprint is available from the patient's
  money tab and is marked "Copy".
- **Why**: FR-023, FR-024, SC-006. No thermal printer support in this slice (clarification 3).
- **Rejected**: printing through a web view (heavier, offline fonts harder); server-made PDFs (offline).

## R14 · Events for history and Phase 2

- **Decision**: new event types written by the PC in the same transaction: `visit_recorded`,
  `diagnosis_recorded` (one per diagnosis, `data.tag`), `invoice_issued`, `invoice_voided`,
  `payment_received`, `deposit_received`, `payment_refunded`, `balance_reminded` (arrival showed
  "owes"). Amounts in `data` as minor units.
- **Why**: Master Plan §6.3 "written from day one"; the patient's history screen shows them.

## R15 · Permissions and limits

- **Decision**: new permission keys: `visits.record`, `billing.collect` (also deposits and credit use),
  `billing.void`, `billing.refund`, `billing.review` (decide "To review"). Defaults (clarification 4):
  Owner all; Receptionist `visits.record`, `billing.collect`, `billing.void`. Discount limit in
  `roles.limits.max_discount_pct` (Owner: absent = no limit; Receptionist: 10). Money settings use the
  existing `settings.clinic`. A new `set_role_money(p_role uuid, p_patch jsonb)` lets the owner change a
  role's money permissions and limit from Settings → Money (the full role editor is slice 007).
- **Why**: FR-029, FR-012; slice 007 builds on the same keys.

## R16 · The admin console (owner's request: "the admin control part")

- **Decision**: extend the platform admin console (specs/admin-console) with money **health**, not
  money **content**:
  - Overview: invoices and payments recorded in the last 7 days (counts) across all clinics, open
    "To review" items, money rows refused as malformed (from `sync_issues`).
  - Clinics list: a "Billing in use" column (last money row time) and an open "To review" count.
  - Clinic detail: counts of invoices, payments, voids, refunds (7 and 30 days), open review flags by
    rule, the clinic's money settings (read-only: fee due, paper, methods), and a **numbering check**
    (any repeated invoice or receipt number; must be zero).
  - No amounts or patient names are shown to platform admins.
  New functions `admin_money_health(p_org)` and two fields added to `admin_overview` and
  `admin_list_clinics`, all behind `admin_assert()` and logged as today.
- **Why**: the admin needs to see that a clinic is billing, that nothing is stuck, and whether its
  licence expired while it was collecting money (R9), to support and to price the subscription.
  Showing clinics' revenue to the platform team is not needed and would be a privacy cost.
- **Rejected**: admin editing a clinic's money settings or rows (the owner's job; the admin can only
  read); totals in pounds (privacy).

## R17 · Sync and volume

- **Decision**: eight new tables in the clinic stream (`payment_methods`, `visits`, `visit_items`,
  `invoices`, `invoice_lines`, `invoice_voids`, `payments`, `review_flags`). Volume per branch per day:
  about 200 visits, 250 invoices, 300 payments; a year of a 3-branch clinic is under 1 M rows, well
  within PowerSync's per-device limits (Master Plan §3). History older than two years can be limited
  per stream later (backlog), not now.
- **Upload routing** in `SynapseConnector`: `invoices`, `invoice_lines`, `invoice_voids`, `payments`
  → `record_money`; `visits`, `visit_items`, `payment_methods` → `merge_row`; `review_flags` is
  download-only.

## R18 · Tests

- Pure Dart: `DiscountMath` (allocation, rounding, limit), `PaymentSplit` (oldest first, overpayment),
  `InvoiceStatus`, `RefundRules`, `VisitBillingDiff` (R11), number formats.
- Data sources on the real local database (`TestDatabase`): balance query, record visit + invoice +
  payment in one transaction, numbering never repeats.
- Cubits and one widget flow per story, with fakes; goldens for the new sheet and the receipt PDF's
  first page rendered to an image.
- pgTAP `money_security.test.sql`: no direct insert, no update or delete, tenant isolation,
  `record_money` keeps a rule breach and flags it, refuses a malformed row and someone else's row,
  idempotent upload, `decide_review_flag` owner only, admin money health admin only.
- The offline two-PC test (tag `sync`): two PCs collect the same invoice offline → both kept,
  credit shown, numbers distinct.
