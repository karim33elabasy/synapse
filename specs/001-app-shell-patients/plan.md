# Implementation Plan: App Shell and Patients on This Device

**Branch**: `claude/stoic-gates-nedwap` (spec directory `001-app-shell-patients`) | **Date**: 2026-11-11 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/001-app-shell-patients/spec.md`

## Summary

The first runnable slice of SYNAPSE: a designed, bilingual application frame on Windows and tablet,
and the patient loop on the device alone — quick register, shared-phone guidance, instant search,
basic profile and edit — with an encrypted local database, an append-only history, a component
gallery, and proof of the Windows foundations.

Technical approach: one Flutter codebase using feature-first clean architecture with `flutter_bloc`,
`get_it` and `dartz`. Data lives in an encrypted PowerSync SQLite database that is opened but not
connected; lists are live queries. Search uses a stored normalised column. The design system is
implemented as theme tokens plus `App*` components, shown in a gallery and guarded by a rules
script, a translations test and golden tests. A GitHub Actions workflow analyses, tests and builds
Windows artifacts on every push. Decisions and their evidence are in [research.md](research.md).

## Technical Context

**Language/Version**: Dart 3.13 on Flutter stable 3.47 (pubspec `sdk: ^3.12.0`)

**Primary Dependencies**: `flutter_bloc`, `get_it`, `dartz`, `equatable`, `go_router`, `powersync`
2.6 (local database with built-in encryption), `flutter_secure_storage`, `easy_localization`,
`intl`, `flutter_local_notifications`, `phosphor_flutter`, `phone_numbers_parser`, `uuid`,
`logging`, `path_provider` (research R15)

**Storage**: encrypted SQLite file on the device through PowerSync, not connected to any server.
Tables: `contacts`, `events` (will sync from slice 002), `local_counters`, `device_settings`
(device only). See [data-model.md](data-model.md). No Supabase in this slice.

**Testing**: `flutter_test`, `mocktail`, `bloc_test`; data-source tests against a real in-memory
database; golden tests (Linux CI only); `tool/check_ui_rules.dart`; translations key test

**Target Platform**: Windows 10/11 desktop first; tablet layout from 600 px wide (Windows or Android
tablet). Phone layouts out of scope. The cloud development session runs analysis and tests on
Linux; Windows builds come from GitHub Actions.

**Project Type**: desktop app (Flutter, single project at the repository root)

**Performance Goals**: ready within 3 s of launch; a local save shows within 100 ms; search results
within 300 ms of the last key press with 20,000 patients; 60 fps while scrolling the list

**Constraints**: fully offline; no patient data in logs or routes; data unreadable outside the app;
Arabic (default, right-to-left) and English; light and dark; fits 1366 × 768; minimum window
600 × 640; keyboard-only operation

**Scale/Scope**: up to 20,000 patients on one device; 5 screens (Patients, register sheet, profile
with edit sheet, search overlay, coming soon) plus the gallery; about 28 shared components

**Unknowns**: none blocking. Two items are verified by building, not by reading: the exact
`EncryptionOptions` arguments (research R3) and the Windows toast (research R9). Both are the
subject of User Story 7.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

Checked against `.specify/memory/constitution.md` v1.2.0.

| # | Principle | Result | How this plan meets it |
| --- | --- | --- | --- |
| I | Runnable vertical slices | Pass | Seven user stories, each ends in something to open; the implementation order below builds the frame thin, then one story at a time through all layers |
| II | Offline-first | Pass | Local database only; live queries; ids and patient numbers made on the device; no delete; offline test = quickstart with the network off (no server exists to reconnect to until slice 002) |
| III | Money is append-only | Not applicable | No money in this slice |
| IV | The database is the authority | Pass, partly deferred | No server yet, so RLS and server checks start in slice 002. `org_id` and all stamps are written now through the temporary identity. Encryption and the Windows notification are proven here, as the principle requires |
| V | Nothing is lost | Pass | Every create and edit inserts an `events` row in the same transaction; no hard delete |
| VI | Reception UX contract | Pass | Two-field registration, plain words from the glossary, F2 and Ctrl+K, Save that explains what is missing; first-use test in the quickstart |
| VII | Arabic and English | Pass | `easy_localization` JSON, `<Feature>Strings`, translations key test, directional layout only |
| VIII | Feature-first clean architecture | Pass | Structure below; one use case per action; cubits on watch use cases; DI by abstract type |
| IX | Generic core | Pass | Patients are stored in `contacts`; "patient" exists only in feature code and labels |
| X | Tests are part of the slice | Pass | Tests listed per story below; no pgTAP because there is no SQL on a server yet |
| XI | Scope discipline | Pass | Out-of-scope list in the spec; four packages beyond the table are justified in research R15 |
| XII | Phase 2 guard rails | Not applicable | |
| XIII | Premium, consistent design | Pass | Tokens and `App*` components first, gallery, goldens in four combinations, rules script in CI, screen checklist at acceptance |

Gate result: **pass**. No violations to justify. Re-checked after Phase 1 design: unchanged.

Notes on the deferred part of IV: nothing in this slice weakens a later server check. The placeholder
identity is behind `CurrentIdentity`, and data made before sign-in is cleared at the first sign-in
(research R2).

## Project Structure

### Documentation (this feature)

```text
specs/001-app-shell-patients/
├── plan.md              # This file
├── research.md          # Phase 0: decisions and evidence
├── data-model.md        # Phase 1: tables, entities, validation
├── quickstart.md        # Phase 1: how to run and validate
├── contracts/
│   ├── ui-contract.md       # routes, shortcuts, screens, components
│   └── domain-contract.md   # repositories, use cases, services, failures
├── checklists/requirements.md
└── tasks.md             # Created by /speckit-tasks
```

### Source Code (repository root)

```text
lib/
├── main.dart                       # bootstrap: locale, DI, database, runApp
├── app.dart                        # MaterialApp.router, themes, localization
├── app_providers.dart              # ThemeCubit, AlertsCubit, SyncStatusCubit
├── core/
│   ├── auth/                       # CurrentIdentity, temporary_identity.dart
│   ├── db/                         # AppDatabase, tables.dart, cols/, schema.dart, write stamps
│   ├── failure/                    # Failure types, FailureMapper, RepoExecutor
│   ├── router/                     # AppRouter, AppRoutes, shell route
│   ├── settings/                   # DeviceSettings: domain / data / manager (theme mode)
│   ├── alerts/                     # Alerts: domain / data / manager, AlertsService
│   ├── strings/                    # ShellStrings, PatientsStrings, CommonStrings, ErrorStrings, GalleryStrings
│   ├── theme/                      # app_colors, app_typography, app_sizes, app_motion, app_shadows, app_theme
│   ├── usecases/                   # MainUsecase, StreamUsecase, NoParams
│   ├── utils/                      # services_locator, ClockService, NumberingService, SecureStore,
│   │                               # SearchNormalizer, PhoneUtil, AgeUtil, AppFormat, dev_tools.dart
│   └── widgets/                    # App* components (ui-contract.md)
└── features/
    ├── shell/presentation/         # AppScaffoldShell, rail, top bar, search overlay, coming-soon screen
    ├── patients/
    │   ├── domain/                 # entities, params, repo, usecases, validators
    │   ├── data/                   # models, datasources (+ patients_sql.dart), repo impl
    │   └── presentation/           # patients_screen, patient_profile_screen, manager/, widgets/
    └── dev_gallery/
        ├── domain/  data/          # sample data repo and use cases
        └── presentation/           # gallery_screen, sections/

