---
description: "Task list for slice 003: services, prices and doctors"
---

# Tasks: Services, Prices and Doctors

**Input**: `specs/003-services-prices-doctors/` — [plan.md](plan.md), [spec.md](spec.md),
[research.md](research.md), [data-model.md](data-model.md),
[contracts/server-contract.md](contracts/server-contract.md),
[contracts/domain-contract.md](contracts/domain-contract.md),
[contracts/ui-contract.md](contracts/ui-contract.md), [quickstart.md](quickstart.md)

**Tests**: kept to the few that protect money, security and schedules (owner's request): pgTAP
for the server write path and permissions, and unit tests for the pure rules. No widget or golden
tests in this slice beyond what already exists.

**CI**: GitHub Actions is not available. Every check runs locally: `dart format .`,
`flutter analyze`, `dart run tool/check_ui_rules.dart`, `flutter test`. Windows and two-PC checks
are done by hand at the end (T055).

## How to work (read before every task)

- Copy the existing patterns; do not invent new ones:
  - Feature layout, cubits, repos, use cases: `lib/features/patients/` (slice 001).
  - Synced tables, stamps, `trackMetadata`: `lib/core/db/schema.dart` and `contacts` there.
  - Server merge function: `supabase/migrations/20261112022425_create_merge_contact.sql`.
  - Upload routing: `lib/core/sync/data/synapse_connector.dart` (`_send`) and
    `lib/core/sync/data/upload_remote.dart`.
  - Permissions: `lib/core/auth/domain/entities/permission.dart`, `context.can(...)` in screens.
  - Screens: only `App*` widgets and tokens (`docs/DESIGN_SYSTEM.md`); every string in a
    `*Strings` class plus `assets/translations/ar.json` and `en.json`.
- Supabase: write the migration file first (`supabase migration new <name>` timestamp format, in
  `supabase/migrations/`), then apply the same SQL to the dev project `cusbnavrvygblecvqlcj` with the
  Supabase MCP `apply_migration`, then run `get_advisors` (security and performance) and fix any
  new error. Never touch any other project.
- A task is done when `flutter analyze` shows no issues, `dart run tool/check_ui_rules.dart` says OK,
  `flutter test` passes, and the app still starts. Commit after each task.

---

## Phase 1: Setup

- [ ] T001 Add `catalogManage('catalog.manage')` and `doctorsManage('doctors.manage')` to the `Permission` enum in `lib/core/auth/domain/entities/permission.dart`
- [ ] T002 [P] Create `lib/core/utils/money.dart`: `CurrencyCode` (code, exponent: EGP/SAR/AED/QAR/USD/EUR = 2, KWD/BHD/OMR/JOD = 3, unknown = 2), `Money(int minor, CurrencyCode currency)` with `+`, `-`, `isZero`, `ceilingMinor` (= 1,000,000 × 10^exponent), `percent(double p, RoundingStep step)` (half-up at the minor unit, then to the step), `RoundingStep` (none, 1, 5, 10, 50 main units), and `MoneyInput.parse(String text, CurrencyCode c)` accepting Western and Arabic-Indic digits, `.` `,` `٫`, ignoring spaces, thousands separators and trailing currency words/symbols; returning a failure key for: not a number (`catalog.validation.price_invalid`), negative (`…price_negative`), above ceiling (`…price_too_high`), more decimals than the exponent (`…price_decimals`)
- [ ] T003 [P] Create `lib/core/utils/region_defaults.dart`: `RegionDefaults.weekStart(String country)` returning ISO weekday — `EG` → 6, `SA` `KW` `QA` `BH` `OM` → 7, anything else → 1; and `weekStartFor(Map settings)` that prefers `settings['week_start']` (1–7) then the country
- [ ] T004 [P] Create `lib/core/utils/deterministic_id.dart`: `DeterministicId.of(String orgId, String key)` = UUID v5 with namespace = `orgId` (use package `uuid`, `Uuid().v5`)
- [ ] T005 [P] Unit tests in `test/core/utils/money_test.dart`: parse cases (`250`, `250.5`, `٢٥٠`, `250 جنيه`, `1,250.50`, `12.250` for KWD ok, `12.2505` for KWD → decimals error, `-5`, `abc`, `1000001`), `percent(10, step 5)` on 233.00 EGP → 255.00, half-up at the minor unit, KWD three-decimal display

---

## Phase 2: Foundational (server, sync, local schema) — blocks every story

- [ ] T006 Migration `create_catalog` in `supabase/migrations/`: tables `departments`, `catalog_items`, `item_prices`, `price_changes` exactly as in `data-model.md` (all standard columns of `docs/SUPABASE.md` §4.1, `field_times jsonb not null default '{}'` on the first three, checks quoted there: `name` 2–60 / 2–80, `color_index` 0–7, `kind in ('service','diagnosis','course','product')`, `service_type in ('consultation','follow_up','procedure','session','other')` required when `kind='service'`, `duration_min` 5–480 and `% 5 = 0`, `default_price_minor >= 0`, `item_prices`: exactly one of `branch_id`/`doctor_id` not null, `price_minor >= 0`); unique partial indexes on `preset_key` and on (`org_id`,`item_id`,`branch_id`,`doctor_id`,`payer_id`) `nulls not distinct` where `deleted_at is null`; RLS enabled with select policy `org_id in (select public.my_org_ids())`; `price_changes` insert-only trigger (`docs/SUPABASE.md` §5.4) and insert policy `updated_by = public.my_member_id(org_id) and public.has_permission(org_id,'catalog.manage')`; function `catalog_search_text(name text, name_i18n jsonb, code text)` mirroring `SearchNormalizer` (lower, strip diacritics, `أإآٱ→ا`, `ة→ه`, `ى→ي`). Apply with MCP, run advisors
- [ ] T007 Migration `create_doctors`: `doctors`, `doctor_services`, `doctor_schedules`, `doctor_periods` exactly as in `data-model.md` (checks: `rule in ('include','exclude')`, `kind in ('regular','dated')` with both dates set only for `dated` and `valid_from <= valid_to`, `weekday` 1–7, `starts`/`ends` match `^[0-2][0-9]:[0-5][05]$`), `field_times` on all four, RLS select policy as T006, foreign keys to `departments`, `catalog_items`, `branches`. Apply, advisors
- [ ] T008 Migration `create_merge_row`: function `public.merge_row(p_table text, p_id uuid, p_op text, p_data jsonb, p_device_ts timestamptz) returns timestamptz`, `security definer`, `set search_path = ''`, written by copying the logic of `merge_contact` and generalising it with the whitelist table in `contracts/server-contract.md` (table → writable columns → permission). Refuse unknown tables, check org membership, `actor_mismatch`, permission per table, foreign ids belong to the org; use `format('%I', …)` only after the whitelist matched; recompute `search_text` for `catalog_items` (with `catalog_search_text`) and `doctors` (normalised name + phone digits). `revoke … from public, anon; grant execute … to authenticated`. Apply, advisors
- [ ] T009 Migration `extend_permissions_catalog`: redefine `public.role_templates()` with `catalog.manage` and `doctors.manage` true for `owner` only; `update public.roles set permissions = permissions || '{"catalog.manage": true, "doctors.manage": true}' where key = 'owner'`. Migration `extend_audit_log_catalog`: widen `audit_log` entity/action checks with the values in `data-model.md`; extend its insert policy so these entities need `catalog.manage` or `doctors.manage`. Migration `extend_org_settings_region`: `settings` default gains `"country": "EG"`; backfill missing `country`; check `week_start` between 1 and 7 when present. Apply all, advisors
- [ ] T010 Migration `publication_catalog`: add the eight tables to the `powersync` publication; and add the eight queries (explicit columns, never `field_times`) to the `clinic` stream in `powersync/sync-config.yaml`
- [ ] T011 pgTAP `supabase/tests/catalog_security.test.sql`, run through MCP `execute_sql` inside `begin … rollback`: clinic A cannot read clinic B's rows in the eight tables; a receptionist's `merge_row` on each mergeable table and `price_changes` insert are refused; an owner's are accepted; `merge_row` refuses an unknown table and a `department_id` of another clinic; a later field wins and an earlier one loses; the same deterministic id sent by two "PCs" ends as one row; `price_changes` update/delete refused. Record results in `specs/003-services-prices-doctors/notes.md` (create it)
- [ ] T012 Local schema: add the eight tables to `lib/core/db/schema.dart` (synced, `trackMetadata: true`, same columns as the server minus `field_times`; money columns `INTEGER`; jsonb as `TEXT`), names in `lib/core/db/tables.dart`, columns in new files `lib/core/db/cols/catalog_cols.dart` and `lib/core/db/cols/doctors_cols.dart`
- [ ] T013 Upload routing: add `mergeRow({memberId, table, id, op, data, deviceTime})` to `UploadRemote` and `SupabaseUploadRemote` in `lib/core/sync/data/upload_remote.dart` (RPC `merge_row` with `p_table`); in `_send` of `lib/core/sync/data/synapse_connector.dart` route `departments`, `catalog_items`, `item_prices`, `doctors`, `doctor_services`, `doctor_schedules`, `doctor_periods` to `mergeRow` (refuse delete op like contacts), and `price_changes` with `events`/`audit_log` (insert-only). Map server `not_allowed` and `23514` to the existing "Needs attention" classification in `lib/core/sync/data/upload_classifier.dart` with reason codes `not_allowed` and `invalid_value` (+ strings)
- [ ] T014 [P] Shared widgets in `lib/core/widgets/`: `app_money.dart` (`AppMoney(Money)` display: Western digits, grouping, symbol from `MoneyStrings`, always LTR; `AppMoneyField` wrapping `AppTextField` kind number with `MoneyInput.parse` on submit), `app_checkbox.dart`, `app_tabs.dart`, `app_select.dart` (searchable combobox: type to filter, arrows, Enter), `app_reason_dialog.dart` (preset reason chips + free text, returns the reason, 1–200 chars). Add each to the gallery sections in `lib/features/dev_gallery/presentation/sections/`. Strings in new `lib/core/strings/money_strings.dart` (`money.symbol.EGP` = `ج.م` / `EGP`, SAR, AED, KWD, BHD, OMR, QAR)
- [ ] T015 Routes and navigation: in `lib/core/router/app_routes.dart` add the paths of `contracts/ui-contract.md`; make Doctors a live rail destination between Patients and Calendar in `lib/features/shell/presentation/widgets/app_rail.dart`; add a "Services and prices" card to `lib/features/settings/presentation/settings_screen.dart`; register both features in `lib/core/utils/services_locator.dart` as their tasks add classes

**Checkpoint**: server tables live on dev with advisors clean, pgTAP green, sync routes ready.

---

## Phase 3: User Story 1 — Start from your specialties (P1) 🎯 MVP

**Goal**: owner ticks specialties and gets the suggested service list. **Test**: quickstart US1.

- [ ] T016 [US1] Create `assets/presets/clinic_catalog.json` (declare under `assets` in `pubspec.yaml`): `{"version":1,"vertical":"clinic","specialties":[{"key","names":{"ar","en"},"color_index","status":"draft|reviewed","services":[{"key","names":{"ar","en"},"service_type","duration_min"}]}]}` with the ten specialties of the spec Assumptions, 10–40 everyday services each in plain Egyptian Arabic and English (dentistry first, most complete); mark dentistry `"reviewed": false` until the pilot clinic checks it
- [ ] T017 [P] [US1] Domain in `lib/features/catalog/domain/`: entities `DepartmentEntity`, `ServiceEntity`, `PresetSpecialty`, `PresetService` (fields in data-model.md, `displayName(lang)` = `nameI18n[lang] ?? name`); repo interface `catalog_repo.dart` (methods of contracts/domain-contract.md; add the rest in later stories); rule `preset_merge.dart` (`PresetMerge.newServices`: skip by `preset_key` and by same normalised name in the department)
- [ ] T018 [US1] Data in `lib/features/catalog/data/`: `preset_source.dart` (reads the asset), models with `fromRow`/`toRow`, `catalog_sql.dart`, `local_catalog_datasource.dart` (`watchDepartments`, `watchServices` with query/department/needs-price/inactive filters, `watchNeedingPriceCount`, `applyPreset` in one `writeTransaction` writing departments and items with `search_text`), `catalog_repo_impl.dart`
- [ ] T019 [US1] Use cases `load_preset`, `plan_preset`, `apply_preset` (refuse without `catalog.manage`), `watch_departments`, `watch_services` in `lib/features/catalog/domain/usecases/`; cubits in `lib/features/catalog/presentation/manager/`
- [ ] T020 [US1] Screens: `lib/features/catalog/presentation/choose_specialties_screen.dart` (two steps: specialty cards → services with checkboxes, "already added" greyed, sticky "Add N services") and `catalog_screen.dart` (header actions, filter bar, table: name + other-language name, specialty dot, kind, minutes, price or "needs a price" chip; empty clinic shows step 1 inline; edit actions hidden without `catalog.manage`). Strings in `lib/core/strings/catalog_strings.dart`

---

## Phase 4: User Story 2 — Set and adjust prices (P1)

**Goal**: keyboard price entry, bulk change with preview, history. **Test**: quickstart US2.

- [ ] T021 [P] [US2] Domain: `ItemPriceEntity`, `PriceChangeEntity`, `BulkChangePlan` (rows: item, old, new, skipped reason), rule `bulk_plan.dart` (`percent` −90…+300 not 0; skip unpriced; skip when the result would be ≤ 0 on a decrease); repo methods `setClinicPrice`, `applyBulkChange`, `watchPriceHistory`
- [ ] T022 [US2] Data: `setClinicPrice` updates `catalog_items.default_price_minor` and inserts a `price_changes` row (`scope clinic`, old, new, currency) in one transaction; `applyBulkChange` does all rows plus history rows with one `bulk_id` and the note in one transaction; `watchPriceHistory` newest first with the member's display name (join local `members`)
- [ ] T023 [US2] Use cases `parse_price`, `set_clinic_price`, `plan_bulk_change`, `apply_bulk_change`, `watch_price_history`; clinic currency read from the local `organizations` row
- [ ] T024 [US2] `lib/features/catalog/presentation/price_entry_screen.dart`: one `AppMoneyField` per row, unpriced first, grouped by specialty; Enter saves and moves next, Shift+Enter previous, Esc leaves; live "N still need a price"; error under the field keeps focus
- [ ] T025 [US2] `bulk_change_sheet.dart` (scope, raise/lower, percent, rounding, note → preview table with old/new/difference and skipped reasons → "Apply to N services") and the history list inside `service_detail_sheet.dart`; zero price shows "free"
- [ ] T026 [P] [US2] Unit test `test/features/catalog/domain/bulk_plan_test.dart`: +10% round 5, −50% on a cheap service skipped, unpriced skipped, KWD three decimals

---

## Phase 5: User Story 6 — Keep the service list right (P2)

Done before doctors because doctors pick from this list.

- [ ] T027 [US6] Domain + data + use cases `save_service` (validation from data-model.md; same name in the same department returns `NameExistsWarning` unless confirmed), `set_service_active`, `save_department`, `set_department_active` (refuse with `DependencyFailure(doctors, services)` counts when active doctors or services use it)
- [ ] T028 [US6] UI: new/edit service side sheet (name, other-language name, specialty `AppSelect` with "Add a specialty", kind segmented, minutes, code, price), turn off/on in the service detail sheet, "Show turned off" switch, search field (normalised), Ctrl+N and Ctrl+F

---

## Phase 6: User Story 3 — Add the clinic's doctors (P1)

- [ ] T029 [P] [US3] Domain in `lib/features/doctors/domain/`: `DoctorEntity`, `DoctorServiceRuleEntity`, rule `offered_services.dart` (`OfferedServices.resolve`: specialty services if `offersAllOfSpecialty`, minus excludes, plus includes, active only), repo `doctors_repo.dart`
- [ ] T030 [US3] Data `lib/features/doctors/data/`: `doctors_sql.dart`, `local_doctors_datasource.dart` (`watchDoctors`, `watchDoctor`, `watchOfferedServices`, `saveDoctor` — on first save also create the regular schedule with id `DeterministicId.of(org, 'regular:<doctor>')`, `setDoctorActive`, `setServiceRule` with id `DeterministicId.of(org, 'offer:<doctor>:<item>')`), repo impl; doctor prices via catalog repo `setDoctorPrice` (item_prices id `DeterministicId.of(org, 'doctor:<item>:<doctor>')`, plus a `price_changes` row `scope doctor`)
- [ ] T031 [US3] Use cases `save_doctor` (name 2–80, title ≤ 20, phone valid when given, notes ≤ 1,000; duplicate name warning), `set_doctor_active`, `set_service_rule`, `watch_doctors`, `watch_doctor`, `watch_offered_services`; all writes refuse without `doctors.manage` (doctor price needs `catalog.manage`)
- [ ] T032 [US3] UI: `doctors_screen.dart` with `AppTabs` Today · This week · All doctors (All doctors table now; the other tabs in US4/US5), `doctor_sheet.dart` (new/edit; branches checkboxes hidden with one branch), `doctor_profile_screen.dart` tabs Details and Services and prices (switch "Offers every service of …", offered list with remove, "Add a service from another specialty", own price inline beside the clinic price). Strings in `lib/core/strings/doctors_strings.dart`

---

## Phase 7: User Story 4 — Each doctor's working week (P1)

- [ ] T033 [P] [US4] Domain rules `lib/features/doctors/domain/rules/period_rules.dart` (`validate`: `HH:MM` step 5, length 15 min–16 h, `endsNextDay = ends <= starts`; `overlaps(a, b)` on minutes of the week with overnight spill into the next weekday and Sunday→Monday wrap) and `schedule_resolver.dart` (`inForce(date)`: dated schedule covering the date else regular; `isInUse(period, today)`; dated ranges must not overlap)
- [ ] T034 [P] [US4] Unit test `test/features/doctors/domain/period_rules_test.dart`: overlap same day, overnight Thu 18:00–01:00 vs Fri 00:30–02:00 overlaps, Sun 23:00–01:00 vs Mon 00:30 wraps, 16 h limit, dated schedule wins inside its range only
- [ ] T035 [US4] Data + use cases `save_period` (validation, overlap against the schedule, branch must be one of the doctor's branches, `ReasonRequiredFailure` when the period is in use and no reason; when in use also insert an `audit_log` row `entity doctor_periods`, `action period_changed`, reason), `end_period` (soft delete; same reason rule, `period_ended`), `copy_period` (returns added and skipped days with reasons), `save_dated_schedule`, `watch_schedules`, `watch_periods`
- [ ] T036 [US4] Shared widget `lib/core/widgets/app_time_field.dart` (typed `HH:MM`, 12/24 h display by language, 5-minute steps, picker optional; add to the gallery)
- [ ] T037 [US4] UI: Working hours tab in `doctor_profile_screen.dart` — schedule selector (Regular + dated ones), seven day rows, period chips "5:00 pm – 11:00 pm · Main branch · Room 2" with edit/remove, "Add period", "Copy to other days", "Add a dated schedule", overlap flags in danger; changing a period in use opens `AppReasonDialog` with chips New contract, Season change, Doctor's request, Correction

---

## Phase 8: User Story 5 — See who works when (P2)

- [ ] T038 [P] [US5] Shared widget `lib/core/widgets/app_week_grid.dart`: first column row headers, seven day columns starting at a given ISO weekday, blocks per period, today highlighted, mirrored in Arabic; add to the gallery
- [ ] T039 [US5] Data + use cases `watch_branch_week` (active doctors working in the branch, periods in force per date) and `watch_today` (`ScheduleResolver.dayView`: now / later / finished using `ClockService` and the clinic time zone)
- [ ] T040 [US5] UI: Today tab (three groups, cards with title, name, specialty dot, hours, room; empty state with "See the week"; branch switcher when the PC serves more than one branch) and This week tab (`AppWeekGrid`, week start from `RegionDefaults.weekStartFor(org.settings)`, ← → navigation mirrored, "This week" button, dated-schedule badge, "Brought up to date at …" when offline)

---

## Phase 9: User Story 7 — What will the patient pay? (P3)

- [ ] T041 [P] [US7] Rule `lib/features/catalog/domain/rules/price_resolver.dart` (`resolve`: doctor price → branch price → clinic price → none, returning `AppliedPrice(price, reason)`) and branch prices (`setBranchPrice`, id `DeterministicId.of(org, 'branch:<item>:<branch>')`, history row `scope branch`) in the catalog data layer
- [ ] T042 [P] [US7] Unit test `test/features/catalog/domain/price_resolver_test.dart` covering all four reasons
- [ ] T043 [US7] UI: `what_price_dialog.dart` (service `AppSelect`, branch select hidden with one branch, doctor select limited to doctors offering it, large `AppMoney` and reason line, "Set a price" for the owner) and branch prices section in `service_detail_sheet.dart` (only with more than one branch)
- [ ] T044 [US7] Migration `create_effective_price`: SQL `effective_price(p_item uuid, p_branch uuid, p_doctor uuid)` mirroring the resolver and view `v_doctor_offered_services` mirroring `OfferedServices`, both `security invoker`; apply, advisors, add 4 checks to `catalog_security.test.sql` and run them

---

## Phase 10: Polish

- [ ] T045 [P] Glossary: add every new label of `CatalogStrings`, `DoctorsStrings`, `MoneyStrings` to `docs/glossary.md`; run `flutter test test/core/strings/translations_test.dart`
- [ ] T046 [P] Docs: apply the schema changes listed at the end of `data-model.md` to `docs/Master Plan.md` §6.2–6.4; add a slice 003 section to `docs/SUPABASE.md` §8 (migrations, advisors result, pgTAP result) and a change-log row
- [ ] T047 Speed check (no new test file needed): in the gallery's sample-data tool or a scratch test, create 500 services and apply a 10% bulk change; record the time in `notes.md` (target under 1 s)
- [ ] T048 Walk the screen checklist of `docs/DESIGN_SYSTEM.md` §13 for every screen in `contracts/ui-contract.md` in Arabic and English, light and dark, at 1366 and 800 wide; fix what fails; record in `notes.md`
- [ ] T049 Final local run: `dart format .`, `flutter analyze`, `dart run tool/check_ui_rules.dart`, `flutter test`; MCP `get_advisors` security and performance; record in `notes.md`; mark tasks [X]
- [ ] T050 Manual checks for the owner (needs people and machines, not an agent): quickstart "Offline" two-PC test (needs slice 002's PowerSync instance), "Gulf readiness" test, SC-001 timing with the dental pilot, and the dental preset review; results in `notes.md`

---

## Dependencies & Execution Order

- Phase 1 → Phase 2 → stories. Phase 2 blocks all stories.
- US1 → US2 → US6 → US3 → US4 → US5 → US7 (each uses the previous one's data); US7's resolver
  (T041–T042) can start any time after Phase 2.
- Within a story: domain → data → use cases → UI.
- Parallel `[P]` tasks touch different files: T002–T005; T014 with T012–T013; T017 with T016;
  T021, T026; T029; T033–T034; T038; T041–T042; T045–T046.

## Implementation Strategy

1. Phases 1–2 (server and sync ready, pgTAP green).
2. US1 + US2: a priced service list → **first demo** (MVP of this slice).
3. US6, US3, US4: the clinic's own list, doctors and their week → **second demo**.
4. US5, US7, polish → slice done; T050 with the pilot clinic.

## Notes

- 50 tasks: Setup 5, Foundational 10, US1 5, US2 6, US6 2, US3 4, US4 5, US5 3, US7 4, Polish 6.
- Tests: 1 pgTAP file (T011, extended in T044) and 4 unit-test files (T005, T026, T034, T042).
- T050 needs a person. Everything else can be done by an agent with the Supabase MCP.
