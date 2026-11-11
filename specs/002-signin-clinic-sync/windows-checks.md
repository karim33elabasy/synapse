# Windows checks (for Karim)

Run these on a Windows 10/11 PC. Slice 001 proofs first (constitution IV), then slice 002 as it
gets built. Tell Claude the result of each line; Claude records them in `notes.md`.

Prepare once: install Flutter 3.47.9 stable and Git, then
`git clone` the repo, `git checkout claude/stoic-gates-nedwap`, `flutter pub get`. For slice 002
checks also copy `env/dev.json` (Claude will tell you where its values are; the anon key is public).

## A. Slice 001 (still open: T096, T103)

| # | Run / do | Expect |
| --- | --- | --- |
| A1 | `flutter test` | all tests pass |
| A2 | `flutter run -d windows` | window opens, shell shows in Arabic or English |
| A3 | Switch language and appearance, close the app, reopen | both choices are remembered |
| A4 | Register a patient, close the app, reopen | the patient is still there |
| A5 | Find the app's database file (path shown in `specs/001-app-shell-patients/quickstart.md`, Story 7) and open it in Notepad | unreadable, no patient text, no "SQLite format" header |
| A6 | Trigger a notification as quickstart Story 7 describes | a Windows toast appears |

## B. Slice 002 (added as stories are built)

To be filled by Claude when US1 and US2 are demo-ready: sign-in on Windows, secure-store session
survives restart, PIN unlock offline, two-PC sync.
