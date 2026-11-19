---
description: "Tasks for 014 Clinic Expenses"
---

# Tasks: Clinic Expenses

**Input**: `specs/014-clinic-expenses/` (plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md)

**Tests**: The owner asked for few tests. This slice has two Dart test files (T010, T011) and one pgTAP file (T061).

**Organization**: Tasks are grouped by user story. Each story ends with something visible, in Arabic and in English.

**Conventions for every task**:

- **Strings.** Add them with
  `python3 tool/add_strings.py lib/core/strings/expense_strings.dart ExpenseStrings rows.json` (keys `expenses.*`). Each
  row is `[Const, key, English, {ar-EG, ar-EG-male (only when a word addresses the user), ar-SA, ar}]`. Then run
  `python3 tool/make_male_arabic.py --adopt` and `--check`.
- **Server functions.** Make them security definer with an empty `search_path`, revoked from public and anon.
- **Patching live functions.** Patch at exact anchors. The patch must raise when an anchor is not found exactly once,
  and skip when it is already applied. Extend checks from their live definition.
- **Money.** Money columns are integer minor units. Expenses are insert-only.
- **Use cases.** Use cases return `Either`. Register everything in `lib/core/utils/services_locator.dart`.
- **Size and hints.** Keep files under 400 lines. Every field gets `help:`, and every Save button gets
  `disabledReason:` (slice 013 rule).

## Format: `[ID] [P?] [Story] Description`

---

## Phase 1: Setup

- [X] T001 Add the dependencies to `pubspec.yaml`:
  - `image_picker` (camera and gallery, approved by the owner);
  - `image`, as a direct dependency at the version already locked in `pubspec.lock`.

  Add the camera permission (`android.permission.CAMERA`) and the `image_picker` queries block to
  `android/app/src/main/AndroidManifest.xml`. Run `flutter pub get` and confirm that the Windows build still compiles
  (`flutter analyze`).
- [X] T002 [P] Add the column constants `lib/core/db/cols/expenses_cols.dart` (`ExpenseCategoriesCols`, `ExpensesCols`,
  `ExpenseTemplatesCols`, `UploadQueueCols`) and the table names in `lib/core/db/tables.dart`:
  - `expenseCategories`, `expenses`, `expenseTemplates` (synced; categories and templates go in `withMetadata`);
  - `uploadQueue` (device-only).
- [X] T003 [P] Create `lib/core/strings/expense_strings.dart` (`ExpenseStrings`) with the first batch (screen titles and
  the rail entry "Expenses" / "المصروفات") and the 14 preset category names in five variants.

---

## Phase 2: Foundational (blocks every story)

- [X] T004 Write `supabase/migrations/20261202100000_expenses_tables.sql` (X1, contracts/server-contract.md):
  - **`expense_categories`:**
    - `name_i18n jsonb not null`, with at least one of `ar` and `en`, each 1–40 characters;
    - `preset_key text check (preset_key ~ '^[a-z_]{2,30}$')`, unique per clinic;
    - `sort smallint`, `desk boolean default false`, `is_active boolean default true`;
    - the standard columns.
  - **`expense_templates`:**
    - `amount_minor bigint not null check (amount_minor > 0)`;
    - `day_of_month smallint not null check (day_of_month between 0 and 28)`;
    - `paid_to` (80 characters at most) and `note` (300 at most);
    - FKs to the category, the account and the branch.
  - **`expenses`:**
    - `amount_minor bigint not null check (amount_minor <> 0)`, `currency text not null`;
    - `cash_day_id null`, `paid_to` (80), `note` (300), `reference` (40);
    - `doctor_id null`, `vat_minor bigint check (vat_minor >= 0)`, `supplier_tax_no` (30);
    - `template_id`, `approval_id`, `reverses_expense_id`, `reason` (200), `photo_path`;
    - `spent_at date not null`, `recorded_by uuid not null`;
    - no `updated_*` columns;
    - a unique index on `reverses_expense_id` where it is not null;
    - indexes on `(org_id, spent_at)`, `(cash_day_id)` and every FK.
  - RLS: select for the caller's clinic.
  - Preset categories for every clinic, with id = `_uuid_v5(org || 'expense_cat|' || key)`, `desk` on for cleaning,
    hospitality, courier and office. Patch `create_clinic` so new clinics get them.
  - `merge_row`: whitelist the categories and templates with permission `expenses.manage`.
  - Add the three tables to the powersync publication.
