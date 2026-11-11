# UI Contract: routes, shortcuts, screens and components

What the user can reach and how. Later slices add to this contract; they do not change it.

## Routes

| Path | Screen | Notes |
| --- | --- | --- |
| `/` | redirects to `/patients` | Becomes the Today screen in slice 006 |
| `/patients` | `PatientsScreen` | List, search field, "New patient" |
| `/patients/new` | `PatientsScreen` with the register sheet open | Optional query `name` or `phone` carries over typed search text (ids and text typed by the user only; never stored patient data) |
| `/patients/:id` | `PatientProfileScreen` | `id` is the patient uuid; unknown id → not-found page |
| `/coming-soon/:section` | `ComingSoonScreen` | `section` ∈ `today`, `calendar`, `queue`, `money`, `reports`, `settings` |
| `/dev/gallery` | `GalleryScreen` | Only when dev tools are enabled (research R11); otherwise not-found |

All routes sit inside one shell (rail, top bar). Paths contain ids only, never names or phones.

## Shell

| Area | Content in this slice |
| --- | --- |
| Rail | Today, Patients, Calendar, Queue, Money, Reports, Settings. Only Patients is live; the others carry a "soon" tag and open the coming-soon page. Gallery entry appears only with dev tools |
| Top bar | Global search (Ctrl+K), status chip "Saved on this device", alerts bell with count, language switch (العربية / English), appearance switch (light / dark) |
| Context panel | Not shown in this slice |

Window classes, sizes and density follow `docs/DESIGN_SYSTEM.md` §5.

## Keyboard

| Key | Where | Action |
| --- | --- | --- |
| F2 | Anywhere | Open "New patient" |
| Ctrl+K | Anywhere | Open global search |
| Enter | Form field | Next field; on the last field, save |
| Ctrl+S | Form | Save |
| Esc | Sheet, dialog, search | Close; asks once if something was typed |
| ↑ ↓ | Lists and results | Move selection |
| Enter | List or result row | Open the patient |
| F1 | Focused field | Show its hint |
| Tab / Shift+Tab | Everywhere | Next / previous control in reading order |

Shortcuts do not fire while a different modal is open, except Esc.

## Screens and their states

### PatientsScreen

| State | What is shown |
| --- | --- |
| First load (only if slower than 200 ms) | Skeleton rows |
| Empty, no patients at all | Empty state: illustration, one sentence, "New patient (F2)" |
| Data | Table: name, patient number, phone, age, last changed. Most recently changed first |
| Search with results | Same table, ranked by match; matched text is not highlighted in this slice |
| Search with no result | "No patient found" with "Register «typed text» as a new patient" |
| Updating | Table stays; a changed or new row highlights once |
| Error | Plain sentence with "Try again" |

Page header: title "Patients" and the single primary action "New patient" with its F2 hint.

### Register sheet (side sheet, 480)

Fields: name, phone. Below the phone field, when the number is already registered: the existing
people (name, number) each with "Same person", and one "Family member" action. Footer: "Save"
(primary, shows Enter hint) and "Cancel". Save is always enabled; on a problem it moves focus to the
field and shows the message.

After save: sheet closes, the row highlights, toast "«name» registered · «number»" with "Open".

### PatientProfileScreen

Header: name, patient number (with copy), age and gender, phone. Sections: Details (phone, second
phone, gender, birth date or age with "approximate" tag, area, notes), Family (other members, each
opens their profile), History (registered and changes, newest first). One primary action: "Edit",
which opens the edit sheet (640) with the same fields and rules.

### Global search (Ctrl+K)

A centred overlay with one field. Shows up to 8 patients as you type and one action row "New
patient". Enter opens the highlighted row.

### GalleryScreen (dev tools only)

Sections: Colours, Type, Spacing and radius, Buttons, Inputs, Selection controls, Chips, Cards,
Table, List rows and avatar, Dialogs and sheets, Toasts and banners, Empty / skeleton / error,
Shortcut hints. A fixed bar switches language and appearance. Tools: "Send a test alert", "Load
20,000 sample patients", "Clear sample patients".

## Shared components delivered in this slice

`AppScaffoldShell`, `AppRail`, `AppTopBar`, `AppPageHeader`, `AppButton`, `AppIconButton`,
`AppTextField` (text, phone, number, multiline, search), `AppSegmented`, `AppDateField`, `AppChip`,
`AppStatusChip`, `AppCard`, `AppSection`, `AppTable`, `AppListTile`, `AppAvatar`, `AppDialog`,
`AppSideSheet`, `AppToast`, `AppBanner`, `AppEmptyState`, `AppSkeleton`, `AppErrorState`, `AppHint`,
`AppShortcut`, `AppPhoneText`, `AppDateText`, `AppSearchOverlay`.

Each supports light and dark, Arabic and English, desktop and touch density, and the states listed
in `docs/DESIGN_SYSTEM.md` §6, and appears in the gallery. `AppMoney`, `AppStepCard`,
`AppPatientHeader` with the alert strip, and calendar and queue blocks are not in this slice.

## Words

Every label above is a key in `PatientsStrings`, `ShellStrings`, `CommonStrings`, `ErrorStrings` or
`GalleryStrings`, with entries in `ar.json` and `en.json`, and the approved terms are added to
`docs/glossary.md`.
