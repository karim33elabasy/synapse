# Slice 001 · implementation notes

Running record of what was verified, measured and learned while building the slice.

## Toolchain (T001)

- Flutter 3.47.9 (stable), Dart 3.13.7, installed in the cloud session on Linux.
- Analysis and tests run in the cloud session. Windows builds run only in GitHub Actions.

## Findings during setup and foundation

| Finding | What was done |
| --- | --- |
| `phosphor_flutter` 2.1.0 does not compile with Flutter 3.47 (`IconData` is now final) | Replaced by `lucide_icons_flutter` behind `AppIcons`; design system, architecture guide, master plan and constitution table updated |
| PowerSync 2.6 encryption needs SQLite3MultipleCiphers selected in `pubspec.yaml` (`hooks.user_defines.sqlite3.source: sqlite3mc`) | Added. The encrypted database opens, writes and reads in tests on Linux. Windows proof is still T096 |
| IBM Plex is published on npm only as WOFF | Converted to TTF with fontTools; licence in `assets/fonts/OFL.txt` |
| `.tr()` does not rebuild const screens after a language switch, and the navigator's global key defeats re-keying above it | `LanguageSwitcher` plus a keyed wrapper around every page in `AppRouter._page`; covered by a widget test |
| `flutter pub add` rewrites `pubspec.yaml`; an edit to the `flutter:` section was lost once | Section rewritten by hand; fonts and translations are checked by tests that render real text |

## Story 1 · the frame (T037)

Verified by widget tests and by looking at rendered pictures of the whole app
(`test/goldens/images/shell_*.png`): Arabic right-to-left with the rail on the right, English
left-to-right, light and dark, 1366 and 800 wide, coming-soon page, language and appearance
switches, "Saved on this device" status. Not yet verified on a real Windows window: remembering
language and appearance across a restart (quickstart Story 1, step 2) needs the Windows build.

## Found by running on a Mac (Flutter 3.44.9)

| Problem | Cause | Fix |
| --- | --- | --- |
| `pub get` failed: `intl ^0.20.3` | `easy_localization` forces `intl 0.20.2` through `flutter_localizations` | `intl: ^0.20.2` |
| `pub get` failed: `sqlite3 ^3.9.1` | newer `sqlite3` needs `meta ^1.19`, Flutter 3.44 pins `meta 1.18` | `sqlite3: ^3.5.2`; pub still picks 3.9.1 on Flutter 3.47 |
| Unhandled `PlatformException -34018` at start, blank window | macOS data-protection keychain needs a signing entitlement | `MacOsOptions(usesDataProtectionKeychain: false)`; also added `network.client` entitlement for slice 002 |
| Any start-up failure left a blank window | `main` only handled the locked-data case | New `StartupFailedScreen` for every other failure (only the exception type is logged) |

Both Flutter 3.44.9 and 3.47.9 were installed in the cloud session and the full suite (169 tests)
passes on each. Golden pictures differ by about 0.2% between the two versions, so goldens are
compared with a 1% tolerance (`test/flutter_test_config.dart`).

## Speed (T097), measured on the Linux cloud machine with the encrypted database

| Measure | Target | Result |
| --- | --- | --- |
| Search over 20,000 patients, worst of 8 queries (Arabic, Latin, phone fragment, code, no match) | under 300 ms | 77 ms |
| Recent list over 20,000 patients | under 300 ms | 5 ms |
| Loading 20,000 sample patients | n/a | 8.3 s |

The screen adds a 150 ms typing pause on top of the search. Save-to-row and cold start were not
measured here (they need the real Windows app); the first is a local write inside one transaction.

## Encryption (T091), proven on Linux in tests

The file contains no patient text and no SQLite header; reopening with the same key works; a
missing or wrong key reports "locked", leaves the file byte-for-byte unchanged and never invents
a key. This does not replace the check on Windows (T096): the same code must be run there.

## Design checklist (T100)

Patients list, register sheet (with the shared-phone question and with errors), profile, edit
sheet, search overlay, coming-soon page and gallery were rendered in light/dark and Arabic/English
(`test/goldens/images`) and inspected at 1366 and 800 wide: aligned to the grid, one primary action,
five list states exist (skeleton, empty, data, updating highlight, error), digits and phones are
left-to-right, no overflow. Found and fixed while checking: sheet shadow painted over the sheet;
collapsed rail items overflowed by 2 px; the language switch left const screens untranslated.
Not covered by a picture: dark-mode edit sheet and 1024-wide layouts.

## Test summary

169 tests pass: data source against the real encrypted database (register, numbering, search,
family, update, history, sample data, encryption), use cases, cubits, 20+ widget flows (register,
shared phone, search, overlay, profile, edit, gallery access, shell layout), and goldens.

## Still open (needs a person)

- **T009 / CI**: every GitHub Actions run since the first push fails within 3 to 4 seconds, before
  any step runs, and no log is available, in this repository and in DentFlow. That points to the
  GitHub account (Actions disabled, a billing or spending limit, or a runner policy), not to the
  workflow. Check Settings > Actions and the billing page. Until it runs, no Windows build exists.
- **T096**: encryption, notification and clean-PC checks on a real Windows PC (quickstart Story 7).
- **T103**: the full quickstart on Windows and a green CI run.
- **T104**: first-use test with five people and the owner's gallery review.
