# Implementation Plan: Doctor Pay and Reports

**Branch**: `015-doctor-pay-reports` (work on `claude/magical-bohr-1puzrr`) | **Date**: 2026-11-19 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/015-doctor-pay-reports/spec.md`, and the owner's note: "plan very well,
research the needs of polyclinics in Egypt and the Gulf and what competing software offers, keep it simple and easily
customisable to fulfil all needs".

## Summary

The rail's Money and Reports tabs come alive.

**Doctor pay.** Each doctor has a versioned pay plan of four parts:
- a fixed part per shift, day or month;
- a share part, a percent or an amount per line, with overrides per service, category or branch;
- deductions (lab, card fee, who carries a discount);
- an optional guarantee, "the higher of".

The owner picks one of seven presets (per shift, percent, percent after lab, per check-up, salary + percent, the
higher of a guarantee or a percent, no pay) and types a number or two. A live preview, drawn by the same calculator,
shows what a sample day earns.

**Earnings.** When a payment or refund is saved, the PC writes insert-only earning rows with the rule used. The
calculator is one Dart module, so the preview equals the statement. Shifts are marked by the first patient in, or by
"Doctor arrived". A linked lab bill corrects its line openly.

**Settlement.** One tap on the desk card or the Money tab pays the doctor from the drawer, which keeps the closing
right. Above the balance it becomes an advance, which needs approval and is recovered in instalments. A statement for
any period prints, exports to PDF and Excel, and adds up to the unit.

**Reports.** A day's summary (which also reaches the owner's bell when a branch closes its last drawer) and nine
reports run on the PC from synced data. They share one page, one filter bar and one export path, so the screen, the
PDF and the Excel always agree.

**Market.** Competing Egyptian products offer "salary, percent, or both" and a percent report. Gulf products leave
commissions to spreadsheets. This plan covers every arrangement we found ([research.md](research.md) A1–A2) with
fewer fields than any of them.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50 (Windows first, Android tablet), Postgres 15 (Supabase)

**Primary Dependencies**: flutter_bloc, get_it, dartz, easy_localization, go_router, PowerSync, supabase_flutter,
`pdf`/`printing` (existing). Excel export uses `archive` (existing) for a small `.xlsx` writer. No new dependency.

**Storage**:
- **Local:** SQLite through PowerSync. New synced tables `doctor_pay_plans`, `doctor_pay_rules`,
  `doctor_shifts_worked`, `doctor_earnings` and `doctor_money`. New columns on `catalog_items`, `invoice_lines` and
  `expenses`.
- **Server:** migrations P1 and P2.

**Testing**: Test-first for money (constitution X):
- `doctor_pay_calculator_test` covers every preset, part payments, refunds, the discount rules, lab, card fee,
  guarantee and rounding;
- `statement_builder_test` covers balances, advances, recovery and period parts;
- `report_rows_test` checks that the totals agree;
- `xlsx_writer_test`;
- one pgTAP file;
- one widget test each for the payout sheet and the plan preview.

**Target Platform**: Windows desktop (reception, owner, accountant), Android tablet

**Project Type**: Offline-first desktop app with a Supabase backend

**Performance Goals**:
- A payout takes under 15 s for a person.
- A statement for a month (2,000 lines) builds in under 300 ms.
- A year report over 50,000 payments opens in under 5 s on a reception PC.
- Writing the earning rows adds under 20 ms to saving a payment.

**Constraints**: Insert-only money. Fully offline. Never refuse a member's well-formed row on the server. Paid periods
are frozen. Integer minor units, basis points, largest-remainder spreading. Five language variants.

**Scale/Scope**:
- 5 new tables, 3 changed tables, 2 migrations;
- about 160 strings;
- screens: the Money tab, the payout sheet, the statement, Settings › Doctors › Pay, the item cost field, the
  Reports tab with the summary and 9 report pages, and the desk card's Due/Pay;
- 2 guided steps.

## Constitution Check

| Principle | Check | Status |
|---|---|---|
| I. Runnable vertical slices | Seven stories, each visible: plan + preview; earnings; payout; statement; advances; reports; month page. Tasks are grouped by story. | Pass |
| II. Offline-first | Plans, earnings, shift marks, payouts, statements and reports all read and write locally. The summary notice comes from synced closings. | Pass |
| III. Money is append-only | `doctor_earnings` is written at collection with the rule snapshot; `doctor_money` is insert-only through `record_doctor_money`; reversals carry a reason. Balances are computed queries. Paid periods are frozen. A drawer payout carries its `cash_day_id`, and a late one is flagged. The server never refuses on a business rule. Integer minor units. | Pass |
| IV. The database is the authority | RLS on all tables. Permissions, accounts and limits are rechecked in `record_doctor_money` and `merge_row`, and the plan-date guard is on the server. | Pass |
| V. Nothing is lost | Adjustments and reversals need a reason and write `audit_log`. Payouts write `events` for the doctor. | Pass |
| VI. Reception UX contract | Reception meets doctor pay only as "Due today · Pay" on the desk card, with one sheet. Presets in plain words, a preview, hints on every field. | Pass |
| VII. Arabic and English | Strings through `add_strings` and `make_male_arabic`; Egyptian and Gulf wording. | Pass |
| VIII. Feature-first clean architecture | `lib/features/doctor_pay/` and `lib/features/reports/` with domain, data and presentation; the calculator is pure domain. | Pass |
| IX. Generic core, vertical presets | The presets are generic, with no specialty column. Lab or material cost is a generic item cost. "Assistant" is a generic second earner. | Pass |
| X. Tests are part of the slice | The calculator and statement tests are written before the code; plus pgTAP and widget tests. | Pass |
| XI. Scope discipline | Insurance, plans, the e-mailed summary and staff payroll stay out ([research.md](research.md) R15). | Pass |
| XIII. Premium, consistent design | Built on `AppSection`/`AppSectionHeader`, `AppTable` and `AppMoney`; the reports share one page widget. | Pass |

Re-checked after design: still passing. R1 was changed during design from worked-out earnings to stored earnings, to
satisfy III.

## Project Structure

### Documentation (this feature)

```text
specs/015-doctor-pay-reports/
├── spec.md, plan.md, research.md (A1–A3, R1–R15), data-model.md, quickstart.md (Q1–Q14)
├── contracts/server-contract.md (P1, P2, pgTAP), contracts/ui-contract.md
└── checklists/requirements.md
```

### Source Code

```text
supabase/migrations/20261210100000_doctor_pay_tables.sql    # P1
supabase/migrations/20261210100100_doctor_pay_rules.sql     # P2 (permissions, limits, record_doctor_money,
                                                            #     record_doctor_earnings, cash views)
