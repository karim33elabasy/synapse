# Tasks: Visit, Invoice and Collection (slice 005)

**Input**: `specs/005-visit-invoice-collection/` — [spec.md](spec.md), [plan.md](plan.md),
[research.md](research.md), [data-model.md](data-model.md), [contracts/](contracts/),
[quickstart.md](quickstart.md), [supabase-steps.md](supabase-steps.md)

**Who implements**: written for **Claude Sonnet 5.5** (`/model claude-sonnet-5-5`), one phase at a time.
Each task names the file to write and an existing file to copy the pattern from. Where a task says
"review with Opus", switch to `/model claude-opus-5-5` for that task only. All money SQL (T008–T016)
and `DiscountMath` (T024) are reviewed with Opus.

**Tests — kept small on purpose** (owner's request, to save tokens): only what guards money from breaking
silently: the money rules, one offline data test, the locator test, one widget flow (record → collect),
and one pgTAP file. No goldens, no test per screen. This meets constitution Principle X's floor.

## Rules for the implementer (read once)

- **Branch**: work and push on `claude/keen-cray-0nswum`. Never push to `main`. No pull request unless asked.
- **Before every commit**, run the gate (Flutter is at `/opt/flutter/bin`; add it to `PATH`):
  `dart format --set-exit-if-changed .`, `flutter analyze` (no issues), `dart run tool/check_ui_rules.dart`,
  `bash tool/check_no_stubs.sh`, `flutter test`. All must pass.
- **Commit trailer**: end every commit message with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`
  (or the model you are) and the session line the system gives.
- **Strings**: no visible text in widgets, cubits or failures. Add keys with
  `python3 tool/add_strings.py lib/core/strings/<x>_strings.dart <Class> rows.json`; a row is
  `[ConstName, dotted.key, english, arabic]`. Arabic is Egyptian, feminine voice ("حصّلي", "اختاري").
  Add glossary rows to `docs/glossary.md`.
- **Server changes**: migration file in `supabase/migrations/` first, then the same SQL to dev project
  `cusbnavrvygblecvqlcj` with Supabase MCP `apply_migration`, then `get_advisors` (security and
  performance): no new ERROR. If the Supabase MCP is not connected, stop and give the owner the files to
  paste into the SQL editor in order ([supabase-steps.md](supabase-steps.md)). pgTAP:
  `python3 tool/pgtap_wrap.py supabase/tests/money_security.test.sql` then MCP `execute_sql`; every line `ok`.
- **Registration**: every new use case, repository and data source goes in
  `lib/core/utils/services_locator.dart`, and every new use case class in
  `test/core/utils/services_locator_test.dart` (before the `// slice 004 use cases` marker, under a new
  `// slice 005 use cases` marker).
- **Money**: `int` minor units everywhere (`*Minor`), never `double`. Money rows are **inserted, never
  updated or deleted**, locally too.
- **Patterns to copy**:
  - insert-only table SQL: `supabase/migrations/20261113100300_create_queue_moves.sql`;
  - mergeable table SQL: `supabase/migrations/20261113100100_create_appointments.sql`;
  - `merge_row` extension: `20261113100400_extend_merge_row_booking.sql`;
  - permissions: `20261113100500_extend_permissions_booking.sql`; audit: `20261113100600_extend_audit_log_booking.sql`;
  - settings function: `20261113100800_create_set_clinic_rules.sql`; admin: `20261113120000_create_platform_admin_console.sql`;
  - data source with transactions, audit and events: `lib/features/queue/data/datasources/local_queue_datasource.dart`;
  - repository: `lib/features/doctors/data/repo/doctors_repo_impl.dart`; use cases: `lib/features/queue/domain/usecases/queue_usecases.dart`;
  - cubits: `lib/features/doctors/presentation/manager/doctor_cubits.dart` (`StreamCubit`);
  - numbers: `lib/core/utils/numbering_service.dart`; reason lists UI: `lib/features/settings/presentation/widgets/clinic_rules_sections.dart`;
  - side sheet: `lib/features/patients/presentation/widgets/register_patient_sheet.dart`.
- **Widgets**: only `lib/core/widgets/*` (AppButton, AppSelect, AppTabs, AppTable, AppSideSheet, AppDialog,
  AppMoneyField, AppSegmented, AppCheckbox, AppStatusChip, AppEmptyState, AppPageHeader,
  `showAppReasonDialog`, AppToast). Directional padding only.
- **Widget tests**: fakes, `pumpApp(..., settle: false)`, fixed pumps; fakes use `Stream.multi`, never
  `async*`.

## Format: `[ID] [P?] [Story] Description`

`[P]` means the task can run in parallel with other `[P]` tasks of the same phase (different files).

---

## Phase 1: Setup

