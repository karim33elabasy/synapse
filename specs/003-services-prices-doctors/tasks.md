---
description: "Task list for slice 003: services, prices and doctors (small steps for a smaller model)"
---

# Tasks: Services, Prices and Doctors

**Input**: `specs/003-services-prices-doctors/` — [plan.md](plan.md), [spec.md](spec.md),
[research.md](research.md), [data-model.md](data-model.md), [contracts/](contracts/),
[quickstart.md](quickstart.md)

**Written for a smaller model.** Each task makes **one** thing (one migration, one file, one
widget, one screen) and ends with a **Verify** line. A task is not done until its Verify passes.

## Rules for every task (read once, apply always)

1. **Copy existing patterns; do not invent.** Reference files:
   - Entity / model / datasource / repo / use case / cubit / screen: the files with the same role in
     `lib/features/patients/` (for example `domain/usecases/register_patient_usecase.dart`,
     `presentation/manager/watch_patients_cubit.dart`, `data/datasources/local_patients_datasource.dart`).
   - Live single-value cubit: `lib/core/usecases/stream_cubit.dart`.
   - Local tables: `lib/core/db/schema.dart` (the `contacts` table), `tables.dart`, `cols/`.
   - Server merge function: `supabase/migrations/20261112022425_create_merge_contact.sql`.
   - pgTAP style: `supabase/tests/merge_contact.test.sql`.
   - Upload routing: `_send` in `lib/core/sync/data/synapse_connector.dart`.
   - Screens: only `App*` widgets and `context.colors` / `AppSizes` / `context.type`; every
     user-visible word is a constant in a `*Strings` class with entries in **both**
     `assets/translations/ar.json` and `en.json`.
2. **No stubs.** Never leave `TODO`, `FIXME`, `UnimplementedError`, empty method bodies, or fake
   return values. If something is genuinely blocked, stop and write the reason in
   `specs/003-services-prices-doctors/notes.md` instead.
3. **Supabase.** Write the migration file first in `supabase/migrations/` (name format
   `YYYYMMDDHHMMSS_<name>.sql`, later than every existing file), then apply the **same SQL** to the dev
   project `cusbnavrvygblecvqlcj` with MCP `apply_migration` (same name), then run MCP
   `get_advisors` with `type: security` and `type: performance`. A new **ERROR** must be fixed in a new
   migration; warnings are copied into `notes.md`. Never touch another project.
4. **Standard Verify** (written as `STD` below) means all of:
   - `flutter analyze` → `No issues found!`
   - `dart run tool/check_ui_rules.dart` → `UI rules: OK`
   - `bash tool/check_no_stubs.sh` → `No stubs`
   - `flutter test` → `All tests passed!`
5. Commit after each task with a message naming the task id. GitHub Actions is **not available**:
   all checks run locally.
6. Mark the task `[X]` in this file only after its Verify passed.

---

## Phase 1: Setup

- [X] T001 Create `tool/check_no_stubs.sh`: grep `-rnE "UnimplementedError|TODO|FIXME"` in `lib/` and `supabase/migrations/`; print the matches and exit 1 if any, otherwise print `No stubs` and exit 0. **Verify:** `bash tool/check_no_stubs.sh` prints `No stubs`.
- [X] T002 In `lib/core/auth/domain/entities/permission.dart` add enum values `catalogManage('catalog.manage')` and `doctorsManage('doctors.manage')`. **Verify:** STD.
- [X] T003 [P] Create `lib/core/utils/currency_code.dart`: class `CurrencyCode(String code, int exponent)` with `static CurrencyCode of(String code)` using EGP, SAR, AED, QAR, USD, EUR = 2; KWD, BHD, OMR, JOD = 3; unknown = 2; and `int get ceilingMinor` = 1,000,000 × 10^exponent. **Verify:** STD.
- [X] T004 [P] Create `lib/core/utils/money.dart`: `Money(int minor, CurrencyCode currency)` (Equatable) with `+`, `-` (throw `ArgumentError` on different currencies), `isZero`, and enum `RoundingStep { none, one, five, ten, fifty }` with `int mainUnits`. **Verify:** STD.
- [X] T005 Add to `lib/core/utils/money.dart` method `Money percent(double p, RoundingStep step)`: new = minor × (1 + p/100) rounded half-up to an integer minor unit, then rounded half-up to the nearest `step.mainUnits × 10^exponent` when step ≠ none. **Verify:** STD.
- [X] T006 Create `lib/core/utils/money_input.dart`: `MoneyInput.parse(String text, CurrencyCode c)` returning `Either<String, Money>` (left = message key). Accept Western and Arabic-Indic digits (use `SearchNormalizer.westernDigits`), decimal `.` `,` `٫`; ignore spaces, thousands separators and trailing letters (currency words/symbols). Errors: not a number → `catalog.validation.price_invalid`; < 0 → `…price_negative`; > ceiling → `…price_too_high`; more decimals than exponent → `…price_decimals`. **Verify:** STD.
- [X] T007 Create test `test/core/utils/money_test.dart` with these cases and make them pass: `250`→25000 EGP; `250.5`→25050; `٢٥٠`→25000; `250 جنيه`→25000; `1,250.50`→125050; KWD `12.250`→12250; KWD `12.2505`→`price_decimals`; `-5`→`price_negative`; `abc`→`price_invalid`; `1000001`→`price_too_high`; `Money(23300 EGP).percent(10, five)`→25500; KWD `percent(10, none)` keeps 3 decimals. **Verify:** `flutter test test/core/utils/money_test.dart` → all pass; then STD.
- [X] T008 [P] Create `lib/core/utils/region_defaults.dart`: `RegionDefaults.weekStart(String country)` → ISO weekday: `EG`→6; `SA`,`KW`,`QA`,`BH`,`OM`→7; others→1; and `weekStartFor(Map<String,dynamic> settings)` preferring `settings['week_start']` when it is 1–7, else the country (default `EG`). **Verify:** STD.
- [X] T009 [P] Create `lib/core/utils/deterministic_id.dart`: `DeterministicId.of(String orgId, String key)` → `const Uuid().v5(orgId, key)` (package `uuid`). **Verify:** STD.

---

## Phase 2: Foundation — server (one migration per task)