supabase/tests/015_doctor_pay.test.sql
powersync/sync-config.yaml                                  # five streams + new columns

lib/core/db/cols/doctor_pay_cols.dart, schema.dart, tables.dart
lib/core/sync/data/synapse_connector.dart                   # doctor_money → record_doctor_money;
                                                            # doctor_earnings → record_doctor_earnings (batched)
lib/core/auth/domain/entities/permission.dart, role_limits.dart, permission_catalogue.dart
lib/core/approvals/domain/entities/approval.dart            # ApprovalKind.doctorAdvance
lib/core/export/xlsx_writer.dart                            # SpreadsheetML in a zip (archive)

lib/features/doctor_pay/
├── domain/
│   ├── entities/ (pay_plan.dart, pay_rule.dart, earning.dart, doctor_money.dart, statement.dart)
│   ├── rules/ (doctor_pay_calculator.dart   # pure: lines + payment + plan → earnings; preview
│   │           statement_builder.dart       # earnings + money + shifts → statement, period parts, recovery
│   │           plan_presets.dart)
│   ├── doctor_pay_repo.dart, doctor_pay_usecases.dart
├── data/ (local_doctor_pay_datasource.dart, doctor_pay_repo_impl.dart)
└── presentation/
    ├── money_screen.dart (doctors' accounts), payout_sheet.dart, statement_screen.dart
    ├── settings/pay_plan_screen.dart (+ preset cards, preview, advanced, history)
    └── manager/ (cubits)

lib/features/billing/data/datasources/local_billing_datasource.dart   # writes earnings in the payment transaction
lib/features/catalog/...                                             # item cost field; line external cost fill
lib/features/expenses/...                                            # "For patient / line" on a Lab expense
lib/features/cash/data/datasources/cash_sql.dart (+ closing PDF)     # doctor payouts line, expected cash
lib/features/desk/presentation/widgets/doctor_card.dart              # Due today · Pay, Doctor arrived
lib/features/queue/...                                               # first patient in → shift mark

lib/features/reports/
├── domain/ (report_spec.dart, report_filter.dart, specs/ (daily_summary, income, expenses_net, doctors,
│            services, cash_days, patients, appointments, debts, activity))
├── data/ (local_reports_datasource.dart)
└── presentation/ (reports_screen.dart, report_page.dart, widgets/ (filter_bar, report_table, bar_chart,
                  export_menu), summary_alert.dart)

lib/features/expenses/presentation/month_screen.dart        # doctors' shares line
assets/guide/flows.json + registries                        # doctor_pay_setup, day_end.pay_doctors
lib/core/router/app_routes.dart, app_router.dart, app_rail.dart   # /money, /reports, statement, pay plan
tool/help_rule.dart                                         # payout sheet and pay plan in the daily screens

test/features/doctor_pay/ (doctor_pay_calculator_test.dart, statement_builder_test.dart, payout_sheet_test.dart,
                           pay_plan_preview_test.dart)
test/features/reports/ (report_rows_test.dart)
test/core/export/xlsx_writer_test.dart
docs/test-sheets/015-doctor-pay.md                          # the hand-calculated month per preset
```

**Structure decision.** Two new feature folders:
- `doctor_pay` (money that belongs to doctors);
- `reports` (reading only).

Billing, catalog, expenses, cash, desk and queue each gain one small hook. The calculator is pure Dart in `domain/rules`
and is shared by the payment hook, the preview and the backfill.

## Phases (for /speckit-tasks)

1. **Foundation:**
   - P1 and P2 written, applied and verified;
   - permissions, limits and the approval kind in Dart;
   - the local schema and the connector routes;
   - the calculator and statement builder with their tests, written first;
   - the hand-calculated test month.
2. **US1 (P1):** Settings › Doctors › Pay (presets, preview, advanced, versions, the date guard), the item cost
   field, and the `doctor_pay_setup` guided step.
3. **US2 (P1):** earnings at payment, refund and credit use (and at invoice and void for the production basis), shift
   marks (first patient, "Doctor arrived"), the linked lab bill, and "Apply to work since".
4. **US3 (P1):** the Money tab, the payout sheet, the desk card's Due/Pay, drawer payouts in expected cash and the
   closing, the slip, and `day_end.pay_doctors`.
5. **US4 (P2):** the statement (lines, period parts, still to come), print, PDF and Excel.
6. **US5 (P2):** advances with approval and instalments, recovery, adjustments and reversals.
7. **US6 (P2):** the Reports tab, the report page, the 9 reports and the summary, the export path, and the bell notice.
8. **US7 (P3):** the month page's doctors' shares; the assistant on an invoice line.
9. **Polish:**
   - the pgTAP run and advisors;
   - docs (SUPABASE.md, glossary, backlog, Master Plan §7.10 and §7.13 "As built");
   - help-rule coverage;
   - the final gate;
   - the owner's walk (quickstart Q1–Q14).

## Complexity Tracking

None. The one design change (R1) was made to comply with constitution III, not to deviate from it.