- [X] T005 Write `supabase/migrations/20261202100100_expense_rules.sql` (X2):
  - add `expenses.record` and `expenses.manage` to the permission catalogue, the `role_templates()` presets and every
    existing role (research R3);
  - add `max_expense_minor` to `role_template_limits()`: receptionist 50000, cashier 50000, branch_manager 200000,
    accountant 0;
  - make `set_role_money` accept `max_expense_minor` (0 to 10^12);
  - add `expense` to the approvals kind check and to the amount-required check; `approver_ok` maps `expense` to
    `expenses.manage`;
  - add entity `expenses` and the rules `over_expense_limit`, `account_not_allowed`, `bad_reversal` and `late_entry`
    to the review_flags checks, and `expenses` to `reversing_entity`;
  - create `record_expense(p_row jsonb) returns jsonb` with the rules in data-model.md (refusals with `bad_row`, kept
    rows with flags, a second save of the same id does nothing);
  - in `decide_review_flag`, a decision of `reversed` on an expense inserts the reversal;
  - in `set_clinic_rules`, accept `expenses: {record_vat: boolean}` and the reasons list `expense_reverse`.
- [X] T006 Write `supabase/migrations/20261202100200_clinic_files_bucket.sql` (X3): the private bucket `clinic-files`
  (2 MB; `image/jpeg` and `image/png`), with select and insert policies on the folder `<org>/`, and no update or
  delete.
- [ ] T007 Apply X1–X3 on dev through MCP. Verify them with a block that rolls back, using the 8 cases in
  contracts/server-contract.md, then run `get_advisors`. Add the three streams to `powersync/sync-config.yaml`, and
  record everything in `docs/SUPABASE.md` under "Slice 014".
- [X] T008 Update the PC side:
  - add the tables to `lib/core/db/schema.dart` (`upload_queue` is local-only);
  - in `lib/core/sync/data/synapse_connector.dart`, send `expenses` to the new `remote.recordExpense` (rpc
    `record_expense`) and the categories and templates through `mergeRow`;
  - in `lib/core/auth/domain/entities/permission.dart`, add `expensesRecord` and `expensesManage`;
  - in `role_limits.dart`, add `maxExpenseMinor` (`max_expense_minor`);
  - in `lib/core/approvals/domain/entities/approval.dart`, add `ApprovalKind.expense`;
  - update the permission titles strings.
- [X] T009 Create the domain in `lib/features/expenses/domain/`:
  - entities `ExpenseCategory`, `Expense` (with `isReversal` and `photoState`), `ExpenseTemplate` and `MonthSummary`;
  - `rules/expense_rules.dart`, with:
    - `needsApproval(member, amount)`;
    - `accountsFor(member, accounts, thisPcDrawer)`;
    - `canReverse(member, expense, today, dayOpen)`;
    - `validate(draft)`: amount > 0, `paid_to` 80 characters at most, `note` 300, `reference` 40, a date within
      `edit_days_back` and at most 7 days back, and a drawer requires an open day;
  - `rules/template_due.dart`, with `isDue(template, today, recordedThisMonth)` and `dueDay(template, month)` (0 means
    the last day);
  - `rules/month_summary.dart`, with `build(payments, refunds, expenses, categories, branch)`;
  - `expenses_repo.dart` and `expenses_usecases.dart`.
- [X] T010 [P] Write `test/features/expenses/expense_rules_test.dart`. It covers: the limit and approval, the accounts
  each role may use, the reversal rights (author same day versus manager), validation, template due dates (day 1, day
  31 to the last day, a paused template, one already recorded this month) and expected cash with expenses and a
  reversal.
