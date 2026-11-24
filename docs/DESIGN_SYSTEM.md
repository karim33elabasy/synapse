# SYNAPSE Design System

Nov 11, 2026 · v1.0

The single source for how SYNAPSE looks, moves and speaks. Every screen is built from the tokens and
components here. If a screen needs something that is missing, the token or component is added here
first, then used. The constitution (Principle VI) makes this file binding.

## 1. Character

SYNAPSE should feel like a precise medical instrument: calm, exact, quietly expensive. A receptionist
looks at it for ten hours a day, so nothing shouts.

| Principle | What it means on screen |
| --- | --- |
| Calm | Neutral surfaces, one accent colour. Colour is used for meaning (status, money owed, alerts), never for decoration |
| Clear hierarchy | One primary action per view. The eye lands on it first, then on the data, then on everything else |
| Generous, not empty | Dense tables and schedules, but with steady rhythm: 4-point grid, aligned edges, consistent gaps |
| Crafted details | Tabular numbers, optical alignment, real empty states, focus rings, smooth 200 ms motion. Details are where "premium" lives |
| Honest feedback | Every action answers within 100 ms: pressed state, saved tick, sync dot. No spinner on local work |
| Bilingual by design | Arabic is not a translated English layout. Both directions are designed and reviewed |

What we avoid: gradients on controls, drop shadows on flat lists, more than one accent colour on a
view, centred body text, icon-only buttons without labels for daily actions, modal on top of modal.

## 2. Colour tokens

Colours are semantic tokens in a `ThemeExtension` (`context.colors.surface`), never raw hex in a
screen. Light is the default theme (bright receptions, printed slips beside the screen); dark is
supported from day one through the same tokens.

### 2.1 Neutrals and brand

| Token | Light | Dark | Use |
| --- | --- | --- | --- |
| `canvas` | `#F5F6F8` | `#0B0F17` | App background behind cards and panels |
| `surface` | `#FFFFFF` | `#121826` | Cards, tables, panels, dialogs |
| `surfaceSunken` | `#EEF0F3` | `#0E131D` | Table header, input fill when disabled, wells |
| `surfaceRaised` | `#FFFFFF` | `#1A2233` | Menus, popovers, dragged items |
| `border` | `#E3E6EB` | `#263042` | Dividers, card outlines |
| `borderControl` | `#8A93A3` | `#5B6781` | Input and checkbox outlines (3:1 against surface) |
| `textPrimary` | `#101828` | `#F2F4F7` | Names, amounts, headings |
| `textSecondary` | `#475467` | `#B4BCCB` | Labels, supporting text |
| `textMuted` | `#667085` | `#8A94A6` | Hints, placeholders, timestamps |
| `primary` | `#2F5BEA` | `#6C8CFF` | Primary button, links, selection, focus ring |
| `primaryHover` | `#264CC9` | `#839EFF` | Hover |
| `primaryPressed` | `#1E3EA6` | `#9DB2FF` | Pressed |
| `primarySoft` | `#EAF0FF` | `#1B2647` | Selected row, active chip, soft button |
| `onPrimary` | `#FFFFFF` | `#0B1533` | Text and icons on `primary` |
| `rail` | `#0B1533` | `#080C14` | Navigation rail background |
| `onRail` | `#C7D0E6` | `#B4BCCB` | Rail icons and labels; active item is white on `primary` |
| `signal` | `#0FB5A6` | `#2DD4BF` | Brand mark, onboarding and empty-state illustrations only |

### 2.2 Meaning

Each has a strong tone (text, icon, solid fill) and a soft tone (background of chips and banners).

| Meaning | Light strong / soft | Dark strong / soft | Use |
| --- | --- | --- | --- |
| `success` | `#137333` / `#E7F6EC` | `#4ADE80` / `#11281C` | Paid, saved, synced, completed |
| `warning` | `#B45309` / `#FEF3E2` | `#FBBF24` / `#2B2110` | Balance owed, waiting, offline for long |
| `danger` | `#C62828` / `#FDECEC` | `#F87171` / `#2E1618` | Medical alert strip, void, refund, error |
| `info` | `#1D6FB8` / `#E8F2FB` | `#60A5FA` / `#12243A` | Hints, guided steps, neutral notices |

