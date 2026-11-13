# Implementation Plan: Visit, Invoice and Collection

**Branch**: `claude/keen-cray-0nswum` (spec directory `005-visit-invoice-collection`) | **Date**: 2026-11-13 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/005-visit-invoice-collection/spec.md` (5 clarifications), and
the owner's direction for this plan: *"plan it according to our docs so it helps our customers a lot and
covers all their needs; make it customizable through app settings; do the Supabase part and the admin
control part."*

## Summary

The slice replaces the clinic's paper money book. After the visit, reception opens one side sheet, ticks
the services from the doctor's slip (most used first), sees them priced from the clinic's price list,
adjusts a price or gives a discount within her limit, and collects: in full, in part, from credit, by any
of the clinic's payment methods. A receipt prints on A5 or A4. Balances, deposits, refunds and voids work
offline and never edit a money row. The owner shapes all of it in **Settings → Money and receipts**, sees
rule breaches under **To review**, and the platform admin sees each clinic's billing health in the admin
console without seeing its money.

Key technical choices:
- **No money row is ever updated** (R1): invoices, lines, voids and payments are insert-only; an invoice's
  status is derived. Money has no sync conflicts by construction.
- **One server door for money** (R2): `record_money` keeps every well-formed row, even from a member turned
  off meanwhile, and writes `review_flags` for broken rules, never refusing them.
- **One ledger** (R8): balance = invoices − payments; deposits, credit use, overpayment and refunds into
  credit are payment rows of different kinds.
- **Exact money maths** (R5): integer minor units, line and invoice discounts, largest-remainder spreading,
  the clinic's rounding step for cash.
- **PDF on the PC** (R13): `pdf` + `printing`, embedded IBM Plex fonts, works offline.

## Technical Context

**Language/Version**: Dart 3.12+ on Flutter 3.44+; SQL (Postgres 17 on Supabase)

**Primary Dependencies**: existing (`flutter_bloc`, `get_it`, `dartz`, `go_router`, `powersync`,
`supabase_flutter`, `easy_localization`, `uuid`, `timezone`, `phone_numbers_parser`) plus **two new
packages**: `pdf` (document building) and `printing` (system print dialog, save as PDF, raster preview for
goldens). Both pure Dart with Windows support (research R13). `file_selector` for the logo if not already
present.

**Storage**: Supabase Postgres (dev project `cusbnavrvygblecvqlcj`) with RLS; PowerSync local SQLite.
Eight new synced tables, three views, three functions, one Storage bucket; see
[data-model.md](data-model.md) and [contracts/server-contract.md](contracts/server-contract.md).

**Testing**: pure rule tests (`DiscountMath`, `PaymentSplit`, `InvoiceStatus`, `RefundRules`,
`VisitBillingDiff`); real-database data-source tests (`TestDatabase`); cubit tests; one widget flow per
story with fakes; goldens for the sheet and a rendered receipt page; the locator test; pgTAP
`money_security.test.sql` (12 checks); the offline two-PC test (tag `sync`).

**Target Platform**: Windows desktop first; tablet layouts below 900 px.

**Project Type**: desktop app + Supabase backend + static admin console (single repository).

**Performance Goals**:
- record, bill and collect a 3-service visit in under one minute by a trained receptionist (SC-001);
  the sheet opens in under 300 ms and saving takes under 200 ms locally;
- receipt ready to print in under 3 s (SC-006);
- balance query under 20 ms for a patient with 500 money rows;
- "To review" item visible within one minute of a row reaching the server (SC-005).

**Constraints**: every money action offline except owner decisions and settings saves; integer minor
units only; no money row updated or deleted; numbers never repeat across PCs; Arabic and English, RTL and
LTR, on screen and on paper; keyboard-complete; design system only.

**Scale/Scope**: per branch per day about 200 visits, 250 invoices, 300 payment rows; up to 10 branches;
8 user stories; 8 new tables; about 9 screens, sheets, dialogs and settings sections; 2 PDF documents;
1 admin console card.

**Unknowns**: none blocking. To prove early while building: `pdf` Arabic shaping with IBM Plex Sans
Arabic (fallback: Noto Naskh Arabic, OFL); PowerSync upload through an RPC for insert-only tables (the
connector already calls RPCs for `merge_row`).

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| # | Principle | Result | How |
| --- | --- | --- | --- |
| I | Runnable vertical slices | Pass | 8 stories, each usable alone; build order below follows priority (US1 + US2 are the MVP) |
| II | Offline-first | Pass | All money actions local and offline; numbers from the PC (R3); conflict-free insert-only money (R1); owner decisions and settings are the only online actions, and are shown as such; offline two-PC test |
| III | Money is append-only | Pass | Insert-only money with derived status (R1); reversals with reasons (void row, negative refund); balances are views/queries (R8); integer minor units (R5); `record_money` never refuses a rule breach, flags it (R2, R9); idempotent upload by id. Cash day attachment deferred to 006 with `cash_day_id` kept null |
| IV | The database is the authority | Pass | RLS select-only on money; writes only via `record_money`; re-checks permissions, limits, refunds, totals, licence; pgTAP 12 checks incl. tenant isolation; `docs/SUPABASE.md` per migration |
| V | Nothing is lost | Pass | Audit for typed/edited prices, discounts, voids, refunds, settings, decisions; events for every money step (R14); duplicate voids recorded |
| VI | Reception UX contract | Pass | One sheet for record + bill + collect, keyboard shortcuts, pre-filled amount, plain refusal messages, balance at arrival |
| VII | Arabic and English | Pass | Strings classes and JSON; receipts and slips in the screen's language with RTL; owner reasons and method names in each language |
| VIII | Clean architecture | Pass | `visits` and `billing` features; one use case per action; domain pure; locator test |
| IX | Generic core | Pass | Visits and invoices speak of contacts and items; country behaviour (rounding, method names) is data |
| X | Tests | Pass | Rules, data sources, cubits, flows, goldens, pgTAP, offline test |
| XI | Scope discipline | Pass | Cash day (006), approvals (007), licence enforcement (008), doctor shares (015), insurance (016), plans and instalments (017), VAT, thermal printers deferred |
| XII | Phase 2 guard rails | Pass | Events and diagnoses recorded for later; no automation here |
| XIII | Premium, consistent design | Pass | Existing components; new ones (bill line, method chips, money timeline) in the gallery with goldens |

Gate result: **pass**. Re-checked after Phase 1 design: **pass**; one note: two new dependencies (`pdf`,
`printing`) are justified in research R13 (no in-house alternative for printable Arabic documents
offline).

## Decisions taken for the owner (Egypt and the Gulf)

All in [research.md](research.md); each can be revisited.

1. **Customizable money settings** (R6): fee due moment, collect-now prompt, slip on arrival, cash
   rounding step, paper, copies, header and footer text, show balance and list price, logo, phone, address.
2. **Payment methods are the clinic's own** (R7): start with Cash, Card, InstaPay, Mobile wallet; rename
   for the Gulf (Mada, K-Net, Benefit Pay, Apple Pay), add, reorder by dragging, turn off; each has a kind
   so cash logic stays right.
3. **Reason lists the owner edits** for discounts, voids and refunds, as for moves and cancellations.
4. **Discount limits per role** set from the same screen (R15); approvals above the limit come in 007.
5. **Cash rounding** (R5): percent discounts round to the clinic's step (whole pound by default in Egypt),
   always in the patient's favour.
6. **Deposits and credit** (R8): credit is offered, never applied silently; overpayment becomes credit.
7. **Fee on arrival** (R11): the invoice is created at check-in with Collect now / Not yet; changing
   services later replaces an unpaid invoice or adds an extra one.
8. **Receipts** (R13): A5 by default, A4 option, one or two copies, reprints marked "Copy", save as PDF.
9. **To review** (R9): the owner accepts or reverses; also flags money taken while the licence had expired,
   ready for slice 008.
10. **Admin console** (R16): billing health per clinic (counts, review items, numbering check, settings,
    sync issues), never amounts or patients.
11. **Left for later**: cash drawer and day (006), approvals (007), licence enforcement (008), doctor shares
    (015), insurance (016), plans and instalments (017), VAT/e-invoicing for Saudi Arabia and Egypt's ETA,
    thermal printers, WhatsApp receipts (backlog).

## Project Structure

### Documentation (this feature)

```text
specs/005-visit-invoice-collection/
├── spec.md
├── plan.md                  # this file
├── research.md              # decisions R1–R18
├── data-model.md            # tables, settings, views, events, audit
├── quickstart.md            # 20 validation scenarios
├── supabase-steps.md        # session steps and owner steps
├── contracts/
│   ├── server-contract.md   # 16 migrations, record_money, decide_review_flag, sync, pgTAP
│   ├── domain-contract.md   # rules, entities, use cases, repos
│   ├── ui-contract.md       # entry points, sheet, money tab, To review, settings, PDFs
│   └── admin-contract.md    # admin console billing health
├── checklists/requirements.md
└── tasks.md                 # next step: /speckit-tasks
```

### Source Code (repository root)

```text
lib/
├── core/
│   ├── money/                       # Money value type, MoneyFormat (currency, digits), shared by features
│   ├── documents/                   # DocumentPrinter (pdf + printing), fonts, page frame (A5/A4, RTL)
│   ├── strings/                     # VisitStrings, BillingStrings, MoneySettingsStrings
│   ├── db/                          # local schema: 8 tables; cols classes
│   ├── sync/data/synapse_connector.dart   # routing: record_money, merge_row, server-only
│   └── router/                      # /review, /settings/money
├── features/
│   ├── visits/
│   │   ├── domain/                  # visit entities, ToothSite, MostUsed, repo, use cases
│   │   ├── data/                    # local datasource, models, repo impl
│   │   └── presentation/            # visit slip document, services/diagnoses picker
│   ├── billing/
│   │   ├── domain/                  # DiscountMath, PaymentSplit, InvoiceStatus, RefundRules, VisitBillingDiff, MoneyNumber, use cases
│   │   ├── data/                    # local datasource (one-transaction record), MoneyQueries, remote (RPCs), repo impls
│   │   └── presentation/            # record-and-collect sheet, money tab, collect/deposit/void/refund dialogs, To review, receipt document
│   ├── queue/ booking/              # arrival hooks: arrival invoice, balance chip, print slip
│   ├── patients/presentation/       # Money tab and balance chip
│   ├── settings/presentation/       # Money and receipts screen (5 sections)
│   ├── setup/                       # new "Money and receipts" step
│   └── dev_gallery/                 # gallery entries; test clinic money data
supabase/
├── migrations/                      # the 16 migrations
└── tests/money_security.test.sql
powersync/sync-config.yaml           # eight new queries
admin/index.html                     # Billing health card, overview tiles, list columns
test/
├── features/visits/ …               # rules, data source, flows
├── features/billing/ …              # rules, data source, cubits, flows, goldens
└── core/money/, core/documents/     # Money, receipt rendering
```

**Structure Decision**: same single app and `supabase/` folder as slices 001–004. Two features because
recording what the doctor did (`visits`, clinical) and money (`billing`, insert-only, audited) change for
different reasons and are owned by different permissions; `core/money` and `core/documents` because slices
006 (cash day), 015 (doctor accounts) and later printing reuse them.

## Build order (one user story at a time)

1. **Foundation**: migrations 1–15 with pgTAP and advisors; local schema and sync for the eight tables;
   connector routing; `core/money`; strings; `pdf`/`printing` spike with Arabic.
2. **US1 Record and collect (MVP)**: `DiscountMath` (no discounts yet), `MoneyNumber`, record-and-collect
   sheet, receipt PDF, Money tab basic.
3. **US2 Fee due moment**: settings Billing section, arrival invoice, Collect now / Not yet,
   `VisitBillingDiff`.
4. **US3 Discounts**: line + invoice discounts, rounding, limits, reasons, settings Discounts section.
5. **US4 Balance, deposit, credit**: `PaymentSplit`, collect from profile, deposit, credit use, balance at
   arrival.
6. **US5 Void and refund**: dialogs, permissions, refund receipts, settings Corrections section.
7. **US6 Visit slip** and **US7 Diagnoses and tooth**.
8. **US8 To review**: `decide_review_flag`, To review screen, badge.
9. **Settings completion**: Payment methods section, Receipts section with logo and preview; setup-guide
   step.
10. **Admin console**: migration 16, overview tiles, list columns, Billing health card.
11. **Polish**: test clinic money data, gallery and goldens, glossary, `docs/SUPABASE.md`, Master Plan
    §6.5 (insert-only status, `invoice_voids`, payment kinds), offline two-PC test, final gate.

## Complexity Tracking

| Item | Why needed | Simpler alternative rejected because |
| --- | --- | --- |
| `record_money` RPC instead of RLS inserts | Constitution III: never refuse a money row for a rule; must accept rows from members turned off meanwhile | RLS insert policies can only accept or refuse, and `my_org_ids()` drops turned-off members |
| Two new packages (`pdf`, `printing`) | Offline printable receipts in Arabic and English | Hand-made printing through a web view needs network fonts and a heavier stack |