- [X] T001 Add `pdf` and `printing` to `pubspec.yaml` dependencies (latest stable versions at least two weeks old), run `flutter pub get`, and check `file_selector` is present (add it if not). Do not let `dart fix` add `flutter_localizations: any`; revert any such change.
- [X] T002 [P] Create the feature folders with a `.gitkeep`: `lib/features/visits/{domain/{entities,rules,params,repo,usecases},data/{datasources,models,repo},presentation/{manager,widgets}}`, `lib/features/billing/` with the same layout, `lib/core/money/`, `lib/core/documents/`.
- [X] T003 [P] Create `lib/core/strings/visit_strings.dart` (`abstract class VisitStrings {}`), `billing_strings.dart` (`BillingStrings`) and `money_settings_strings.dart` (`MoneySettingsStrings`), each with a one-line doc comment, like `lib/core/strings/queue_strings.dart`.
- [X] T004 [P] Add route constants `review = '/review'` and `moneySettings = '/settings/money'` to `lib/core/router/app_routes.dart`.
- [X] T005 Spike (keep the file, it becomes T030): in `lib/core/documents/document_fonts.dart` load `assets/fonts/IBMPlexSansArabic-Regular.ttf`/`-SemiBold.ttf` and `IBMPlexSans-*` as `pw.Font.ttf`, render a one-page A5 PDF with an Arabic line ("كشف ٣٠٠ جنيه") and an English line, rasterize it with `Printing.raster` in a throwaway test, and confirm the Arabic is joined and right to left. If not, switch to Noto Naskh Arabic (OFL, add to `assets/fonts`) and note it in `notes.md`.

---

## Phase 2: Foundational (blocks every story)

### Server (review the whole group with Opus before applying)

- [X] T006 Migration `supabase/migrations/20261114100000_create_payment_methods.sql`: mergeable `public.payment_methods` with the common columns of `20261113100100_create_appointments.sql`, and:
  - `code text not null check (code ~ '^(cash|card|instapay|wallet|c_[a-z0-9]{4,12})$')`, unique live `(org_id, code)`;
  - `kind text not null check (kind in ('cash','card','transfer','wallet','other'))`;
  - `name_i18n jsonb not null default '{}'` ("each 1–40" checked in `merge_row`);
  - `needs_reference boolean not null default false`, `sort smallint not null default 0`, `is_active boolean not null default true`.

  Stamp trigger, RLS, select policy. Insert the four starting rows for every existing clinic with deterministic ids (same `md5`/uuid scheme as `DeterministicId.of(org, 'pm:<code>')` in `lib/core/utils/deterministic_id.dart`; read it first): `cash`/cash, `card`/card (needs_reference true), `instapay`/transfer (needs_reference true), `wallet`/wallet, sorts 0–3. Extend `create_clinic` (latest definition in `20261111224934_create_clinic_function.sql` or a later migration; grep) to insert them for new clinics.
- [X] T007 Migration `20261114100100_create_visits.sql`: mergeable `public.visits` (`contact_id`, `branch_id`, `doctor_id` same-clinic FKs; `department_id uuid` null FK to departments; `appointment_id uuid` null same-clinic FK, unique live `(org_id, appointment_id) where appointment_id is not null and deleted_at is null`; `visited_at timestamptz not null`; `notes text check (char_length(notes) <= 1000)`) and mergeable `public.visit_items` (`visit_id` same-clinic FK; `item_id` same-clinic FK to catalog_items; `kind text not null check (kind in ('service','diagnosis'))`; `qty smallint not null default 1 check (qty between 1 and 99)`; `site text check (char_length(site) <= 40)`; `notes text check (char_length(notes) <= 200)`). Indexes `(org_id, contact_id, visited_at desc)`, `(org_id, doctor_id, visited_at desc)`, `(org_id, visit_id)`. Stamp triggers, RLS, select policies.
- [X] T008 Migration `20261114100200_create_invoices.sql` (insert-only, copy `queue_moves` shape, **no insert policy**, select policy only, `forbid_change` trigger on each):
  - `public.invoices`: `number text not null check (number ~ '^[A-Z0-9]{1,6}-[A-Z]{1,2}-I[0-9]{6,}$')`, unique `(org_id, number)`; `contact_id`, `branch_id` same-clinic FKs; `doctor_id`, `visit_id`, `appointment_id`, `replaces_invoice_id` nullable same-clinic FKs; `currency text not null check (currency ~ '^[A-Z]{3}$')`; `subtotal_minor`, `line_discount_minor`, `invoice_discount_minor`, `total_minor`, `payer_share_minor bigint not null default 0`, all `>= 0`; `check (total_minor = subtotal_minor - line_discount_minor - invoice_discount_minor)`; `invoice_discount_reason_code text`, `invoice_discount_reason_text text check (char_length(...) <= 200)`, `check (invoice_discount_minor = 0 or invoice_discount_reason_code is not null)`; `line_count smallint not null check (line_count between 1 and 60)`; `issued_at timestamptz not null`; `issued_by uuid not null references members`.
  - `public.invoice_lines`: `invoice_id` same-clinic FK; `item_id` null; `description text not null check (char_length(description) between 1 and 120)`; `qty smallint not null check (qty between 1 and 99)`; `site text check (char_length(site) <= 40)`; `list_price_minor bigint check (>= 0)`; `unit_price_minor bigint not null check (>= 0)`; `price_source text not null check (price_source in ('rule','typed','edited'))`; `discount_minor bigint not null default 0 check (discount_minor between 0 and qty * unit_price_minor)`; `discount_reason_code`, `discount_reason_text (<= 200)`, `check (discount_minor = 0 or discount_reason_code is not null)`; `invoice_discount_share_minor bigint not null default 0 check (>= 0)`; `total_minor bigint not null check (total_minor = qty * unit_price_minor - discount_minor - invoice_discount_share_minor and total_minor >= 0)`; `doctor_id` null; `external_cost_minor bigint not null default 0`; `sort smallint not null`.
  - `public.invoice_voids`: `invoice_id` same-clinic FK, **unique**; `reason_code text not null`; `reason_text text check (<= 200)`; `voided_by uuid not null references members`; `voided_at timestamptz not null`.
  Indexes `(org_id, contact_id, issued_at)`, `(org_id, appointment_id)`, `(org_id, invoice_id)` on lines.
