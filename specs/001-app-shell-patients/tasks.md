---
description: "Task list for slice 001: app shell and patients on this device"
---

# Tasks: App Shell and Patients on This Device

**Input**: Design documents from `specs/001-app-shell-patients/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md), [contracts/ui-contract.md](contracts/ui-contract.md), [contracts/domain-contract.md](contracts/domain-contract.md), [quickstart.md](quickstart.md)

**Tests**: Included. The constitution (Principle X) makes tests part of every slice. Inside a story,
write the listed tests first and see them fail, then implement.

**Organization**: Tasks are grouped by user story. Each story is built through domain, data and
presentation together and ends with the app running (constitution, Principle I).

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: the user story the task belongs to (US1 … US7)

## Rules for every task

- Follow `docs/ARCHITECTURE.md` and `docs/DESIGN_SYSTEM.md` exactly. Absolute `package:synapse/…`
  imports. No text, colour, size, table or column literal in a screen.
- Every new user-visible string: a constant in the named `*Strings` class plus entries in
  `assets/translations/ar.json` and `assets/translations/en.json`, and the term in `docs/glossary.md`.
- Every new `App*` component: supports light/dark, RTL/LTR, desktop/touch density and its states,
  and is added to the gallery section file named in the task.
- A task is done when `dart format .`, `flutter analyze` (zero issues),
  `dart run tool/check_ui_rules.dart` and `flutter test` pass, and the app still launches.
- Commit after each task or logical group.

## Path Conventions

Single Flutter project at the repository root: `lib/`, `test/`, `assets/`, `tool/`, `windows/`,
`.github/`. Paths below are relative to the repository root.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: a project that analyses, tests and builds a Windows artifact before any feature exists.

- [X] T001 Install the Flutter stable SDK (3.47.x) in the working environment if `flutter` is missing, run `flutter --version` and `flutter pub get`, and record the versions at the top of `specs/001-app-shell-patients/notes.md` (create the file)
- [X] T002 Update `pubspec.yaml`: remove `cupertino_icons`; add `flutter_bloc`, `get_it`, `dartz`, `equatable`, `go_router`, `powersync`, `flutter_secure_storage`, `easy_localization`, `intl`, `flutter_local_notifications`, `phosphor_flutter`, `phone_numbers_parser`, `uuid`, `logging`, `path_provider`; dev: `mocktail`, `bloc_test` (latest compatible versions via `flutter pub add`); declare `assets/translations/` and the font families `IBMPlexSans` and `IBMPlexSansArabic` (weights 400, 500, 600)
- [X] T003 [P] Add the font files for IBM Plex Sans and IBM Plex Sans Arabic (Regular, Medium, SemiBold) and their `OFL.txt` licence under `assets/fonts/`
- [X] T004 [P] Replace `analysis_options.yaml` with `flutter_lints` plus the rules in `docs/ARCHITECTURE.md` §13 (`prefer_const_constructors`, `prefer_const_literals_to_create_immutables`, `avoid_print`, `always_declare_return_types`, `prefer_final_locals`, `unawaited_futures`, `use_build_context_synchronously`, `directives_ordering`, `require_trailing_commas`, `always_use_package_imports`)
- [X] T005 [P] Write `tool/check_ui_rules.dart`: scan `lib/features/**.dart` and exit 1 listing file and line for `Color(0x`, `Colors.`, `TextStyle(`, `EdgeInsets.only(left:`, `EdgeInsets.only(right:`, `EdgeInsets.fromLTRB(`, `Alignment.centerLeft`, `Alignment.centerRight`, `Alignment.topLeft`, `Alignment.topRight`, `Alignment.bottomLeft`, `Alignment.bottomRight`, and `Text('` / `Text("` with a literal; add `test/tool/check_ui_rules_test.dart` with one passing and one failing fixture string
- [X] T006 [P] Create `assets/translations/ar.json` and `assets/translations/en.json` with the first keys (`common.app_name`) and `docs/glossary.md` with a two-column table (Arabic, English) and its header rule "words come from here"
- [X] T007 Create `.github/workflows/build.yml`: job `test` on ubuntu-latest (`flutter pub get`, `dart format --set-exit-if-changed .`, `flutter analyze`, `dart run tool/check_ui_rules.dart`, `flutter test`); job `windows` on windows-latest building `flutter build windows --release` twice and uploading artifacts `SYNAPSE-windows` (no flags) and `SYNAPSE-windows-review` (`--dart-define=SYNAPSE_DEV_TOOLS=true`); trigger on push to any branch and on pull requests; cancel in-progress runs per ref
- [X] T008 Set the Windows window in `windows/runner/main.cpp` and `windows/runner/win32_window.cpp`: title "SYNAPSE", opening size 1366 × 768, minimum size 600 × 640 through `WM_GETMINMAXINFO` (scaled for DPI)
- [ ] T009 Replace `lib/main.dart` with bootstrap only (`WidgetsFlutterBinding.ensureInitialized`, `EasyLocalization.ensureInitialized`, `setupLocator`, `runApp`) and create `lib/app.dart` showing a placeholder home; delete `test/widget_test.dart`; replace `README.md` with a short description that links `docs/` and `specs/001-app-shell-patients/quickstart.md`; push and confirm the workflow is green and both Windows artifacts exist (record the run in `specs/001-app-shell-patients/notes.md`)

**Checkpoint**: a Windows artifact that opens an empty window; CI green.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: the small shared base every story needs. Kept to base classes and one-job services; no
feature tables or screens here.

- [X] T010 [P] Create `lib/core/usecases/main_usecase.dart` (`MainUsecase<T, Param>` with `Future<Either<Failure, T>> call({required Param params})`, `StreamUsecase<T, Param>` with `Stream<Either<Failure, T>> call({required Param params})`, `NoParams`) as in `docs/ARCHITECTURE.md` §4.1
- [X] T011 [P] Create `lib/core/failure/failure.dart`: `Failure` (`errorMessage`, `messageKey`, `errorTrace`, `Equatable`, const) and subclasses `ValidationFailure(field, messageKey)`, `NotFoundFailure`, `StorageFailure`, `StorageLockedFailure`; create `lib/core/strings/error_strings.dart` (`errors.generic`, `errors.storage`, `errors.storage_locked`, `errors.not_found`, `errors.try_again`) with ar/en entries
- [X] T012 Create `lib/core/failure/failure_mapper.dart` (`FailureMapper.map(Object e, StackTrace t)`: SQLite/PowerSync exceptions → `StorageFailure`, `Failure` → itself, anything else → generic; `errorMessage` holds the exception type only, never its message text) and `lib/core/failure/repo_executor.dart` (`execute`, `executeStream`, no connectivity check) as in `docs/ARCHITECTURE.md` §4.2; tests in `test/core/failure/failure_mapper_test.dart` proving a patient name inside an exception message never reaches `errorMessage`
- [X] T013 [P] Create `lib/core/utils/clock_service.dart` (`ClockService.now()` returns UTC; `FakeClockService` in `test/helpers/fake_clock.dart`)
- [X] T014 [P] Create `lib/core/auth/current_identity.dart` (interface: `orgId`, `branchId`, `branchCode`, `memberId`, `deviceId`, `deviceCode`) and `lib/core/auth/temporary_identity.dart` with the constants in `data-model.md` "Temporary identity" (org `00000000-0000-4000-8000-000000000001`, branch `…0002` code `LOC`, member `…0003`, device `…0004` code `A`)
- [X] T015 [P] Create `lib/core/utils/secure_store.dart` (interface `SecureStore`: `read(key)`, `write(key, value)`; `FlutterSecureStore` implementation; `InMemorySecureStore` in `test/helpers/`)
- [X] T016 Create `lib/core/db/tables.dart` (`Tables.contacts`, `events`, `localCounters`, `deviceSettings`), `lib/core/db/cols/common_cols.dart` (`id`, `org_id`, `created_at`, `updated_at`, `created_by`, `updated_by`, `device_id`, `deleted_at`), and `lib/core/db/schema.dart` with a PowerSync `Schema` containing only the local-only table `device_settings` (`value` text) for now
- [X] T017 Create `lib/core/db/app_database.dart`: `AppDatabase` interface (`watch`, `getAll`, `getOptional`, `writeTransaction`; inside a transaction `insert(table, row)` and `update(table, id, changes)` that add `org_id`, `created_at`/`created_by` on insert, and `updated_at`, `updated_by`, `device_id` from `CurrentIdentity` and `ClockService`; `insertEvent(...)`; **no delete method**) and `PowerSyncAppDatabase` that opens the file `synapse.db` under the application support directory with PowerSync encryption (`EncryptionOptions`, read the exact API from the installed package), using a 32-byte random key stored in `SecureStore` under `db_key_v1`; if the file exists and the key is missing or wrong, throw so the mapper returns `StorageLockedFailure`; never recreate the file; never call `connect()`
- [X] T018 Create `test/helpers/test_database.dart`: opens a real PowerSync database in a temporary directory with the app schema, a `FakeClockService` and `TemporaryIdentity`; add `test/core/db/app_database_test.dart` proving insert and update add every stamp and that an update cannot change `created_at` or `created_by`
- [X] T019 Create `lib/core/utils/services_locator.dart` with `setupLocator()` in the section order of `docs/ARCHITECTURE.md` §5 (Core → Secure storage → Database → Auth → Data sources → Repositories → Use cases), registering by abstract type; call it from `lib/main.dart`
- [X] T020 [P] Create `lib/core/utils/app_logger.dart` on `package:logging`, printing in debug builds only, with a doc comment "ids only, never patient data"
- [X] T021 [P] Create `test/core/strings/translations_test.dart`: fails when `ar.json` and `en.json` do not have identical key sets, when any `static const String` in `lib/core/strings/*.dart` has no entry in both files, or when a JSON key has no constant

**Checkpoint**: an encrypted database opens on launch; base classes exist; user stories can start.

---

## Phase 3: User Story 1 - Open SYNAPSE and feel at home (Priority: P1) 🎯 MVP

**Goal**: a designed, bilingual frame with navigation, top bar, language and appearance switches.

**Independent Test**: quickstart "Story 1 · the frame": launch offline, switch language and
appearance, resize to tablet width, reopen, open a coming-soon section.

### Tests for User Story 1 (write first)

- [X] T022 [P] [US1] `test/core/settings/theme_cubit_test.dart`: `ThemeCubit` emits the stored mode, defaults to light, and `setThemeMode` persists (bloc_test, mocked use cases)
- [X] T023 [P] [US1] `test/core/settings/device_settings_datasource_test.dart`: `theme_mode` round-trips through the real test database; unknown value → `light`
- [X] T024 [P] [US1] `test/features/shell/shell_layout_test.dart`: pump the shell at 1366, 1024 and 800 wide in `ar` and `en`; assert the rail shows labels at ≥1280 and icons only below, the rail is on the right in Arabic, there is no overflow, and tapping "Calendar" shows the coming-soon page with a back action
- [X] T025 [P] [US1] `test/goldens/core_components_test.dart` (first part): goldens for `AppButton` (5 variants × default/disabled/loading), `AppIconButton`, `AppChip`, `AppStatusChip`, `AppEmptyState` in light/dark × ar/en, with bundled fonts loaded in `test/flutter_test_config.dart`

### Implementation for User Story 1

- [X] T026 [P] [US1] Create `lib/core/theme/app_colors.dart`: `AppColors` `ThemeExtension` with every token and both value sets from `docs/DESIGN_SYSTEM.md` §2.1 and §2.2 (use the exact hex values in that file), the eight department hues, and `extension BuildContextColors on BuildContext { AppColors get colors }`
- [X] T027 [P] [US1] Create `lib/core/theme/app_sizes.dart` (spacing `s2…s64`, radius `r6, r8, r12, r16`, control heights 40/48, row heights 44/56, icon 20/24, breakpoints 600/900/1280, rail 72/232, sheet 480/640, form max 720, text max 920), `lib/core/theme/app_motion.dart` (`instant` 100 ms, `quick` 200 ms, `gentle` 320 ms and curves; zero durations when `MediaQuery.disableAnimations`), `lib/core/theme/app_shadows.dart` (levels 0–3 from §4)
- [X] T028 [P] [US1] Create `lib/core/theme/app_typography.dart`: styles `display 32/40 w600`, `headline 24/32 w600`, `title 18/26 w600`, `subtitle 16/24 w500`, `body 14/22 w400`, `bodyStrong 14/22 w600`, `label 13/18 w500`, `caption 12/16 w400`; family `IBMPlexSansArabic` with fallback `IBMPlexSans` for `ar` (line height +2) and the reverse for `en`; tabular figures feature on a `numeric` variant
- [X] T029 [US1] Create `lib/core/theme/app_theme.dart`: `AppTheme.light()` and `AppTheme.dark()` building `ThemeData` only from T026–T028 (colour scheme, text theme, focus ring 2 px `primary`, scrollbars, tooltips), plus `lib/core/theme/density.dart` choosing desktop or touch density from the last pointer kind
- [X] T030 [P] [US1] Create `lib/core/strings/common_strings.dart` and `lib/core/strings/shell_strings.dart` (`shell.nav.today|patients|calendar|queue|money|reports|settings`, `shell.soon_tag`, `shell.coming_soon.title|body|back`, `shell.status.saved_on_device`, `shell.status.saved_on_device_hint`, `shell.language.arabic|english`, `shell.theme.light|dark`, `shell.search.placeholder`, `shell.alerts.title|empty`) with ar/en entries and glossary rows
- [X] T031 [P] [US1] Create `lib/core/widgets/app_icons.dart` (`AppIcons` constants mapping to Phosphor regular/fill; a `directional` helper that mirrors back/next/chevrons in RTL) and `lib/core/widgets/app_button.dart` (`AppButton` variants primary, secondary, soft, ghost, danger; sizes md, lg; optional icon; `isLoading` keeps width; optional shortcut hint) and `lib/core/widgets/app_icon_button.dart` (tooltip required)
- [X] T032 [P] [US1] Create `lib/core/widgets/app_chip.dart` (`AppChip` filter/tag, `AppStatusChip` taking a tone enum `neutral|info|primary|success|warning|danger` with icon and word), `lib/core/widgets/app_empty_state.dart` (illustration slot, one sentence, one action), `lib/core/widgets/app_page_header.dart` (title at start, exactly one primary action at end)
- [X] T033 [US1] Create device settings through all layers: `lib/core/settings/domain/` (`ThemeModeSetting` enum with `value`/`fromValue`, `DeviceSettingsRepo`, `WatchThemeModeUsecase`, `SetThemeModeUsecase`), `lib/core/settings/data/` (`MainDeviceSettingsDatasource`, `LocalDeviceSettingsDatasource` on `device_settings` row id `theme_mode`, `DeviceSettingsRepoImpl`), `lib/core/settings/manager/theme_cubit.dart`; register in `services_locator.dart`
- [X] T034 [US1] Create `lib/core/router/app_routes.dart` (path constants from `contracts/ui-contract.md`) and `lib/core/router/app_router.dart` (`GoRouter` with one `ShellRoute`; `/` → `/patients`; `/coming-soon/:section` accepting only `today|calendar|queue|money|reports|settings`; not-found page for anything else)
- [X] T035 [US1] Create `lib/features/shell/presentation/widgets/app_rail.dart` (dark `rail` surface, seven destinations, active pill, "soon" tag on non-live ones, labels at ≥1280 else icons with tooltips) and `lib/features/shell/presentation/widgets/app_top_bar.dart` (search field placeholder that is focusable, status chip "Saved on this device" with hint, alerts bell placeholder, language switch, appearance switch)
- [X] T036 [US1] Create `lib/features/shell/presentation/app_scaffold_shell.dart` (rail + top bar + content on `canvas`, window classes from `docs/DESIGN_SYSTEM.md` §5.1), `lib/features/shell/presentation/coming_soon_screen.dart`, `lib/features/shell/presentation/not_found_screen.dart`, and a temporary `lib/features/patients/presentation/patients_screen.dart` showing `AppPageHeader` and the first-use `AppEmptyState`
- [X] T037 [US1] Wire `lib/app.dart` and `lib/app_providers.dart`: `EasyLocalization` (supported `ar`, `en`; start locale `ar`; fallback locale `en`; `saveLocale: true`), `MaterialApp.router` with light/dark themes driven by `ThemeCubit`, `AppScrollBehavior` allowing mouse drag; language switch calls `context.setLocale`; verify quickstart Story 1 manually and note the result in `specs/001-app-shell-patients/notes.md`

**Checkpoint**: the designed frame runs in Arabic and English, light and dark, and remembers both.

---

## Phase 4: User Story 2 - Register a new patient in seconds (Priority: P1)

**Goal**: name + phone → saved at once with a permanent number, offline, keyboard only.

**Independent Test**: quickstart "Story 2 · register".

### Tests for User Story 2 (write first)

- [X] T038 [P] [US2] `test/core/utils/phone_util_test.dart`: case table — `01012345678`, `+20 101 234 5678`, `0020 1012345678`, `٠١٠١٢٣٤٥٦٧٨` all → `+201012345678`; a Saudi `+966 5x` number accepted; `12345`, `abc`, empty → invalid; national display for Egyptian numbers
- [X] T039 [P] [US2] `test/features/patients/domain/patient_validators_test.dart`: name "not empty after trimming; at least 2 characters; at most 120"; extra spaces collapsed; phone must parse; each failure returns the message key from `data-model.md` "Validation rules"
- [X] T040 [P] [US2] `test/core/utils/numbering_service_test.dart` (real test database): first number `LOC-A-000001`; 1,000 sequential calls give 1,000 distinct numbers; after deleting the counter row the next number is one above the highest `contacts.code` with the prefix; `PatientCodeFormat.parseSerial` round-trips
- [X] T041 [P] [US2] `test/features/patients/data/local_patients_datasource_register_test.dart` (real test database): `registerPatient` inserts one `contacts` row with all stamps, `source = walk_in`, `lifecycle = active`, a code, and exactly one `events` row `contact_created` in the same transaction; a thrown error inside the transaction leaves no row and does not consume a number
- [X] T042 [P] [US2] `test/features/patients/data/patients_repo_impl_test.dart`: success → `Right`; data source throwing → `Left(StorageFailure)`; and `test/features/patients/domain/register_patient_usecase_test.dart`: invalid input → `ValidationFailure` and the repo is never called
- [X] T043 [P] [US2] `test/features/patients/presentation/patient_cubit_test.dart` and `watch_patients_cubit_test.dart` (bloc_test): state sequences for success and failure; a second `register` call while one is running is ignored
- [X] T044 [P] [US2] `test/features/patients/presentation/register_flow_test.dart` (widget, real test database): F2 opens the sheet with focus in name; typing name, Tab, phone, Enter saves, closes the sheet and shows the row and a toast with the name and number; empty name + Enter keeps the sheet open, focuses name and shows the message; Esc with text asks once, Esc without text closes

### Implementation for User Story 2

- [X] T045 [US2] Add `contacts`, `events` (synced-type tables) and `local_counters` (local-only) to `lib/core/db/schema.dart` with exactly the columns and indexes in `data-model.md`; create `lib/core/db/cols/contacts_cols.dart`, `events_cols.dart`, `local_counters_cols.dart`; create `lib/core/db/event_keys.dart` (`contact_created`, `contact_updated`)
- [X] T046 [P] [US2] Create `lib/core/utils/phone_util.dart` (`PhoneNumber` value object `e164`, `national`; `PhoneUtil.parse(String input, {String defaultRegion = 'EG'})` converting Arabic-Indic and Persian digits first; returns null when invalid) on `phone_numbers_parser`
- [X] T047 [P] [US2] Create `lib/core/utils/numbering_service.dart`: `PatientCodeFormat.format(branchCode, deviceCode, serial)` → `LOC-A-000001` (6 digits, zero-padded) and `parseSerial`; `NumberingService.nextPatientCode(tx)` reading and writing `local_counters` row `contact:<branch>-<device>` inside the caller's transaction; `reconcile()` on startup raising the counter to the highest serial in `contacts.code`
- [X] T048 [P] [US2] Create `lib/features/patients/domain/entities/patient_entity.dart` (fields in `data-model.md` "Domain entities", `copyWith`, `fake`, getters `ageYears`, `hasFamily`), `patient_summary_entity.dart`, `patient_gender.dart` (`male`, `female`, `value`/`fromValue`, unknown → null), and `lib/features/patients/domain/params/register_patient_params.dart` (`fullName`, `phoneInput`, `familyOfPatientId?`)
- [X] T049 [P] [US2] Create `lib/features/patients/domain/validators/patient_validators.dart` with the name and phone rules and message keys from `data-model.md`, and `lib/core/strings/patients_strings.dart` with the keys for the list, register sheet, toast and validation (`patients.title`, `patients.new_patient`, `patients.quick_register.title|name_label|name_hint|phone_label|phone_hint|save|cancel`, `patients.registered_toast` with `{name}` and `{code}`, `patients.discard.title|body|discard|keep`, `patients.validation.*`, `patients.empty.title|body`, `patients.columns.*`) in ar/en and the glossary
- [X] T050 [US2] Create `lib/features/patients/domain/repo/patients_repo.dart` with `watchPatients` and `registerPatient` from `contracts/domain-contract.md`, and use cases `lib/features/patients/domain/usecases/watch_patients_usecase.dart` and `register_patient_usecase.dart` (validates, then calls the repo)
- [X] T051 [US2] Create `lib/features/patients/data/models/patient_model.dart` (`fromRow`, `toRow`, `fromEntity`, column names from `ContactsCols`, safe defaults) and `patient_summary_model.dart`
- [X] T052 [US2] Create `lib/features/patients/data/datasources/patients_sql.dart`, `main_patients_datasource.dart`, `local_patients_datasource.dart`: `watchPatients(query: '')` ordered by `updated_at` desc limit 50 where `deleted_at IS NULL`; `registerPatient` in one `writeTransaction` (next code, insert contact, `insertEvent(contact_created)`); and `lib/features/patients/data/repo/patients_repo_impl.dart` with `RepoExecutor`; register all in `services_locator.dart`; call `NumberingService.reconcile()` at startup
- [X] T053 [P] [US2] Create `lib/core/widgets/app_text_field.dart` (`AppTextField` kinds text, phone, number, multiline, search; label above, hint below, error replaces hint; phone and number are LTR with tabular digits; `onSubmitted` moves focus or submits), `lib/core/widgets/app_hint.dart` ("What is this?" popover on click and F1), `lib/core/widgets/app_shortcut.dart` (renders a key hint and registers the shortcut through `Shortcuts`/`Actions`)
- [X] T054 [P] [US2] Create `lib/core/widgets/app_side_sheet.dart` (widths 480/640, `gentle` motion, scrim, focus trap, Esc handling with a dirty check callback), `lib/core/widgets/app_dialog.dart` (confirm variant, max 560), `lib/core/widgets/app_toast.dart` (success/info/warning/error, bottom start, 4 s, optional action)
- [X] T055 [P] [US2] Create `lib/core/widgets/app_table.dart` (sticky header, row hover and selection, keyboard arrows and Enter, numeric columns end-aligned, one-time row highlight API), `lib/core/widgets/app_skeleton.dart` (shown only after 200 ms), `lib/core/widgets/app_error_state.dart` (plain sentence + retry), `lib/core/widgets/app_phone_text.dart`, `lib/core/widgets/app_date_text.dart`, and `lib/core/utils/app_format.dart` (dates, numbers, phone display; Western digits)
- [X] T056 [US2] Create `lib/features/patients/presentation/manager/watch_patients_cubit/` (cubit + states, subscribes to `WatchPatientsUsecase`, cancels in `close`) and `lib/features/patients/presentation/manager/patient_cubit/` (register action, ignores re-entry while loading)
- [X] T057 [US2] Create `lib/features/patients/presentation/widgets/register_patient_sheet.dart` (two fields, autofocus name, Enter/Tab flow, Save always enabled and explains what is missing, discard confirmation) and rebuild `lib/features/patients/presentation/patients_screen.dart` (page header with "New patient" + F2 hint, `AppTable` of recent patients: name, patient number, phone, age, last changed; states first load / empty / data / updating / error; highlight the new row; toast with "Open")
- [X] T058 [US2] Add routes `/patients` and `/patients/new` (opens the sheet; optional `name` or `phone` query pre-fills) in `lib/core/router/app_router.dart`, provide the cubits at the route, register the global F2 shortcut in `lib/features/shell/presentation/app_scaffold_shell.dart`; run quickstart Story 2 (including the kill-and-reopen step) and note the result in `specs/001-app-shell-patients/notes.md`

**Checkpoint**: patients can be registered offline with the keyboard and survive a restart.

---

## Phase 5: User Story 3 - Find a patient instantly (Priority: P1)

**Goal**: forgiving, ranked search by name, phone or number from the list and from Ctrl+K.

**Independent Test**: quickstart "Story 3 · find" (uses hand-registered patients until US6 adds
the sample-data tool; the 20,000-patient timing is re-run in Phase 10).

### Tests for User Story 3 (write first)

- [X] T059 [P] [US3] `test/core/utils/search_normalizer_test.dart`: case table — `أحمد`, `إحمد`, `آحمد`, `ٱحمد` → `احمد`; `فاطمة` → `فاطمه`; `مصطفى` → `مصطفي`; `مؤمن` → `مومن`; `رائد` → `رايد`; diacritics and tatweel removed; `  Ahmed   ALI ` → `ahmed ali`; `٠١٠` and `۰۱۰` → `010`
- [X] T060 [P] [US3] `test/features/patients/data/local_patients_datasource_search_test.dart` (real test database, 200 seeded rows): finds by partial Arabic name typed without hamza, by partial Latin name ignoring case, by any 4 digits of the phone typed in Arabic-Indic digits, by part of the code; order is starts-with, then word-starts-with, then contains, ties by `updated_at` desc; limit respected; `search_text` is rewritten on register
- [ ] T061 [P] [US3] `test/features/patients/presentation/watch_patients_cubit_search_test.dart`: typing three characters quickly triggers one subscription after 150 ms; results replace without emitting a loading state once data exists
- [X] T062 [P] [US3] `test/features/shell/search_overlay_test.dart` (widget): Ctrl+K opens the overlay from the patients screen; arrow down + Enter navigates to `/patients/<id>`; no match shows the "register" row which opens the sheet with the typed text; Esc closes

### Implementation for User Story 3

- [X] T063 [P] [US3] Create `lib/core/utils/search_normalizer.dart` (`SearchNormalizer.normalize(String)` with exactly the rules in `research.md` R4, and `buildSearchText({fullName, phoneE164, phoneNational, phone2…, code})`)
- [X] T064 [US3] Write `search_text` on every contact write in `lib/features/patients/data/models/patient_model.dart` / `local_patients_datasource.dart`, and add the ranked search query to `lib/features/patients/data/datasources/patients_sql.dart` (bound `LIKE` parameters: starts-with, word-starts-with, contains; `deleted_at IS NULL`; limit 50); make `WatchPatientsUsecase` normalise the query
- [X] T065 [US3] Add debounce (150 ms) and re-subscription to `lib/features/patients/presentation/manager/watch_patients_cubit/watch_patients_cubit.dart`; add the search field (kind `search`) to `lib/features/patients/presentation/patients_screen.dart` with the "no patient found" state offering "Register «text» as a new patient" (digits → phone, otherwise → name); strings `patients.search.placeholder|no_results|register_typed` in ar/en
- [X] T066 [US3] Create `lib/core/widgets/app_search_overlay.dart` (centred overlay, one field, up to 8 rows, action row, arrow keys, Enter, Esc) and `lib/features/shell/presentation/widgets/global_search.dart` using its own route-scoped `WatchPatientsCubit`; register Ctrl+K in `app_scaffold_shell.dart`; make the top-bar search field open it
- [X] T067 [US3] Add the minimal route `/patients/:id` in `lib/core/router/app_router.dart` showing name, number and phone through a temporary `lib/features/patients/presentation/patient_profile_screen.dart` (replaced in US5; unknown id → not-found); run quickstart Story 3 steps 2–6 and note results in `specs/001-app-shell-patients/notes.md`

**Checkpoint**: P1 stories complete — a usable register-and-find loop. **This is the first demo.**

---

## Phase 6: User Story 4 - A phone number that is already registered (Priority: P2)

**Goal**: "same person or family member?" instead of duplicates; families linked.

**Independent Test**: quickstart "Story 4 · shared phone".

### Tests for User Story 4 (write first)

- [X] T068 [P] [US4] `test/features/patients/data/local_patients_datasource_family_test.dart` (real test database): `findByPhone` returns all non-deleted patients on the number and honours `exceptPatientId`; registering with `familyOfPatientId` when nobody has a family creates one `family_id`, writes it to every existing patient on that phone and to the new one in the same transaction, and inserts `contact_updated` events with `{"reason": "family_link"}` for the existing ones; when a family already exists the new patient joins it and no existing row changes
- [X] T069 [P] [US4] `test/features/patients/presentation/shared_phone_flow_test.dart` (widget, real test database): typing an existing phone lists the people with "Same person" and "Family member"; "Same person" navigates to that profile and creates nothing; "Family member" saves a second patient with a new code; same phone + exactly the same name asks for one more confirmation

### Implementation for User Story 4

- [X] T070 [US4] Add `findByPhone` to `PatientsRepo`, `FindPatientsByPhoneUsecase` (parses raw input; invalid → empty list) in `lib/features/patients/domain/usecases/find_patients_by_phone_usecase.dart`, the query in `patients_sql.dart`, and implementations in the data source and repo; register in DI
- [X] T071 [US4] Implement the family link inside `registerPatient` in `lib/features/patients/data/datasources/local_patients_datasource.dart` exactly as `data-model.md` "Family link" states, all in one transaction
- [X] T072 [US4] Create `lib/features/patients/presentation/manager/phone_matches_cubit/` (looks up matches 300 ms after the phone field settles) and `lib/features/patients/presentation/widgets/phone_matches_panel.dart` (people as `AppListTile` with name and number, "Same person" on each, one "Family member" action, plain question text); add `lib/core/widgets/app_list_tile.dart` and `lib/core/widgets/app_avatar.dart` (initials on a tint derived from the name), `lib/core/widgets/app_banner.dart`
- [X] T073 [US4] Integrate the panel into `register_patient_sheet.dart`: Save is replaced by the two choices while matches exist; same-name confirmation through `AppDialog`; strings `patients.same_phone.question|same_person|family_member|same_name_confirm_title|same_name_confirm_body` in ar/en and the glossary; run quickstart Story 4 steps 1, 2 and 4

**Checkpoint**: a shared number never produces a duplicate patient.

---

## Phase 7: User Story 5 - Open and correct a patient's basic details (Priority: P2)

**Goal**: a real profile with details, family and history, and an edit sheet.

**Independent Test**: quickstart "Story 5 · profile" and Story 4 step 3.

### Tests for User Story 5 (write first)

- [X] T074 [P] [US5] `test/core/utils/age_util_test.dart`: age N on a fixed clock → 1 July of (year − N); `ageFrom` is correct before and after the birthday; ages 0 and 120 accepted, −1 and 121 rejected
- [ ] T075 [P] [US5] `test/features/patients/domain/update_patient_usecase_test.dart`: every rule in `data-model.md` "Validation rules" (second phone valid and "must differ from `phone_e164`"; birth date "not in the future; not more than 120 years ago"; age "whole number 0 to 120"; area up to 80; notes up to 2,000); both birth date and age set → validation failure
- [X] T076 [P] [US5] `test/features/patients/data/local_patients_datasource_update_test.dart` (real test database): update changes only the given columns, never `code`, `created_at`, `created_by`; inserts exactly one `contact_updated` event whose `data.changes` lists only changed columns with `from` and `to` and never `search_text`/`updated_at`; no event and no write when nothing changed; `watchPatient` emits the new value; `watchPatientHistory` newest first
- [X] T077 [P] [US5] `test/features/patients/presentation/profile_flow_test.dart` (widget, real test database): open from the list; Edit; add second phone, gender, age 34, area; correct the name; save; profile, list and search show the new values; age shows with the "approximate" tag; the number has no edit control; changing the phone to an existing one shows the same-person / family-member panel; unknown id shows not-found

### Implementation for User Story 5

- [X] T078 [P] [US5] Create `lib/core/utils/age_util.dart` (`birthDateFromAge`, `ageFrom` using `ClockService`), `lib/features/patients/domain/params/update_patient_params.dart`, `lib/features/patients/domain/entities/patient_history_entry_entity.dart`, and extend `patient_validators.dart` with the remaining rules and keys
- [X] T079 [US5] Add `watchPatient`, `watchFamilyMembers`, `watchPatientHistory`, `updatePatient` to `PatientsRepo`; create use cases `watch_patient_usecase.dart`, `watch_family_members_usecase.dart`, `watch_patient_history_usecase.dart`, `update_patient_usecase.dart` in `lib/features/patients/domain/usecases/`
- [X] T080 [US5] Implement them in `patients_sql.dart`, `local_patients_datasource.dart` (update in one transaction: diff against the current row, write changes, rewrite `search_text`, family link when `familyOfPatientId` is set, one `contact_updated` event) and `patients_repo_impl.dart`; add `lib/features/patients/data/models/patient_history_entry_model.dart`; register in DI
- [X] T081 [P] [US5] Create `lib/core/widgets/app_segmented.dart`, `lib/core/widgets/app_date_field.dart` (typed entry plus picker, LTR digits), `lib/core/widgets/app_card.dart` and `lib/core/widgets/app_section.dart`
- [X] T082 [US5] Create cubits `lib/features/patients/presentation/manager/watch_patient_cubit/`, `watch_family_cubit/`, `watch_history_cubit/` and extend `patient_cubit` with `update`
- [X] T083 [US5] Replace `lib/features/patients/presentation/patient_profile_screen.dart`: header (avatar, name, patient number with copy, age and gender, phone), sections Details / Family / History from `contracts/ui-contract.md`, one primary action "Edit"; create `widgets/patient_details_section.dart`, `widgets/patient_family_section.dart`, `widgets/patient_history_section.dart`
- [X] T084 [US5] Create `lib/features/patients/presentation/widgets/edit_patient_sheet.dart` (640; name, phone, second phone, gender segmented with "not set", a birth date / age toggle, area, notes; same validation behaviour and phone-matches panel as registration; code shown read-only); strings `patients.profile.*`, `patients.edit.*`, `patients.history.registered|details_changed|family_linked`, `patients.age_years` with plural forms, `patients.approximate` in ar/en and the glossary; run quickstart Story 5 and Story 4 step 3

**Checkpoint**: the whole patient loop works: register, find, open, correct.

---

## Phase 8: User Story 6 - See every building block of the design (Priority: P3)

**Goal**: a running gallery of every shared component, reachable only with dev tools.

**Independent Test**: quickstart "Story 6 · gallery".

### Tests for User Story 6 (write first)

- [ ] T085 [P] [US6] `test/features/dev_gallery/gallery_access_test.dart`: with dev tools off, `/dev/gallery` resolves to not-found and the rail has no gallery entry; with dev tools on, the gallery opens and its language and appearance switches change the whole page
- [ ] T086 [P] [US6] Complete `test/goldens/core_components_test.dart`: goldens in light/dark × ar/en for `AppTextField` (default, focused, error, disabled; phone kind), `AppSegmented`, `AppDateField`, `AppTable` (rows, hover, selected, empty), `AppListTile` + `AppAvatar`, `AppCard`, `AppSection`, `AppDialog`, `AppSideSheet`, `AppToast` (4 tones), `AppBanner` (3 tones), `AppSkeleton`, `AppErrorState`, `AppHint`, `AppShortcut`, `AppSearchOverlay`, `AppRail`, `AppTopBar`
- [ ] T087 [P] [US6] `test/features/dev_gallery/sample_data_test.dart` (real test database): `loadSamplePatients(count: 500)` inserts 500 rows with code prefix `SMP-` and `source = import`, valid `search_text`, mixed Arabic and Latin names; `clearSamplePatients` removes only those rows and leaves a hand-registered patient untouched

### Implementation for User Story 6

- [ ] T088 [P] [US6] Create `lib/core/utils/dev_tools.dart` (`DevTools.enabled` = `kDebugMode || bool.fromEnvironment('SYNAPSE_DEV_TOOLS')`) and guard the `/dev/gallery` route and rail entry with it in `app_router.dart` and `app_rail.dart`
- [ ] T089 [US6] Create `lib/features/dev_gallery/presentation/gallery_screen.dart` with a fixed bar (language, appearance) and one file per section under `lib/features/dev_gallery/presentation/sections/` (colours, type, spacing_radius, buttons, inputs, selection, chips, cards, table, list_rows, dialogs_sheets, toasts_banners, states, shortcuts), each showing every component of `contracts/ui-contract.md` in each state; `lib/core/strings/gallery_strings.dart` in ar/en
- [ ] T090 [US6] Create sample data through all layers: `lib/features/dev_gallery/domain/` (`SampleDataRepo`, `LoadSamplePatientsUsecase`, `ClearSamplePatientsUsecase`), `lib/features/dev_gallery/data/` (generator from built-in Arabic and Latin name lists, batched inserts of 500 per transaction through `AppDatabase`), a `sample_data_cubit`, and a Tools section in the gallery with "Load 20,000 sample patients" and "Clear sample patients" showing progress; run quickstart Story 6

**Checkpoint**: the owner can review the whole design system running, in a review build.

---

## Phase 9: User Story 7 - Proof that the foundations hold on Windows (Priority: P3)

**Goal**: evidence for encryption, the Windows notification and the automatic build.

**Independent Test**: quickstart "Story 7 · foundations on Windows".

### Tests for User Story 7 (write first)

- [ ] T091 [P] [US7] `test/core/db/encryption_test.dart`: after inserting a patient named `ZZTESTNAME` and closing the database, the raw file bytes do not contain `ZZTESTNAME` nor the SQLite header `SQLite format 3`; reopening with the same key reads the row; reopening with a different key or with the key removed maps to `StorageLockedFailure` and leaves the file bytes unchanged
- [ ] T092 [P] [US7] `test/core/alerts/alerts_cubit_test.dart`: `raiseAlert` adds to the list and calls `AlertsService.show` once; `markAllRead` clears the unread count; a failing `AlertsService` still adds the alert to the list

### Implementation for User Story 7

- [ ] T093 [US7] Create `lib/features/shell/presentation/storage_locked_screen.dart` (blocking, plain words, no data shown, no "reset" action) and show it from `lib/main.dart` / `lib/app.dart` when opening the database returns `StorageLockedFailure`; strings in `error_strings.dart`
- [ ] T094 [US7] Create alerts through all layers: `lib/core/alerts/domain/` (`AlertEntity`, `AlertsRepo`, `WatchAlertsUsecase`, `RaiseAlertUsecase`, `MarkAlertsReadUsecase`), `lib/core/alerts/data/` (in-memory repo, `AlertsService` interface, `LocalNotificationsAlertsService` on `flutter_local_notifications` with Windows initialisation, no-op on unsupported platforms), `lib/core/alerts/manager/alerts_cubit.dart`; provide `AlertsCubit` in `app_providers.dart`; replace the bell placeholder in `app_top_bar.dart` with a count badge and a popover list
- [ ] T095 [US7] Add "Send a test alert" to the gallery Tools section (raises the alert after 3 seconds so the window can be minimised); strings in ar/en
- [ ] T096 [US7] Push, download `SYNAPSE-windows-review` and `SYNAPSE-windows`, and run quickstart Story 7 on a Windows PC: record in `specs/001-app-shell-patients/notes.md` for each of encryption, reopen, notification, and clean-PC launch either "passed" with date and build number or the exact failure; a failure of encryption stops the slice and is raised to the owner (research R3); a failure of the toast is added to `docs/backlog.md` (research R9). **This task needs a person with a Windows PC.**

**Checkpoint**: the risky foundations are proven or explicitly escalated.

---

## Phase 10: Polish & Cross-Cutting Concerns

**Purpose**: acceptance of the slice as a whole.

- [ ] T097 Measure with 20,000 sample patients and record in `specs/001-app-shell-patients/notes.md`: time from last key press to results (target 0.3 s), time from Save to visible row (target 0.1 s), cold start (target 3 s); if search misses the target, add an index or a prefix path in `patients_sql.dart` and re-measure
- [ ] T098 [P] Add `test/features/patients/presentation/keyboard_only_test.dart`: register, search, open, edit and save a patient using only key events (SC-008)
- [ ] T099 [P] Add `test/features/patients/data/numbering_stress_test.dart`: 1,000 rapid registrations give 1,000 distinct codes (SC-009)
- [ ] T100 Walk the screen checklist in `docs/DESIGN_SYSTEM.md` §13 for Patients, register sheet, profile, edit sheet, search overlay and coming-soon in ar/en × light/dark at 1366, 1024 and 800 wide; fix what fails; record the result per screen in `specs/001-app-shell-patients/notes.md`
- [ ] T101 [P] Review `docs/glossary.md` so every label used in this slice has its approved Arabic and English term, and remove unused keys from `ar.json`, `en.json` and the `*Strings` classes
- [ ] T102 [P] Update docs for what was learned: `docs/ARCHITECTURE.md` (any convention that changed in practice, the real `AppDatabase` API), `docs/DESIGN_SYSTEM.md` (any token or component added or adjusted), `docs/SUPABASE.md` slice log (confirm "no Supabase work" and what slice 002 inherits), `docs/backlog.md` (ideas deferred during the slice)
- [ ] T103 Run every automated check and the full `quickstart.md` once more end to end; confirm CI is green with both artifacts
- [ ] T104 Acceptance with people (owner): first-use test with five people (SC-002: at least 4 of 5 register and find a patient unaided; SC-001: under 20 seconds) and the owner's review of the gallery (SC-012); record results in `specs/001-app-shell-patients/notes.md`. **This task needs the owner.**

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: no dependencies.
- **Foundational (Phase 2)**: needs Setup. Blocks every story.
- **US1 (Phase 3)**: needs Foundational.
- **US2 (Phase 4)**: needs US1 (the frame and tokens host the screen).
- **US3 (Phase 5)**: needs US2 (patients must exist; reuses the list cubit and table).
- **US4 (Phase 6)**: needs US2. Independent of US3 (its "Same person" navigation uses the route from T067; if US3 is skipped, do T067 first).
- **US5 (Phase 7)**: needs US2 and T067. Uses the phone-matches panel from US4 for the phone-change case; if US4 is not done, that one scenario waits.
- **US6 (Phase 8)**: needs US1; the gallery is complete only after US5 has created the last components.
- **US7 (Phase 9)**: needs Foundational and US1 (top bar) and the gallery Tools section from US6 for the test alert.
- **Polish (Phase 10)**: needs all stories.

### Story completion order

```text
Setup → Foundational → US1 → US2 → US3 ─┬→ US4 → US5 → US6 → US7 → Polish
                                         └ first demo (MVP of the slice)
```

### Within each story

Tests first (they fail), then domain → data → DI → components → cubits → screens → route, then the
story's quickstart check with the app running.

### Parallel Opportunities

- Phase 1: T003, T004, T005, T006 together after T002.
- Phase 2: T010, T011, T013, T014, T015, T020, T021 together; then T012, T016 → T017 → T018 → T019.
- US1: tests T022–T025 together; T026, T027, T028, T030, T031, T032 together; then T029, T033 → T034 → T035 → T036 → T037.
- US2: tests T038–T044 together; T046, T047, T048, T049 together; T053, T054, T055 together (three different component files) while T050 → T051 → T052 proceed.
- US3: tests T059–T062 together; T063 alone, then T064 → T065 → T066 → T067.
- US4: T068, T069 together.
- US5: tests T074–T077 together; T078 and T081 together.
- US6: T085, T086, T087, T088 together.
- US7: T091, T092 together.
- Polish: T098, T099, T101, T102 together.

## Parallel Example: User Story 2

```text
# Tests first, together:
T038 phone_util_test · T039 patient_validators_test · T040 numbering_service_test ·
T041 datasource_register_test · T042 repo and use-case tests · T043 cubit tests · T044 register_flow_test

# Then, together:
T046 phone_util.dart · T047 numbering_service.dart · T048 entities and params · T049 validators and strings
T053 text field, hint, shortcut · T054 side sheet, dialog, toast · T055 table, skeleton, error state, formats
```

## Implementation Strategy

### MVP first

1. Phase 1 and Phase 2.
2. US1 → run the app: the designed frame. **Show the owner.**
3. US2 → run the app: register patients. **Show the owner.**
4. US3 → run the app: find patients. **First demo of the slice.**

### Incremental delivery

5. US4 → shared phone. 6. US5 → profile. 7. US6 → gallery review by the owner. 8. US7 → Windows
proof. 9. Polish and acceptance.

Each step leaves `main` building and launching on Windows. Stop after any story if priorities
change; what exists is usable.

## Notes

- 104 tasks: Setup 9, Foundational 12, US1 16, US2 21, US3 9, US4 6, US5 11, US6 6, US7 6, Polish 8.
- T096 and T104 need a person (a Windows PC and the owner). Everything else can be done by an agent.
- Constraints quoted from `data-model.md` in task text are binding; do not relax them at
  implementation time.
- No task creates anything under `supabase/` or `powersync/`.