- [X] T010 Migration `create_departments`: table `public.departments` per data-model.md (standard columns of `docs/SUPABASE.md` §4.1, `name` text check length 2–60, `name_i18n jsonb not null default '{}'`, `color_index smallint not null default 0 check 0–7`, `preset_key text`, `is_active boolean not null default true`, `field_times jsonb not null default '{}'`); index on `org_id`; unique partial index (`org_id`,`preset_key`) where `preset_key is not null and deleted_at is null`; RLS enabled; select policy `to authenticated using (org_id in (select public.my_org_ids()))`; server-arrival trigger like `contacts`. **Verify:** MCP `execute_sql` `select relrowsecurity from pg_class where relname='departments'` → true; advisors no new ERROR.
- [X] T011 Migration `create_catalog_items`: table per data-model.md (`department_id` FK, `kind` check in ('service','diagnosis','course','product'), `service_type` check in ('consultation','follow_up','procedure','session','other') and `not null when kind='service'`, `name` 2–80, `name_i18n`, `code` ≤ 12, `duration_min` 5–480 and `% 5 = 0` required for services, `default_price_minor bigint check (>= 0 and < 1000000000000)`, `preset_key`, `search_text text not null default ''`, `is_active`, `field_times`), indexes (`org_id`,`department_id`) and (`org_id`,`is_active`), unique partial on `preset_key`, RLS select policy as T010. **Verify:** advisors no new ERROR; `execute_sql` inserting a row with `duration_min = 7` inside `begin…rollback` fails with check violation.
- [X] T012 Migration `create_item_prices`: table per data-model.md (`item_id` FK, `branch_id` FK null, `doctor_id uuid` null (FK added in T015), `payer_id uuid` null, `price_minor bigint not null check >= 0`, check exactly one of branch_id/doctor_id not null, `field_times`), unique index (`org_id`,`item_id`,`branch_id`,`doctor_id`,`payer_id`) `nulls not distinct where deleted_at is null`, RLS select policy. **Verify:** advisors no new ERROR.
- [X] T013 Migration `create_price_changes`: table per data-model.md (`scope` check in ('clinic','branch','doctor'), `old_minor`/`new_minor` bigint null, `currency text not null`, `bulk_id uuid`, `note` ≤ 200, `changed_at timestamptz not null`), index (`org_id`,`item_id`,`changed_at desc`), insert-only trigger (`docs/SUPABASE.md` §5.4), RLS: select policy as T010 and insert policy `to authenticated with check (updated_by = public.my_member_id(org_id) and public.has_permission(org_id,'catalog.manage'))`. **Verify:** `execute_sql` in `begin…rollback`: update of a row raises the insert-only error.
- [X] T014 Migration `create_catalog_search_text`: SQL function `public.catalog_search_text(p_name text, p_i18n jsonb, p_code text) returns text` immutable, `set search_path=''`: lower-case; remove Arabic diacritics `[ً-ٰٟـ]`; replace `أإآٱ`→`ا`, `ة`→`ه`, `ى`→`ي`, `ؤ`→`و`, `ئ`→`ي`; collapse spaces; join name, every value of `p_i18n`, and lower(code) with spaces. **Verify:** `select public.catalog_search_text('أحمد فاطمة','{"en":"Scaling"}','ab1')` → `احمد فاطمه scaling ab1`.
- [X] T015 Migration `create_doctors`: table `public.doctors` per data-model.md (`name` 2–80, `title` ≤ 20, `department_id` FK, `phone_e164`, `notes` ≤ 1000, `branch_ids jsonb` null, `offers_all_of_specialty boolean not null default true`, `is_active`, `search_text text not null default ''`, `field_times`), RLS select policy; and `alter table public.item_prices add constraint … foreign key (doctor_id) references public.doctors(id)`. **Verify:** advisors no new ERROR.
- [X] T016 Migration `create_doctor_services`: table (`doctor_id`, `item_id` FKs, `rule` check in ('include','exclude'), `field_times`), unique partial (`org_id`,`doctor_id`,`item_id`) where `deleted_at is null`, RLS select policy. **Verify:** advisors no new ERROR.
- [X] T017 Migration `create_doctor_schedules`: table (`doctor_id` FK, `kind` check in ('regular','dated'), `valid_from`/`valid_to date`, check `(kind='regular' and valid_from is null and valid_to is null) or (kind='dated' and valid_from is not null and valid_to is not null and valid_from <= valid_to)`, `label` ≤ 40, `field_times`), RLS select policy. **Verify:** advisors no new ERROR.
- [X] T018 Migration `create_doctor_periods`: table (`schedule_id`, `doctor_id`, `branch_id` FKs, `weekday smallint check 1–7`, `starts`/`ends text check ~ '^([01][0-9]|2[0-3]):[0-5][05]$'`, `room` ≤ 20, `label` ≤ 20, `field_times`), index (`org_id`,`doctor_id`), RLS select policy. **Verify:** advisors no new ERROR.
- [X] T019 Migration `create_merge_row`: `public.merge_row(p_table text, p_id uuid, p_op text, p_data jsonb, p_device_ts timestamptz) returns timestamptz`, `security definer`, `set search_path = ''`. Copy `merge_contact`'s logic and make it generic with the whitelist table of `contracts/server-contract.md` (table → writable columns → permission key). Order: validate op/data → whitelist lookup (unknown table → `raise 'invalid_op'`) → org and `my_member_id` (`not_allowed`) → `actor_mismatch` → permission (`not_allowed`) → every foreign id in data (department_id, item_id, doctor_id, branch_id, schedule_id, device_id, each element of branch_ids) belongs to the org (`not_allowed`) → insert (`on conflict (id) do nothing`) or field-level merge using `field_times`, building SQL with `format('%I', …)` **only** for whitelisted names → recompute `search_text` for `catalog_items` (T014 function) and `doctors` (normalised name + digits of phone). `revoke all … from public, anon; grant execute … to authenticated`. **Verify:** advisors no new ERROR (the definer warning is expected: note it); `select public.merge_row('nope', gen_random_uuid(), 'PUT', '{}', now())` as `authenticated` raises `invalid_op`.
- [X] T020 Migration `extend_permissions_catalog`: redefine `public.role_templates()` adding `"catalog.manage": true, "doctors.manage": true` to the owner JSON only; `update public.roles set permissions = permissions || '{"catalog.manage": true, "doctors.manage": true}'::jsonb where key = 'owner';`. **Verify:** `select key, permissions ? 'catalog.manage' from public.roles` → owner true, receptionist false.
- [X] T021 Migration `extend_audit_log_catalog`: widen `audit_log` checks: entity adds `departments`,`catalog_items`,`doctors`,`doctor_periods`; action adds `department_changed`,`item_changed`,`doctor_changed`,`period_changed`,`period_ended`; extend the insert policy so these entities require `catalog.manage` (departments, catalog_items) or `doctors.manage` (doctors, doctor_periods). Read the current constraint names first with `execute_sql`. **Verify:** advisors no new ERROR.
- [X] T022 Migration `extend_org_settings_region`: change the default of `organizations.settings` to include `"country":"EG"`; `update public.organizations set settings = settings || '{"country":"EG"}' where not settings ? 'country'`; add check `(not settings ? 'week_start') or ((settings->>'week_start')::int between 1 and 7)`. **Verify:** `select settings->>'country' from public.organizations` → `EG` for every row.
- [X] T023 Migration `publication_catalog`: `alter publication powersync add table` for the eight new tables. **Verify:** `select tablename from pg_publication_tables where pubname='powersync'` lists them.
- [X] T024 Edit `powersync/sync-config.yaml`: change the organizations query to `SELECT id, name, settings, currency, timezone FROM organizations …`; add one query per new table listing every column except `field_times`, `WHERE org_id IN my_org`. **Verify:** each new table appears once; no line contains `field_times`.
- [X] T025 Create `supabase/tests/catalog_security.test.sql` (pgTAP, copy the setup of `merge_contact.test.sql`; two clinics, an owner and a receptionist in A, an owner in B). Checks: (1) B's owner reads 0 rows of A in each of the eight tables; (2) receptionist `merge_row` on `departments` and `doctors` → `not_allowed`; (3) receptionist insert into `price_changes` refused; (4) owner `merge_row` creates a department; (5) a later `name` wins, an earlier one is ignored; (6) `merge_row` with a `department_id` of clinic B → `not_allowed`; (7) same id sent twice → one row; (8) `price_changes` update refused; (9) `catalog_search_text('أحمد','{}',null)` = `catalog_search_text('احمد','{}',null)`. **Verify:** run the file through MCP `execute_sql` wrapped in `begin; … rollback;` → every line `ok`; paste the summary into `notes.md` (create the file).