- [X] T011 [P] Write `test/features/expenses/month_summary_test.dart`. It checks quickstart Q9's month exactly (income
  48,000, expenses 31,000, net 17,000; per branch; per category; a reversal cancels out; VAT total).
- [X] T012 Create the data layer in `lib/features/expenses/data/`:
  - `local_expenses_datasource.dart`, with these live queries:
    - expenses with filters;
    - categories;
    - templates;
    - recorded-this-month by template;
    - the payee suggestions (the last 10);
    - the month's payments, refunds and expenses by clinic day;
  - writes for an expense (insert-only) and its reversal;
  - writes for categories and templates (update or insert with metadata);
  - `expenses_repo_impl.dart`.

  Register everything in `services_locator.dart`.

**Checkpoint**: the server is ready, the domain is tested, and data flows offline.

---

## Phase 3: User Story 1 · Record an expense from the drawer (Priority: P1) 🎯 MVP

**Goal**: The receptionist's quick sheet. The drawer's expected cash drops, the closing shows the expenses, approval
above the limit, Undo and reversal.

**Independent test**: Quickstart Q1, Q2 and Q8.

- [X] T013 [US1] In `lib/features/cash/data/datasources/cash_sql.dart`, add
  `_expenses = COALESCE((SELECT SUM(e.amount_minor) FROM expenses e WHERE e.cash_day_id = d.id), 0)` and count late
  expenses like late transfers. In `cash_models.dart` and `CashDayView`, add `expensesMinor`, so that
  `expectedMinor = opening + cashIn + cashOut − transfers − expenses`. Add an "Expenses" line, with each expense (who
  recorded it and the category) to `close_day_sheet.dart` and to the closing PDF (`lib/features/cash/presentation/documents/`).
- [X] T014 [US1] Create `lib/features/expenses/presentation/quick_expense_sheet.dart` following
  contracts/ui-contract.md "Quick expense":
  - category chips (`desk` categories, most used first, then "Other…");
  - a large amount field;
  - "Paid to" with suggestions;
  - a collapsed note;
  - a photo button (wired in US6);
  - Save, with its `disabledReason` and "Ask for approval (limit {})".
  - With no open day, it shows "Open the cash day first" and a button that opens it.
- [X] T015 [US1] Approval: when `needsApproval`, open the existing approval dialog of slice 007 with kind `expense` and
  the amount, and save with its `approval_id`. Reuse the discount approval flow in `lib/core/approvals/`.
- [X] T016 [US1] After saving, show the toast "Expense saved · drawer now expects {}" with Undo for 10 seconds. Undo
  records the reversal with the reason "Entered by mistake" while the day is open. Create
  `presentation/manager/quick_expense_cubit.dart`.
- [X] T017 [US1] On the desk:
  - put "Record expense" on the money card in `lib/features/desk/presentation/widgets/day_panel.dart`, shown with
    `expenses.record`;
  - add the F8 shortcut and its action in `desk_page.dart`;
  - add a command palette entry.
- [X] T018 [US1] Add the US1 strings (the sheet, its hints, its reasons and its toasts), and add the quick sheet to the
  daily screens in `tool/help_rule.dart`.

---

## Phase 4: User Story 2 · Categories the clinic sets (Priority: P1)

**Goal**: Settings › Expenses › Categories, including "Reception may use".

**Independent test**: Quickstart Q7.

- [X] T019 [US2] Create `lib/features/expenses/presentation/settings/expense_settings_screen.dart` and
  `categories_section.dart`:
  - a list with drag to reorder;
  - rename in Arabic and English (each 1–40 characters);
  - the "Reception may use" toggle;
  - On/Off;
  - "Add category".
  - It is read-only without `expenses.manage`. A category in use can only be turned off.
- [X] T020 [US2] Add the route `AppRoutes.expenseSettings`, a Settings home entry under Money, and a settings search
  entry (keywords: مصروفات، بنود، مصاريف، expenses, categories).
