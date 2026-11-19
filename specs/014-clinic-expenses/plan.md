# Implementation Plan: Clinic Expenses

**Branch**: `014-clinic-expenses` (work on `claude/magical-bohr-1puzrr`) | **Date**: 2026-11-19 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/014-clinic-expenses/spec.md`, and the owner's note: "dependable, suitable to
all Egyptian and Gulf polyclinics, customisable, easy to use and not complicated, especially for the receptionist".

## Summary

Clinics record what they spend as insert-only money rows.

**For reception.** A three-tap quick sheet records petty cash from the PC's drawer (F8 or the desk's money card). It
offers only the categories the owner marked "reception may use".

**For the accountant and owner.** The full form pays from any account and adds:

- a reference number;
- a date up to 7 days back;
- a doctor tag (lab costs);
- an optional VAT amount (the Gulf);
- monthly templates, which appear in "Next steps" when due.

**Cash and limits.** Drawer expenses lower the day's expected cash, so closings stop showing false shortages. Each
role has a limit per expense, and above it the slice 007 approval flow applies.

**Corrections.** A mistake is reversed with a reason and never edited.

**Server.** It keeps every row and flags rule breaks in "To review". It writes expenses through a new
`record_expense`, so the existing `record_money` is not touched.

**Photo.** A bill photo is queued on the PC and uploads by itself.

**Month page.** It shows income − expenses = net, per branch and per category, with a placeholder line for doctor
shares (slice 015).

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50 (Windows first, Android tablet)

**Primary Dependencies**: flutter_bloc, get_it, dartz, easy_localization, go_router, PowerSync, supabase_flutter,
file_selector (existing), and `image_picker` (new, approved by the owner) for taking the bill photo with the tablet
camera. `image` is already in the build through `pdf`; it is declared as a direct dependency at the locked version (no
new code).

**Storage**: Local: SQLite through PowerSync, the new synced tables `expense_categories`, `expenses` and
`expense_templates`, and the device-only `upload_queue`. Server: migrations X1–X3 and the private bucket `clinic-files`.

**Testing**: Unit tests for the domain (month summary, template due, expected cash) and one pgTAP file. The owner
asked for few tests.

**Target Platform**: Windows desktop (reception, accountant), Android tablet

**Project Type**: Offline-first desktop app with a Supabase backend

**Performance Goals**:
- the quick sheet saves in under 20 s for a person;
- the list of 1,000 expenses in a month opens in under 300 ms;
- the month page builds in under 300 ms from local data.

**Constraints**: Insert-only money. Fully offline. Never refuse a member's well-formed row on the server; flag it
instead. Nothing recurring is paid by itself. Five language variants.

**Scale/Scope**:
- 3 tables, 3 migrations, 1 bucket;
- about 90 strings;
- 4 screens: the quick sheet, the expenses list with its full form, the month page, and Settings › Expenses;
- 1 guided-steps flow.

## Constitution Check

| Principle | Check | Status |
|---|---|---|
| I. Runnable vertical slices | Each story ends with something visible (quick sheet, list, month page, settings). Tasks are grouped by story. | Pass |
| II. Offline-first | Recording, reversal, templates and the month page read and write locally. The photo is queued. Only the photo's first view on another PC needs the internet (an allowed exception: attachments). | Pass |
| III. Money is append-only | `expenses` is insert-only through `record_expense`. A reversal is a negative row with a reason. Expected cash is worked out from rows. A closed day is untouched, and a late row is flagged. The server never refuses on a business rule. | Pass |
| IV. Database is the authority | RLS on all tables. Permissions and limits are rechecked in `record_expense` and `merge_row`. Unique reversal index. The checks are extended from the live ones. | Pass |
| Plain words, Arabic first | Strings go through `add_strings` and `make_male_arabic`, and every field has a hint (slice 013 rule). | Pass |

Re-checked after design: still passing.

## Project Structure

### Documentation (this feature)

```text
specs/014-clinic-expenses/
├── spec.md, plan.md, research.md (E1–E12, R1–R12), data-model.md, quickstart.md (Q1–Q11)
├── contracts/server-contract.md (X1–X3, pgTAP), contracts/ui-contract.md
└── checklists/requirements.md
```

### Source Code

```text
supabase/migrations/20261202100000_expenses_tables.sql      # X1
supabase/migrations/20261202100100_expense_rules.sql        # X2 (permissions, limits, approvals, flags, record_expense)
supabase/migrations/20261202100200_clinic_files_bucket.sql  # X3
supabase/tests/014_expenses.test.sql
powersync/sync-config.yaml                                  # three streams

lib/core/db/cols/expenses_cols.dart, schema.dart, tables.dart          # tables + upload_queue (device-only)
lib/core/sync/data/synapse_connector.dart                   # expenses → record_expense; categories/templates → merge_row
lib/core/auth/domain/entities/permission.dart, role_limits.dart        # expenses.*, maxExpenseMinor
lib/core/approvals/domain/entities/approval.dart            # ApprovalKind.expense
lib/core/files/upload_queue.dart, photo_shrink.dart          # local queue + uploader (reused by slice 018)

lib/features/expenses/
├── domain/ (entities, rules: expense_rules.dart (limit, account rights, reversal rights), template_due.dart,
│            month_summary.dart; repo; usecases)
├── data/ (local_expenses_datasource.dart, expenses_remote.dart (photo URL), repo_impl.dart)
└── presentation/
    ├── quick_expense_sheet.dart                            # reception
    ├── expense_form_sheet.dart                             # full form
    ├── expenses_screen.dart, widgets/ (expense_row, expense_details, due_strip, filters)
    ├── month_screen.dart
    ├── settings/expense_settings_screen.dart (+ categories, templates, options sections)
    └── manager/ (cubits)

lib/features/cash/data/datasources/cash_sql.dart, cash_models.dart, close_day_sheet.dart, closing PDF  # Expenses line
lib/features/desk/presentation/widgets/day_panel.dart       # "Record expense" on the money card + F8
lib/features/roles/...                                      # "Most per expense without approval"
assets/guide/flows.json + guide registries                  # expense_due flow
lib/core/router/app_routes.dart, app_router.dart, settings home + search index
tool/help_rule.dart                                         # quick sheet and form in the daily screens

test/features/expenses/ (expense_rules_test.dart, month_summary_test.dart)
```

**Structure decision**: A new feature folder `lib/features/expenses/` with the usual clean layers. The cash feature
gains only the Expenses line, and the guide gains one flow. The photo queue is built in `lib/core/files/` so slice 018
reuses it.

## Phases (for /speckit-tasks)

1. **Foundation**:
   - X1–X3 written, applied and verified;
   - permissions and limits in Dart;
   - the tables in the local schema;
   - connector routing;
   - the domain rules and the month summary, with their tests.
2. **US1 (P1)**: the quick sheet, drawer expenses in expected cash, the closing line, the approval above the limit,
   Undo and reversal.
3. **US2 (P1)**: categories in Settings › Expenses, and "Reception may use".
4. **US3 (P2)**: the full form (accounts, reference, date, doctor tag, VAT) and the account totals.
5. **US4 (P2)**: recurring templates, the due strip and the guided-steps flow `expense_due`.
6. **US5 (P2)**: the month page.
7. **US6 (P3)**: the photo queue, the uploader and the viewer.
8. **Polish**: the pgTAP run, advisors, docs (SUPABASE.md, glossary, backlog), help-rule coverage and the final gate.

## Complexity Tracking

None.