**Checkpoint**: eight tables on dev, advisors clean, pgTAP all `ok`.

---

## Phase 3: Foundation — app (sync and local schema)

- [X] T026 Add the eight table names to `lib/core/db/tables.dart` (`departments`, `catalogItems`, `itemPrices`, `priceChanges`, `doctors`, `doctorServices`, `doctorSchedules`, `doctorPeriods`). **Verify:** STD.
- [X] T027 [P] Create `lib/core/db/cols/catalog_cols.dart` with column-name constants for `departments`, `catalog_items`, `item_prices`, `price_changes` (one abstract class per table). **Verify:** STD.
- [X] T028 [P] Create `lib/core/db/cols/doctors_cols.dart` with column-name constants for the four doctor tables. **Verify:** STD.
- [X] T029 Add the eight tables to `lib/core/db/schema.dart` as normal synced tables with `trackMetadata: true` (copy `contacts`), columns as on the server minus `field_times` (money `Column.integer`, jsonb `Column.text`, booleans `Column.integer`); also add `currency` and `timezone` to the local `organizations` table if missing. **Verify:** STD (the app database tests still pass).
- [X] T030 Add `Future<DateTime?> mergeRow({required String memberId, required String table, required String id, required String op, required Map<String, dynamic> data, required DateTime deviceTime})` to `UploadRemote` and `SupabaseUploadRemote` in `lib/core/sync/data/upload_remote.dart` (RPC `merge_row`, params `p_table`, `p_id`, `p_op`, `p_data`, `p_device_ts`). **Verify:** STD.
- [X] T031 In `_send` of `lib/core/sync/data/synapse_connector.dart` add a case for the seven mergeable tables calling `remote.mergeRow` (delete op → `ChangeNotSendable('delete_not_allowed')`, raise server time like contacts), and add `Tables.priceChanges` next to `Tables.events` (insert-only). **Verify:** STD.
- [X] T032 In `lib/core/sync/data/upload_classifier.dart` map server message `not_allowed` → park with reason `not_allowed` and Postgres code `23514` → park with reason `invalid_value`; add `sync.reason.not_allowed` and `sync.reason.invalid_value` strings (ar/en) where the other sync reasons live. **Verify:** STD; add two cases to the classifier's existing test file and they pass.

---

## Phase 4: Foundation — shared widgets (one per task, each added to the gallery)

- [X] T033 [P] Create `lib/core/strings/money_strings.dart` with keys `money.symbol.EGP`, `.SAR`, `.AED`, `.QAR`, `.KWD`, `.BHD`, `.OMR` and entries in both JSON files (ar: `ج.م`, `ر.س`, `د.إ`, `ر.ق`, `د.ك`, `د.ب`, `ر.ع`; en: the codes). **Verify:** STD (translations test passes).
- [X] T034 Create `lib/core/widgets/app_money.dart`: `AppMoney(Money money, {TextStyle? style})` showing grouped Western digits with exactly `exponent` decimals (`25,000.00` / `12.250`) and the symbol from `MoneyStrings`, `textDirection: ltr`, numeric style. Add an example to `lib/features/dev_gallery/presentation/sections/input_sections.dart`. **Verify:** STD.
- [X] T035 Create `lib/core/widgets/app_money_field.dart`: `AppMoneyField` wrapping `AppTextField` (kind number) with `currency`, `initial`, `onSubmitted(Money?)`; parses with `MoneyInput.parse`, shows the error key translated under the field, keeps focus on error; empty text = null (needs a price). Add to the gallery. **Verify:** STD.
- [X] T036 [P] Create `lib/core/widgets/app_checkbox.dart` (checked, unchecked, disabled, focus ring via `AppPressable`, label). Add to the gallery. **Verify:** STD.
- [X] T037 [P] Create `lib/core/widgets/app_tabs.dart` (horizontal tabs, active underline in `primary`, keyboard ← →, RTL-aware). Add to the gallery. **Verify:** STD.
- [X] T038 Create `lib/core/widgets/app_select.dart`: searchable combobox (`AppSelect<T>(items, labelOf, value, onChanged, placeholder)`): type to filter (normalised), ↑ ↓ Enter, Esc closes, optional "add new" row callback. Add to the gallery. **Verify:** STD.
- [X] T039 Create `lib/core/widgets/app_reason_dialog.dart`: `showAppReasonDialog(context, title, presetKeys)` returning `Future<String?>`: chips for presets plus a free-text field; confirm disabled until a chip or 1–200 characters. Add to the gallery. **Verify:** STD.
- [X] T040 Create `lib/core/widgets/app_time_field.dart`: `AppTimeField(value: int minutesOfDay?, onChanged)`: typed `HH:MM` (Western or Arabic-Indic digits), 5-minute steps (round to nearest 5), shown as 12-hour with ص/م in Arabic and am/pm in English. Add to the gallery. **Verify:** STD.
- [X] T041 Create `lib/core/widgets/app_week_grid.dart`: `AppWeekGrid(rows, weekStart ISO weekday, today, blocksFor(row, isoWeekday))`: first column row headers, seven day columns starting at `weekStart`, today's column highlighted, mirrored in Arabic. Add to the gallery. **Verify:** STD.
- [X] T042 Routes: add to `lib/core/router/app_routes.dart` the paths of `contracts/ui-contract.md` (`/settings/catalog`, `/settings/catalog/specialties`, `/settings/catalog/price-entry`, `/settings/catalog/what-price`, `/doctors`, `/doctors/:id`) with builder helpers. Do not add screens yet. **Verify:** STD.
- [X] T043 Make Doctors a live rail destination between Patients and Calendar in `lib/features/shell/presentation/widgets/app_rail.dart` (icon `AppIcons.doctors` = a stethoscope icon from Lucide; add it to `app_icons.dart`), pointing to `/doctors`; temporary page: `ComingSoonScreen` until T089. **Verify:** STD; `test/features/shell/shell_layout_test.dart` still passes.