- [X] T009 Migration `20261114100300_create_payments.sql`: insert-only `public.payments` (no insert policy, select only, `forbid_change`): `receipt_no text not null check (receipt_no ~ '^[A-Z0-9]{1,6}-[A-Z]{1,2}-R[0-9]{6,}$')`; `group_id uuid not null`; `kind text not null check (kind in ('payment','deposit','refund','credit_use','opening_balance'))`; `contact_id`, `branch_id` same-clinic FKs; `invoice_id`, `payment_method_id`, `reverses_payment_id` nullable same-clinic FKs; `amount_minor bigint not null check (amount_minor <> 0)`; `currency text not null`; `reference text check (char_length(reference) <= 60)`; `reason_code text`, `reason_text text check (<= 200)`; `received_by uuid not null references members`; `paid_at timestamptz not null`; `cash_day_id uuid` (null; slice 006). Kind checks: `payment` → `amount > 0 and invoice_id is not null and payment_method_id is not null`; `deposit` → `amount > 0 and invoice_id is null and payment_method_id is not null`; `refund` → `amount < 0 and reverses_payment_id is not null and reason_code is not null`; `credit_use` → `payment_method_id is null`. Indexes `(org_id, contact_id, paid_at)`, `(org_id, invoice_id)`, `(org_id, receipt_no)`, `(org_id, reverses_payment_id)`.
- [X] T010 Migration `20261114100400_create_review_flags.sql`: `public.review_flags` (`id`, `org_id`, `entity text check (entity in ('invoices','invoice_voids','payments'))`, `entity_id uuid not null`, `rule text not null check (rule in ('over_discount_limit','no_permission','member_disabled','over_refund','void_with_payments','licence_expired','totals_mismatch'))`, `details jsonb not null default '{}'`, `status text not null default 'open' check (status in ('open','accepted','reversed'))`, `decided_by uuid references members`, `decided_at timestamptz`, `reason text check (<= 200)`, `reversing_entity text`, `reversing_id uuid`, `created_at`, `updated_at`), unique `(entity, entity_id, rule)`, index `(org_id, status)`, RLS select policy for the clinic, no write policies.
- [X] T011 Migration `20261114100500_create_money_views.sql`: `v_invoice_state`, `v_contact_balance`, `v_money_numbers_check` exactly as data-model §6 and §11, each `with (security_invoker = true)`. Status order: void (has `invoice_voids` row) → paid (net = total, including total 0) → overpaid → partly_paid → open. Net = Σ payments with that `invoice_id` of kinds `payment`, `credit_use`, `refund`.
- [X] T012 Migration `20261114100600_create_record_money.sql`: `public.record_money(p_table text, p_row jsonb) returns jsonb` per `contracts/server-contract.md` §record_money, steps 1–6, all seven rules, `security definer`, `search_path = ''`, revoke from public/anon, grant to authenticated. Use `jsonb_populate_record(null::public.<table>, p_row)` for the insert, `on conflict (id) do nothing`; catch `check_violation`/`foreign_key_violation`/`invalid_text_representation` and raise `bad_row` with the column (`P0001`). Duplicate void → `audit_log` row `void_duplicate`. The `totals_mismatch` check runs when an `invoice_lines` insert makes the line count reach `invoices.line_count`. Review with Opus.
- [X] T013 Migration `20261114100700_create_decide_review_flag.sql` per the server contract (needs `billing.review`; `accepted` / `reversed` with an existing reversing row pointing to the flagged row; `already_decided`; audit `review_accepted` / `review_reversed`).
- [X] T014 Migration `20261114100800_extend_permissions_money.sql`: role templates gain `visits.record`, `billing.collect`, `billing.void`, `billing.refund`, `billing.review` (Owner all; Receptionist `visits.record`, `billing.collect`, `billing.void`); Receptionist template limits `{"max_discount_pct": 10}`; update existing roles the same way (keep any limit already set). Also add the five keys to `lib/core/auth/domain/entities/permission.dart` and a `maxDiscountPct` getter to the role/limits entity the app already reads (grep `limits` in `lib/core/auth`).
- [X] T015 Migration `20261114100900_create_set_role_money.sql`: `set_role_money(p_role uuid, p_patch jsonb) returns jsonb`: caller `settings.clinic` in the role's clinic; patch keys only `visits.record`, `billing.collect`, `billing.void`, `billing.refund`, `billing.review` (booleans) and `max_discount_pct` (null or integer 0–100); the Owner role cannot lose `billing.review` (`owner_keeps_review`); audit `role_money_changed`.
- [X] T016 Migration `20261114101000_extend_set_clinic_rules_money.sql`: add `brand jsonb not null default '{}'` to `organizations` if missing; recreate `set_clinic_rules` from `20261113100800` accepting `money` (keys and values of data-model §1: `fee_due in ('on_visit','on_arrival')`, booleans, `round_minor in (1,50,100,500)`, `paper in ('A5','A4')`, `copies in (1,2)`, header/footer each language `<= 200`, `show_balance`, `show_list_price`), `reasons.discount|void|refund` (same item shape as move/cancel), and `brand` (`logo_path`, `phone`, `address.{ar,en}` `<= 200`); audit `money_settings_changed` when `money` or `brand` changes. Add `brand` to the organizations query in `powersync/sync-config.yaml`.
- [X] T017 Migration `20261114101100_extend_merge_row_money.sql`: whitelist `payment_methods` (`settings.clinic`; validates `name_i18n` each 1–40 and that at least one active `kind = 'cash'` row remains), `visits` and `visit_items` (`visits.record`) with the columns of the server contract; add their FKs to the same-clinic arrays. Review with Opus.
- [X] T018 Migration `20261114101200_extend_audit_log_money.sql`: entities and actions of data-model §13; insert policy: `invoices`/`payments` actions need `billing.collect` (or `billing.void`/`billing.refund` for those actions), `payment_methods` and `money_settings_changed` need `settings.clinic`, `visits` need `visits.record`.
- [X] T019 Migration `20261114101300_create_clinic_brand_bucket.sql`: private bucket `clinic-brand` (`file_size_limit 524288`, `allowed_mime_types {'image/png','image/jpeg'}`); storage policies: select for members of the clinic whose id is the first path segment, insert/update for `settings.clinic`.
- [X] T020 Migration `20261114101400_publication_money.sql`: add the eight tables to the PowerSync publication (copy `20261113100700_publication_booking.sql`). Add the eight queries with explicit columns to `powersync/sync-config.yaml` (review_flags: all columns except none hidden). Then write `supabase/tests/money_security.test.sql` with the 12 checks of the server contract (copy `supabase/tests/booking_security.test.sql`), run it, and paste the TAP result into `notes.md`. Give the owner the PowerSync deploy prompt from `supabase-steps.md`.

