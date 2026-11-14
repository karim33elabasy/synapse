# Tasks: Cash Day and Today Screen (slice 006)

**Input**: `specs/006-cash-day-today/` — [spec.md](spec.md), [plan.md](plan.md), [research.md](research.md),
[data-model.md](data-model.md), [contracts/](contracts/), [quickstart.md](quickstart.md),
[supabase-steps.md](supabase-steps.md)

**Who implements**: **Claude Sonnet 5.5**, one phase at a time. Every task names the file to write and an existing
slice 005 file to copy the pattern from. Tasks marked **(Opus review)** are money logic: after writing them, stop
and ask the owner to switch to Opus for a review before going on.

**Tests — small on purpose** (owner's request): the cash rules, one offline data test, one widget flow (blind
closing), the locator test, pgTAP `cash_security` (6 checks). No goldens.

## Rules for the implementer (read once; every one of these was learned the hard way in slice 005)

- **Branch**: `claude/keen-cray-0nswum`. Never `main`. No pull request unless asked.
- **Flutter** is at `/opt/flutter/bin`: start every shell command with `export PATH=/opt/flutter/bin:$PATH`.
- **Gate before every commit** (run long ones in the background and poll the output file with
  `until grep -q EXIT file; do sleep 3; done`, never a bare `sleep`):
  `dart format --set-exit-if-changed .`, `flutter analyze` (no issues), `dart run tool/check_ui_rules.dart`,
  `bash tool/check_no_stubs.sh`, `flutter test`. If `bulk_speed_test` fails only in the full run, rerun it alone;
  it is borderline timing.