---

## Phase 5: US1 — Start from your specialties (P1) 🎯 MVP

**Goal**: owner ticks specialties and gets the suggested service list. **Test**: quickstart US1.

- [X] T044 [US1] Create `assets/presets/clinic_catalog.json` with shape `{"version":1,"vertical":"clinic","specialties":[{"key","names":{"ar","en"},"color_index","reviewed":false,"services":[{"key","names":{"ar","en"},"service_type","duration_min"}]}]}` and the **dentistry** specialty only: exactly 30 common services (examples: كشف / Examination, تنظيف جير / Scaling and polishing, حشو كومبوزيت / Composite filling, علاج عصب / Root canal treatment, خلع / Extraction, تركيبة زيركون / Zirconia crown, تقويم – زيارة متابعة / Orthodontic follow-up, زراعة / Implant, تبييض / Whitening …), keys `dentistry.<snake_case>`. Declare `assets/presets/` in `pubspec.yaml`. **Verify:** `python3 -c "import json;d=json.load(open('assets/presets/clinic_catalog.json'));print(len(d['specialties'][0]['services']))"` → 30; STD.
- [X] T045 [US1] Add to the same file: dermatology (20 services), physiotherapy (15), internal medicine (10), paediatrics (10). Plain everyday Arabic; no prices. **Verify:** the python check counts 5 specialties; every service has `names.ar`, `names.en`, `service_type` in the five allowed values, `duration_min` a multiple of 5.
- [X] T046 [US1] Add: obstetrics and gynaecology (12), ophthalmology (10), ear nose and throat (10), orthopaedics (10), general practice (8). **Verify:** 10 specialties; same field checks; no duplicate `key`.
- [X] T047 [P] [US1] Create `lib/features/catalog/domain/entities/department_entity.dart` (`id, name, nameI18n (Map<String,String>), colorIndex, presetKey?, isActive`, `displayName(lang)` = `nameI18n[lang] ?? name`, `fake`). **Verify:** STD.
- [X] T048 [P] [US1] Create `lib/features/catalog/domain/entities/service_entity.dart` (`id, departmentId, serviceType (enum ServiceType with value/fromValue), name, nameI18n, code?, durationMin, clinicPrice (Money?), presetKey?, isActive`; getters `needsPrice`, `isFree`, `displayName(lang)`; `fake`). **Verify:** STD.
- [X] T049 [P] [US1] Create `lib/features/catalog/domain/entities/preset.dart` (`PresetCatalog(version, specialties)`, `PresetSpecialty(key, names, colorIndex, reviewed, services)`, `PresetService(key, names, serviceType, durationMin)`) with `fromJson`. **Verify:** STD.
- [X] T050 [US1] Create `lib/features/catalog/domain/rules/preset_merge.dart`: `PresetMerge.newServices(PresetSpecialty s, List<ServiceEntity> existing, String? departmentId)` returns the preset services not already present by `presetKey`, nor by the same `SearchNormalizer.normalize(name)` in that department. **Verify:** STD.
- [X] T051 [US1] Create test `test/features/catalog/domain/preset_merge_test.dart`: skips by key; skips by normalised name (`أحمد` vs `احمد`); keeps new ones. **Verify:** `flutter test test/features/catalog/domain/preset_merge_test.dart` passes; STD.
- [X] T052 [US1] Create `lib/features/catalog/domain/repo/catalog_repo.dart` with only these methods for now: `watchDepartments`, `watchServices({query, departmentId, onlyNeedingPrice, includeInactive})`, `watchNeedingPriceCount`, `applyPreset(ApplyPresetParams)`; and `domain/params/apply_preset_params.dart` (`List<PresetSpecialty> specialties`, `Map<String, Set<String>> chosenServiceKeys`). **Verify:** STD.
- [X] T053 [US1] Create `lib/features/catalog/data/datasources/preset_source.dart` reading the asset with `rootBundle` into `PresetCatalog`. **Verify:** STD.
- [X] T054 [US1] Create `lib/features/catalog/data/models/department_model.dart` and `service_model.dart` (`fromRow`, `toRow`, `name_i18n` JSON text ↔ map, price minor + clinic currency → `Money?`). **Verify:** STD.
- [X] T055 [US1] Create `lib/features/catalog/data/datasources/catalog_sql.dart` (queries: departments by active; services with optional `search_text LIKE`, department, `default_price_minor IS NULL`, active filter; count of unpriced active services). **Verify:** STD.
- [X] T056 [US1] Create `lib/features/catalog/data/datasources/local_catalog_datasource.dart` with `watchDepartments`, `watchServices`, `watchNeedingPriceCount`, and `applyPreset`: one `writeTransaction` inserting each new department (id `DeterministicId.of(org, 'dept:<preset_key>')`) and each chosen service (`kind 'service'`, `search_text` from `SearchNormalizer` over name, i18n values and code), plus one `audit_log` row `entity departments`, `action department_changed`, `diff {"preset": [keys]}`. **Verify:** STD.
- [X] T057 [US1] Create test `test/features/catalog/data/local_catalog_datasource_test.dart` using `TestDatabase` (no network): applyPreset writes N departments and M services with `search_text`; applying again adds nothing; rows are in the local upload queue (`SELECT count(*) FROM ps_crud` > 0). This is the slice's **offline test for catalog**. **Verify:** test passes; STD.
- [X] T058 [US1] Create `lib/features/catalog/data/repo/catalog_repo_impl.dart` (RepoExecutor, as patients) for the methods so far; register datasource, repo and preset source in `lib/core/utils/services_locator.dart`. **Verify:** STD; `test/core/utils/services_locator_test.dart` extended with the new repo passes.
- [X] T059 [US1] Use cases in `lib/features/catalog/domain/usecases/`: `watch_departments_usecase.dart`, `watch_services_usecase.dart` (normalises the query), `watch_needing_price_count_usecase.dart`, `load_preset_usecase.dart`, `apply_preset_usecase.dart` (returns `PermissionFailure` when `CurrentMember` lacks `catalogManage`); register in the locator. **Verify:** STD.
- [X] T060 [US1] Cubits in `lib/features/catalog/presentation/manager/`: `catalog_list_cubit.dart` (services + departments + count, search with 150 ms debounce like `WatchPatientsCubit`) and `choose_specialties_cubit.dart` (selected specialties, chosen service keys, apply). **Verify:** STD.
- [X] T061 [US1] Create `lib/core/strings/catalog_strings.dart` and both JSON sections `catalog.*` for US1 labels (title, choose specialties question, add N services, already added, needs a price, kinds, minutes, add your own specialty) and add the terms to `docs/glossary.md`. **Verify:** translations test passes; STD.
- [X] T062 [US1] Create `lib/features/catalog/presentation/choose_specialties_screen.dart`: step 1 specialty cards with checkboxes (name, service count); step 2 per specialty an expandable list of services with `AppCheckbox` (all ticked, "already added" greyed and disabled); sticky footer primary "Add N services"; success toast and back to the catalog. **Verify:** STD; run the app (`flutter run -d macos` or windows), add dentistry, see the services.
- [X] T063 [US1] Create `lib/features/catalog/presentation/catalog_screen.dart`: header (title, primary "New service" placeholder hidden until US6, secondary "Enter prices" hidden until US2), filter bar (search, specialty chips, "Needs a price (N)" chip), `AppTable` (name + other-language name muted, specialty colour dot, kind, minutes, price `AppMoney` / "needs a price" warning chip / "free"); empty clinic shows `ChooseSpecialtiesScreen` step 1 inline; every edit action shown only if `context.can(Permission.catalogManage)`. Wire route `/settings/catalog` and the "Services and prices" card in `lib/features/settings/presentation/settings_screen.dart`. **Verify:** STD; run the app as owner and as receptionist: receptionist sees no add button.
- [X] T064 [US1] Widget smoke test `test/features/catalog/presentation/choose_specialties_flow_test.dart` (copy `register_flow_test.dart` style with a fake repo): pick dentistry, untick one service, add → repo received N−1 services. **Verify:** test passes; STD.

