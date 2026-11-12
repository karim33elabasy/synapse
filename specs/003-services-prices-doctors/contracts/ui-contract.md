# UI Contract: Services, Prices and Doctors

Builds on `specs/001-app-shell-patients/contracts/ui-contract.md` and slice 002's screens. Every
screen follows `docs/DESIGN_SYSTEM.md` and passes its §13 checklist in Arabic and English, light
and dark, at 1366, 1024 and 800 wide.

## Navigation

Rail: Today, Patients, **Doctors** (live), Calendar, Queue, Money, Reports, Settings.
Settings home shows cards: **Services and prices** (new), Staff, This PC.

## Routes

| Path | Screen |
| --- | --- |
| `/settings/catalog` | Services and prices (first-run "choose specialties" when empty) |
| `/settings/catalog/specialties` | Add specialties from the suggested list |
| `/settings/catalog/price-entry` | Price entry mode |
| `/settings/catalog/services/:id` | Service detail: prices (clinic, branches, doctors) and history |
| `/settings/catalog/what-price` | What will the patient pay? |
| `/doctors` | Doctors: tabs Today · This week · All doctors (Today is default) |
| `/doctors/:id` | Doctor profile: Details · Services and prices · Working hours |

Ids only in paths. `/settings/catalog*` editing actions are hidden without `catalog.manage`;
the screens stay readable.

## Keyboard

| Key | Where | Action |
| --- | --- | --- |
| Ctrl+N | Services, Doctors lists | New service / new doctor |
| Enter / Shift+Enter | Price entry | Save and next / save and previous |
| Esc | Price entry | Leave entry mode (keeps saved prices) |
| Ctrl+F | Lists | Focus the search field |
| ← → | This week | Previous / next week (mirrored in Arabic) |
| T | Doctors | Jump to Today |

## Screens

### Choose specialties (first run and "Add specialties")

Two steps in one page. Step 1: a grid of specialty cards (icon, name, number of suggested
services); tick to select; "Add your own specialty" link. Step 2: for each picked specialty a
collapsible list of its services with checkboxes (all ticked), kind and minutes; "Untick all" per
specialty; a sticky footer: "Add 34 services" (primary). Services the clinic already has are shown
greyed "already added".

### Services and prices

Page header: title, primary "New service" (Ctrl+N), secondary "Enter prices", overflow "Change
prices in bulk", "What will the patient pay?", "Add specialties". Filter bar: search, specialty
chips, "Needs a price (12)" chip, "Show turned off" switch. Table: name (and other-language name
in muted text), specialty colour dot, kind, minutes, clinic price (`AppMoney` or "needs a price"
warning chip or "free"), number of branch/doctor prices. Row opens the service detail as a side
sheet (640).

Five states as in the design system. Empty clinic → the choose-specialties step 1 inline.

### Price entry

Full-width table with one editable `AppMoneyField` per row, unpriced first, grouped by specialty;
counter "12 still need a price"; saved rows tick; invalid input shows the message under the field
and keeps focus. Leaving with unsaved text asks once.

### Bulk change (side sheet 640)

Step 1: scope (all, a specialty, the ticked rows), direction (raise / lower), percent, rounding
(none, 1, 5, 10, 50), optional note. Step 2 preview table: service, old, new, difference; skipped
rows with their reason; totals line. Primary "Apply to 58 services". Success toast with "View
history".

### Service detail (side sheet 640)

Header: name, specialty, kind, minutes, edit. Prices: clinic price (edit inline), per-branch prices
(only if more than one branch), per-doctor prices; each with remove. History: newest first, with
amount change, who, when, bulk note. Turn off / turn on at the bottom.

### What will the patient pay? (dialog 560)

Service combobox, branch select (hidden with one branch), doctor select (filtered to doctors who
offer it). Large `AppMoney` result and the reason line. "Set a price" action when none (owner).

### Doctors · Today

Cards in three groups: Working now (with "until 11:00 pm"), Later today ("from 5:00 pm"), Finished.
Each card: avatar initials, title and name, specialty dot and name, room. Branch switcher when the
PC serves more than one branch. Empty: "No doctor works in this branch today" with "See the week".

### Doctors · This week

`AppWeekGrid`: first column doctor (name, specialty), seven day columns starting at the clinic's
week start; period blocks with times; today's column highlighted; a dated-schedule badge on
affected days; week navigation with "This week" button; "Brought up to date at 10:42" when the PC
is offline.

### Doctors · All doctors

Table: name with title, specialty, phone, branches, days worked per week, active state. Primary
"New doctor". Row opens the profile.

### Doctor profile

Header: avatar, title and name, specialty, phone, branches, "Edit" primary. Tabs:
- **Details**: fields of the doctor; "No longer working" switch at the bottom with confirmation.
- **Services and prices**: "Offers every service of {specialty}" switch; the offered list with
  remove; "Add a service from another specialty"; per-row own price (edit inline) beside the clinic
  price.
- **Working hours**: schedule selector (Regular, and each dated schedule with its range); a week
  editor: seven day rows, periods as chips "5:00 pm – 11:00 pm · Main branch · Room 2" with edit
  and remove; "Add period" per day; "Copy to other days" on a period; "Add a dated schedule".
  Overlap flags in `danger` with the explanation. Changing a period in use opens the reason dialog
  with chips "New contract", "Season change", "Doctor's request", "Correction" and free text.

### New / edit doctor (side sheet 640)

Name, title, specialty (combobox with "Add a specialty"), phone, branches (checkboxes, hidden with
one branch), notes. Save → profile opens on Working hours for a new doctor.

## Components added to the gallery

`AppMoney`, `AppMoneyField`, `AppTimeField`, `AppWeekGrid`, `AppCombobox` (`AppSelect`),
`AppCheckbox`, `AppTabs`, `AppSpecialtyDot`, `AppReasonDialog` (chips plus free text).

## Words

New string classes `CatalogStrings`, `DoctorsStrings`, `MoneyStrings` (currency symbols per
code); all terms added to `docs/glossary.md`. Preset names live in the preset asset, not in the
translation files.
