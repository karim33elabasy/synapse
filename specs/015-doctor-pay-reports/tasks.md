---
description: "Tasks for 015 Doctor Pay and Reports"
---

# Tasks: Doctor Pay and Reports

**Input**: `specs/015-doctor-pay-reports/` (plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md)

**Tests**: Money rules are test-first (constitution X). There are:
- Dart tests: T012, T013, T014;
- widget tests: T024, T036;
- the pgTAP file: T066;
- the hand-calculated month: T015.

The owner asked for few tests, so there are no others.

**Organization**: Tasks are grouped by user story. Each story ends with something visible, in Arabic and in English.

**Conventions for every task**:

- **Strings.** Add them with `python3 tool/add_strings.py <file> <Class> rows.json`:
  - doctor pay strings go in `lib/core/strings/doctor_pay_strings.dart` (`DoctorPayStrings`, keys `doctor_pay.*`);
  - report strings go in `lib/core/strings/report_strings.dart` (`ReportStrings`, keys `reports.*`).

  Each row is `[Const, key, English, {ar-EG, ar-EG-male (only when a word addresses the user), ar-SA, ar}]`. Then run
  `python3 tool/make_male_arabic.py --adopt` and `--check`.
- **Server functions.** They are security definer with an empty `search_path`, revoked from public and anon. Patch
  live functions at exact anchors; a patch raises when the anchor is not found exactly once and skips when it is
  already applied. Extend checks from their live definition, reading both the `ARRAY[...]` and the `'{...}'` forms.
  Append flags with `array_append`.
- **Money.**
  - Integer minor units, and percents in basis points.
  - Rounding is half up, once per line; spreading uses the largest remainder.
  - `doctor_earnings` and `doctor_money` are insert-only.
- **Use cases.** Use cases return `Either`. Register everything in `lib/core/utils/services_locator.dart`.
- **Screens.** Build them from `AppSection`/`AppSectionHeader` (with an icon badge), `AppCard`, `AppTable` and
  `AppMoney`. Every field gets `help:`, and every Save button gets `disabledReason:`. Keep files under 400 lines.

## Format: `[ID] [P?] [Story] Description`

---

## Phase 1: Setup

- [X] T001 [P] Add the column constants in `lib/core/db/cols/doctor_pay_cols.dart`:
  `DoctorPayPlansCols`, `DoctorPayRulesCols`, `DoctorShiftsWorkedCols`, `DoctorEarningsCols` and `DoctorMoneyCols`.
  Add the new column names to `CatalogItemsCols` (`cost_kind`, `cost_value`), `InvoiceLinesCols` (`assistant_id`) and
  `ExpensesCols` (`invoice_line_id`).
- [X] T002 [P] Create the empty strings classes `lib/core/strings/doctor_pay_strings.dart` and
  `lib/core/strings/report_strings.dart`, with the rail labels, tab titles and preset names (the first batch of
  strings).
- [X] T003 [P] Create the feature folders `lib/features/doctor_pay/{domain,data,presentation}` and
  `lib/features/reports/{domain,data,presentation}`, each with a README line saying what it owns.

---

## Phase 2: Foundational (blocks every story)

