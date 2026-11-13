# UI contract: Visit, Invoice and Collection (slice 005)

Design system only (`docs/DESIGN_SYSTEM.md`); every string in `VisitStrings`, `BillingStrings`,
`MoneySettingsStrings` with English and Egyptian Arabic (feminine voice) and glossary rows. Keyboard
complete; RTL and LTR. Desktop first, tablet below 900 px.

## Entry points

| Where | Action | Shortcut |
| --- | --- | --- |
| Queue (slice 004), a ticket in Done or In room | **Record visit** (primary) | `F8` |
| Queue / arrivals, a waiting ticket | **Print slip** | `Ctrl+P` |
| Arrival step (slice 004) | "Owes 300 · Collect" chip; with `on_arrival`: **Collect now** / **Not yet** | `Enter` / `Esc` |
| Patient profile | new **Money** tab; header chip "Owes 300" or "In credit 200"; buttons **Record visit**, **Collect**, **Deposit** | `F8`, `F9`, — |
| Shell navigation | **To review** badge for members with `billing.review` (count of open flags) | — |
| Settings | new **Money and receipts** entry | — |

## Record visit and collect (side sheet, ~960 px)

Three zones, one screen (research R12):

1. **Services and diagnoses** (start side): search field (focused), "Usually" chips for the doctor's
   most used services, tick list grouped by specialty; a second tab for diagnoses; per ticked service:
   qty stepper, tooth/body field (FDI keypad for dental specialties), note.
2. **Bill** (end side): one row per service: name, qty, **price field** (editable in place; shows
   "list 500" under it when edited, "typed" badge when there was no list price), line discount button
   (amount/percent toggle + reason chips). Below: subtotal, **Invoice discount** (amount/percent + reason),
   total in large type. A limit hint when discounting: "Your limit: 10%"; over it, the field turns red and
   Save is disabled with "Above your limit (10%)".
3. **Collect** (bottom bar): amount (pre-filled with what is owed today), method chips (active methods in
   order), reference field only when the method needs it, "Use credit (1,000)" switch when in credit,
   result line ("Leaves 300 owed" / "300 goes to credit"). Buttons: **Save and print** (primary, `Enter`),
   **Save without paying**, **Cancel**.

States: loading skeleton; price missing → line highlighted with "Type a price"; offline → no message;
saved → toast with the receipt number and **Reprint**.

When the appointment already has an invoice (fee on arrival): banner "Already billed at arrival:
Consultation 300 · paid 300" and the diff outcome before saving ("A new invoice will replace the unpaid
one" / "Added services go on a new invoice of 500" / "Removing a paid service needs a refund").

## Patient Money tab

Balance card (owes / credit), then a timeline newest first: invoices (number, status chip, total, paid),
payments, deposits, refunds, voids, each opening a detail side sheet with **Reprint**, **Void** (unpaid
and permission), **Refund** (paid and permission). Filters: All, Open, Paid, Void.

Dialogs: **Collect** (balance split preview "Pays INV …123 in full, 100 left on …130"), **Deposit**,
**Void** (reason chips + text), **Refund** (max shown, amount, reason, "Back to patient" (method) or
"Into credit").

## To review (route `/review`, owner)

List of open flags: rule in plain words, the money row (who, when, which PC, amount, patient), details
("Limit 10%, given 15%"). Actions: **Accept** (optional note) and **Reverse** (opens Void or Refund
pre-filled, then decides). Decided items under a "Decided" filter. Offline: list visible, actions show
"Needs internet".

## Settings → Money and receipts (route `/settings/money`, `settings.clinic`)

Sections (research R6), each saving on its own:

1. **Billing**: fee due (segmented: "When the visit is recorded" / "On arrival"), ask "collect now?"
   (switch), print slip on arrival (switch), rounding step (segmented: 0.01 / 0.50 / 1 / 5, in the
   clinic currency).
2. **Payment methods**: drag-to-reorder list (as clinic rules lists), add, rename in both languages,
   kind, needs reference, turn off; the last cash method cannot be turned off.
3. **Discounts**: per role: limit field (percent) or "No limit"; reasons list (add, rename, hide, reorder).
4. **Corrections**: who may void unpaid invoices and who may refund (per role switches); void reasons;
   refund reasons.
5. **Receipts**: paper (A5 / A4), copies (1 / 2), header and footer text in each language, show balance,
   show list price; logo upload, phone and address; **Preview receipt** (renders a sample PDF).

Each section shows "Needs internet to save" when offline (settings go through server functions, as in
slice 004's clinic rules).

## Documents (PDF)

- **Receipt** (A5 or A4, the screen's language, RTL for Arabic): logo, clinic name, branch, header text;
  receipt number, date and time, patient name and number; lines (service, tooth, qty, price, discount,
  total); subtotal, discounts with reasons, total; paid now, method, reference; balance after (when on);
  received by; footer text; "Copy" watermark on reprints.
- **Refund / deposit receipts**: same frame, titled accordingly.
- **Visit slip**: patient, number, age, doctor, date, ticket; tick boxes of the doctor's 12 most used
  services and 12 diagnoses; lines for tooth/notes.

## Setup guide and gallery

- The setup guide (slice 004) gains a step "Money and receipts" (methods, fee due, logo).
- Dev gallery: the sheet, the money tab, the review list, receipt preview; goldens in both languages.
- "Fill a test clinic" also records visits, invoices, payments, a deposit, a refund and a void for the
  generated bookings.
