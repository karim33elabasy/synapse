# Implementation Plan: Cash Day and Today Screen

**Branch**: `claude/keen-cray-0nswum` (spec directory `006-cash-day-today`) | **Date**: 2026-11-14 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification (3 clarifications) and the owner's direction: *"plan well, premium UI and UX,
the Supabase logic too, every scenario a clinic in Egypt or the Gulf can meet, chosen in settings, best
practices."*

## Summary

Every PC gets its own drawer and a **cash day**: opened with a blind count (a notes-and-coins grid per currency),
attached to every payment taken on that PC, closed with a blind count that reveals the expected cash and the
difference, and never changed afterwards. Cash leaves the drawer by **transfers** to the bank, the safe or the
owner. Money that reaches the clinic after its day was closed is kept and raised as a **late entry**; a large
difference is raised for the owner. The **Today screen** becomes reception's home: five large actions with
shortcuts, today's appointments and queue, the money card, and the **colleague** panel with the two guided flows of
a visit plus start- and end-of-day steps. Slice 005's leftovers come along: the logo on receipts, the "owes"
history entry, and the diagnosis list.

Key choices (research):
- **Insert-only cash rows through `record_money`** (R2): opening, closing, transfers; a day is open while it has no
  closing row; flags instead of refusals (late entry, difference, expected mismatch).
- **Expected cash is computed** from the rows on the PC and on the server (R3); the closing keeps a snapshot that
  the server re-checks.
- **Everything regional is data** (R4, R5, R9): denominations per currency, three-decimal Gulf currencies, day
  change hour for late-night and Ramadan hours, float to keep, transfer destinations, threshold, home screen.

## Technical Context

**Language/Version**: Dart 3.12+ on Flutter 3.44+; SQL (Postgres 17 on Supabase)

**Primary Dependencies**: existing only (`flutter_bloc`, `get_it`, `dartz`, `go_router`, `powersync`,
`supabase_flutter`, `easy_localization`, `pdf`, `printing`, `file_selector`). No new package.

**Storage**: Supabase Postgres (dev `cusbnavrvygblecvqlcj`) with RLS; PowerSync local SQLite. Four new synced
tables, one local-only table, two views, `settings.cash`; see [data-model.md](data-model.md) and
[contracts/server-contract.md](contracts/server-contract.md).

**Testing**: rules (`CashMath`, `WorkingDate`, `Denominations`, `DayGuard`, `GuidedFlows`); data on
`TestDatabase`; one widget flow (blind closing); pgTAP `cash_security` (6); locator test.

**Target Platform**: Windows desktop first; tablet layouts below 900 px.

**Project Type**: desktop app + Supabase backend + static admin console.

**Performance Goals**: open or close a day in under 30 s (SC-003); Today screen first paint under 500 ms with 200
appointments; live updates from another PC within 5 s (SC-005).

**Constraints**: offline for opening, closing, transfers; insert-only money; blind count; clock guard; RTL/LTR on
screen and paper; three-decimal currencies exact.

**Scale/Scope**: 1–6 PCs per branch, one day per PC per date, ~300 payments per day per PC; 9 user stories;
4 synced tables; ~6 screens, sheets and dialogs; 1 PDF (closing report).

**Unknowns**: none blocking. To prove while building: the confirmation prompt for migration 4 (owner may paste
it), and the `printing` dialog with the closing report on Windows.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| # | Principle | Result | How |
| --- | --- | --- | --- |
| I | Runnable vertical slices | Pass | 9 stories, each usable; MVP = US1–US3 + US6 |
| II | Offline-first | Pass | Open, close, transfer offline; numbers from the PC; local guided-step ticks |
| III | Money is append-only | Pass | Cash days, closings, transfers insert-only; day closed by a closing row; corrections on a later day; clock guard; late rows kept and flagged; drawer money carries `cash_day_id` |
| IV | The database is the authority | Pass | `record_money` re-checks expected, permissions, threshold; RLS select-only; pgTAP 6 checks |
| V | Nothing is lost | Pass | Audit for every cash action; reasons for differences and reversals; count details kept |
| VI | Reception UX contract | Pass | Today screen, five actions with shortcuts, one-button guided steps, plain refusals |
| VII | Arabic and English | Pass | Strings classes; closing report in the screen's language with RTL; owner-named accounts in both languages |
| VIII | Clean architecture | Pass | `cash` and `today` features; billing reads the open day through a domain port |
| IX | Generic core | Pass | Regional behaviour is data (denominations, hour, threshold, float), no country branches |
| X | Tests | Pass | Rules, data, one flow, pgTAP, locator |
| XI | Scope discipline | Pass | Expenses, payouts, approvals, the steps engine, bank reconciliation deferred |
| XII | Phase 2 guard rails | Pass | `balance_reminded` event only |
| XIII | Premium, consistent design | Pass | Existing components; new denomination grid, step card and action tile in the gallery |