- [X] T004 Write migration P1 `supabase/migrations/20261210100000_doctor_pay_tables.sql`, as in
  `contracts/server-contract.md` P1.
  - **The tables:** `doctor_pay_plans`, `doctor_pay_rules`, `doctor_shifts_worked`, `doctor_earnings` and
    `doctor_money`, with the checks from data-model.md:
    - `preset in (per_shift, percent, percent_after_lab, per_visit, salary_percent, guarantee_percent, none, custom)`;
    - `basis in (collection, production)`;
    - `fixed_kind`/`guarantee_kind in (none, shift, day, month)`;
    - `share_kind in (none, percent, amount)` and `share_value ≤ 10000` when percent;
    - `discount_rule in (shared, clinic, doctor)`;
    - `card_fee_bp 0–1000` and `withholding_bp 0–5000`;
    - `note ≤ 300`;
    - `doctor_pay_rules.scope in (service, category, branch)`, unique `(plan_id, scope, target_id)`;
    - `doctor_shifts_worked.how in (first_patient, manual)`;
    - `doctor_earnings.source in (payment, refund, credit_use, invoice, void, shift, cost_link, backfill)` and
      `role in (doctor, assistant)`;
    - `doctor_money.kind in (payout, advance, adjustment)`, `instalments 1–24`, `reason ≤ 200`, and
      `withholding_minor between 0 and amount`;
    - the unique reversal index.
  - **Each table:** RLS select, the stamp trigger, indexes on every foreign key, and the publication.
  - **Columns:** add them to `catalog_items` (`cost_kind in (none, fixed, percent)`, `cost_value ≥ 0`),
    `invoice_lines` (`assistant_id` → doctors) and `expenses` (`invoice_line_id` → invoice_lines). Also the index
    `invoice_lines(doctor_id)`.
  - **`merge_row`:** the whitelist and permissions for the plans, rules and shift marks. The plan guard
    `plan_period_paid` refuses a `valid_from` on or before the doctor's last payout `paid_at`. A shift mark on an
    absent `doctor_day_status` day is `invalid_value`.
- [X] T005 Write migration P2 `supabase/migrations/20261210100100_doctor_pay_rules.sql`, as in the contract P2:
  - **Permissions:** the full replacement of `permission_catalogue()` (+ `doctors.manage` doctors sensitive,
    `doctors.pay` cash requires `cash.manage`, `reports.view` reports sensitive), `role_templates()`,
    `role_template_limits()` (`max_doctor_payout_minor`) and `role_limits_valid()`; the role backfill; the
    `set_role_money` patch.
  - **Checks:** approvals kind `doctor_advance`; review_flags entity and reversing_entity `doctor_money`; rule
    `over_payout_limit`.
  - **Functions:** `record_doctor_money` and `record_doctor_earnings`; the `decide_review_flag` patch.
  - **Clinic rules:** `set_clinic_rules`, reasons list `doctor_adjust`.
  - **Views:** `v_cash_day` gains `doctor_payouts_minor` (appended) and subtracts it from expected cash;
    `v_cash_day_late` gains `doctor_money`.
- [X] T006 Apply P1 and P2 on dev through MCP. Verify them in a block that always rolls back (`raise exception` at the
  end), using contract cases 1–9, then run `get_advisors`. Add any covering-index fix as its own migration.
- [X] T007 [P] Add the tables and columns to `lib/core/db/schema.dart` and `lib/core/db/tables.dart`. Add the five
  streams and the new columns to `powersync/sync-config.yaml`.
- [X] T008 Route the uploads in `lib/core/sync/data/synapse_connector.dart` and `upload_remote.dart`:
  - `doctor_money` → `record_doctor_money`;
  - `doctor_earnings` → `record_doctor_earnings`, batched per source;
  - plans, rules and shift marks → `merge_row`.

  Update the fake in `test/core/sync/synapse_connector_test.dart`.
- [X] T009 [P] Permissions:
  - `lib/core/auth/domain/entities/permission.dart`: `doctorsManage`, `doctorsPay` and `reportsView` (in `writes`
    where they write);
  - `permission_catalogue.dart`;
  - `supabase/tests/fixtures/permission_keys.txt`;
  - `role_limits.dart`: `maxDoctorPayoutMinor`;
  - `approval.dart`: `ApprovalKind.doctorAdvance`, with its text in the approvals inbox;
  - the permission titles and hints in `PermissionStrings`.
- [X] T010 [P] Domain entities in `lib/features/doctor_pay/domain/entities/`: `PayPlan`, `PayRule`, `Earning`,
  `DoctorMoney`, `ShiftWorked` and `Statement`, with the fields of data-model.md.
- [X] T011 [P] `lib/features/doctor_pay/domain/rules/plan_presets.dart`: the seven presets of research.md R3 as plan
  templates, each with the fields it asks for and a one-line example text.