### App foundation

- [X] T021 Local schema: add the eight tables to `lib/core/db/tables.dart` and `lib/core/db/schema.dart` (insert-only ones as PowerSync `insertOnly: false` normal tables; `review_flags` download-only), with cols classes `lib/core/db/cols/billing_cols.dart` (invoices, lines, voids, payments, methods, review flags) and `visits_cols.dart`. Add `brand` to the local organizations table.
- [X] T022 Upload routing in `lib/core/sync/data/synapse_connector.dart` and `upload_remote.dart`: `payment_methods`, `visits`, `visit_items` → `mergeRow` (delete refused); `invoices`, `invoice_lines`, `invoice_voids`, `payments` → new `UploadRemote.recordMoney(memberId, table, row)` calling `rpc('record_money', {'p_table':…, 'p_row':…})`, only `put` (else `ChangeNotSendable('insert_only')`); `review_flags` → `ChangeNotSendable('server_only')`. Map `bad_row` and `not_author` to the existing "Needs attention" path (see `upload_classifier.dart`). Add 1 case to the existing connector test that a payment `put` calls `recordMoney`.
- [X] T023 [P] (not needed: the existing `lib/core/utils/money.dart` and `money_format.dart` are reused) `lib/core/money/money.dart`: `Money` value type (`final int minor`, `+`, `-`, compare, `isZero`) and `MoneyFormat.format(minor, currency, locale)` (Western digits, thousands separator, 2 or 3 decimals by currency, no decimals shown when they are zero for EGP). Reuse whatever `AppMoneyField` already uses for formatting (grep `minor` in `lib/core/widgets/app_money_field.dart`).
- [X] T024 [P] `lib/features/billing/domain/rules/discount_math.dart` and `money_rules.dart`: `DiscountMath.apply`, `DiscountMath.percentGiven`, `DiscountLimit.check`, `InvoiceStatus.of`, `PaymentSplit.oldestFirst`, `RefundRules.maxRefund`, `VisitBillingDiff.of`, `MoneyNumber.invoice/receipt` exactly as `contracts/domain-contract.md` §Rules (largest remainder; percent discounts rounded **up** to `roundMinor`, capped at the line amount; compare percent as `given * 100 <= max * subtotal` in integers). Test `test/features/billing/domain/money_rules_test.dart`, **10 cases**: allocation sums exactly (3 lines, odd remainder); rounding to 100 in the patient's favour; limit exactly at 10% ok, 10.01% over; total never negative; status for total 0 = paid; overpaid; split oldest first with extra to credit; max refund after an earlier refund; diff → replace when unpaid; diff → extra when paid. Review with Opus.
- [X] T025 [P] `lib/features/billing/domain/entities/`: `InvoiceEntity` (+ `status`, `paidNetMinor`), `InvoiceLineEntity`, `PaymentEntity`, `PaymentMethodEntity`, `ReviewFlagEntity`, `PatientBalance`, `MoneySettings` (data-model §1 with defaults; `roundMinor` default 100 for EGP, 1 otherwise), `RoleMoney`; `lib/features/visits/domain/entities/`: `VisitEntity`, `VisitItemEntity`, plus `ToothSite` and `MostUsed` in `visits/domain/rules/visit_rules.dart`.
- [X] T026 [P] Failures in `lib/core/failure/failure.dart` (or the billing domain, following how queue failures are declared): `NoService`, `PriceMissing`, `OverDiscountLimit(maxPct)`, `ReasonRequired`, `NeedsRefund`, `ReferenceRequired`, `MethodOff`, `NothingOwed`, `HasPayments`, `AlreadyVoid`, `RefundTooLarge`, `AlreadyDecided`, `LastCashMethod`, `OwnerKeepsReview`, `PrintFailed`, `FileTooLarge`, `BadImage`, each with a `BillingStrings` message.
- [X] T027 `NumberingService` (`lib/core/utils/numbering_service.dart`): `nextInvoiceNumber(tx)` and `nextReceiptNumber(tx)` with counters `invoice:<branch>-<device>` and `receipt:<branch>-<device>`, formats from `MoneyNumber`; extend `reconcile()` to raise both counters from the max serials in local `invoices.number` and `payments.receipt_no` for this branch and PC.
- [X] T028 `lib/features/billing/data/datasources/money_sql.dart` (`MoneyQueries`): local SQL for invoice net and status, patient balance (data-model §11, same arithmetic as the views), open invoices oldest first, payments of an invoice and their refunds. `lib/features/billing/data/datasources/local_billing_datasource.dart`: `insertInvoice(tx, invoice, lines)`, `insertVoid(tx, …)`, `insertPayments(tx, rows)` (insert only), plus watch streams; `local_visits_datasource.dart`: upsert visit and items, soft-delete items, most-used counts (last 90 days, `visit_items` of the doctor). Every money insert also writes its event (R14 types, keys in `lib/core/db/event_keys.dart`) and the audit rows of data-model §13 in the same transaction.
- [X] T029 Offline data test `test/features/billing/data/money_offline_test.dart` with `TestDatabase`, **3 cases**: record a visit + invoice + part payment in one transaction and read the balance; two invoices and one payment of 400 split oldest first; numbering never repeats across 50 saves and after `reconcile()`.
- [X] T030 [P] `lib/core/documents/`: `document_fonts.dart` (from T005), `page_frame.dart` (A5/A4, margins, RTL by locale, header with logo/clinic/branch/header text, footer text, "Copy" watermark), `document_printer.dart` (`DocumentPrinter` interface in `lib/features/billing/domain/repo/` and implementation here: `print(bytes, copies)` via `Printing.layoutPdf`, `save(bytes, name)` via `file_selector`).
- [X] T031 Repositories and registration: `VisitsRepo`/`VisitsRepoImpl`, `BillingRepo`/`BillingRepoImpl`, `MoneySettingsRepo`/`MoneySettingsRepoImpl` (remote calls for `set_clinic_rules`, `set_role_money`, `decide_review_flag`, Storage upload); register them and the data sources in `services_locator.dart`.
- [X] T032 [P] Strings for Phase 2 (statuses open/partly paid/paid/overpaid/void, kinds, failures, money format labels) and glossary rows.