Flow kinds (specs/017, decision 3) have their own pair, used only for the Care and Sales marks of Automation:

| Kind | Light strong / soft | Dark strong / soft |
| --- | --- | --- |
| `care` | `#0F766E` / `#E6F6F4` | `#2DD4BF` / `#0F2A27` |
| `sales` | `#5B3BB5` / `#EDE7FB` | `#A78BFA` / `#221A3A` |

Rules:

- Every text and icon pair meets WCAG AA (4.5:1; 3:1 for large text and control outlines). The pairs
  above were checked; a new pair is checked before it is added.
- Meaning is never carried by colour alone: a status chip has an icon or a word as well.
- The medical alert strip is always `danger` strong with white text, full width, and cannot be
  dismissed.

### 2.3 Status colours (appointments and queue)

| Status | Chip tone |
| --- | --- |
| Booked | `info` soft |
| Confirmed | `primary` soft |
| Checked in / waiting | `warning` soft |
| In room | `primary` solid |
| Completed | `success` soft |
| No-show | neutral sunken with strikethrough time |
| Cancelled | neutral sunken, muted text |
| Conflict | `danger` soft |
| Urgent | `danger` solid |

Department colours (calendar columns) come from a fixed set of eight muted hues defined in the
tokens file; clinics choose from the set and cannot enter a free colour.

## 3. Typography

| | Family | Why |
| --- | --- | --- |
| Arabic | IBM Plex Sans Arabic | Modern, highly legible at small sizes, full weight range |
| Latin and digits | IBM Plex Sans | Same design family, so mixed Arabic and English lines sit on one rhythm; true tabular figures |

Fonts are bundled in `assets/fonts` (the app works offline; nothing is fetched at runtime). Both are
open licence (SIL OFL).

| Style token | Size / line height | Weight | Use |
| --- | --- | --- | --- |
| `display` | 32 / 40 | 600 | Today's collected total, big queue number |
| `headline` | 24 / 32 | 600 | Screen title |
| `title` | 18 / 26 | 600 | Card and dialog title, patient name in header |
| `subtitle` | 16 / 24 | 500 | Section header, large button label |
| `body` | 14 / 22 | 400 | Default text, table cells, inputs |
| `bodyStrong` | 14 / 22 | 600 | Amounts and names inside tables |
| `label` | 13 / 18 | 500 | Field labels, chips, button label |
| `caption` | 12 / 16 | 400 | Hints, timestamps, table header |

- Arabic text uses the same sizes with line height +2 (Arabic needs more vertical room).
- Money, times, phone numbers, patient codes and ticket numbers use tabular figures and are always
  laid out left-to-right, in both languages.
- Digits are Western (0-9) in both languages by default; a clinic setting can switch Arabic UI to
  Arabic-Indic digits. Receipts follow the same setting.
- No all-caps. No italic in Arabic. Text never shrinks below 12.
- Text scales with the system setting up to 1.3 without breaking layouts (on Linux up to 1.0: GNOME's
  "Large text" on top of its display scaling made every screen too big there).
- Display size (Settings › This PC, kept on that PC only): 80, 90, 100, 110 or 125%, applied to the
  whole interface like a browser zoom (`lib/core/theme/app_zoom.dart`: layout at the window size
  divided by the zoom, painted scaled back up). Ctrl and + / - / 0 change it from anywhere. Default
  100%; a Linux PC whose screen is narrower than 1280 logical pixels starts at 90%.

## 4. Space, shape, depth and motion

**Spacing (4-point grid):** `s2` 2 · `s4` 4 · `s8` 8 · `s12` 12 · `s16` 16 · `s20` 20 · `s24` 24 ·
`s32` 32 · `s40` 40 · `s48` 48 · `s64` 64. Inside a component 8 or 12; between components 16; between
sections 24 or 32; page gutter 24 on desktop, 16 on tablet.