- [X] T012 [P] Test first: `test/features/doctor_pay/doctor_pay_calculator_test.dart`.
  - **Presets:** each of the seven, on the sample day.
  - **Payments:** a part payment, 400 then 600 on 1,000 at 50% → 200 and 300; spreading a payment over two doctors'
    lines by largest remainder.
  - **Refunds and production:** a refund → −share on the refund day; production basis on the invoice and on a void.
  - **Discounts:** the shared, clinic and doctor rules.
  - **Deductions:** lab (`external_cost`) deducted; card fee on a card method.
  - **Rules:** service over category over branch over plan.
  - **Assistant and rounding:** an assistant's amount; half-up rounding to the unit.
- [X] T013 [P] Test first: `test/features/doctor_pay/statement_builder_test.dart`.
  - **Balances:** opening + lines = closing.
  - **Fixed parts:** shifts (two a day); a day with no patients but a manual mark; a monthly salary pro rata to the
    period.
  - **Guarantees:** the guarantee top-up per shift, day and month ("the higher of").
  - **Money rows:** payout with withholding; an advance in 3 instalments with a short month carrying forward; an
    adjustment; a reversal.
  - **Late costs:** a cost link after a payout lands in the next period.
  - **Still to come:** worked out from unpaid lines.
- [ ] T014 [P] Test first: `test/features/reports/report_rows_test.dart`. Income grouped by doctor, by service and by
  branch gives the same total. The daily summary equals the closing figures. The doctors report equals the statements.
- [X] T015 [P] Write the hand-calculated test month `docs/test-sheets/015-doctor-pay.md`: one doctor per preset,
  every kind of row, and the expected statement for each, to the unit.
- [X] T016 Implement `lib/features/doctor_pay/domain/rules/doctor_pay_calculator.dart` (pure Dart) until T012 passes.
  It provides:
  - `earningsFor(payment, invoice, lines, plans, rules, items)` → `List<Earning>` with the rule snapshot;
  - `preview(plan, rules, sampleDay)`;
  - `costLinkAdjustment(line, bill, earnings)`.
- [X] T017 Implement `lib/features/doctor_pay/domain/rules/statement_builder.dart` until T013 passes: earnings + money
  rows + shift marks + plans → `Statement` (lines, period parts, recovery, balances, still to come).
- [X] T018 Data layer: `lib/features/doctor_pay/domain/doctor_pay_repo.dart`, `doctor_pay_usecases.dart`,
  `data/local_doctor_pay_datasource.dart` and `data/doctor_pay_repo_impl.dart`.
  - **Watch:** plans and rules per doctor; earnings, money and shifts in a period; the last payout date; the balances
    of all doctors.
  - **Save:** a plan version (with the date guard), a rule, a shift mark (with the deterministic id), a money row.
  - Register them in the service locator.

**Checkpoint**: The server is ready. The calculator and statement are tested. Stories can start.

---

## Phase 3: User Story 1 - Set a doctor's pay arrangement in a minute (P1) 🎯 MVP

**Goal.** The owner picks a preset, types a number or two, sees a correct preview, and saves a dated version.

**Independent test.** Set all seven presets on seven doctors. Each preview matches the test sheet (T015).

- [ ] T019 [US1] `PayPlanCubit` in `lib/features/doctor_pay/presentation/manager/pay_plan_cubit.dart`. It holds:
  - the current version and its history;
  - the chosen preset and its fields;
  - the rules;
  - the earliest allowed date (the day after the last payout);
  - a preview recomputed through the calculator on every change;
  - save, and new version.
- [ ] T020 [US1] `lib/features/doctor_pay/presentation/settings/pay_plan_screen.dart`. A route
  `/settings/doctors/:id/pay` (`AppRoutes.doctorPayOf`) shows, in order:
  1. the preset cards;
  2. the preset's own fields;
  3. the preview section (an editable sample day, the result line by line);
  4. a folded "Advanced" section;
  5. "From date" with its guard message;
  6. the version history.