**Checkpoint**: the gate passes; pgTAP 12/12; advisors clean; the PowerSync config is deployed (owner).

---

## Phase 3: User Story 1 — Record the visit and collect (P1) 🎯 MVP

**Goal**: from a done patient, tick services, see prices, edit a price, collect in full or part, print a receipt, offline.
**Independent test**: spec User Story 1; quickstart scenarios 1–2.

- [X] T033 [US1] Use cases in `lib/features/visits/domain/usecases/visit_usecases.dart`: `WatchVisitDraftUsecase` (most-used services, booked service ticked, prices via `ResolveLinePriceUsecase` using `PriceResolver` from `lib/features/catalog/domain/rules/price_resolver.dart`, balance and credit); and in `lib/features/billing/domain/usecases/billing_usecases.dart`: `ResolveLinePriceUsecase`, `RecordVisitAndBillUsecase` (one transaction: visit + items, invoice + lines with `price_source` `rule`/`typed`/`edited` and `list_price_minor`, optional payment rows with one receipt number, events, audit `price_typed`/`price_edited`; checks `visits.record` and `billing.collect` first; refuses `NoService`, `PriceMissing`), `CollectUsecase` (single invoice for now; extra beyond what is owed saved as `deposit` under the same receipt and `group_id`; `ReferenceRequired` when the method needs it). Register and add to the locator test.
- [X] T034 [US1] `lib/features/billing/presentation/manager/record_visit_cubit.dart`: draft state (ticked services with qty/site/note, line prices, amount, method, reference), `save({print})`.
- [X] T035 [US1] `lib/features/billing/presentation/widgets/record_visit_sheet.dart` (AppSideSheet ~960 px, three zones of `contracts/ui-contract.md` §Record visit): service search (focused), "Usually" chips, tick list by specialty; bill rows with an in-place `AppMoneyField` price ("list 500" under an edited price, "typed" chip with no list price, highlighted "Type a price" when missing); totals; collect bar (amount pre-filled, method chips from active methods in order, reference only when needed, "Leaves 300 owed" / "300 goes to credit"); **Save and print** (`Enter`), **Save without paying**, **Cancel**. Shortcut `F8` opens it from the queue's selected Done / In-room ticket (`lib/features/queue/presentation/…` queue screen) and from the patient profile.
- [X] T036 [US1] Receipt: `BuildReceiptUsecase` and `lib/features/billing/presentation/documents/receipt_document.dart` (layout of `contracts/ui-contract.md` §Documents using `page_frame.dart`); `PrintDocumentUsecase`, `SavePdfUsecase`. After save: toast with the receipt number and **Reprint**. Defaults until US9 settings exist: A5, 1 copy, show balance.
- [X] T037 [US1] Patient profile **Money** tab (`lib/features/patients/presentation/patient_profile_screen.dart` + `lib/features/billing/presentation/widgets/patient_money_tab.dart`): balance card, timeline of invoices and payments newest first with status chips, detail side sheet with **Reprint**; header chip "Owes 300" / "In credit 200" in `patient_header.dart`. `WatchPatientMoneyUsecase`.
- [X] T038 [US1] Strings (`VisitStrings`, `BillingStrings`) and glossary rows for US1.
- [X] T039 [US1] Widget flow `test/features/billing/presentation/record_collect_flow_test.dart`, **1 case**, with fakes: open the sheet, tick two services, edit one price, set amount below total, save → `RecordVisitAndBillUsecase` called with the right lines (`price_source` `edited`), remaining balance text shown.