**Radius:** `r6` chips and tags · `r8` buttons and inputs · `r12` cards, panels and tables · `r16`
dialogs and sheets · full for avatars and dots.

**Depth:** flat by default. Separation comes from `canvas` against `surface` plus a 1 px `border`.

| Level | Shadow | Use |
| --- | --- | --- |
| 0 | none, 1 px border | Cards, tables, panels |
| 1 | `0 1 2 rgba(16,24,40,.06)` | Sticky headers, hovered card |
| 2 | `0 8 24 rgba(16,24,40,.12)` | Menus, popovers, date pickers |
| 3 | `0 24 48 rgba(16,24,40,.18)` + 40% scrim | Dialogs, side sheets |

In dark theme, raised levels use `surfaceRaised` and a lighter border instead of a stronger shadow.

**Motion**

| Token | Duration | Curve | Use |
| --- | --- | --- | --- |
| `instant` | 100 ms | ease-out | Hover, press, checkbox |
| `quick` | 200 ms | ease-out cubic | Menus, chips, row highlight, snack bar |
| `gentle` | 320 ms | emphasized decelerate | Side sheet, dialog, panel resize |

- Motion explains a change (a ticket moves up the queue, a saved row flashes `primarySoft` once); it
  never decorates. No bounce, no parallax.
- New rows arriving from sync fade in over 200 ms so the list never jumps under the cursor.
- Respect the system "reduce motion" setting: all durations become 0 except opacity fades.

## 5. Layout

### 5.1 Window classes

| Class | Width | Shell |
| --- | --- | --- |
| Desktop wide | 1280 and up | Rail with labels (232) · content · context panel (360) |
| Desktop | 900 to 1279 | Rail icons only (72) · content · context panel opens as an overlay sheet |
| Tablet | 600 to 899 | Rail icons only (72) · content; context panel is a bottom or side sheet; touch density |
| Phone (later) | under 600 | Bottom bar; one pane |

The window cannot be made smaller than 600 × 640 on Windows. It opens at 1366 × 768, the most common
reception PC resolution, and every daily screen is designed to fit that size without scrolling the
primary action out of view.

### 5.2 The shell

```text
┌──────┬──────────────────────────────────────────────────┬──────────────┐
│      │  Top bar: branch · search (Ctrl+K) · sync · user │              │
│ Rail ├──────────────────────────────────────────────────┤  Colleague   │
│      │  Page header: title · primary action             │  panel       │
│      │  Content                                         │  (guided     │
│      │                                                  │   steps)     │
└──────┴──────────────────────────────────────────────────┴──────────────┘
```

- **Rail:** dark `rail` surface. Today, Patients, Calendar, Queue, Money, Reports, Settings. The
  active item is a `primary` pill. In Arabic the rail sits on the right.
- **Top bar:** branch switcher, global search, sync status, alerts bell, current user with "Lock"
  and "Switch user".