- [ ] T021 [P] [US1] `lib/features/doctor_pay/presentation/settings/advanced_section.dart`: a rules table per
  service, category or branch (add/edit/remove), who carries a discount, card fee, the basis, withholding, the
  assistant's share and "may see own statement".
- [ ] T022 [P] [US1] The item cost field: "Lab or material cost" (none, fixed amount, or percent of the price) in the
  service editor under `lib/features/catalog/presentation/`, saved through `merge_row`.
- [ ] T023 [US1] Link "Pay" from the doctor's settings page and from Settings › Doctors. Add the guided step
  `doctor_pay_setup` ("Set how each doctor is paid", done when every active doctor has a plan) to
  `assets/guide/flows.json` and its registries (`guide_keys.dart`, `guide_facts.dart`, `guide_conditions.dart`).
- [ ] T024 [P] [US1] Widget test `test/features/doctor_pay/pay_plan_preview_test.dart`: choosing "Percent after lab
  50%" shows 700 for the crown with lab 600, and a date on or before the last payout disables Save with the reason.

**Checkpoint**: The owner can set any doctor's pay and trust the preview.

---

## Phase 4: User Story 2 - Shares worked out by themselves as patients pay (P1)

**Goal.** Every payment, refund and credit use writes the right earning rows, with no extra work at the desk.

**Independent test.** Run the T015 test month through the billing flows. The rows equal the sheet.

- [ ] T025 [US2] Hook `lib/features/billing/data/datasources/local_billing_datasource.dart`.
  - **What triggers it:** in the same transaction that inserts a payment, a refund or a credit use.
  - **What it writes:** the calculator's `doctor_earnings` rows (id uuid v5 of `payment|line|role`), for lines whose
    doctor has a plan in force on the line's service date.
  - **Production basis:** write on invoice issue and reverse on void.
- [ ] T026 [US2] Fill `invoice_lines.external_cost_minor` from the item's `cost_kind`/`cost_value` when a line is added
  or its qty or price changes, in the same datasource.
