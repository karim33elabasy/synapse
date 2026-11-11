# Research: App Shell and Patients on This Device

**Date**: 2026-11-11 · **Spec**: [spec.md](spec.md) · **Plan**: [plan.md](plan.md)

Each entry is a decision the plan depends on. "Checked" says what the decision rests on;
"To prove" says what the implementation must still demonstrate.

## R1. Toolchain

- **Decision**: Flutter stable 3.47.x with Dart 3.13.x. The pubspec keeps `sdk: ^3.12.0`.
- **Checked**: the stable channel on 2026-11-11 is Flutter 3.47.9 / Dart 3.13.7, and the SDK archive
  can be downloaded in the cloud session, so `flutter analyze` and `flutter test` can run there.
  A Windows build cannot run in the cloud session (Linux); it runs in GitHub Actions.
- **Alternatives**: pinning an exact Flutter version with FVM. Rejected for now: one developer, CI
  uses `channel: stable`; pin when the first clinic build ships.

## R2. Local database without a server

- **Decision**: use the `powersync` package (2.6.x) as the local database from this slice, opened
  but never connected. Tables that will sync later (`contacts`, `events`) are declared as normal
  PowerSync tables with the server's column names; device-only tables (`local_counters`,
  `device_settings`) are declared local-only.
- **Rationale**: slice 002 then only adds a connector; no query, model or screen changes. PowerSync
  works fully offline when `connect()` is never called.
- **Consequence**: writes accumulate in PowerSync's upload queue. Data created before sign-in is
  test data (spec, Assumptions), so slice 002 clears the local database at the first sign-in
  instead of rewriting placeholder ids. `docs/SUPABASE.md` is updated to say so.
- **Alternatives**: plain `sqlite3`/`sqflite` now and PowerSync in 002 (rejected: rewrites the data
  layer and proves nothing about PowerSync on Windows); local-only tables now, converted to synced
  later (rejected: needs a data copy step for no benefit).

## R3. Encryption of the local database

- **Decision**: open the database with PowerSync's built-in encryption (`EncryptionOptions`), with
  a random 256-bit key created on first launch and kept in the Windows credential store through
  `flutter_secure_storage`.
- **Checked**: the `powersync` changelog states that 2.x "adds encryption support to the powersync
  package (see the EncryptionOptions class)" and that `powersync_sqlcipher` was removed and is
  marked discontinued on pub.dev; `powersync` depends on `sqlcipher_flutter_libs`.
  `flutter_secure_storage` 11.2 lists Windows support.
- **To prove (User Story 7)**: a Windows build opens, writes and reopens the encrypted file, and
  the file shows no readable patient text. The exact constructor arguments are read from the
  package API reference at implementation time; they were not available offline.
- **Failure rule**: if the database file exists but the key is missing or wrong, the app shows a
  blocking plain-language screen and never recreates or overwrites the file.
- **Fallback if the proof fails on Windows**: stop and raise it before slice 002 (constitution IV).
  Options then: field-level encryption of name and phone, or requiring BitLocker on clinic PCs.

## R4. Search that tolerates Arabic spelling

- **Decision**: store one normalised column `search_text` on each patient row and search it with a
  single `LIKE '%term%'`. `search_text` = normalised full name + space + digits of both phones (in
  national and international form) + space + patient number in lower case.
- **Normalisation (one pure function, used for writing and for the typed query)**: lower-case;
  trim and collapse spaces; remove Arabic diacritics and tatweel; `أ إ آ ٱ → ا`; `ة → ه`; `ى → ي`;
  `ؤ → و`; `ئ → ي`; Arabic-Indic and Persian digits → Western digits.
- **Ranking**: rows whose `search_text` starts with the term first, then rows where a word starts
  with the term, then other matches; ties by most recently changed. Limit 50.
- **Rationale**: PowerSync 2.x no longer allows user-defined SQL functions written in Dart, so
  normalisation cannot happen inside the query. A stored column keeps the query trivial, works the
  same on every device after sync, and a scan of 20,000 short rows is a few milliseconds.
- **Schema impact**: `contacts.search_text` is added to Master Plan §6.3. Any writer of contacts
  (app, import tool) must fill it.
- **Alternatives**: FTS5 (rejected: no infix match for phone fragments, and tokenising Arabic needs
  the same normalisation anyway); filtering in Dart (rejected: loads every row on each key press).
- **To prove**: SC-003, 0.3 s with 20,000 patients, measured with the sample-data action.

## R5. Phone numbers

- **Decision**: `phone_numbers_parser` (pure Dart) to validate and convert input to E.164, with
  Egypt as the default region. Display uses the national format for Egyptian numbers and the
  international format otherwise, always left-to-right.