- **Commit trailer**: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` and the session line the system
  gives.
- **`dart fix --apply` takes ONE file path per call** (two paths print "dart help"). After any `dart fix`, check
  `pubspec.yaml` did not change (`git diff pubspec.yaml`); revert if it did.
- **Strings**: no text in widgets. Add with
  `bash /tmp/claude-0/-home-user-synapse/111e22df-864d-5bcc-9787-30e71f2727be/scratchpad/strings.sh <file> <Class> <rows.json>`
  (rows `[Const, dotted.key, english, arabic]`; it also writes glossary rows). If that helper is gone, use
  `python3 tool/add_strings.py` and add glossary rows to `docs/glossary.md` by hand. Arabic: Egyptian, feminine
  voice.
- **UI rules checker** (`tool/check_ui_rules.dart`) refuses in `lib/features/**`: `Text('…${x}')` (any `Text(` whose
  first argument starts with a quote — build the string first or use `.join`), `TextStyle(` (in PDF code use a
  `typedef PdfStyle = pw.TextStyle;`), `EdgeInsets.only(left|right…)` and `fromLTRB`, `Alignment.centerLeft/Right`
  (in PDF code use `pw.Alignment(-1, 0)`), `Colors.*`, `Color(0x…)`.
- **Widget tests**: fakes with `Stream<Either<…>>.value(...)` or `Stream.multi`; never `async*` in a fake. Give the
  cubit to the widget through the sheet's `BlocProvider(create:)` ONLY — do **not** also `addTearDown(cubit.close)`:
  closing a cubit twice hung the slice 005 test. Pump fixed durations; a side sheet needs ~6 × 250 ms to slide in
  before tapping inside it.
- **Cubits**: cancel subscriptions without awaiting (`unawaited(s.cancel())`) in `close()`.
- **Registration**: every new use case in `lib/core/utils/services_locator.dart` and in
  `test/core/utils/services_locator_test.dart` (after the `// slice 005 use cases` marker, under a new
  `// slice 006 use cases` marker).
- **SQL lessons**: in plpgsql use `array_append(v, 'x')`, never `v || 'x'` for `text[]`; no nested `declare` block
  inside an `if` (the SQL editor run dropped such a function); in a Dart string holding SQL, write `\$` for a
  literal `$`. Turning a member off in pgTAP needs `disabled_reason`. Under `set local role authenticated`, read
  ids you need BEFORE switching role (RLS hides other clinics' rows).
- **Server**: migration file first, then Supabase MCP `apply_migration` with the same SQL to dev
  `cusbnavrvygblecvqlcj`, then `get_advisors` (security): no new ERROR. A migration that drops a check or policy
  may wait for a confirmation nobody can answer: do NOT retry in the same turn; continue with app tasks and list the
  file for the owner to paste into the SQL editor. Record SQL-editor migrations afterwards with
  `insert into supabase_migrations.schema_migrations (version, name) values (...) on conflict do nothing`.
- **pgTAP**: `python3 tool/pgtap_wrap.py supabase/tests/cash_security.test.sql > /tmp/run.sql`, then pass the file's
  text to MCP `execute_sql`; the result comes back as an error whose text is the TAP output — every line `ok`.
- **Patterns to copy (slice 005)**:
  - insert-only money tables: `supabase/migrations/20261114100300_create_payments.sql`;
  - mergeable table: `20261114100000_create_payment_methods.sql`;
  - `record_money`: `20261114100700_create_record_money.sql` (copy the whole function and extend);
  - local data source: `lib/features/billing/data/datasources/local_billing_datasource.dart`
    (`_insertPayment`, `_audit`, `_settingsIn`, `writeTransaction`);
  - repo / use cases / `Acting<P>` / `_needs`: `lib/features/billing/{data/repo,domain/usecases}/…`;
  - cubit with several streams: `lib/features/billing/presentation/manager/patient_money_cubit.dart`;
  - side sheet: `lib/features/billing/presentation/record_visit_sheet.dart`; dialog: `…/widgets/money_dialogs.dart`;
  - settings section: `lib/features/settings/presentation/money_settings_screen.dart`;
  - PDF: `lib/features/billing/presentation/documents/receipt_pdf.dart`;
  - router factory wiring: `_billingFactory` in `lib/core/router/app_router.dart`;
  - port between features: `lib/core/db/arrival_hooks.dart` (queue → billing).

## Format: `[ID] [P?] [Story] Description`

---

## Phase 1: Setup

- [X] T001 Create feature folders with `.gitkeep`: `lib/features/cash/{domain/{entities,rules,params,repo,usecases,failures},data/{datasources,models,repo},presentation/{manager,widgets,documents}}` and `lib/features/today/{domain/{entities,rules,repo,usecases},data/{datasources,repo},presentation/{manager,widgets}}`.
- [X] T002 [P] Create `lib/core/strings/cash_strings.dart` (`abstract class CashStrings {}`) and `lib/core/strings/today_strings.dart` (`abstract class TodayStrings {}`), one-line doc comment each (copy `lib/core/strings/billing_strings.dart`'s first line style).
- [X] T003 [P] In `lib/core/router/app_routes.dart` add `static const String today = '/today';` and `static const String cashDays = '/settings/cash-days';`; remove `'today'` from `soonSections`.

---

## Phase 2: Foundational

### Server (Opus review of T004–T013 before applying)

- [X] T004 Migration `supabase/migrations/20261115100000_create_cash_accounts.sql`: mergeable `public.cash_accounts` (copy `20261114100000_create_payment_methods.sql`): `branch_id uuid not null` same-clinic FK; `kind text not null check (kind in ('drawer','safe','bank','owner','wallet'))`; `name_i18n jsonb not null default '{}' check (jsonb_typeof(name_i18n)='object')`; `device_id uuid` FK devices; `is_active boolean not null default true`; unique live `(org_id, device_id) where device_id is not null and deleted_at is null`; `check (kind <> 'drawer' or device_id is not null)`. Function `seed_cash_accounts(p_org)` inserting one `owner` account per branch (`name_i18n {}`) when none; run it for existing clinics; re-create `create_clinic` from `20261114100900_extend_permissions_money.sql` adding `perform public.seed_cash_accounts(v_org);`.
- [X] T005 Migration `20261115100100_create_cash_days.sql` (copy `20261114100300_create_payments.sql`: no insert policy, select only, `forbid_change`, stamp trigger):
  - `cash_days`: `branch_id`, `cash_account_id` (same-clinic FKs), `device_id uuid not null` FK devices, `business_date date not null`, `opening_minor bigint not null check (>= 0)`, `previous_closing_minor bigint`, `opening_difference_reason text check (char_length <= 200)`, `count_details jsonb not null default '{}'`, `opened_by uuid not null` FK members, `opened_at timestamptz not null`, `auto_opened boolean not null default false`; unique `(device_id, business_date)`; `id_org` unique key.
  - `cash_day_closings`: `cash_day_id uuid not null` same-clinic FK, **unique**; `counted_minor bigint not null check (>= 0)`; `expected_minor bigint not null`; `difference_minor bigint not null check (difference_minor = counted_minor - expected_minor)`; `difference_reason text check (<= 200)`, `check (difference_minor = 0 or difference_reason is not null)`; `method_totals jsonb not null default '[]'`; `count_details jsonb not null default '{}'`; `closed_by`, `closed_at`; `closed_elsewhere boolean not null default false`.
  - `cash_transfers`: `cash_day_id`, `from_account_id`, `to_account_id` (same-clinic FKs); `amount_minor bigint not null check (amount_minor <> 0)`; `note text check (<= 200)`; `reverses_transfer_id uuid` self FK; `reason text check (<= 200)`; `check ((amount_minor > 0 and reverses_transfer_id is null) or (amount_minor < 0 and reverses_transfer_id is not null and reason is not null))`; `moved_by`, `moved_at`.
- [X] T006 Migration `20261115100200_link_payments_cash_day.sql`: `alter table payments add constraint payments_cash_day_fk foreign key (cash_day_id, org_id) references cash_days (id, org_id)`; index `(org_id, cash_day_id)`.
- [X] T007 Migration `20261115100300_extend_review_flags_cash.sql`: drop and re-add the `entity` check (add `cash_days`, `cash_day_closings`, `cash_transfers`) and the `rule` check (add `late_entry`, `cash_difference`, `expected_mismatch`); the constraint names are the auto names of `20261114100400_create_review_flags.sql` (look them up with `select conname from pg_constraint where conrelid = 'public.review_flags'::regclass`). This one may need the owner to paste it (see rules).
- [X] T008 Migration `20261115100400_create_cash_views.sql`: `v_cash_day` (`security_invoker = true`): per `cash_days` row: `opening_minor`, `cash_in_minor` = Σ `payments.amount_minor` where `payments.cash_day_id = d.id and amount_minor > 0` and method `kind = 'cash'`, `cash_out_minor` = Σ the negative ones (refunds) with method kind cash, `transfers_minor` = Σ `cash_transfers.amount_minor` of the day, `expected_minor = opening + cash_in + cash_out − transfers`, `closed` = exists closing. `v_cash_day_late`: payments and transfers whose `server_received_at` > their day's closing `server_received_at`.
- [X] T009 Migration `20261115100500_extend_record_money_cash.sql` **(Opus review)**: re-create `record_money` from the current file `20261114100700_create_record_money.sql`: accept `cash_days`, `cash_day_closings`, `cash_transfers`; `v_need` = `cash.manage` for them, `cash.oversee` for a transfer with `reverses_transfer_id` or a closing with `closed_elsewhere`; after insert: `late_entry` when the row is a `payments`/`cash_transfers` row whose `cash_day_id` already has a closing; for `cash_day_closings`: `cash_difference` when `abs(difference_minor) > coalesce((settings->'cash'->>'difference_threshold_minor')::bigint, 5000)`, `expected_mismatch` when `expected_minor <> (select expected_minor from v_cash_day where cash_day_id = …)`; flags insert with `entity = p_table`. Keep `array_append`. The `v_at` for cash rows is `opened_at`/`closed_at`/`moved_at`.
- [X] T010 Migration `20261115100600_extend_permissions_cash.sql`: role templates gain `"cash.manage": true` (owner, receptionist) and `"cash.oversee": true` (owner); update existing roles; re-create `set_role_money` from `20261114101000_create_set_role_money.sql` accepting the two keys. App: add `cashManage('cash.manage')` and `cashOversee('cash.oversee')` to `lib/core/auth/domain/entities/permission.dart`.
- [X] T011 Migration `20261115100700_extend_set_clinic_rules_cash.sql`: re-create `set_clinic_rules` from `20261114101100_extend_set_clinic_rules_money.sql`: accept key `cash` (validate data-model §1: threshold `>= 0` number, `require_open_day` boolean, `day_change_hour` 0–6, `float_minor` null or `>= 0`, `count_helper` boolean, `hidden_denominations` array of numbers, `print_closing` boolean, `check_methods` array of kinds, `today_home in ('receptionists','everyone')`); merge one level like `money`; audit action `cash_settings_changed` when `cash` changes.
- [X] T012 Migration `20261115100800_extend_merge_row_cash.sql`: re-create `merge_row` from `20261114101200_extend_merge_row_money.sql`: whitelist `cash_accounts` (`kind`, `name_i18n`, `device_id`, `is_active`, `branch_id`, `deleted_at`, `updated_at`, `device_id`) with permission `settings.clinic`, EXCEPT a `drawer` row whose `device_id` is the caller's own device may be written with `cash.manage`.
- [X] T013 Migrations `20261115100900_extend_audit_log_cash.sql` (entities `cash_days`, `cash_transfers`, `cash_accounts`; actions `cash_day_opened`, `cash_day_closed`, `cash_transfer_made`, `cash_transfer_reversed`, `cash_settings_changed`, `diagnosis_changed`; policy: `cash_*` entities need `cash.manage`, `cash_accounts` needs `settings.clinic` or `cash.manage`) — copy `20261114100600_extend_audit_log_money.sql`; and `20261115101000_publication_cash.sql` (the four tables). Add the four queries with explicit columns to `powersync/sync-config.yaml`.
- [X] T014 pgTAP `supabase/tests/cash_security.test.sql` with the 6 checks of `contracts/server-contract.md` (copy `supabase/tests/money_security.test.sql` fixtures and helpers `_t`, `_t_pay`; add a `_t_day(id, opening)` helper). Run it; record the result in `specs/006-cash-day-today/notes.md`.

### App foundation

- [X] T015 Local schema: `lib/core/db/tables.dart` (+ `withMetadata`), `lib/core/db/cols/cash_cols.dart`, `lib/core/db/schema.dart` (four tables; `count_details`, `method_totals`, `name_i18n` as text JSON; booleans as integer) and a local-only table `guided_steps` (`Table.localOnly`, columns `state`, `at`). Update `test/core/db/schema_test.dart`'s table set.
- [X] T016 Upload routing in `lib/core/sync/data/synapse_connector.dart`: `cash_accounts` → `mergeRow` (add `name_i18n` already JSON); `cash_days`, `cash_day_closings`, `cash_transfers` → `recordMoney` (put only). Booleans to add to `_booleanColumns`: `auto_opened`, `closed_elsewhere`. JSON columns sent as JSON: add `count_details`, `method_totals` handling (decode text to JSON before `recordMoney`, like `_jsonColumns` does for `diff`).
- [X] T017 [P] `lib/core/region/denominations.dart`: `Denominations.forCurrency(String code) → List<int>` (minor units) with the table of research R4; `static int total(Map<int, int> counts)`. Test file `test/core/region/denominations_test.dart`: **2 cases** (EGP grid sum; KWD three decimals `0.005` = 5 minor).
- [X] T018 [P] `lib/features/cash/domain/rules/cash_rules.dart` **(Opus review)**: `CashMath.expected({opening, payments: List<(int amount, String? methodKind)>, transfers: List<int>})` (only `methodKind == 'cash'` counts; refunds are negative amounts); `CashMath.methodTotals`; `CashMath.suggestTransfer(expected, floatMinor)`; `WorkingDate.of(DateTime nowLocal, int changeHour)` (before the hour → yesterday); `DayGuard.check({DateTime? lastServer, DateTime now, CashDay? open, String today})` → `ok | clockBehind | alreadyOpen | previousOpen`. Test `test/features/cash/domain/cash_rules_test.dart`, **5 cases**: expected ignores card and credit use; refunds lower it; transfers lower it; working date at 01:30 with hour 4 is yesterday; clock behind refuses.
- [X] T019 [P] Entities `lib/features/cash/domain/entities/cash_entities.dart`: `CashAccount`, `CashDay` (+ `isOpen`), `CashClosing`, `CashTransfer`, `CashDayView` (day, expected, method totals, transfers, late entries), `CashSettings` (data-model §1 with `fromJson`/`toJson`/`copyWith`, defaults by currency exponent like `MoneySettings`). Failures `lib/features/cash/domain/failures/cash_failures.dart`: `ClockBehindFailure`, `AlreadyOpenFailure`, `PreviousDayOpenFailure(date)`, `CashDayNotOpenFailure`, `OverExpectedFailure`, each with a `CashStrings` key.
- [X] T020 `lib/features/cash/data/datasources/local_cash_datasource.dart` **(Opus review)**: copy the shape of `LocalBillingDatasource`. Methods: `watchOpenDay()` (this device's day without closing, with expected via SQL mirroring `v_cash_day`), `ensureDrawer(tx)` (deterministic id `DeterministicId.of(orgId, 'drawer:$deviceId')`, insert if missing), `openDay(...)`, `closeDay(...)`, `transfer(...)`, `reverseTransfer(...)`, `watchDays({allPcs})`, `watchAccounts()`, `saveAccount(...)`, `cashSettings()` / `watchCashSettings()`. Every write: audit row (`_audit`), clock guard via `ServerTimeService.read()`. No updates of money rows, ever.
- [X] T021 Port for billing: `lib/core/db/open_cash_day.dart`: `abstract class OpenCashDay { Future<String?> openDayId(DbTransaction tx); Future<bool> requireOpenDay(DbTransaction tx); }`. `LocalCashDatasource` implements it. In `LocalBillingDatasource` add an optional `OpenCashDay? cashDay` field; in `_insertPayment` set `'cash_day_id': await cashDay?.openDayId(tx)` for every kind except `credit_use`; in `_collectInside` and `deposit` and `refund`: when the method kind is `cash`, `requireOpenDay` is true and `openDayId` is null → throw `CashDayNotOpenFailure` (import from cash domain is NOT allowed in billing data: declare `CashDayNotOpenFailure` in `lib/core/failure/failure.dart` instead and re-export). Wire in `services_locator.dart` (`cashDay: getIt<LocalCashDatasource>()`).
- [X] T022 Repo, use cases, registration: `lib/features/cash/domain/repo/cash_repo.dart`, `data/repo/cash_repo_impl.dart`, `domain/usecases/cash_usecases.dart` with the use cases of `contracts/domain-contract.md` (permission first via `_needs` like billing). Register all; add to the locator test.
- [X] T023 Offline data test `test/features/cash/data/cash_offline_test.dart` (copy `test/features/billing/data/money_offline_test.dart` setup, wire billing with `cashDay`), **3 cases**: open 500 → collect 300 cash + 200 card + refund 50 cash → expected 750, card 200; close with 740 → difference −10 stored, the day is closed and a new cash payment throws `CashDayNotOpenFailure`; a transfer of 500 lowers expected by 500.
- [X] T024 [P] Strings for Phase 2 failures and labels in `CashStrings`; glossary rows.

**Checkpoint**: gate green; pgTAP 6/6 (or files handed to the owner); PowerSync config updated.

---

## Phase 3: User Story 1 — Open the cash day (P1) 🎯 MVP

- [X] T025 [US1] `lib/features/cash/presentation/manager/cash_day_cubit.dart`: watches the open day and settings; `open(counted, date, reason, counts)`; exposes `previousClosing` only after `counted` is entered (blind).
- [X] T026 [US1] `lib/features/cash/presentation/widgets/count_input.dart`: the denomination grid (rows "note × count = subtotal", running total, tabular figures) when `count_helper` is on, else an `AppMoneyField`; returns `(totalMinor, counts)`. Hide `hidden_denominations`.
- [X] T027 [US1] `lib/features/cash/presentation/widgets/open_day_dialog.dart`: working date (`AppDateField`, default `WorkingDate.of`) → `CountInput` → Continue → reveal "Last closing: X · difference Y" → reason when different → Open. Errors in plain words (clock behind, previous day open with a "Close it" button).
- [X] T028 [US1] Strings and glossary rows for US1.

## Phase 4: User Story 2 — Payments carry the day (P1)

- [X] T029 [US2] In the record-visit sheet, the collect dialogs and the arrival prompt: when collecting fails with `CashDayNotOpenFailure`, show "Open the cash day to take cash" with an **Open the day** button that opens `open_day_dialog` and then retries the same save without losing what was typed. Files: `lib/features/billing/presentation/record_visit_sheet.dart`, `widgets/patient_money_section.dart`, `billing_actions.dart` (use a callback from `BillingFactory.openCashDay` so billing does not import cash presentation).
- [X] T030 [US2] Setting `require_open_day = false`: `LocalCashDatasource.openDayId` opens a day automatically (opening 0, `auto_opened = 1`) inside the same transaction.
- [X] T031 [US2] Strings.

## Phase 5: User Story 3 — Close the day (P1)

- [X] T032 [US3] `lib/features/cash/presentation/close_day_sheet.dart` (side sheet, 3 steps — copy the sheet frame of `record_visit_sheet.dart`): Count (blind `CountInput`) → Review (opening, cash in, cash out, transfers, expected, counted, difference chip: green 0 / amber ≤ threshold / red above; reason required when ≠ 0; non-cash totals with a "matches" tick for the `check_methods` kinds; float suggestion button that makes a transfer to the Owner account first) → Done (summary, Print closing). `Esc` back a step, `Enter` continue.
- [X] T033 [US3] `lib/features/cash/presentation/documents/closing_pdf.dart` (copy `receipt_pdf.dart`; `typedef PdfStyle`): clinic, PC, date, opening, cash in/out, transfers, expected, counted, difference and reason, method totals with ticks, late entries, closed by; A5/A4 from money settings; print when `print_closing`.
- [X] T034 [US3] Widget flow `test/features/cash/presentation/close_day_flow_test.dart`, **1 case**: fake repo with an open day expected 750 → the expected amount is NOT on screen before typing the count → type 740 → difference −10 shown, Close disabled until a reason is typed → reason → closed (`repo.closed` received counted 740, expected 750).
- [X] T035 [US3] Strings.

## Phase 6: User Story 6 — Today screen (P1)

- [X] T036 [US6] `lib/features/today/data/datasources/local_today_datasource.dart` + repo + `WatchTodayUsecase`: today's appointments of this branch (next first, with patient, doctor, status), queue counts per doctor (waiting, in room name), money today on this PC's open day by method, expected cash. Live (`db.watch`).
- [X] T037 [US6] `lib/features/today/presentation/today_screen.dart` + `manager/today_cubit.dart` (layout of `contracts/ui-contract.md`): header (date, cash chip with Open/Close actions, sync), five `ActionTile`s (`widgets/action_tile.dart`, 96 px, icon + label + shortcut chip; New patient → `AppRoutes.patientsNew`, Book → book sheet via `BookingFactory`, Check in → `AppRoutes.queue`, Collect → patient search then the Money collect dialog, Queue → `AppRoutes.queue`), appointments list with an in-place Arrive (call the queue's arrive through `QueueFactory` / the existing arrivals flow and `promptArrivalMoney`), queue per doctor card, money card. Tablet: one column, tiles 3+2.
- [X] T038 [US6] Route `/today` in `lib/core/router/app_router.dart` (replace the coming-soon section); shell shortcuts F3 Book, F4 Check in, F9 Collect, F6 Queue next to the existing F2 in `lib/features/shell/presentation/app_scaffold_shell.dart`; after unlock, receptionists (and everyone when `today_home = everyone`) land on `/today` (router redirect from `/`).
- [X] T039 [US6] Strings.

**Checkpoint (MVP = Phases 1–6)**: quickstart 1–6 and 11 pass. Commit.

## Phase 7: User Story 4 — Transfers (P2)

- [X] T040 [US4] `widgets/transfer_dialog.dart`: destination chips (active non-drawer accounts), amount (default float suggestion), note; above expected → `showAppConfirm`. Owner reverse action on a transfer row (reason via `showAppReasonDialog`).
- [X] T041 [US4] Settings: destinations list in the Cash day section (T050) — add/rename/turn off accounts of kind bank/safe/owner/wallet (copy the payment methods list of `money_settings_screen.dart`).
- [X] T042 [US4] Strings.

## Phase 8: User Story 5 — Late entries (P2)

- [X] T043 [US5] Late entries on the closing (cash days list and closing PDF): local query of payments/transfers of the day whose `server_received_at` is after the closing's; "To review" already lists the server flags — add rule labels `late_entry`, `cash_difference`, `expected_mismatch` to `reviewRuleLabel` in `lib/features/billing/presentation/review_screen.dart`, `ReviewRule` enum and `BillingModels.flag`, plus `reverseFlagged` support for `cash_transfers` (a reversing transfer on the current day).
- [X] T044 [US5] `lib/features/cash/presentation/cash_days_screen.dart` (route `/settings/cash-days`): rows date, PC, opening, expected, counted, difference chip, late badge; open a row → closing report; owner: "Close this PC's day" (closing with `closed_elsewhere`) for another PC's open day. Settings entry.
- [X] T045 [US5] Strings.

## Phase 9: User Stories 7–8 — The colleague (P2/P3)

- [X] T046 [US7] `lib/features/today/domain/rules/guided_flows.dart`: `GuidedFlows.of(TodayState, Set<String> ticked)` builds flows of research R11 (steps `{id, flow, textKey, args, action, done}`); start-of-day and end-of-day flows (end after the last `doctor_periods` end of today). Test `test/features/today/guided_flows_test.dart`, **1 case** (arrival flow: collect step done when the invoice is paid).
- [X] T047 [US7] `lib/features/today/presentation/widgets/colleague_panel.dart`: one card per flow, steps with a circle → tick (200 ms), one button each, Skip; ticks saved in `guided_steps` (local-only) through `TickStepUsecase`.
- [X] T048 [US8] Start/end-of-day cards wired to open/close the day.
- [X] T049 [US7] Strings.

## Phase 10: Settings and carry-overs (US9)

- [X] T050 [US9] Settings → Money and receipts → **Cash day** section in `lib/features/settings/presentation/money_settings_screen.dart` (fields of research R9), saved through `SaveClinicRulesUsecase` with patch `{'cash': …}`; "Needs internet" offline.
- [X] T051 [US9] Logo: picker in the Receipts section (`file_selector`, png/jpg ≤ 512 KB) → Supabase Storage upload `clinic-brand/<org>/logo.<ext>` (upsert) through a new `BillingRemote.uploadLogo` → `set_clinic_rules {'brand': {'logo_path': …}}`; a `LogoCache` in `lib/core/documents/logo_cache.dart` downloads it to the app support folder when `brand.logo_path` changes and returns bytes; `ReceiptEntity.logo`, slip and closing PDFs use it.
- [X] T052 [US9] `balance_reminded` event: in `promptArrivalMoney` (`lib/features/billing/presentation/billing_actions.dart`) after the owed amount is known, call a new `RecordBalanceReminderUsecase(contactId, owedMinor, appointmentId)` that writes one event per appointment (skip when an event with that `appointment_id` exists).
- [X] T053 [US9] Diagnoses tab in `lib/features/catalog/presentation/catalog_screen.dart`: list of `catalog_items` kind `diagnosis`, add / rename (ar, en) / turn off through the catalog data source (`kind: 'diagnosis'`, no price); audit `diagnosis_changed`.
- [X] T054 [US9] Strings.

## Phase 11: Admin console

- [X] T055 Migration `20261115101100_extend_admin_money_cash.sql`: re-create `admin_money_health` and `admin_list_clinics` from `20261114101500_extend_admin_console_money.sql` adding the fields of `contracts/admin-contract.md`; apply; check as an admin (read the org id before `set local role`).
- [X] T056 `admin/index.html`: Cash days block in the Billing health tab; warning chip "N days left open" in the clinics list; check the script parses (`node -e` new Function test as in slice 005).

## Phase 12: Polish

- [X] T057 [P] Fill a test clinic: open a day on this PC before the slice 005 money data, a transfer, and close it (`lib/features/dev_gallery/data/datasources/test_clinic_datasource.dart`).
- [X] T058 [P] `docs/Master Plan.md` §6.6 (cash tables as built), §7.2 (Today screen), §7.8 (blind count, threshold, day change hour, float); `docs/SUPABASE.md` slice 006 entry and change-log row; `docs/backlog.md`.
- [X] T059 Run the full gate; fix everything. Ask the owner to run `/code-review high` with Opus.
- [X] T060 `specs/006-cash-day-today/notes.md`: built, gate and pgTAP results, deferrals, owner manual checks (PowerSync deploy, quickstart 1–19 on two PCs).

---

## Dependencies and execution order

- Phase 1 → Phase 2 (server T004–T014 before app sync T015–T016; T021 before any collect change) → stories.
- MVP chain: US1 → US2 → US3 → US6. US4 and US5 need US3. US7–US8 need US6. US9 is independent after Phase 2.
- Admin (Phase 11) needs only Phase 2.
- Within a story: rules → data → use cases + registration → cubit → widgets → strings. Commit after each phase.

## Parallel opportunities

- Phase 1: T002, T003. Phase 2: T017, T018, T019, T024 alongside the migrations.
- After the MVP: US4/US5 and US9 and the admin console in separate sessions.

## Implementation strategy

1. **MVP**: Phases 1–6 — open, payments on the day, close (blind), Today screen. Meets both "done when" checks
   with the colleague arriving in Phase 9.
2. Then transfers and late entries (the pilot needs them the first week), then the colleague, settings and
   carry-overs, then the admin console. Polish last.

## Test budget

| Test | Cases |
| --- | --- |
| `denominations_test.dart` | 2 |
| `cash_rules_test.dart` | 5 |
| `cash_offline_test.dart` | 3 |
| `close_day_flow_test.dart` | 1 |
| `guided_flows_test.dart` | 1 |
| `services_locator_test.dart` | list additions |
| `cash_security.test.sql` | 6 checks |