- [ ] T027 [US2] Shift marks: the first patient goes in (the queue's "in room" step in `lib/features/queue/`) during a
  `doctor_periods` window of that weekday and branch → `doctor_shifts_worked` with `how=first_patient`, through the
  repo. Add "Doctor arrived" (and Undo, the same day only) to the desk doctor card's menu.
  - *Done in US3:* "Doctor arrived" and its same-day Undo are in the desk card's menu
    (`doctor_pay/presentation/desk_doctor_pay.dart`, `DoctorShiftMenu`). The queue's first-patient mark is
    still open.
- [ ] T028 [US2] The linked lab bill: an optional "For patient / service" picker on a Lab-category expense in
  `lib/features/expenses/presentation/expense_form_sheet.dart` (the patient's recent invoice lines). On save, the
  calculator's `costLinkAdjustment` row is written, `source=cost_link`, dated on the expense's day.
- [ ] T029 [US2] "Apply to work since …" in the plan screen. It writes `source=backfill` earnings for payments since
  the date that have none, never before the last payout, and shows a count before writing.

**Checkpoint**: Balances move by themselves as the clinic works.

---

## Phase 5: User Story 3 - Pay the doctor at the end of the shift (P1)

**Goal.** One tap pays the due amount from the drawer, and the closing stays right.

**Independent test.** Pay a doctor from the drawer, then close the day: expected cash includes the payout (quickstart
Q7).

- [X] T030 [US3] `MoneyCubit` and `lib/features/doctor_pay/presentation/money_screen.dart` at route `/money`:
  - **Doctor cards:** plan in words, due today, balance, advance left, Pay, Statement;
  - **Filters:** branch, and "only with money due";
  - **Owner strip:** "Set pay" for doctors with no plan.
- [X] T031 [US3] `lib/features/doctor_pay/presentation/payout_sheet.dart`:
  - **Amount:** prefilled with the due amount; "Pay up to" a date.
  - **Account:** this PC's drawer by default (others with `cash.oversee`), with the drawer's cash after this payout.
  - **Withholding:** the withholding line.
  - **Over the balance:** above the balance it becomes payout + advance, the approval asked through `ApprovalAsker`,
    and an instalments field.
  - **Slip:** printed in A4 or receipt width, Arabic or English.
- [X] T032 [US3] Drawer payouts in the cash day: `lib/features/cash/data/datasources/cash_sql.dart` (expected cash −
  payouts net of withholding; the late count), `cash_entities.dart` (`doctorPayoutsMinor`), the close-day sheet and the
  closing PDF line "Paid to doctors".
- [X] T033 [US3] The desk doctor card (`lib/features/desk/presentation/widgets/doctor_card.dart`): "Due today 1,450 ·
  Pay" after the doctor's last shift ends or after "Out" on the last patient. It opens the payout sheet.
- [X] T034 [US3] The guided step `day_end.pay_doctors` ("Pay the doctors who are due"), ticked by itself when nothing
  is due, in `flows.json` and its registries.
- [X] T035 [US3] The rail: Money (`AppIcons.money`) for the owner, `doctors.manage` or `doctors.pay`, without the
  "soon" tag. Add the route in `app_routes.dart`/`app_router.dart` and the search index entry.
- [X] T036 [P] [US3] Widget test `test/features/doctor_pay/payout_sheet_test.dart`: paying 2,000 against 1,450 due
  shows the 550 advance line and asks for approval; withholding 5% shows 72.50 and 1,377.50.

**Checkpoint**: Reception settles doctors in seconds, and closings stay right.

---

## Phase 6: User Story 4 - The doctor's statement (P2)

**Goal.** A statement for any period, line by line, that adds up and prints.

**Independent test.** The test month's statements match T015 to the unit, on screen, in the PDF and in the Excel
file.

- [X] T037 [US4] `StatementCubit` and `lib/features/doctor_pay/presentation/statement_screen.dart` at route
  `/money/doctor/:id`:
  - **Period picker:** Today, This week, This month, Last month, custom.
  - **Header:** plan versions used, opening balance.
  - **Table:** each row kind with its icon and colour.
  - **Footer:** totals, closing balance, still to come.
- [ ] T038 [P] [US4] `lib/core/export/xlsx_writer.dart`: a minimal SpreadsheetML workbook in a zip, built with
  `archive`. It supports string and number cells, a bold header row and RTL sheets. Test it in
  `test/core/export/xlsx_writer_test.dart` (the file opens; cells round-trip).
- [X] T039 [US4] Statement print and PDF (A4, with the clinic header) in
  `lib/features/doctor_pay/presentation/statement_pdf.dart`, using the existing `pdf`/`printing` helpers. The Excel
  export goes through T038.
  - *Excel waits for T038:* the statement shows Print and PDF. The Excel button appears once
    `DoctorPayFactory.exportStatementExcel` is set in `lib/core/router/doctor_pay_route.dart` (null until the
    Reports slice's `xlsx_writer.dart` lands); the screen and the PDF already share `StatementLineText`, which the
    workbook rows should use too.
- [X] T040 [US4] The doctor's own statement in the room (slice 010 doctor scope), when `show_statement` is on: a
  "My statement" entry on the room page, for their own doctor id only.

**Checkpoint**: Doctors can be shown exactly how their money was worked out.

---

## Phase 7: User Story 5 - Advances and corrections (P2)

**Goal.** Advances are recovered by themselves. Mistakes are corrected openly.

**Independent test.** An advance of 3,000 over 3 months is recovered 1,000 a month; a short month carries forward
(quickstart Q8).

- [X] T041 [US5] "Give advance" in the Money tab (`doctors.manage`): amount, account and instalments 1–24. Without
  `doctors.manage` it goes through an approval of kind `doctor_advance`.
- [X] T042 [US5] "Adjust" on the statement (`doctors.manage`): amount, + or −, and a reason from the list
  `doctor_adjust` (defaults: bonus, penalty, correction, other) or free text. It writes `audit_log`.
  - *Trail:* the insert-only `doctor_money` row (author, time, reason, server flags) is the trail. A separate
    `audit_log` row is not written yet: the live `audit_log` checks have no `doctor_money` entity or adjust action,
    so the upload would be refused. That needs a small server patch (entity `doctor_money`, action
    `doctor_adjusted`) first.
- [X] T043 [US5] "Reverse" on a payout, advance or adjustment: a reason is required; only one reversal per row.
- [X] T044 [US5] The reasons list `doctor_adjust` in `ClinicRules` and Settings › Money › reason lists.

**Checkpoint**: Every Egyptian clinic's سلفة and correction is handled with a trail.

---

## Phase 8: User Story 6 - The Reports tab and the daily summary (P2)

**Goal.** The owner sees the day and any report, with the same numbers on screen, in PDF and in Excel.

**Independent test.** For a closed day, the summary equals the closing and the statements. For a month, each grouping
of income gives the same total (quickstart Q11–Q12).

- [ ] T045 [US6] `lib/features/reports/domain/report_spec.dart` and `report_filter.dart`:
  - the period (presets and custom), branch, doctor and group by;
  - a `ReportSpec` with an id, a title, filters, columns, a query and `toRows()`;
  - the totals row.
- [ ] T046 [US6] `lib/features/reports/data/local_reports_datasource.dart`: the SQL for each spec over local tables,
  using the indexes. Check a year of 50,000 payments on a seeded local DB in under 5 s.
- [ ] T047 [P] [US6] Daily summary spec (`specs/daily_summary.dart`): income by method, expenses, doctors' shares, net,
  patients seen and new, no-shows, each drawer's difference, and a comparison with the same weekday last week.
- [ ] T048 [P] [US6] Income spec (by day, method, doctor, service, category, branch) and Expenses and net spec (with
  doctors' shares).
- [ ] T049 [P] [US6] Doctors spec (earned, paid, balance per doctor, from the statement builder) and Services spec
  (count, income, average price).
- [ ] T050 [P] [US6] Cash days spec (opening, expected, counted, difference, late entries) and Debts spec (who owes,
  by age: 0–30, 31–60, 61–90, 90+).
- [ ] T051 [P] [US6] Patients spec (new, returning, by source) and Appointments spec (booked, attended, no-show,
  cancelled; busiest hours and weekdays).
- [ ] T052 [P] [US6] Activity log spec (who, what, when, reason; filter by member and action) from `audit_log`.
- [ ] T053 [US6] `lib/features/reports/presentation/report_page.dart`:
  - one page for any spec: a filter bar, a table with totals, and an optional bar chart;
  - an export menu with Print, PDF (`report_pdf.dart`) and Excel (T038).

  The screen and the exports all use `toRows()`.
- [ ] T054 [US6] `lib/features/reports/presentation/reports_screen.dart` at route `/reports`: "Today" (the summary) on
  the left, the grouped report list on the right (Money, Patients, Control). The rail entry Reports is for the owner
  and `reports.view`, without the "soon" tag.
- [ ] T055 [US6] The summary notice in `lib/features/reports/presentation/summary_alert.dart` and the alerts bell. When
  sync brings the closing of a branch's last open cash day for a date, it adds "The day closed at {branch}: net {amount}"
  for members with `reports.view`. The alert opens the summary. Each branch and day is shown once.

**Checkpoint**: The owner runs the clinic from the Reports tab.

---

## Phase 9: User Story 7 - Month page and second earner (P3)

**Goal.** Net after doctors on the month page; assistants paid where clinics use them.

**Independent test.** The month page shows income − expenses − doctors' shares = net (quickstart Q13). An assisted
line pays both doctors.

- [ ] T056 [US7] `lib/features/expenses/presentation/month_screen.dart` and `MonthSummaryBuilder`: replace "Doctors'
  shares: coming with doctor accounts" with the real figure (earnings plus period parts in the month), and net after
  it.
- [ ] T057 [US7] "Assisted by" (optional doctor) on an invoice line in the billing line editor; it writes
  `invoice_lines.assistant_id`. The calculator then adds the assistant's row (`role=assistant`, `assist_kind`/
  `assist_value` of the assistant's plan).

---

## Phase 10: Polish & Cross-Cutting Concerns

- [ ] T058 [P] Strings pass. Review every new key in five variants (Egyptian, Gulf, MSA, male forms, English). Add
  `tool/help_rule.dart` coverage for the payout sheet, the pay plan screen and the report page.
- [ ] T059 [P] `docs/glossary.md` (the new terms: plan, share, guarantee, advance, withholding, statement, still to
  come) and `docs/backlog.md` (staff payroll, an inventory-based materials cost, the e-mailed or WhatsApp summary,
  insurer shares in slice 016).
- [ ] T060 [P] Master Plan §7.10 and §7.13: an "As built in slice 015" note each. `docs/SUPABASE.md`: a slice 015
  section with the dev verification table.
- [ ] T061 [P] The design check: the Money and Reports screens follow the "Sections that stand apart" rules in
  `docs/DESIGN_SYSTEM.md`; golden images for the Money tab and the summary (Arabic and English, 1366).
- [ ] T062 Performance: the payment save with earnings stays under 20 ms extra; a month statement under 300 ms; a year
  report under 5 s (plan.md goals). Record the numbers in `docs/test-sheets/015-doctor-pay.md`.
- [ ] T063 The offline check (quickstart Q10): two PCs offline for an hour, then sync. The balances equal the online
  run. Record it in the test sheet.
- [ ] T064 The final gate:
  - `flutter analyze lib test` with 0 issues;
  - `dart run tool/check_ui_rules.dart`;
  - `bash tool/check_no_stubs.sh`;
  - `make_male_arabic --check`;
  - `flutter test`, all passing.

  Then mark the tasks [X], commit and push to the dev branch.
- [ ] T065 Remind the owner to deploy `powersync/sync-config.yaml` (five streams and the new columns).
- [X] T066 The pgTAP file `supabase/tests/015_doctor_pay.test.sql` with the 9 contract cases. Run the same checks on dev
  in a block that rolls back (T006).
- [ ] T067 The owner walks quickstart Q1–Q14 on two PCs and a tablet (acceptance).

---

## Dependencies

- **Order.**
  1. Phase 1, then Phase 2.
  2. Within Phase 2: T004–T006 (server) before T007–T008 (sync). T012–T015 (tests and sheet) before T016–T017
     (calculator, statement). T018 after T010 and T016.
  3. Then the stories.
- **Story dependencies:**
  - **US1** needs Phase 2.
  - **US2** needs Phase 2. It can run beside US1, but its rows only appear for doctors with a plan, so test it after
    US1.
  - **US3** needs US2 for "due today" (it shows 0 without earnings).
  - **US4** needs US2. T038 (the Excel writer) has no dependency.
  - **US5** needs US3 (money rows) and US4 (the statement to adjust on).
  - **US6** needs US2 for shares. Its reports other than doctors and the summary need only Phase 2.
  - **US7** needs US2.
- **Polish** comes after the stories it touches.

## Parallel examples

- **Phase 1:** T001, T002 and T003 together.
- **Phase 2:** T009, T010 and T011 together. Then T012, T013, T014 and T015 (tests and the sheet) together, before
  T016 and T017.
- **US1:** T021, T022 and T024 beside T019 and T020.
- **US4:** T038 at any time after Phase 2.
- **US6:** T047–T052 (one spec each) together once T045 and T046 are done.
- **Polish:** T058–T061 together.

## Implementation strategy

1. **MVP (US1 + US2 + US3).** The owner sets pay, shares accrue, and reception pays at the end of the shift with a
   correct closing. That alone replaces the paper and spreadsheet most Egyptian clinics use.
2. **Then US4 + US5.** Statements, advances and corrections: trust and the سلفة.
3. **Then US6.** The Reports tab and the daily summary for the owner.
4. **Then US7.** The month page's net and assistants.
5. Each story ends with a commit, the gate (`analyze`, the UI rules, the strings check) and a push to the dev branch.