---

## Phase 6: US2 — Set and adjust prices (P1)

- [X] T065 [P] [US2] Create `lib/features/catalog/domain/entities/price_change_entity.dart` (`id, itemId, scope enum, branchId?, doctorId?, oldPrice?, newPrice?, bulkId?, note?, changedAt, changedByName`). **Verify:** STD.
- [X] T066 [US2] Create `lib/features/catalog/domain/rules/bulk_plan.dart`: `BulkChangePlan.build(services, percent, step)` → rows `(service, old, new, skippedReason?)`; skip unpriced (`skipped_unpriced`), skip when a decrease makes the price ≤ 0 (`skipped_zero`); percent allowed −90…+300 and ≠ 0 else `ValidationFailure('percent','catalog.validation.bulk_percent')`. **Verify:** STD.
- [X] T067 [US2] Create test `test/features/catalog/domain/bulk_plan_test.dart`: +10% round 5 on 233.00 → 255.00; −95% refused; −50% on 1.00 with step 5 → skipped_zero; unpriced skipped; KWD keeps 3 decimals. **Verify:** test passes; STD.
- [X] T068 [US2] Add to the repo interface and data source: `setClinicPrice(itemId, Money?)` = update `default_price_minor` and insert one `price_changes` row (`scope 'clinic'`, old, new, currency, `changed_at` now) in one transaction. **Verify:** STD.
- [X] T069 [US2] Add `applyBulkChange(plan, note)` to repo and data source: one transaction, one `bulk_id` (uuid v4), update every non-skipped row and insert its `price_changes` row with the note. **Verify:** STD.
- [X] T070 [US2] Add `watchPriceHistory(itemId)` to repo and data source: `price_changes` for the item newest first, joined with local `members` for the display name. **Verify:** STD.
- [X] T071 [US2] Extend `local_catalog_datasource_test.dart`: setClinicPrice writes the price and one history row; applyBulkChange on 3 items writes 3 history rows with the same `bulk_id`; a failing write inside the bulk leaves every price unchanged. **Verify:** tests pass; STD.
- [X] T072 [US2] Use cases `set_clinic_price_usecase.dart` (permission, ceiling), `plan_bulk_change_usecase.dart`, `apply_bulk_change_usecase.dart`, `watch_price_history_usecase.dart`; a `clinic_currency` provider reading the local `organizations.currency` (default EGP). Register. **Verify:** STD.
- [X] T073 [US2] Create `lib/features/catalog/presentation/price_entry_screen.dart` and its cubit: one `AppMoneyField` per row, unpriced first, grouped by specialty; Enter saves and focuses the next row, Shift+Enter previous, Esc leaves; header counter "N still need a price"; route `/settings/catalog/price-entry`; show the "Enter prices" button in the catalog header (owner only). **Verify:** STD; run the app: price 5 services with the keyboard only.
- [X] T074 [US2] Create `lib/features/catalog/presentation/bulk_change_sheet.dart` and cubit: scope (all, a specialty, ticked rows), raise/lower `AppSegmented`, percent field, rounding `AppSegmented`, note; preview table (service, old, new, difference, skipped reason); primary "Apply to N services"; owner only. Add the entry to the catalog header overflow. **Verify:** STD; run the app: +10% on dentistry, compare preview with the list.
- [X] T075 [US2] Create `lib/features/catalog/presentation/service_detail_sheet.dart` (640): header (name, specialty, kind, minutes), clinic price inline edit with `AppMoneyField` (owner only), history list (amount change, who, when, bulk note). Open it from a catalog row. **Verify:** STD; run the app: history shows the two changes.
- [X] T076 [US2] Widget smoke test `test/features/catalog/presentation/price_entry_flow_test.dart` with a fake repo: type `250` + Enter → repo got 25000 and focus moved to row 2; type `abc` + Enter → error shown, focus stays. **Verify:** test passes; STD.