- [X] T021 [US2] Add the US2 strings.

---

## Phase 5: User Story 3 · Pay from the bank, the safe or the owner (Priority: P2)

**Goal**: The full form, other accounts, and the account totals.

**Independent test**: Quickstart Q4 and Q10.

- [X] T022 [US3] Create `lib/features/expenses/presentation/expense_form_sheet.dart`:
  - the quick-sheet fields;
  - the account (`accountsFor`; defaults to this PC's drawer);
  - the date (today back to the `edit_days_back` limit, at most 7 days);
  - the reference (40 characters at most);
  - "For a doctor" (optional);
  - VAT included (0 to the amount) and the supplier's tax number (30 characters at most), both only when
    `settings.expenses.record_vat` is on.
- [X] T023 [US3] Account totals: show the day's expenses per non-drawer account in the cash feature's account totals
  section (`lib/features/cash/presentation/widgets/account_totals_section.dart`). Read them from local `expenses`
  where `account_id` is set and the account is not a drawer, and show them beside the slice 012 view figures.
- [X] T024 [US3] Add "Record VAT on expenses" to Settings › Expenses › Options. It saves through `set_clinic_rules`
  `{expenses: {record_vat}}`. The default is on for SA, AE, BH and OM, from the clinic's country.
- [X] T025 [US3] Add the US3 strings.

---

## Phase 6: User Story 4 · Recurring expenses (Priority: P2)

**Goal**: Templates, the due strip, and "Next steps".

**Independent test**: Quickstart Q6.

- [X] T026 [US4] Create `presentation/settings/templates_section.dart`: add, edit and pause templates. Each has a
  category, an amount > 0, an account, a payee (80 characters at most), a note (300 at most) and a day (1–28 or "last
  day"), and the section shows the next due date.
- [X] T027 [US4] Create the expenses screen `lib/features/expenses/presentation/expenses_screen.dart`, with a due strip
  at the top (the templates where `isDue`) and "Record", which opens the full form prefilled. Add "Use this amount
  from now on", which updates the template.
- [X] T028 [US4] Add the guided-steps flow `expense_due` to `assets/guide/flows.json`, with:
  - urgency 3;
  - the trigger `expense_templates_due`;
  - the step `record_expense`, with the condition `expense_recorded_this_month`, needs `expenses.record`, and args
    `name` and `amount`.

  Add the trigger and condition to `lib/features/guide/domain/registry/` and the keys to `guide_keys.dart`. Feed the
  due templates into `GuideFacts` through `NextStepsCubit`, and add the action `record_expense` to the guide's action
  runner.
- [X] T029 [US4] Add the US4 strings (and the guide flow's title, step and hint in `GuideStrings`).

---

## Phase 7: User Story 5 · The month at a glance (Priority: P2)

**Goal**: Income − expenses = net, per branch and per category.

**Independent test**: Quickstart Q9.

- [X] T030 [US5] Create `lib/features/expenses/presentation/month_screen.dart` and its cubit:
  - month ‹ › and branch;
  - the cards Income, Expenses, Net and Doctors' shares (shown as coming soon);
  - category bars with their percentages, and last month beside them;
  - the VAT total when VAT is recorded;
  - "as of last sync";
  - each category opens the filtered list.
  - It is shown to `cash.oversee`.
- [X] T031 [US5] Create the list part of the expenses screen:
  - filters for date range, branch, category, account and recorded by;
  - rows with the marks Reversed, Reversal, Photo waiting and To review;
  - the total of what is listed;
  - a details side panel with "Reverse…" (the reasons come from the clinic's `expense_reverse` list, or are typed).

  Add the route `/expenses` and a rail entry for `expenses.record`.
- [X] T032 [US5] Add the reason list `expense_reverse` to the money settings reason editors, and the US5 strings.

---

## Phase 8: User Story 6 · The bill photo (Priority: P3)

**Goal**: Camera on tablets, a file on PCs, shrunk, queued and uploaded by itself.

**Independent test**: Quickstart Q3.

- [X] T033 [US6] Create `lib/core/files/photo_shrink.dart`: decode with `image`, resize to 1600 px on the long side,
  encode as JPEG at quality 80, and refuse a result over 2 MB.
- [X] T034 [US6] Create `lib/core/files/upload_queue.dart`. It writes to the device-only `upload_queue`
  (`bucket`, `path`, `local_path`, `entity`, `entity_id`, `attempts`, `last_error`) and runs an uploader that works
  while online, with backoff (1, 2, 5, 10 and 30 minutes), into the bucket `clinic-files` at the path
  `<org>/expenses/<id>.jpg`. Start it in the app's sync lifecycle. A `watchPending(entityId)` stream feeds the "Photo
  waiting" state.
- [X] T035 [US6] Create the photo picker widget `lib/features/expenses/presentation/widgets/bill_photo_field.dart`:
  - on Android: "Take a photo" (`ImagePicker.pickImage(source: camera)`) and "Choose from gallery";
  - on Windows: "Choose a file" (file_selector);
  - a thumbnail with Remove;
  - when the camera permission is refused, a plain explanation.

  Wire it into the quick sheet and the full form, so the expense saves `photo_path` and enqueues the upload.
- [X] T036 [US6] Viewing: in the details panel, show the local file when it is on this PC, or a signed URL from the
  bucket when online, or "On PC {}, not uploaded yet".
- [X] T037 [US6] Add the US6 strings.

---

## Phase 9: Polish and cross-cutting

- [X] T060 Role editor: add "Most per expense without approval" (`max_expense_minor`) to the money section in
  `lib/features/roles/`, saved through `set_role_money`.
- [ ] T061 Create the pgTAP file `supabase/tests/014_expenses.test.sql` with the 8 cases. Run the same checks on dev in
  a block that rolls back.
- [X] T062 Update the docs:
  - `docs/glossary.md` (the new terms);
  - `docs/backlog.md` (payroll and advances, the lab module linking a patient, camera capture on Windows webcams);
  - Master Plan §7.9 "As built in slice 014";
  - `docs/SUPABASE.md`.
- [X] T063 Final gate:
  - `flutter analyze lib test` is clean;
  - `dart run tool/check_ui_rules.dart` passes, including the help rule;
  - `bash tool/check_no_stubs.sh` passes;
  - `make_male_arabic --check` passes;
  - `flutter test test/features/expenses test/features/cash test/features/guide` passes.

  Then mark the tasks [X], commit and push to the dev branch.
- [ ] T064 Walk quickstart Q1–Q11 on two PCs and a tablet (the owner's acceptance).

---

## Dependencies

- **Order.** Phase 1, then Phase 2 (T004–T007 server before T008, T009 before T010–T012), then the stories.
- **US1** needs T013 (the cash formula) and the domain.
- **US2** is independent of US1, apart from the settings screen shared with US3 and US4 (T019 creates it).
- **US3** needs US1's sheet pieces.
- **US4** needs US3's form.
- **US5** needs the data layer and the list. It can run in parallel with US3 and US4.
- **US6** needs the US1 and US3 forms for wiring; T033 and T034 can start any time after Phase 2.

## Parallel examples

- After Phase 2:
  - US1 (T013–T018) can run alongside US2 (T019–T021) and the US6 core (T033–T034).
  - US5 (T030–T032) can run alongside US3 and US4 once T012 is done.
- T010 and T011 can run in parallel.

## Implementation strategy

1. The foundation, then US1 (the MVP: petty cash from the drawer and closings that add up).
2. US2 (categories), then US3 and US4 (accountant work), then US5 (the month page), then US6 (the photo with the
   camera).
3. Polish and the gate.

## Task counts

| Phase | Tasks |
|---|---|
| Setup | 3 |
| Foundational | 9 |
| US1 | 6 |
| US2 | 3 |
| US3 | 4 |
| US4 | 4 |
| US5 | 3 |
| US6 | 5 |
| Polish | 5 |
| **Total** | **42** |