Gate result: **pass**. Re-checked after design: **pass**.

## Decisions taken for the owner (Egypt and the Gulf)

1. One drawer per PC, owned by the PC (clarification 1); the owner can close a PC's day from their own PC when the
   PC is gone.
2. Blind count with a notes-and-coins grid per currency, including KWD, BHD and OMR with three decimals (R4).
3. Differences above an owner-set amount go to "To review" (clarification 3); defaults 50.00 or 5.000 by currency.
4. A day change hour (default 04:00) for evening clinics and Ramadan (R5).
5. A float to keep in the drawer, with a transfer suggestion at closing (R8).
6. Transfer destinations are the clinic's own accounts: banks, safe, owner, wallets (R1, R8).
7. Cash collection without an open day: asked to open (default) or opened automatically and flagged (setting).
8. Non-cash totals per method with a "matches the machine/bank" tick at closing.
9. The Today screen is the receptionist's home; the owner can make it everyone's.
10. Left for later: expenses and doctor payouts (1B), approvals (007), steps engine (013), bank reconciliation.

## Project Structure

### Documentation

```text
specs/006-cash-day-today/
├── spec.md · plan.md · research.md (R1–R15) · data-model.md · quickstart.md (19 scenarios) · supabase-steps.md
├── contracts/ server-contract.md · domain-contract.md · ui-contract.md · admin-contract.md
├── checklists/requirements.md
└── tasks.md                # next: /speckit-tasks
```

### Source Code

```text
lib/core/region/denominations.dart          # notes and coins per currency
lib/features/cash/{domain,data,presentation} # days, closings, transfers, accounts, cash days list, settings section
lib/features/today/{domain,data,presentation}# Today screen, colleague (GuidedFlows), action tiles
lib/features/billing/…                       # cash_day_id on payments; open-day check; logo on documents
lib/features/catalog/presentation/…          # Diagnoses tab
lib/core/documents/                          # closing report PDF frame, logo
supabase/migrations/ (12) · supabase/tests/cash_security.test.sql · powersync/sync-config.yaml · admin/index.html
```

**Structure Decision**: two features: `cash` (money in the drawer, insert-only, owner oversight) and `today`
(reception's home and guidance, reads many features' domains). Billing knows the open day through a small domain
port (`OpenCashDay`) implemented by `cash`, as the queue knows billing through `ArrivalHooks`.

## Build order

1. **Foundation**: migrations 1–11 + pgTAP; local schema and sync; `record_money` routing for the three tables;
   `core/region/denominations`; strings.
2. **US1 Open** (blind count, grid, clock guard, previous-day guard).
3. **US2 Payments carry the day** (billing port, open-day prompt, auto-open setting).
4. **US3 Close** (blind count, review, method ticks, float suggestion, report PDF).
5. **US6 Today screen** (tiles, appointments, queue, money card) — MVP done.
6. **US4 Transfers** and accounts; **US5 Late entries** in "To review" and on the report.
7. **US7–US8 Colleague** (flows, ticks, start/end of day).
8. **Settings → Cash day**; **US9 carry-overs** (logo, `balance_reminded`, diagnoses).
9. **Admin console** (migration 12, Cash days block).
10. **Polish**: gallery, test clinic cash data, Master Plan §6.6/§7.2/§7.8, SUPABASE.md, gate, notes.

## Complexity Tracking

| Item | Why needed | Simpler alternative rejected because |
| --- | --- | --- |
| Closing keeps an `expected_minor` snapshot besides the computed view | The owner must see what the receptionist saw; the server flags a mismatch when rows were missing on the PC | Computing only on the server hides what the PC knew at closing time |