---

## Phase 7: US6 — Keep the service list right (P2; before doctors because they pick services)

- [X] T077 [US6] Add to repo and data source `saveService(SaveServiceParams)` (insert or update; recompute `search_text`; audit row `item_changed` with a diff of changed columns) and `setServiceActive(id, bool)`. Create `domain/params/save_service_params.dart`. **Verify:** STD.
- [X] T078 [US6] Add `saveDepartment(SaveDepartmentParams)` and `setDepartmentActive(id, bool)` to repo and data source (audit `department_changed`); `setDepartmentActive(false)` returns `DependencyFailure(activeDoctors, activeServices)` when either count > 0 (count doctors with `department_id` and active services). **Verify:** STD.
- [X] T079 [US6] Use cases `save_service_usecase.dart` (validation from data-model.md: name 2–80, duration 5–480 step 5, code ≤ 12; same normalised name in the department → `NameExistsWarning` unless `params.confirmedDuplicate`), `set_service_active_usecase.dart`, `save_department_usecase.dart` (name 2–60), `set_department_active_usecase.dart`; all refuse without `catalogManage`. **Verify:** STD.
- [X] T080 [US6] Create `lib/features/catalog/presentation/service_sheet.dart` (new/edit, 480): name, other-language name (label shows which language), specialty `AppSelect` with "Add a specialty" row (opens a small dialog for name + colour), kind `AppSegmented`, minutes, code, optional `AppMoneyField`; duplicate-name confirm dialog. Show "New service" (Ctrl+N) in the catalog header, owner only. **Verify:** STD; run the app: add "Teeth whitening" with an English name; search `تبييض` finds it.
- [X] T081 [US6] In `service_detail_sheet.dart` add "Turn off" / "Turn on" (owner only) and in `catalog_screen.dart` the "Show turned off" switch and Ctrl+F; specialty chip menu "Turn off specialty" shows the `DependencyFailure` counts in an `AppDialog`. **Verify:** STD; run the app: turning off dentistry with services is refused with counts.

---

## Phase 8: US3 — Add the clinic's doctors (P1)

