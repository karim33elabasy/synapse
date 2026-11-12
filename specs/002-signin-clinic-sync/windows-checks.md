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

### B1. US1 (after the dev project has a clinic and an owner, see notes.md T040)

| # | Run / do | Expect |
| --- | --- | --- |
| B1.1 | `flutter run -d windows --dart-define-from-file=env/dev.json` | the sign-in screen, nothing else |
| B1.2 | Sign in as the owner, pick a branch, name the PC, confirm | the app opens; the top bar shows clinic and branch |
| B1.3 | Settings > This PC | clinic, branch, PC name, code like `MN-A`, version |
| B1.4 | Close and reopen the app | the app opens without the sign-in screen, because the PC is registered |

### B2. US2: PIN and lock

| # | Run / do | Expect |
| --- | --- | --- |
| B2.1 | After registering the PC, the lock screen asks the owner to choose a PIN | two steps (type, type again), then the app opens |
| B2.2 | Ctrl+L | lock screen; the open screen and any typed text are back after unlocking |
| B2.3 | Switch the network off (Wi-Fi/Ethernet off), lock, unlock with the PIN | unlocks at once |
| B2.4 | Type a wrong PIN | message with the tries left; five wrong PINs: "Sign in again" |
| B2.5 | Leave the PC idle for the clinic's idle time (5 minutes) | locks by itself |
| B2.6 | Time lock-to-working with a stopwatch (PIN typed, Enter) | under 5 seconds; the PIN check itself about 0.25 s |
| B2.7 | Arabic: the whole lock screen is mirrored, the PIN boxes stay left-to-right | yes |

### B3. US3: shared PC

| # | Run / do | Expect |
| --- | --- | --- |
| B3.1 | Two members signed in on the PC; open "New patient", type a name, then Ctrl+Shift+L | asked once about the typed text; after "yes" the form is gone and the lock screen shows |
| B3.2 | Second member unlocks | the first member's typed text is nowhere |
| B3.3 | Settings > This PC > Sign out of this PC with nothing waiting | member leaves the lock screen |
| B3.4 | Make a change offline, then try to sign out | refused with the number of waiting changes |

### B4. US5 and US6: sync status and Needs attention (needs the PowerSync instance, T064)

| # | Run / do | Expect |
| --- | --- | --- |
| B4.1 | Top bar while online and idle | "Up to date"; click opens the panel with the last contact time |
| B4.2 | Switch the network off, register a patient | "Working offline"; back on: "N changes waiting", then "Up to date" |
| B4.3 | PC 1 offline: Mona edits a patient. PC 2: an Owner turns Mona off. PC 1 online | an item "Change to a patient" with the reason "The account was turned off or signed out…" |
| B4.4 | Open the item as the Owner; Set aside without a reason, then with one | first refused, then the item leaves the list |
| B4.5 | Open the item as a receptionist | only Try again is offered, with the line that only an owner can set it aside |
| B4.6 | A brand-new PC before its first download finishes | "Updating from the clinic…" above the empty list |

### B5. US8: staff and clinic settings (needs the PowerSync instance and internet)

| # | Run / do | Expect |
| --- | --- | --- |
| B5.1 | Settings as the Owner | Staff and Clinic appear; as a receptionist they do not |
| B5.2 | Staff > Add a member (name, sign-in name, temporary password) | the member appears; they can sign in and must choose a new password and PIN |
| B5.3 | Reset password; turn an account off with a reason; turn it back on; change a role | each works; the last Owner cannot be turned off or demoted |
| B5.4 | Network off | the list stays; Add and every action are disabled with one hint |
| B5.5 | Clinic > Lock after 2 minutes; 0 and 31 | 2 saved; 0 and 31 refused; both PCs lock after 2 idle minutes once online |
