# UI Contract: screens, routes, shortcuts and components

Every screen follows `docs/DESIGN_SYSTEM.md` and passes its §13 checklist in light/dark ×
Arabic/English, at 1366 and 800 wide. All text is a key in the strings classes below; words come
from `docs/glossary.md` (extended in this slice).

## Routes and gates

| Route | Screen | Who |
| --- | --- | --- |
| `/welcome` | Sign-in on an unregistered PC | Anyone; the only route while unregistered |
| `/welcome/register-pc` | Register this PC: branch list and PC name | Owner just signed in |
| `/welcome/practice-data` | "Practice data will be removed" confirmation (only when there is any) | Owner |
| (overlay) | Lock screen: list of people on this PC, PIN pad, "Sign in", "Forgot PIN?" | Registered PC, nobody unlocked |
| (overlay step) | Choose PIN / change password | After a sign-in that needs it |
| `/settings` | Settings home: This PC, Staff, Clinic | Everyone sees This PC; Staff and Clinic need permissions |
| `/settings/this-pc` | Clinic, branch, PC name and code, app version, last contact with the clinic, "Sign out of this PC" | Everyone |
| `/settings/staff` | Staff list, add, reset password, disable/enable, change role | `staff.manage` |
| `/settings/clinic` | "Lock this PC after N minutes" | `settings.clinic` |
| `/sync/attention` | "Needs attention" list and item detail (side sheet) | Everyone; discard needs `sync.discard` |

Redirect order (ARCHITECTURE §6): unregistered → `/welcome`; registered and nobody unlocked → lock
overlay above the current route; missing permission → no-permission screen. No ids of people or
patients in paths except the existing `/patients/:id`.

The rail's Settings item stops being "coming soon".

## Top bar (DESIGN_SYSTEM §5.2)

| Element | Behaviour |
| --- | --- |
| Clinic and branch | Text, start side; no switcher in this slice |
| Sync status | `AppSyncStatus`: dot + word ("Up to date" / "Working offline" / "N changes waiting" / "Needs attention"); click opens `AppSyncPanel` (last contact, waiting count, link to the list) |
| Current user | Name with a menu: Lock (Ctrl+L), Switch user, Change my PIN, This PC |

## Shortcuts (new)

| Key | Action |
| --- | --- |
| Ctrl+L | Lock |
| Ctrl+Shift+L | Switch user |
| Digits, Backspace, Enter | PIN pad on the lock screen |
| Esc | Close sheets and panels; on the lock screen, back to the people list |

Shortcuts are shown beside their actions (FR-038).

## Components (new; gallery and goldens in the same task)

| Component | States | Notes |
| --- | --- | --- |
| `AppPinField` | empty, typing (dots), error with tries left, blocked, disabled | 4 to 6 boxes; digits always LTR; keyboard and on-screen pad; never shows digits |
| `AppPinPad` | normal, pressed, disabled | 48 dp keys on tablet |
| `AppPersonTile` | normal, hover, focused, selected, blocked | Avatar initials, name, role chip; used on the lock screen and Staff list |
| `AppSyncStatus` | upToDate, offline, waiting(n), needsAttention | Word always present (meaning not by colour alone) |
| `AppSyncPanel` | with and without issues | Popover from the status |
| `AppLockScreen` | people list, PIN entry, signing in, needs internet | Full-window overlay with the clinic name; blurs nothing underneath (privacy: content hidden, not blurred) |
| `AppPasswordField` | normal, show/hide, error | Built on `AppTextField`; never logged |
| `AppInfoRow` | label/value pairs | For This PC |

Existing components reused: `AppButton`, `AppTextField`, `AppSideSheet`, `AppDialog`, `AppTable`,
`AppEmptyState`, `AppStates`, `AppToast`, `AppHint`, `AppSegmented`, `AppChip`, `AppPageHeader`.

## Strings classes (new)

`AuthStrings` (`auth.*`), `DevicesStrings` (`devices.*`), `StaffStrings` (`staff.*`),
`SettingsStrings` (`settings.*`), `SyncStrings` (`sync.*`, including one key per `reason_code`),
plus additions to `ShellStrings` and `ErrorStrings`. The translations test covers them like slice
001's.

## Screen notes that are easy to get wrong

- **Sign-in**: the sign-in name field is LTR in both languages; Arabic letters show the keyboard
  hint; the password field has show/hide; the button says what is missing.
- **Register this PC**: the branch list shows name and code; the PC name has a hint ("so you can
  tell your PCs apart, for example Reception 1"); one primary action.
- **Lock screen**: people sorted by last unlock on this PC; a blocked person shows "Sign in again"
  instead of the PIN field; "Sign in" for someone new is a secondary action; works fully offline
  except "Sign in".
- **Needs attention item**: one sentence of what, one of why, one of what the choices do; the
  refused new-patient case says the patient is not in the list until the change is sent.
- **Staff screen offline**: list visible, every action disabled with the "needs the internet" hint
  shown once at the top, not on every button.