assets/
├── translations/ar.json, en.json
└── fonts/                          # IBM Plex Sans, IBM Plex Sans Arabic (+ OFL licence)

test/
├── core/                           # normalizer, phone, age, numbering, failure mapper, strings, db
├── features/patients/              # domain, data (in-memory database), presentation (cubits, widgets)
├── features/shell/                 # shell widget tests
└── goldens/                        # core components: light/dark × ar/en

tool/check_ui_rules.dart
.github/workflows/build.yml         # analyze, rules, test; Windows clinic and review artifacts
windows/runner/                     # opening size 1366 × 768, minimum 600 × 640
docs/glossary.md                    # approved words used in this slice
```

**Structure Decision**: single Flutter project at the repository root, feature-first with three
layers per feature, as fixed by the constitution and `docs/ARCHITECTURE.md` §2. Two deliberate
placements: the frame is a feature (`shell`) with presentation only, and device settings and alerts
live under `core/` with their own small domain/data/manager folders because every feature uses
them. No `supabase/` or `powersync/` folder is created in this slice.

## Implementation order (vertical, one story at a time)

`/speckit-tasks` turns this into tasks grouped by user story. Each step ends with the app running.

| Step | Story | Built through all layers | Tests added | You can see |
| --- | --- | --- | --- | --- |
| 0 | Setup | Packages, lints, fonts, CI workflow (analyze, test, Windows build), `tool/check_ui_rules.dart`, DI skeleton | Workflow green | A Windows artifact that opens an empty window |
| 1 | US1 frame | Tokens and themes; the components the frame needs (button, icon button, chip, rail, top bar, page header, empty state); router and shell; language and appearance switches; translations; encrypted database open with `device_settings`; window sizes | Translations test; theme cubit; shell widget test at three widths, RTL and LTR; goldens for these components | The designed frame in both languages and both appearances |
| 2 | US2 register | `contacts`, `events`, `local_counters`; identity and stamps; numbering; phone parsing; validators; register use case, repo, data source; text field, side sheet, toast, table, skeleton, error state; Patients screen with the recent list; F2 | Validators, phone, numbering (including recovery), data source against a real database, repo failures, cubits, register widget flow, double-submit | Register patients offline; they survive restart |
| 3 | US3 find | `search_text` and normaliser; ranked watch query; search field with debounce; five list states; search overlay and Ctrl+K; arrow keys; "register what I typed" | Normaliser case table (Arabic variants, digits); ranking; cubit resubscribe; overlay keyboard test | Instant, forgiving search |
| 4 | US4 shared phone | `findByPhone`; family link transaction; same-person / family-member choice in the sheet; same-name confirmation | Family link cases (none, existing family, several people); widget flow for both choices | No duplicates for a shared number |
| 5 | US5 profile | Watch patient, family and history; update use case with age handling; profile screen and edit sheet; segmented control, date field, section, list row, avatar, dialog | Age and date rules; update writes one event with only changed fields; phone change re-check; profile widget test | Open, complete and correct a patient |
| 6 | US6 gallery | Gallery screen with every component and state; dev-tools switch; sample data load and clear | Gallery reachable only with dev tools; remaining goldens | The whole design system running |
| 7 | US7 foundations | Encryption check and locked-storage screen; alerts list, bell and Windows toast; review and clinic artifacts in CI | Storage-locked failure path; alerts cubit; results of the manual Windows checks recorded | Evidence that the foundations hold |
| 8 | Acceptance | Screen checklist for every screen in four combinations; performance with 20,000 patients; glossary; docs updated | Full suite green | The slice demo |

Components are created in the step that first needs them and added to the gallery in that same
step; step 6 completes the gallery rather than starting it.

## Risks specific to this slice

| Risk | Handling |
| --- | --- |
| PowerSync encryption does not work on Windows | Proven in step 7 on a real build; fallback options in research R3; raised before slice 002 |
| The Windows toast fails | In-app list still works; logged in the backlog (research R9) |
| PowerSync 2.x needs native build hooks the CI image lacks | Step 0 builds a Windows artifact before any feature work, so it surfaces on day one |
| Golden tests flicker between machines | Compared on Linux CI only, with bundled fonts (research R13) |
| The design drifts from the design system | Rules script and goldens in CI; gallery review by the owner at step 6 |
| Search too slow at 20,000 | Measured at step 3 with sample data; the stored column allows an index-free scan of short rows; fall back to a prefix index if needed |

## Documentation updated with this plan

- `docs/Master Plan.md` §6.3: `contacts.search_text` and `contacts.birth_date_is_estimate` added;
  §11 package list gains `phone_numbers_parser`, `uuid`, `logging`, `path_provider`.
- `docs/SUPABASE.md` slice 001 note: local data made before sign-in is cleared at the first sign-in
  in slice 002, not rewritten.
- `docs/glossary.md` is created during implementation (step 8), not by this plan.

## Complexity Tracking

No constitution violations. Nothing to justify.
