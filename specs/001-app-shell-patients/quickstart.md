# Quickstart: validate slice 001

How to run the slice and prove it works. Details live in [spec.md](spec.md),
[data-model.md](data-model.md) and [contracts/](contracts/).

## Prerequisites

- Flutter stable 3.47 or newer (Dart 3.13).
- For a Windows run: Windows 10 or 11 with Visual Studio 2022 "Desktop development with C++".
- No account, no internet, no Supabase.

## Run

Get packages:

```bash
flutter pub get
```

Run with the gallery and sample-data tools:

```bash
flutter run -d windows --dart-define=SYNAPSE_DEV_TOOLS=true
```

Run as a clinic build would behave:

```bash
flutter run -d windows --release
```

Without a Windows PC: push the branch, open the "Build" run in GitHub Actions and download
`SYNAPSE-windows-review` (with the gallery) or `SYNAPSE-windows` (clinic build).

## Automated checks

```bash
dart format --set-exit-if-changed .
```

```bash
flutter analyze
```

```bash
dart run tool/check_ui_rules.dart
```

```bash
flutter test
```

Expected: all pass. The translations test proves `ar.json` and `en.json` have identical keys;
goldens are compared on the Linux CI runner only.

## Manual validation, one user story at a time

Do each with the network disconnected.

**Story 1 · the frame**

1. Start the app. It opens in Arabic, right-to-left, on Patients, within 3 seconds.
2. Switch to English, then to dark. Close and reopen: English and dark are kept.
3. Narrow the window to about 800 wide: the rail collapses to icons, nothing overlaps.
4. Open Calendar: a "coming soon" page with a way back.

**Story 2 · register**

1. Press F2. Type a name, Tab, type `01012345678`, Enter. Time it: under 20 seconds.
2. The sheet closes, the row is highlighted, the toast shows the name and `LOC-A-000001`.
3. Press F2, leave the name empty, press Enter: focus is on the name with a plain message.
4. Register one with `٠١٠١٢٣٤٥٦٧٩` (Arabic-Indic digits) and one with `+20 101 234 5670`: both accepted.
5. Kill the app from Task Manager right after a save, reopen: the patient is there.

**Story 3 · find**

1. In the gallery, "Load 20,000 sample patients".
2. Register "أحمد مصطفى"; search `احمد مصطفي`: found.
3. Search the last four digits of a phone; search a patient number: found.
4. Results appear within 0.3 seconds of the last key. Use ↓ and Enter to open one.
5. Search nonsense: "No patient found" with the register action carrying the text.
6. Press Ctrl+K on the profile screen: the search overlay opens.

**Story 4 · shared phone**

1. Register "Mona" with a number. Press F2, type "Omar" and the same number.
2. Mona is listed with "Same person" and "Family member". Choose "Family member": Omar is saved.
3. Open Omar: Mona appears under Family, and the reverse.
4. Start a third registration with that number and choose "Same person" on Mona: her profile opens
   and no new patient exists.

**Story 5 · profile**

1. Open a patient, press Edit, add second phone, gender, age 34 and area; correct the name; save.
2. The profile, the list and search all show the new values at once. Age shows 34 with
   "approximate".
3. The patient number has no edit control.
4. History lists "Registered" and "Details changed" with time.

**Story 6 · gallery**

1. In a review build open the gallery; flip language and appearance; compare with
   `docs/DESIGN_SYSTEM.md`.
2. In a clinic build `/dev/gallery` is not reachable and the rail has no gallery entry.

**Story 7 · foundations on Windows**

1. Register a patient, close the app. Open the database file (under the app's data folder in
   `%APPDATA%`) with DB Browser for SQLite and with Notepad: no name or phone is readable, and the
   file does not open as a normal database.
2. Reopen the app: data is there, nothing was asked.
3. In the gallery press "Send a test alert", then minimise within 3 seconds: a Windows notification
   appears; the bell shows the alert in the app.
4. The GitHub Actions run for the latest push has both Windows artifacts and they start on a PC
   that never had SYNAPSE.

## Acceptance

- Walk the screen checklist in `docs/DESIGN_SYSTEM.md` §13 for Patients, the register sheet, the
  profile, the search overlay and the coming-soon page, in Arabic and English, light and dark.
- First-use test (SC-002): five people register one patient and find them again without help.
- Record the results of Story 7 in the slice's notes; a failure there is raised before slice 002.
