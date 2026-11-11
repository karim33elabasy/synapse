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

## CI (T009)

Open: the first workflow runs failed within seconds, before any step ran, with no log available.
See the status section at the end of this file.