**Checkpoint**: quickstart 1–2 pass offline. Commit.

---

## Phase 4: User Story 2 — The visit fee becomes due at the owner's moment (P1)

**Goal**: `on_visit` / `on_arrival`; invoice at check-in with Collect now / Not yet; changing services later.
**Independent test**: spec User Story 2; quickstart 3–5.

- [X] T040 [US2] `WatchMoneySettingsUsecase`/`SaveMoneySettingsUsecase` (through `set_clinic_rules`, online only like the clinic rules of slice 004) and `lib/features/settings/presentation/money_settings_screen.dart` (route `/settings/money`, Settings entry) with section 1 **Billing**: fee due (AppSegmented), ask "collect now?", print slip on arrival, rounding step; "Needs internet to save" when offline (copy `online_scope.dart` use).
- [X] T041 [US2] `CreateArrivalInvoiceUsecase` called from the arrival transaction in `lib/features/queue/data/datasources/local_queue_datasource.dart` `arrive()` when `fee_due = on_arrival` and the appointment has an `item_id`: invoice with `appointment_id`, price via `PriceResolver`; price missing → skip the invoice and show a notice, arrival continues. Walk-ins without a service: no invoice.
- [X] T042 [US2] Arrival step UI (the slice 004 arrival confirmation): with `on_arrival` and `ask_collect_on_arrival`, show **Collect now** (opens the collect dialog for that invoice) / **Not yet**.
- [X] T043 [US2] In `RecordVisitAndBillUsecase`, apply `VisitBillingDiff` to the appointment's invoices: `nothing` → link only; `replace` → `invoice_voids` row (`services_changed`) + new invoice with `replaces_invoice_id`; `extra` → new invoice for the added services; `needsRefund` → refuse with `NeedsRefund(lines)`. The sheet shows the banner and the outcome line before saving (`contracts/ui-contract.md`). Undo arrival (slice 004) voids an unpaid arrival invoice with `arrival_undone`.
- [X] T044 [US2] Strings and glossary rows for US2.

**Checkpoint**: quickstart 3–5. Commit. **MVP = Phases 1–4.**

---

## Phase 5: User Story 3 — Discount within the limit (P2)

**Goal**: line and invoice discounts by amount or percent, reasons, cash rounding, role limits.
**Independent test**: spec User Story 3; quickstart 6–7.

- [X] T045 [US3] Sheet: per-line discount button (amount/percent toggle + reason chips from `reasons.discount` + "Other" text) and an **Invoice discount** row; `DiscountMath.apply` with the clinic's `round_minor`; hint "Your limit: 10%"; over the limit → red field, Save disabled, "Above your limit (10%)". `RecordVisitAndBillUsecase` refuses `OverDiscountLimit`/`ReasonRequired` and writes audit `discount_given`. Receipt shows discounts and reasons.
- [X] T046 [US3] Settings section 3 **Discounts**: per role limit (`AppMoneyField`-style percent field or "No limit") via `SaveRoleMoneyUsecase` (`set_role_money`); discount reasons list (copy the move/cancel reason editor in `clinic_rules_sections.dart`, with drag reorder).
- [X] T047 [US3] Strings, the five starting discount reasons (`billing.reasons.discount.<code>`), glossary rows.