- **Global search (Ctrl+K):** one field for patients by name, phone or code, and for actions ("new
  patient", "close day"). Results appear as you type, from the local database.
- **Sync status:** a dot with a word. Green "Up to date", grey "Working offline", amber "3 changes
  waiting", red "Needs attention". Clicking it opens the list.
- **Page header:** the screen title on the start side and exactly one filled primary button on the
  end side.
- **Content width:** forms are at most 720 wide; reading text at most 920; tables and the calendar
  use the full width.

### 5.3 Density

| | Desktop (mouse) | Tablet (touch) |
| --- | --- | --- |
| Control height | 40 | 48 |
| Table row | 44 | 56 |
| Minimum hit target | 32 × 32 | 48 × 48 |
| Icon size | 20 | 24 |

Density follows the input device, not only the width: a touch event on a desktop window switches the
affected controls to touch targets.

## 6. Components

All shared components live in `lib/core/widgets`, are prefixed `App`, read only tokens, and support
RTL, both themes, keyboard focus and the five states: default, hover, focus, pressed, disabled.
Screens never use raw `Scaffold`, `ElevatedButton`, `TextFormField`, `DataTable` or `AlertDialog`.

| Component | Variants | Notes |
| --- | --- | --- |
| `AppButton` | primary, secondary (outline), soft, ghost, danger; sizes md, lg; with icon; loading | One primary per view. Loading keeps the width and shows a spinner in place of the icon |
| `AppActionTile` | the five large Today actions | 96 high, icon 28, label `subtitle`, shortcut hint (F2…F6) in `caption` |
| `AppTextField` | text, number, money, phone, search, multiline | Label above, hint below, error replaces hint. Money and phone are left-to-right with tabular digits |
| `AppSelect`, `AppCombobox` | single, searchable, with "add new" row | Opens on type; arrow keys and Enter work |
| `AppDateField`, `AppTimeField` | day, range, time | Typing works; picker is optional |
| `AppCheckbox`, `AppSwitch`, `AppRadio`, `AppSegmented` | | Switch only for settings that apply at once |
| `AppChip`, `AppStatusChip` | filter, tag, status | Status chips take a status value, not a colour |
| `AppCard`, `AppSection` | plain, clickable, with header action | Level 0 depth |
| `AppTable` | sortable, sticky header, row selection, row actions, footer totals | Numbers end-aligned; hover shows row actions; Enter opens the row |
| `AppListTile`, `AppAvatar` | patient row, doctor row | Avatar shows initials on a tinted colour derived from the name |
| `AppPatientHeader` | compact, full | Name, code, age, phone, balance chip, and the alert strip under it |
| `AppAlertStrip` | medical alert, balance owed, licence | Full width, cannot be covered |
| `AppDialog` | confirm, form, reason-required | Max 560 wide. Destructive confirm repeats the object name; reason dialogs offer preset reasons as chips |
| `AppSideSheet` | 480, 640 | Used for create and edit so the list stays visible behind |
| `AppToast` | success, info, warning, error; with Undo | Bottom start corner, 4 s, never covers the primary action |
| `AppBanner` | info, warning, danger | Inline at the top of the content it concerns |
| `AppEmptyState` | first use, no results, no permission | Illustration, one sentence, one action |
| `AppSkeleton` | row, card, table | Shown only when a load takes more than 200 ms |
| `AppErrorState` | with retry | Plain sentence, never a technical message |
| `AppStepCard` | guided step: todo, active, done | Used in the colleague panel; one button per step and a "Done" tick |
| `AppInfoTip`, `AppInfoLabel`, `AppHint` | the circled "i" beside a setting | A card anchored to the icon with the setting's name and one to three short sentences (what it does, which choice suits which clinic, an example). Opens on click, hover and keyboard focus (Enter, Space or F1 pins it); Esc or a click outside closes it; 48 dp target on touch. Every field takes it through `help:` (`AppTextField`, `AppMoneyField`, `AppSelect`, `AppSegmented`, `AppCheckbox`, `AppSection`, `AppPageHeader`). Every setting has one |
| `AppDescription` | the short line under a setting's name | Always visible, muted `caption`, one line of at most ~90 characters that wraps to two lines at most: what the setting is used for or where it takes effect ("Shown on the printed receipt.", "Not used yet." when it is saved but nothing reads it). Every field and `AppSection`, `AppInfoLabel`, `AppListTile` take it through `description:`; a field that already has a hint under it keeps the hint instead. Settings home entries say what is inside. The info icon keeps the longer explanation |
| `AppMoney`, `AppDateText`, `AppPhoneText` | | The only way amounts, dates and phones are rendered |
| `AppShortcut` | | Renders a key hint and registers the shortcut |
| `AppQueueTicket`, `AppAppointmentBlock` | | Calendar and queue building blocks, coloured by status |

### 6.1 Every list and data view handles five states

1. Loading for the first time: skeleton.
2. Empty: `AppEmptyState` that says what will appear here and offers the action that fills it.
3. Data.
4. Updating while showing data: the data stays; changed rows highlight once.
5. Failed with nothing to show: `AppErrorState` with retry.

### 6.2 Forms

- One column. Labels above fields. Required fields are unmarked; optional ones say "optional".
- The first field is focused when the form opens. Tab order follows reading order. Enter moves to
  the next field and submits on the last one. Esc closes and asks only if something was typed.
- Validation runs when a field loses focus and again on Save. The Save button stays enabled and,
  when something is missing, scrolls to the field and says what is missing in plain words.
- Saving is instant (local). The sheet closes, the new row highlights in the list, and a toast
  offers Undo where undo is possible.
- Sensitive actions open a reason dialog: preset reasons as chips plus free text.

### 6.3 Tables and money

- Amounts are end-aligned, tabular, with the currency shown once in the column header.
- Negative amounts and refunds are `danger` text with a minus sign; never brackets, never red
  background.
- Owed balances are `warning`; zero balance is `textMuted`.
- Totals sit in a sticky footer row in `bodyStrong`.

## 7. Icons and illustration

- One icon set: Lucide, through the `AppIcons` class. The active rail item is marked by its pill, not by a different icon weight. (Phosphor was the first choice; its Flutter package no longer compiles with current Flutter.)
- Icons that imply direction (back, next, chevrons, send) mirror in RTL. Icons for real-world objects
  (phone, clock, check) do not.
- Every daily action shows icon and label together. Icon-only buttons are allowed for row actions
  and always have a tooltip.
- Illustrations are simple line drawings in `textMuted` with one `signal` accent, used only in empty
  states, onboarding and the practice run.

### 7.1 The brand mark

The brand kit lives in `assets/images/brandkit/` (read its `README-Brand-Guidelines.md`). The app ships only the trimmed copies in `assets/images/brand/` (1x, 2.0x, 3.0x), drawn through `lib/core/widgets/brand_logo.dart`:

- `BrandSymbol(height:)`: the gradient symbol alone (collapsed rail, narrow lock screen).
- `BrandLockup(height:, onDark:)`: symbol and wordmark (expanded rail, brand panel). `onDark` picks the light lettering.
- `BrandWordmark(height:, onDark:)`: the wordmark alone.

Scale by height only. Never stretch, rotate, recolour, shadow or outline the mark, and never redraw it with icons or text.

Platform icons come from the same kit: Windows `app_icon.ico`, macOS and iOS app icon sets, Android adaptive icon (foreground on #0B0F17, plus a monochrome layer for themed icons), web icons and favicon, Linux window icon, and the admin console favicon. The installed name is SYNAPSE everywhere; the Windows installer script is `windows/installer/synapse.iss`.

## 8. Keyboard and focus

- Everything reachable by mouse is reachable by keyboard.
- Focus ring: 2 px `primary` with a 2 px offset, visible on keyboard focus only.
- Fixed shortcuts: F2 New patient · F3 Book · F4 Check in · F5 Collect · F6 Queue · Ctrl+K Search ·
  Ctrl+S Save · Esc Close · Ctrl+L Lock · F1 Help for the focused field. Shortcuts are shown beside
  their actions and are the same in both languages.
- Lists: arrow keys move, Enter opens, type to jump.

## 9. Right-to-left

- Layout mirrors fully: rail, sheets, table column order, progress direction, toasts.
- Use start and end everywhere; `left` and `right` are forbidden in layout code.
- Stay left-to-right inside an RTL screen: numbers, money, times, phone numbers, patient codes,
  Latin names, and the calendar's time axis.
- Mixed names (Arabic name with a Latin code beside it) are wrapped with explicit direction so
  punctuation does not jump.
- Every screen is reviewed in Arabic first, because Arabic is the main language of the first users.

## 10. Voice and words

- Short sentences in everyday words, from the approved glossary (`docs/glossary.md`, one row per
  term in both languages). Egyptian everyday Arabic for the UI, not formal terms.
- Buttons are verbs that say what happens: "Collect 300", "Check in", "Close the day". Never "OK" or
  "Submit".
- Errors say what happened and what to do next. They never blame and never show codes.
- Confirmations repeat the object: "Cancel Mona's appointment on Tuesday 10:00?"
- Numbers that matter appear in the button or the step: "Collect the rest (150)".

## 11. Printed documents

Receipts, visit slips and statements follow the same system: IBM Plex, the clinic logo at the top,
one accent line in the clinic's brand colour, generous margins, tabular amounts, and the document
number and print time in the footer. They are designed for A5 and for 80 mm receipt paper, in black
and white first.

## 12. How it is built

```text
lib/core/theme/
  app_colors.dart        ThemeExtension with every colour token, light and dark
  app_typography.dart    Text styles per language
  app_sizes.dart         Spacing, radius, control heights, breakpoints
  app_motion.dart        Durations and curves
  app_shadows.dart       Depth levels
  app_theme.dart         ThemeData for light and dark, built only from the files above
lib/core/widgets/        App* components
lib/features/dev_gallery/  Every component in every state, switchable AR/EN and light/dark
```

- The **component gallery** is a real screen in every build (the clinic PCs need its Speech test);
  its sample-data tools stay debug-only. A component is added to the gallery in
  the same task that creates it, so the design system can be seen running from slice 001.
- Golden tests cover the core components in four combinations: light and dark, Arabic and English.
- A lint check fails the build on `Color(0x…)`, `Colors.`, `EdgeInsets.only(left:` or `right:`, and
  raw `TextStyle(` inside `lib/features`.

## 12.1 As built in slice 001

- Components that exist: `AppButton`, `AppIconButton`, `AppChip`, `AppStatusChip`, `AppTextField`,
  `AppHint`, `AppShortcut`, `AppSegmented`, `AppCard`, `AppSection`, `AppTable`, `AppListTile`,
  `AppAvatar`, `AppDialog` (`showAppConfirm`), `AppSideSheet`, `AppToast`, `AppBanner`,
  `AppEmptyState`, `AppSkeleton`, `AppErrorState`, `AppPageHeader`, `AppSearchOverlay`,
  `AppPhoneText`, `AppCodeText`, `AppDateText`, and the shell (`AppRail`, `AppTopBar`).
- Not yet built: `AppMoney`, `AppDateField` (dates are typed as day/month/year in a text field),
  `AppCombobox`, `AppSelect`, `AppCheckbox`, `AppSwitch`, `AppStepCard`, `AppPatientHeader` and the
  alert strip.
- Tokens added beyond section 2: `onRailStrong`, `railActive`, `scrim`, `shadow` and the
  `AppColors.transparent` constant (the rules check forbids raw colours in features).
- Icons are Lucide (see section 7).
- The gallery (`/dev/gallery`) and its pictures (`test/goldens/images`) are the visual record.

## 13. Screen checklist ("is it premium?")

A screen is not done until every line is true:

- [ ] Built only from `App*` components and tokens; passes the lint check.
- [ ] One primary action; it is visible at 1366 × 768 without scrolling.
- [ ] Looks right in Arabic and English, light and dark, at 1366, 1024 and 800 wide.
- [ ] All five data states exist and were looked at.
- [ ] Works with the keyboard only; focus order is natural; shortcuts are shown.
- [ ] Every amount, date and phone goes through `AppMoney`, `AppDateText`, `AppPhoneText`.
- [ ] Responds within 100 ms; no spinner on local work.
- [ ] Edges align to the 4-point grid; no orphan gaps; text never truncates a name without a tooltip.
- [ ] Words come from the glossary; a new receptionist understands each label without help.
- [ ] Sensitive actions ask for a reason; destructive ones repeat the object name.

## Sections that stand apart (reception feedback, Nov 2026)

Reception said the PC screens "run into each other". From now on:

- The page (`canvas`, light `#EDF0F4`) is clearly darker than the cards (`surface`, white). Borders
  are `#DCE1E8`.
- `AppCard` is depth level 1: border plus a soft shadow (`shadow` at 6%, blur 12, y 2).
- Every section header is `AppSectionHeader`: an icon on a soft coloured square (`AppSectionIcon`,
  primary by default or a `tag()` colour), the title, what is beside it, and a line under it.
  `AppSection` and the Desk's `DeskBlock` use it; give each block its own icon and colour.
- A screen with several groups names them: the Desk has three zones, Doctors and rooms, Reception
  work, and Money and the day, each a `title` heading with a primary icon over its cards, 24 apart.