- **Reason for the new package (constitution VIII)**: correct validation and formatting for every
  country needs maintained metadata; hand-written rules would cover Egyptian mobiles only and
  would be wrong for Gulf numbers, the second market.
- **Alternatives**: `libphonenumber` platform plugins (rejected: native code, weaker on Windows);
  hand-written Egypt-only rules (rejected above).

## R6. Patient numbers

- **Decision**: `<branch code>-<device code>-<6-digit serial>`, for example `LOC-A-000001` in this
  slice (temporary branch `LOC`, temporary device `A`). The serial lives in the local-only table
  `local_counters` and is read, incremented and written in the same transaction as the patient row.
- **Safety**: on app start the counter is raised to the highest serial already present in
  `contacts` for this prefix, so a lost counter can never reissue a number.
- **Alternatives**: random short codes (rejected: receptionists read numbers aloud; serials are
  easier); server-issued numbers (rejected: must work offline).

## R7. Remembering language and appearance

- **Decision**: language is saved by `easy_localization` itself (its built-in saved locale);
  appearance is saved in the local-only table `device_settings`.
- **Rationale**: no extra package. The database opens before the first frame, so there is no flash
  of the wrong theme.

## R8. Window size, shortcuts and navigation

- **Decision**: minimum window size (600 × 640) and opening size (1366 × 768) are set in the
  Windows runner (`windows/runner`), as DentFlow does, with no package. Shortcuts use Flutter's
  `Shortcuts`/`Actions` behind `AppShortcut`. Navigation uses `go_router` with one shell route.
- **Checked**: `window_manager` 0.6.0 requires Dart 3.13 and adds a dependency for something the
  runner does in a few lines.

## R9. Alerts and the Windows notification

- **Decision**: `AlertsService` keeps an in-app list and, on Windows, raises a toast through
  `flutter_local_notifications`. In this slice the only alert is the test alert in the gallery.
- **Checked**: `flutter_local_notifications` 23.x lists Windows; its Windows part allows `xml`
  below 8 and `pdf` 3.13 needs `xml` 7.x, so the conflict DentFlow hit no longer exists on paper.
  `pdf` is not added in this slice.
- **To prove (User Story 7)**: the toast appears from a real Windows build. If it does not, the
  in-app list still satisfies the constitution (the toast is optional) and the failure is logged in
  the backlog.

## R10. Fonts and icons

- **Decision**: bundle IBM Plex Sans and IBM Plex Sans Arabic (weights 400, 500, 600) as assets
  with their OFL licence file; icons from `phosphor_flutter` through an `AppIcons` class.
- **Rationale**: design system §3 and §7; nothing is fetched at runtime.

## R11. The gallery and "test builds"

- **Decision**: the gallery route and the sample-data action exist only when the build is a debug
  build or is compiled with `--dart-define=SYNAPSE_DEV_TOOLS=true`. The CI Windows artifact is built
  twice: a clinic build without the flag and a review build with it.
- **Rationale**: the owner must be able to open the gallery in a downloaded build (SC-012) while a
  clinic build cannot reach it (User Story 6, scenario 3).

## R12. Enforcing the design rules

- **Decision**: `tool/check_ui_rules.dart` scans `lib/features` and fails on `Color(0x`, `Colors.`,
  `TextStyle(`, `EdgeInsets.only(left:`/`right:`, `Alignment.centerLeft/Right`, and string literals
  passed to `Text(`. A translations test fails when `ar.json` and `en.json` differ in keys or a
  `<Feature>Strings` constant has no entry. Both run in CI.
- **Alternatives**: `custom_lint` rules (rejected for now: more setup than a 60-line script).

## R13. Golden tests

- **Decision**: goldens for the core components in light/dark × Arabic/English, generated and
  compared on the Linux CI runner only, with the bundled fonts loaded in the test setup.
- **Rationale**: font rendering differs between operating systems; one reference platform avoids
  false failures.

## R14. Logging

- **Decision**: `package:logging` with a printer that is active in debug builds only. No remote
  error reporting in this slice; Sentry joins with slice 002 when there is a network path. Log
  lines carry ids only (FR-039), enforced by a unit test on `FailureMapper`.

## R15. Packages added in this slice

`flutter_bloc`, `get_it`, `dartz`, `equatable`, `go_router`, `powersync`, `flutter_secure_storage`,
`easy_localization`, `intl`, `flutter_local_notifications`, `phosphor_flutter`, `uuid`, `logging`,
`path_provider`, `phone_numbers_parser`; dev: `mocktail`, `bloc_test`.

Not in the constitution's table and therefore justified here: `phone_numbers_parser` (R5), `uuid`
(row ids made on the device), `logging` (ARCHITECTURE §12), `path_provider` (location of the
database file). `cupertino_icons` is removed.