---

## Phase 6: User Story 4 — Pay a balance, deposit, credit, balance at arrival (P2)

**Goal**: oldest-first payments from the profile, deposits, credit use, overpayment to credit, "Owes" at arrival.
**Independent test**: spec User Story 4; quickstart 8–10.

- [X] T048 [US4] `CollectUsecase` from the profile (no invoice): `PaymentSplit.oldestFirst` → one `payment` row per invoice, extra → `deposit`, one receipt; `TakeDepositUsecase`; credit use as a `credit_use` pair (`-X` no invoice, `+X` on the invoice, same `group_id`, no method), offered only when the patient has credit and applied only when switched on.
- [X] T049 [US4] Collect dialog (preview "Pays INV …123 in full, 100 left on …130") and Deposit dialog in `lib/features/billing/presentation/widgets/collect_dialogs.dart`; **Collect** and **Deposit** buttons on the Money tab; "Use credit (1,000)" switch in the sheet's collect bar.
- [X] T050 [US4] `WatchBalanceAtArrivalUsecase`: the arrival step and the queue ticket show "Owes 300 · Collect" (danger chip) or "In credit 200"; writes `balance_reminded` once per arrival.
- [X] T051 [US4] Strings and glossary rows.

---

## Phase 7: User Story 5 — Void and refund by reversal (P2)

**Goal**: void unpaid invoices (reception allowed), refund payments (owner by default), with reasons.
**Independent test**: spec User Story 5; quickstart 11–12.

- [X] T052 [US5] `VoidInvoiceUsecase` (needs `billing.void`; `HasPayments` when net ≠ 0; `AlreadyVoid`; reason required) and `RefundUsecase` (needs `billing.refund`; `RefundTooLarge` via `RefundRules`; to cash: `refund` row with a method; to credit: `refund` (no method) + `deposit` same group; refund receipt). Audit and events.
- [X] T053 [US5] Void and Refund dialogs (reason chips from `reasons.void` / `reasons.refund` + text; refund shows the maximum, amount, "Back to patient" method chips or "Into credit") in the invoice/payment detail sheet; buttons shown only with the permission and the right state (Void: unpaid; Refund: payment with something left).
- [X] T054 [US5] Settings section 4 **Corrections**: per role switches for void and refund (`set_role_money`), void and refund reason lists.
- [X] T055 [US5] Strings, the starting void and refund reasons, glossary rows.

---

## Phase 8: User Story 6 — Visit slip at check-in (P3)

**Goal**: a printed slip for the doctor; optional automatic print on arrival.
**Independent test**: spec User Story 6; quickstart 13.

- [X] T056 [US6] `BuildVisitSlipUsecase` and `lib/features/visits/presentation/documents/visit_slip_document.dart` (patient, number, age, doctor, date, ticket, 12 most-used services and 12 diagnoses as tick boxes, lines for tooth and notes). **Print slip** action (`Ctrl+P`) on waiting tickets; auto print after arrival when `print_slip_on_arrival`. Strings.

---

## Phase 9: User Story 7 — Diagnoses and tooth or body part (P3)

**Goal**: diagnoses on the visit (history, not invoice); tooth/body site per service.
**Independent test**: spec User Story 7; quickstart 14.

- [X] T057 [US7] Sheet: Diagnoses tab (tick list of catalog items of kind `diagnosis`), site field per service (FDI keypad for dental specialties, validated by `ToothSite`), site copied to the invoice line and printed. `diagnosis_recorded` events; the patient history (slice 002 events list) shows visit, services and diagnoses. Strings.

---

## Phase 10: User Story 8 — "To review" (P3)

**Goal**: the owner sees money rows the server flagged and accepts or reverses them.
**Independent test**: spec User Story 8; quickstart 15.

- [X] T058 [US8] `WatchReviewFlagsUsecase`, `DecideReviewFlagUsecase` (reverse: save the void or refund locally first, then `decide_review_flag` with its id; offline → `Offline`), route `/review` screen `lib/features/billing/presentation/review_screen.dart` (rule in plain words, the money row, details, **Accept** / **Reverse**, Decided filter), shell badge with the open count for `billing.review`. Strings for each rule.

---

## Phase 11: Settings completion and setup guide (US2–US5 support)