- [X] T082 [P] [US3] Create `lib/features/doctors/domain/entities/doctor_entity.dart` (`id, name, title?, departmentId, phone?, notes?, branchIds? (null = all), offersAllOfSpecialty, isActive`; `worksIn(branchId)`; `displayName` = title + name; `fake`) and `doctor_service_rule_entity.dart` (`doctorId, itemId, rule enum OfferRule {include, exclude}`). **Verify:** STD.
- [X] T083 [US3] Create `lib/features/doctors/domain/rules/offered_services.dart`: `OfferedServices.resolve(doctor, allServices, rules)` = (active services of the doctor's department if `offersAllOfSpecialty`) − excludes + active includes, sorted by name. **Verify:** STD.
- [X] T084 [US3] Create test `test/features/doctors/domain/offered_services_test.dart`: flag on → all of specialty; exclude removes; include from another specialty adds; inactive service never offered; flag off → only includes. **Verify:** test passes; STD.
- [X] T085 [US3] Create `lib/features/doctors/domain/repo/doctors_repo.dart` (methods for doctors and service rules from `contracts/domain-contract.md`), `data/models/doctor_model.dart` (branch_ids JSON text ↔ list), `data/datasources/doctors_sql.dart`. **Verify:** STD.
- [X] T086 [US3] Create `lib/features/doctors/data/datasources/local_doctors_datasource.dart`: `watchDoctors(query, includeInactive)`, `watchDoctor`, `saveDoctor` (insert/update, `search_text`, audit `doctor_changed`; on insert also create the regular schedule with id `DeterministicId.of(org,'regular:<doctorId>')`, `kind 'regular'`), `setDoctorActive`, `setServiceRule(doctorId, itemId, OfferRule?)` (id `DeterministicId.of(org,'offer:<doctor>:<item>')`; null → set `deleted_at`). And repo impl; register in the locator. **Verify:** STD.
- [X] T087 [US3] Add `setDoctorPrice(itemId, doctorId, Money?)` to the catalog repo and data source: upsert `item_prices` id `DeterministicId.of(org,'doctor:<item>:<doctor>')` (null → `deleted_at`), plus a `price_changes` row `scope 'doctor'`. **Verify:** STD.
- [X] T088 [US3] Create test `test/features/doctors/data/local_doctors_datasource_test.dart` with `TestDatabase` (offline): saving a doctor creates exactly one regular schedule; setting the same service rule twice keeps one row (same id); setDoctorPrice twice keeps one `item_prices` row and two history rows; rows are queued for upload (`ps_crud`). This is the **offline test for doctors**. **Verify:** test passes; STD.
- [X] T089 [US3] Use cases in `lib/features/doctors/domain/usecases/`: `save_doctor_usecase.dart` (name 2–80, title ≤ 20, phone valid when given via `PhoneUtil.parse`, notes ≤ 1000, duplicate-name warning), `set_doctor_active_usecase.dart`, `set_service_rule_usecase.dart`, `watch_doctors_usecase.dart`, `watch_doctor_usecase.dart`, `watch_offered_services_usecase.dart` (uses `OfferedServices.resolve`), `set_doctor_price_usecase.dart` (needs `catalogManage`); others need `doctorsManage`. Register. **Verify:** STD.
- [X] T090 [US3] Create `lib/core/strings/doctors_strings.dart` + `doctors.*` JSON sections (list, tabs, fields, offered services, own price, no longer working, validation) and glossary rows. **Verify:** translations test passes; STD.
- [ ] T091 [US3] Create `lib/features/doctors/presentation/doctors_screen.dart` with `AppTabs` Today · This week · All doctors; build only All doctors now (`AppTable`: name with title, specialty dot, phone, branches, active state; primary "New doctor" owner-only); Today and This week show `AppEmptyState` until US5; route `/doctors` replaces the coming-soon page from T043. **Verify:** STD; run the app.
- [ ] T092 [US3] Create `lib/features/doctors/presentation/doctor_sheet.dart` (new/edit, 640): name, title, specialty `AppSelect` (with "Add a specialty"), phone, branches (`AppCheckbox` list, hidden when the clinic has one branch), notes; duplicate-name confirm; after creating, open the profile. **Verify:** STD; run the app: add three doctors.
- [ ] T093 [US3] Create `lib/features/doctors/presentation/doctor_profile_screen.dart` with header (avatar, title + name, specialty, phone, branches, "Edit" owner-only) and `AppTabs` Details · Services and prices · Working hours (empty until US4). Details tab: read-only fields and the "No longer working" `AppSwitch` (owner only, confirm dialog). Route `/doctors/:id`. **Verify:** STD; run the app.
- [ ] T094 [US3] In the profile, build the Services and prices tab as `lib/features/doctors/presentation/widgets/doctor_services_tab.dart`: switch "Offers every service of {specialty}"; offered list (name, clinic price, own price `AppMoneyField` inline, remove); "Add a service from another specialty" `AppSelect`; edits owner-only. **Verify:** STD; run the app: give one doctor an own price.

---

## Phase 9: US4 — Each doctor's working week (P1)

- [ ] T095 [P] [US4] Create `lib/features/doctors/domain/entities/schedule_entity.dart` (`id, doctorId, kind, validFrom?, validTo?, label?`, `covers(date)`) and `period_entity.dart` (`id, scheduleId, doctorId, branchId, weekday, startsMin, endsMin, room?, label?`; getters `endsNextDay = endsMin <= startsMin`, `lengthMin`, `partOfDay` morning <12:00, afternoon <17:00, evening otherwise). **Verify:** STD.
- [ ] T096 [US4] Create `lib/features/doctors/domain/rules/period_rules.dart`: `validate(p)` (5-minute steps, length 15 min–16 h → `doctors.validation.period_length`); `overlaps(a, b)` comparing intervals on a 7×1440-minute week where a period that ends next day spills into the next weekday and Sunday (7) wraps to Monday (1). **Verify:** STD.
- [ ] T097 [US4] Create `lib/features/doctors/domain/rules/schedule_resolver.dart`: `inForce(schedules, date)` (dated covering the date, else regular); `datedOverlap(a, b)`; `isInUse(schedule, period, today)` (schedule in force on or before today). **Verify:** STD.
- [ ] T098 [US4] Create test `test/features/doctors/domain/period_rules_test.dart`: same-day overlap; Thu 18:00–01:00 overlaps Fri 00:30–02:00; Sun 23:00–01:00 overlaps Mon 00:30–01:30; 16 h 05 min refused; 10 min refused; dated schedule wins inside its range only; two dated ranges sharing a day overlap. **Verify:** test passes; STD.
- [ ] T099 [US4] Add to repo and data source: `watchSchedules(doctorId)`, `watchPeriods(scheduleId)`, `saveDatedSchedule`, `savePeriod(period, reason?)` (when `reason` given also insert `audit_log` `entity doctor_periods`, `action period_changed`, reason, diff), `endPeriod(id, reason?)` (`deleted_at`; audit `period_ended` when reason). **Verify:** STD.
- [ ] T100 [US4] Use case `save_period_usecase.dart`: validate; refuse overlap with any non-deleted period of the same schedule (`doctors.validation.period_overlap` with the other period's day and times as args); branch must be in `doctor.branchIds` (or any branch when null); when `isInUse` and no reason → `ReasonRequiredFailure`. **Verify:** STD.
- [ ] T101 [US4] Use cases `end_period_usecase.dart` (reason rule as above), `copy_period_usecase.dart` (for each picked weekday: add a copy unless it overlaps → returned in `skipped` with the reason), `save_dated_schedule_usecase.dart` (from ≤ to; no overlap with another dated schedule), `watch_schedules_usecase.dart`, `watch_periods_usecase.dart`. Register all. **Verify:** STD.
- [ ] T102 [US4] Create `lib/features/doctors/presentation/widgets/period_dialog.dart` (add/edit one period: weekday, two `AppTimeField`s, branch select hidden with one branch, room, label; shows the overlap message from the use case; opens `showAppReasonDialog` with presets New contract, Season change, Doctor's request, Correction when the use case returns `ReasonRequiredFailure`). **Verify:** STD.
- [ ] T103 [US4] Create `lib/features/doctors/presentation/widgets/working_hours_tab.dart`: schedule selector (Regular + each dated schedule with its range; "Add a dated schedule" dialog with two `AppDateField`s and a label), seven weekday rows from the clinic week start, period chips "5:00 pm – 11:00 pm · Main branch · Room 2" with edit/remove, "Add period" per day, "Copy to other days" (weekday checkboxes, then a toast listing skipped days); overlapping periods (from offline merges) shown in `danger` with the explanation; edits owner-only. Plug it into the profile's third tab. **Verify:** STD; run the app: enter quickstart US4 hours.
- [ ] T104 [US4] Widget smoke test `test/features/doctors/presentation/period_flow_test.dart` with a fake repo: add 17:00–23:00 Monday → saved; add 22:00–23:30 Monday → overlap message visible, nothing saved. **Verify:** test passes; STD.

---

## Phase 10: US5 — See who works when (P2)

- [ ] T105 [US5] Add `ScheduleResolver.dayView(doctors, schedules, periods, branchId, date, nowMinutes)` returning `DoctorDay` rows grouped `now`, `later`, `finished` (overnight periods from yesterday count for today until they end). Add 3 cases to `period_rules_test.dart`. **Verify:** tests pass; STD.
- [ ] T106 [US5] Add `watchBranchWeek(branchId)` to repo and data source: active doctors working in the branch with all their non-deleted schedules and periods (one query each, combined in Dart). **Verify:** STD.
- [ ] T107 [US5] Use cases `watch_today_usecase.dart` (dayView with `ClockService` converted to the clinic `timezone` from the local `organizations` row) and `watch_branch_week_usecase.dart`. Register. **Verify:** STD.
- [ ] T108 [US5] Build the Today tab `lib/features/doctors/presentation/widgets/today_tab.dart`: three groups (Working now "until …", Later today "from …", Finished), cards (avatar, title + name, specialty dot, hours, room); branch `AppSelect` only when the PC's member can see more than one branch; empty state "No doctor works in this branch today" with "See the week". Make Today the default tab. **Verify:** STD; run the app.
- [ ] T109 [US5] Build the This week tab `lib/features/doctors/presentation/widgets/week_tab.dart` with `AppWeekGrid` (week start from `RegionDefaults.weekStartFor(org.settings)`), period blocks, ← → week navigation (mirrored in Arabic), "This week" button, a badge on days covered by a dated schedule, and "Brought up to date at …" from the existing sync status when offline. **Verify:** STD; run the app: a Ramadan date shows Ramadan hours.

---

## Phase 11: US7 — What will the patient pay? (P3)

- [ ] T110 [P] [US7] Create `lib/features/catalog/domain/rules/price_resolver.dart`: `PriceResolver.resolve(service, branchPrices, doctorPrices, branchId?, doctorId?)` → `AppliedPrice(price?, reason: doctor | branch | clinic | none)`, order doctor → branch → clinic → none. **Verify:** STD.
- [ ] T111 [US7] Create test `test/features/catalog/domain/price_resolver_test.dart` covering the four reasons and "doctor price wins in every branch". **Verify:** test passes; STD.
- [ ] T112 [US7] Add `setBranchPrice(itemId, branchId, Money?)` to repo and data source (id `DeterministicId.of(org,'branch:<item>:<branch>')`, null → `deleted_at`, history row `scope 'branch'`) and `watchItemPrices(itemId)`; use cases `set_branch_price_usecase.dart`, `resolve_price_usecase.dart`. Register. **Verify:** STD.
- [ ] T113 [US7] In `service_detail_sheet.dart` add the Branch prices section (only with more than one branch; add/edit/remove, owner only) and Doctor prices list (read-only here, link to the doctor). **Verify:** STD.
- [ ] T114 [US7] Create `lib/features/catalog/presentation/what_price_dialog.dart` (560): service `AppSelect`, branch select (hidden with one branch), doctor select (only doctors offering the service), large `AppMoney`, reason line, "Set a price" for the owner when none; open from the catalog header overflow and route `/settings/catalog/what-price`. **Verify:** STD; run the app: quickstart US7 combinations.
- [ ] T115 [US7] Migration `create_effective_price`: `public.effective_price(p_item uuid, p_branch uuid, p_doctor uuid) returns bigint` and view `public.v_doctor_offered_services`, both `security invoker`, mirroring T110 and T083. Add 4 checks to `catalog_security.test.sql` (one per reason) and run them. **Verify:** advisors no new ERROR; pgTAP all `ok`.

---

## Phase 12: Polish

- [ ] T116 [P] Review `docs/glossary.md`: every key of `CatalogStrings`, `DoctorsStrings`, `MoneyStrings` has its row. **Verify:** `flutter test test/core/strings/translations_test.dart` passes.
- [ ] T117 [P] Apply the schema changes listed at the end of `data-model.md` to `docs/Master Plan.md` §6.2–6.4. **Verify:** the section mentions `default_price_minor`, `doctor_schedules`, `doctor_periods`, `price_changes`.
- [ ] T118 [P] Add a "Slice 003" section to `docs/SUPABASE.md` §8 (migration list, advisors warnings, pgTAP summary) and a change-log row. **Verify:** file renders; the listed migrations match `list_migrations` on dev.
- [ ] T119 Create `test/features/catalog/data/bulk_speed_test.dart`: 500 services in a `TestDatabase`, `applyBulkChange` +10%; assert it finishes in under 1,000 ms; record the time in `notes.md`. **Verify:** test passes.
- [ ] T120 Walk the screen checklist of `docs/DESIGN_SYSTEM.md` §13 for: catalog, choose specialties, price entry, bulk sheet, service detail, service sheet, what price, doctors (3 tabs), doctor sheet, doctor profile (3 tabs), period dialog — in Arabic and English, light and dark, at 1366 and 800 wide; fix what fails; record per screen in `notes.md`. **Verify:** STD.
- [ ] T121 Final run: STD; MCP `get_advisors` security and performance (no new ERROR); `bash tool/check_no_stubs.sh` → `No stubs`; every task above marked `[X]`. **Verify:** all four STD lines pass; summary written in `notes.md`.
- [ ] T122 Manual checks for the owner (people and machines needed, not an agent): quickstart "Offline" two-PC test (needs slice 002's PowerSync instance), "Gulf readiness" test, SC-001 timing with the dental pilot, and the dental preset review (set `"reviewed": true` after it). **Verify:** `notes.md` has a dated result line for each of the four checks.

---

## Dependencies & Execution Order

- Phase 1 → Phase 2 (server) → Phase 3 (app sync) → Phase 4 (widgets) → stories.
- Stories in this order: US1 → US2 → US6 → US3 → US4 → US5 → US7. T110–T111 can run any time
  after Phase 1.
- Inside a story: entities → rules (+ their test) → repo / data source (+ offline test) → use cases →
  strings → screens → widget smoke test.
- `[P]` tasks touch different files and depend on nothing unfinished: T003, T004, T008, T009;
  T027, T028; T033, T036, T037; T047, T048, T049; T065; T082; T095; T110; T116–T118.

## Implementation Strategy

1. Phases 1–4: helpers, server, sync, widgets (pgTAP green, app unchanged for users).
2. US1 + US2 → **first demo**: a priced service list.
3. US6 + US3 + US4 → **second demo**: the clinic's own list, doctors and their week.
4. US5 + US7 + polish → slice done; T122 with the pilot clinic.

## Notes

- 122 tasks, each making one thing with its own Verify.
- Tests: 1 pgTAP file (T025, extended in T115); 8 unit tests (money, preset merge, bulk plan,
  offered services, period rules, price resolver, classifier cases, locator); 2 offline data-source
  tests (T057 catalog, T088 doctors); 3 widget smoke tests (T064, T076, T104); 1 speed test (T119).
- `tool/check_no_stubs.sh` (T001) runs in every Verify, so placeholder code cannot pass.
- T122 needs a person.