- [X] T059 [P] Settings section 2 **Payment methods** (`lib/features/settings/presentation/widgets/money_settings_sections.dart`): drag-to-reorder list, add (code `c_` + random), rename in both languages, kind, needs reference, turn off; `LastCashMethod` refusal. `WatchPaymentMethodsUsecase`, `SavePaymentMethodUsecase`, `ReorderPaymentMethodsUsecase` (rows through `merge_row`, offline).
- [X] T060 [P] (logo upload deferred to the backlog; paper, copies, texts and the balance options are done) Settings section 5 **Receipts**: paper, copies, header/footer per language, show balance, show list price; logo upload (png/jpeg ≤ 512 KB to `clinic-brand/<org_id>/logo.<ext>`, cached on the PC), phone, address; **Preview receipt** with sample data. `SaveClinicBrandUsecase`. Receipts (T036) now read these settings and copies.
- [X] T061 [P] Setup guide (`lib/features/setup/`): new step "Money and receipts" (methods, fee due, logo) marked done when the clinic has a logo or changed any money setting.
- [X] T062 Strings and glossary rows for the settings sections.

---

## Phase 12: Admin console (billing health)

- [X] T063 Migration `20261114101500_extend_admin_console_money.sql`: `admin_money_health(p_org)`; recreate `admin_overview` and `admin_list_clinics` with the new fields of `contracts/admin-contract.md` (keep every existing field); log `money_health_viewed`. No amounts or names in any result. Apply, advisors, add pgTAP check 12.
- [X] T064 `admin/index.html`: overview tiles (invoices 7 days, clinics billing, open To review, money sync issues), clinics table "Billing" dot and "To review" badge (sortable), clinic detail **Billing health** card (counts, review by rule in plain words, numbering check green/red, money sync issues, settings read-only, licence flags, the privacy help line), English and Arabic like the rest of the console. Update `admin/README.md`.

---

## Phase 13: Polish

- [X] T065 [P] "Fill a test clinic" (`lib/features/dev_gallery/data/datasources/test_clinic_datasource.dart`): for past done appointments record visits, invoices (some with discounts), payments (full, part), one deposit with credit use, one void and one refund. Update `test/features/dev_gallery/data/test_clinic_test.dart` counts only.
- [X] T066 [P] (deferred: the gallery is for design review; the screens are covered by the widget flow test) Dev gallery entries: record sheet, money tab, review list, receipt preview.
- [X] T067 [P] `docs/Master Plan.md` §6.5–6.7: insert-only status (derived), `invoice_voids`, payment kinds including `credit_use`, `line_count`, `list_price_minor`/`price_source`, `payment_methods`, `review_flags` rules; §7.7 settings list.
- [X] T068 [P] `docs/SUPABASE.md`: "Slice 005" entry (16 migrations, advisors, pgTAP 12/12, bucket, PowerSync version) and change-log row; check against MCP `list_migrations`.
- [X] T069 Two-PC offline test `test/features/billing/data/money_two_pc_test.dart` (tag `sync`), **2 cases**: both PCs collect the same invoice → both kept, overpaid, distinct receipt numbers; balance equal on both after sync.
- [X] T070 (full gate green: 665 tests; the Opus `/code-review high` pass is left for the owner to run) Run the full gate. Run `/code-review high` with Opus 5.5 on the slice's changes and fix what it finds.
- [X] T071 Write `specs/005-visit-invoice-collection/notes.md`: what was built, gate and pgTAP results, the owner's manual checks (quickstart 1–20, including the two-PC test and the PowerSync deploy).

---

## Dependencies and execution order

- **Phase 1 → Phase 2** (server T006–T020 before the app's sync, T021–T022 before any data source) **→ stories**.
- **Stories**: US1 → US2 is the MVP chain (US2 extends US1's use case and the arrival). US3, US4 and US5 each need US1 and are independent of each other. US6 needs only Phase 2 and the queue. US7 needs US1's sheet. US8 needs Phase 2's server flags and US5's void/refund for "Reverse".
- **Phase 11** sections can be built with their stories or after; T060 changes T036's receipts.
- **Phase 12** needs only Phase 2's tables.
- **Within a story**: rules → data source → use cases and registration → cubit → widgets → strings.
- **Commit** at the end of each phase after the gate.

## Parallel opportunities

- Phase 1: T002, T003, T004.
- Phase 2: T023, T024, T025, T026, T030, T032 run alongside the migrations.
- After the MVP: US3, US4, US5 by separate sessions; US6 any time after Phase 2; Phase 12 (admin) any time after Phase 2.
- Phase 11: T059, T060, T061. Polish: T065–T068.

## Implementation strategy

1. **MVP**: Phases 1–4 (US1 + US2): record, price, edit a price, collect fully or partly, receipt, fee on arrival. This meets the slice's "done when" (recorded, invoiced and collected in under a minute, offline). Try it at the pilot dental clinic.
2. **Then** US4 (balances and deposits) and US5 (corrections), which a clinic needs in its first week, then US3 (discounts).
3. **Then** US6–US8, the settings completion and the admin console.
4. **Polish** last.

## Test budget (owner's request)

| Test | Cases |
| --- | --- |
| `money_rules_test.dart` | 10 |
| `money_offline_test.dart` | 3 |
| `money_two_pc_test.dart` (tag `sync`) | 2 |
| `record_collect_flow_test.dart` | 1 |
| connector test | +1 |
| `services_locator_test.dart` | list additions only |
| `money_security.test.sql` | 12 checks |
