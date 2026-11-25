# Feature Specification: Obsidian Glass (زجاج أسود) design-system refresh

**Feature Branch**: `020-obsidian-glass`

**Created**: 2026-11-25

**Status**: Draft

**Input**: User description: "Design-system refresh to direction 2 'Obsidian Glass / زجاج أسود' chosen by the owner from
`docs/design/design-directions.html`. The app must look futuristic, premium, elite and characteristic; interactive
isometric line figures (Hairline) make it feel friendly and professional. Dark is the primary theme with a matching
light theme; glass and blur are used sparingly with a performance fallback (low-end PCs, reduced motion, a setting)
and a measured frame budget; WCAG AA in both themes; Arabic quality (font metrics, tabular money digits); the shared
component API stays stable so screens need no rewrite; every golden picture is regenerated and reviewed; Hairline
figures in empty states, the lock screen, section heroes and onboarding, never on dense data screens; reduced motion
respected; delivered in shippable phases (tokens → typography and fonts → core components → shell and rail → screens
polish → Hairline figures → goldens and QA), with the admin console as a later optional phase; DESIGN_SYSTEM.md
updated."

## Sources

- `docs/design/design-directions.html`, Direction 2 "Obsidian Glass" (data block `id: 'd2'` and the `.d2` CSS): the
  personality, the light and dark token tables, chart and temperature colours, type scale and fonts, radii, depth and
  glass, motion, icon style, Hairline usage, the live components, the three screens (Desk, Inbox, Reports › Growth),
  the lock and PIN screen, and its Flutter notes and risks. Where this spec and the page differ, this spec wins and
  says why.
- `docs/DESIGN_SYSTEM.md` v1.0 (binding today), `.specify/memory/constitution.md` 1.4.0 (Principles VI, VII, XIII).
- `@lucasmarkes/hairline` 0.5.1 (MIT): thirty-three isometric line figures that answer the pointer.

## Baseline: what the app already has

- Every colour, size, depth, motion and text style is a token (`AppColors`, `AppSizes`, `AppShadows`, `AppMotion`,
  `AppTypography`); screens never use raw colours or text styles, and an automated check enforces it.
- About sixty shared `App*` components, a component gallery that runs in every build, and 173 golden pictures
  (56 subjects × light/dark × Arabic/English, plus whole screens at 1366 wide).
- Light is the default theme today; dark exists through the same token names. Each PC keeps its own theme and
  display size (Settings › This PC).
- Fonts are IBM Plex Sans and IBM Plex Sans Arabic, bundled (the app is offline). Receipts and printed documents use
  the same bundled IBM Plex.
- The design system says "no gradients on controls" and "no bounce"; the chosen direction relaxes both, deliberately
  and narrowly (FR-012, FR-027).

## Clarifications needed

None block planning. Every open choice has a recommended answer in **Owner decisions** at the end (in Egyptian Arabic,
recommendation in brackets); the plan is built on the recommended answers.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - The whole app wears the Obsidian palette, dark first, with a matching light theme (Priority: P1)

A receptionist opens SYNAPSE on a PC that never chose a theme and sees the new deep obsidian dark theme: near-black
canvas with a faint violet glow at the top start and a cyan glow at the bottom end, violet primary actions, cyan as the
single accent, and calm, readable status colours. A PC that already chose light keeps light, and the light theme is
the same system in daylight colours, not a lesser copy. Every existing screen changes look without being rebuilt,
because only the token values and the inside of shared components change.

**Why this priority**: The palette is the largest visible change for the least risk; it proves the "same names, new
values" promise and is shippable on its own.

**Independent Test**: Launch the app on a fresh PC: the Desk, Patients, Inbox, Reports and Settings screens show the
Obsidian dark palette; switch to light in Settings › This PC and back; check both in Arabic and English. No screen
file changed.

**Acceptance Scenarios**:

1. **Given** a PC with no saved theme, **When** the app starts, **Then** it opens in the Obsidian dark theme.
2. **Given** a PC whose saved theme is light, **When** the refresh is installed, **Then** it stays light, in the
   Obsidian light colours.
3. **Given** any screen in either theme and language, **When** its text, icons, control outlines and chart marks are
   measured, **Then** every pair meets WCAG AA (text 4.5:1, large text, outlines and chart marks 3:1).
4. **Given** a status, temperature or money state, **When** it is shown, **Then** it carries a word or an icon as well
   as its colour.

---

### User Story 2 - Text and numbers read beautifully in Arabic and English (Priority: P1)

Titles and big figures are set in a technical geometric face (Space Grotesk for Latin, Noto Kufi Arabic for Arabic),
running text in a clear sans (Inter for Latin, Noto Kufi Arabic for Arabic), money, times, phones and codes in aligned
(tabular) digits that stay left-to-right inside Arabic. Arabic lines are taller so no diacritic or tall letter is
clipped. Everything works with no internet.

**Why this priority**: Typography is half of "premium" and the biggest Arabic risk; it must land early so every later
phase is reviewed with the final fonts.

**Independent Test**: Open the gallery's Typography section and the Desk in Arabic and English with no network:
every style renders in the new faces, columns of amounts align digit under digit, nothing is clipped at 100% and
125% display size.

**Acceptance Scenarios**:

1. **Given** a PC with no internet, **When** the app starts, **Then** all text renders in the new bundled fonts (no
   fallback boxes, no download).
2. **Given** a column of amounts in a table, **When** shown in Arabic or English, **Then** digits align vertically and
   read left-to-right.
3. **Given** Arabic running text in a 40-px control or a 44-px table row, **When** shown at every display size,
   **Then** no glyph is clipped and the control height is unchanged.
4. **Given** a printed receipt or visit slip, **When** printed after the refresh, **Then** it looks exactly as before
   (printing keeps IBM Plex, black and white).

---

### User Story 3 - Shared components become Obsidian Glass, with glass used sparingly and a performance fallback (Priority: P1)

Buttons, fields, chips, cards, tables, tabs, sheets, dialogs, toasts, banners, KPI tiles and the other shared
components take the new shapes (larger radii, pill chips), the glass depth (translucent cards with a 1-px top light
line, a coloured glow under the one primary button, a cyan focus ring with a soft halo) and the new motion. Real
background blur appears only on things that float above the page (dialogs, side sheets, menus, the search overlay,
toasts, the lock card), never behind tables or long lists, which stay solid. Each PC has a "Visual effects" setting
(Automatic, Full, Light, Off); Automatic measures the PC's own frame times and steps down by itself when the PC
struggles. The system "reduce motion" choice, or the app's own "Reduce motion" switch, removes movement but keeps every
state readable.

**Why this priority**: Components carry the look into every screen; the effects levels are what make glass safe on
modest reception PCs.

**Independent Test**: Open the gallery in all four combinations (light/dark × Arabic/English) and each effects level:
every component shows its five states (default, hover, focus, pressed, disabled); switch Visual effects between the
four levels and see blur appear and disappear on a side sheet while tables stay solid; turn on Reduce motion and see
sheets appear without sliding.

**Acceptance Scenarios**:

1. **Given** any screen, **When** it shows a table, a list longer than one screen, a form or the queue, **Then** those
   surfaces are solid (no translucency, no blur behind them).
2. **Given** Visual effects is Automatic on a PC that misses the frame budget, **When** the app measures it, **Then**
   it steps down to Light (no live blur) within two seconds of sustained misses and remembers it on that PC.
3. **Given** Visual effects is Off, **When** any screen is shown, **Then** surfaces are opaque, the canvas glow is
   gone, figures rest, and nothing else changes (same layout, same words).
4. **Given** reduce motion is on (system or app), **When** a sheet opens or a page changes, **Then** it appears with
   at most a fade, no slide, no overshoot, no blur-in.
5. **Given** a screen built before the refresh, **When** the refreshed components are used, **Then** it compiles and
   behaves unchanged (same constructor parameters, same keyboard behaviour, same sizes and hit targets).

---

### User Story 4 - The shell feels like a night cockpit: rail, top bar and canvas (Priority: P2)

The navigation rail is a deep obsidian strip; the active item sits on a soft violet pill with a thin luminous edge and
a cyan icon with a faint glow. The top bar is a translucent strip over the canvas glow; the canvas carries two static
light pools (violet and cyan). On Windows the window's own title bar follows the app's theme (dark title bar in the
dark theme). In Arabic the rail sits on the right.

**Why this priority**: The shell frames every screen; it is visible all day but depends on the tokens and components.

**Independent Test**: Start the app in each theme and language; move through all rail items; resize from 1366 to 900
to 800 wide (labels collapse to icons); on Windows check the title bar colour follows the theme switch.

**Acceptance Scenarios**:

1. **Given** the dark theme, **When** the app runs on Windows, **Then** the window title bar is dark; in the light
   theme it is light.
2. **Given** any rail item, **When** it is active, **Then** it is marked by its pill and luminous edge, never by a
   different icon, and the mark is visible in Off effects too.
3. **Given** effects Light or Off, **When** the canvas is drawn, **Then** it costs no work per frame after the first
   paint.

---

### User Story 5 - The daily screens are polished to the approved mock-ups (Priority: P2)

The Desk, the Inbox, Reports › Growth and the lock/PIN screen match the direction's mock-ups at 1366 × 768: one
gradient-thread "hero" card per screen at most (for example "Synapse earned you"), luminous KPI figures, the "now"
ticket marked with the brand gradient, and the brand gradient on funnel bars. Changes are limited to choosing which
existing component variant a screen uses; no screen is rewritten.

**Why this priority**: These are the screens the owner and reception judge in the first minute.

**Independent Test**: Put each of the four screens side by side with the mock-up in `docs/design/design-directions.html`
in both themes and languages at 1366 × 768; the primary action is visible without scrolling; the screen checklist
(DESIGN_SYSTEM §13) passes.

**Acceptance Scenarios**:

1. **Given** the Desk at 1366 × 768, **When** it opens, **Then** the primary action is visible without scrolling and
   at most one card carries the gradient thread.
2. **Given** Reports › Growth, **When** it shows KPI tiles, **Then** figures use the figure style with tabular digits
   and each delta has an arrow and a sign as well as colour.
3. **Given** the lock/PIN screen, **When** it is shown, **Then** the PIN dots and keypad digits use the numeral face,
   always left-to-right.

---

### User Story 6 - Hairline figures make empty moments friendly (Priority: P2)

Interactive isometric line figures appear where the screen has no data to show: a live field of pillars on the
onboarding (setup wizard) and section heroes, a vault dial on the lock screen, a phone in layers when WhatsApp is not
connected yet, a hub with links when there are no automation flows, and a bar chart at zero when a report period has
no figures. They answer the mouse, keyboard focus and touch; they play on their own only on the lock screen, the
onboarding and section heroes; they rest when reduce motion is on; they never appear inside tables, the queue, the
cash desk or any screen dense with data.

**Why this priority**: The owner asked for the figures to make the product friendly and professional; they depend on
nothing else being finished except the tokens.

**Independent Test**: Open Inbox with WhatsApp not connected, Automation with no flows, a report period with no
figures, the lock screen and the setup wizard; move the mouse over each figure and see it answer; turn on reduce motion
and see them rest but still answer; check they never appear on the Desk, Queue, Patients list or Money screens with
data.

**Acceptance Scenarios**:

1. **Given** a first-use empty state listed in FR-041, **When** it is shown, **Then** it shows its figure, one
   sentence and one action, and the figure answers the pointer.
2. **Given** the lock screen, **When** nobody touches the PC, **Then** the vault figure plays its own loop, and stops
   using work when the screen is not visible.
3. **Given** a screen reader, **When** it reaches a figure, **Then** it reads a short description in the UI language.
4. **Given** reduce motion or effects Off, **When** a figure is shown, **Then** it rests, and still answers the
   pointer.

---

### User Story 7 - The admin console matches the new look (Priority: P3, optional)

The Synapse team's web admin console (`admin/index.html`) takes the same Obsidian tokens, fonts and figures, so the
product feels like one brand. This phase is optional and comes after the app is done.

**Why this priority**: Only the Synapse team sees the console; it does not affect clinics.

**Independent Test**: Open the console in a browser offline-cached and online; check colours, fonts and both themes;
nothing about its behaviour changes.

**Acceptance Scenarios**:

1. **Given** the console, **When** it loads, **Then** it uses the Obsidian light and dark tokens and the same font
   families, served with the console (no third-party font requests).

---

### Edge Cases

- **Low-end or virtual PCs** (Core i3 with integrated graphics, remote desktop, a Linux PC on software rendering):
  Automatic steps down to Light and, if still over budget, to Off; the choice is remembered per PC; a person can always
  choose a level by hand, and a hand choice is never overridden.
- **A PC that improves** (driver update): Automatic never steps up by itself during a session; it re-checks once at the
  next start.
- **Glass behind text**: text over a translucent surface is checked against the worst background it can sit on (the
  brightest glow point in light, the canvas in dark); if a pair fails, that surface is solid.
- **Neon fatigue**: no more than three glowing elements are visible on one view (the primary button, the active rail
  item, the keyboard focus ring); status chips never glow.
- **A screen full of alerts**: chips, banners and alert strips stay flat; the medical alert strip stays solid `danger`
  with white text, full width, never translucent.
- **Display size 80% to 125% and system text up to 1.3** (1.0 on Linux): no clipped Arabic, no overflow; the figures
  scale with their box.
- **Mixed Arabic and Latin on one line** ("Synapse كسّبك"): both scripts share one baseline rhythm.
- **Arabic-Indic digits setting**: digits switch as today; money stays tabular.
- **Printing**: receipts, slips and statements are unchanged (black and white, IBM Plex).
- **Fonts missing from an old build cache**: the app falls back to the bundled IBM Plex, never to a download.
- **Hairline figure on a translucent surface**: the figure's plates must be filled with the solid colour beneath; a
  figure is placed only on solid surfaces or the canvas.
- **Pointer leaves the window, or the window is minimised**: figures and the effects meter stop working.
- **Touch density** (tablet, touch on a desktop): figures answer touch drags; hit targets unchanged (48 × 48).
- **Goldens on a different Flutter version**: the existing 1% tolerance stays; a change above it is reviewed.
- **Another slice adds a component during the refresh** (spec 019 is being built now): new components use the token
  names, so they inherit the new look; any colour 019 adds is mapped in the token contract.

## Requirements *(mandatory)*

### Functional Requirements

**Palette and tokens (US1)**

- **FR-001**: The app MUST provide the Obsidian dark and Obsidian light palettes with the exact values in
  [data-model.md](data-model.md) §1, through the existing token names, plus the new tokens listed there (accent,
  glass fills, glow, ambient light pools, brand and primary gradients, chart palette of six, temperature palette of
  six pairs, Hairline colours).
- **FR-002**: Dark MUST be the default theme for a PC that never chose one; a PC's saved choice MUST be kept.
- **FR-003**: Every text, icon, control-outline and chart-mark pair defined by the tokens MUST meet WCAG AA (4.5:1 for
  text, 3:1 for large text, outlines, focus rings and chart marks) in both themes, including text over every
  translucent surface against its worst possible background; an automated test MUST fail the build when a pair fails.
- **FR-004**: The light accent (cyan) MUST NOT be used for body text (3.5:1); text that needs the accent hue uses
  `care`.
- **FR-005**: Meaning MUST never be carried by colour alone (unchanged rule, re-verified for every recoloured
  component).
- **FR-006**: The radius scale MUST become xs 5 · sm 9 · md 12 · lg 18 · xl 26 · full (pills for chips), mapped onto
  the existing radius token names so every component follows without code changes in screens.
- **FR-007**: Spacing (4-point grid) and density (40/44 desktop, 48/56 touch, minimum hit targets) MUST stay unchanged.

**Typography (US2)**

- **FR-008**: Display, headline and the new `figure` style MUST use Space Grotesk (Latin) with Noto Kufi Arabic
  (Arabic); title, subtitle, body, label and caption MUST use Inter (Latin) with Noto Kufi Arabic (Arabic); codes and
  key hints MAY use JetBrains Mono. All fonts MUST be bundled with the app under open licences; nothing is fetched at
  runtime.
- **FR-009**: The type scale MUST be: display 40/46 · headline 26/34 · title 18/26 · subtitle 16/24 · body 14/24 ·
  bodyStrong 14/24 · label 13/18 · caption 12/16 · figure 44/48 (weights 600, 600, 600, 500, 400, 600, 500, 400, 500).
  Arabic adds +4 to the line height of running text (body, bodyStrong, subtitle) and +2 to all other styles.
- **FR-010**: Money, times, phone numbers, patient codes, ticket numbers, PIN digits and KPI figures MUST use tabular
  digits in the numeral face and stay left-to-right in both languages.
- **FR-011**: Printed documents MUST keep their current fonts and look.

**Components, glass and effects (US3)**

- **FR-012**: The primary button MUST carry the primary gradient with a 1-px inner top highlight and a soft coloured
  glow beneath it; secondary, soft, ghost and danger buttons MUST stay flat. Gradients on other controls stay
  forbidden.
- **FR-013**: Cards, panels and KPI tiles MUST use the glass panel look (translucent fill over the canvas, 1-px top
  light line, soft long shadow) at effects Full and Light, and a solid look at Off.
- **FR-014**: Tables, lists longer than one screen, forms, the queue, the calendar grid, the cash desk and the medical
  alert strip MUST always be solid.
- **FR-015**: Real background blur MUST be used only on floating layers (dialog, side sheet, menu and popover, search
  overlay, toast, the lock card), at most two blurred regions visible at once, and only at effects Full.
- **FR-016**: Each PC MUST have a "Visual effects" setting in Settings › This PC with Automatic (default), Full, Light
  and Off, kept on that PC only, applied at once without restart.
- **FR-017**: Automatic MUST measure the PC's own frame times during use and step down one level when the frame budget
  (FR-020) is missed for two seconds of activity, remember the level on that PC, never step up during a session, and
  re-check once at the next start; a level chosen by hand MUST never be changed by the app.
- **FR-018**: The app MUST honour the system "reduce motion" setting and MUST offer its own "Reduce motion" switch in
  Settings › This PC (either one turns motion off): durations become zero except opacity fades; no slide, overshoot,
  blur-in or glow pulse; figures rest.
- **FR-019**: The keyboard focus ring MUST be a 2-px accent ring with a 2-px gap and a soft accent halo, shown on
  keyboard focus only, and visible at every effects level.
- **FR-020**: Frame budget: on the reference low-end PC (Assumptions) at 1366 × 768, during the scripted scenario
  (scroll a 500-row table, open and close a side sheet 10 times, switch rail items 10 times, open the search overlay),
  at effects Automatic: at least 95% of frames within 16.7 ms, 90th-percentile raster time at most 12 ms and build time
  at most 8 ms, and opening a side sheet drops at most 2 frames.
- **FR-021**: The gallery MUST include a frame meter that runs the scripted scenario on the PC it is on and shows the
  results (percentiles and frames over budget) so the budget can be checked on real clinic PCs.
- **FR-022**: The public constructors, parameters, sizes, keyboard behaviour and semantics of every shared component
  MUST stay compatible; new looks are reached by new optional parameters or by token values, never by renaming or
  removing parameters. No screen file needs to change to compile.
- **FR-023**: New shared components needed by the direction (the glass surface and the effects scope) MUST be added
  to the gallery and the design system in the same task that creates them.
- **FR-024**: Icons MUST stay Lucide through `AppIcons`, drawn at the stroke weight nearest 1.5 px; the active rail icon
  is accent-coloured with a faint glow; directional icons mirror in Arabic; status icons sit in translucent circles.
- **FR-025**: Status and temperature chips MUST become pills with a tinted fill and a 35% border of their own colour,
  with no glow.

**Shell (US4)**

- **FR-026**: The rail, top bar and canvas MUST follow the direction: obsidian rail with a faint top sheen and a 1-px
  end border; active item on a translucent violet pill with a luminous inner edge; translucent top bar; canvas with two
  static light pools (violet top-start, cyan bottom-end), mirrored in Arabic; all drawn once and not repainted per
  frame.
- **FR-027**: Motion MUST use instant 140 ms, quick 240 ms, gentle 420 ms; standard curve (0.22, 1, 0.36, 1); the
  emphasized curve with a slight overshoot (0.34, 1.3, 0.64, 1) MUST be used only for side sheets and dialogs entering;
  lists and data never bounce. Pages enter with a fade and an 8-px rise, plus a blur-in only at effects Full.
- **FR-028**: On Windows the window title bar MUST follow the app's theme.

**Screens (US5)**

- **FR-029**: The Desk, Inbox, Reports › Growth and the lock/PIN screen MUST match the direction's mock-ups at 1366 ×
  768 in both themes and languages, using only shared components and tokens.
- **FR-030**: At most one card per screen MAY carry the brand-gradient thread (border or top line).
- **FR-031**: The "now" queue ticket and funnel bars MAY use the brand gradient; KPI figures use the luminous figure
  style (text to primary tint); nothing else uses gradients.
- **FR-032**: Screen changes MUST be limited to choosing component variants and placing figures; every screen file
  stays under its size limit and passes the UI rules check.

**Hairline figures (US6)**

- **FR-033**: The app MUST draw the Hairline figures itself (no embedded browser, nothing downloaded), faithful to the
  original geometry and pointer response, offline, in both themes, with the original MIT licence and author credited in the
  app's licences page and in the source.
- **FR-034**: The first set MUST be: terrain (pillars rising around the pointer), vault (dial and bolts), phone (layers),
  hub (tiles on links) and plot (bars at zero).
- **FR-035**: Figures MUST use the Hairline colour tokens (dark: lit cyan, violet edges; light: lit violet, grey
  edges), stroke 0.8 px, intensity 0.8 (vault 0.7), and their plates MUST be filled with the solid colour beneath.
- **FR-036**: Figures MUST answer mouse movement, touch drags and keyboard focus; they MUST play on their own only on
  the lock screen, the onboarding and section heroes; in empty states they answer the pointer only.
- **FR-037**: Figures MUST rest (no self-play, no springs) under reduce motion or effects Off, and still answer the
  pointer.
- **FR-038**: A figure MUST do no work while it is at rest, off screen, or its route is not visible.
- **FR-039**: Each figure MUST have an accessible description in Arabic and English and is otherwise decorative (not
  focusable unless it has keyboard behaviour).
- **FR-040**: Figures MUST NOT appear inside tables, lists, the queue, the calendar, the cash desk, forms, or any
  screen while it shows data; at most one figure per view.
- **FR-041**: Figures MUST appear in: the lock/PIN screen (vault), the setup wizard and practice run welcome (terrain,
  playing), Inbox with WhatsApp not connected and Inbox first use (phone), Automation with no flows (hub), Reports and
  Growth for a period with no figures (plot), and section heroes where the screen has one (terrain); every other empty
  state keeps its icon.
- **FR-042**: `AppEmptyState` MUST accept an optional figure in place of its icon without changing existing calls.

**Quality, documents and later phases**

- **FR-043**: Every golden picture MUST be regenerated in the phase whose change moves it, reviewed by a person side by
  side with the old picture, and committed only after review; new goldens MUST cover each effects level for the glass
  components and each figure at rest in both themes.
- **FR-044**: `docs/DESIGN_SYSTEM.md` MUST be updated in the same phase as each change (character, colour, type,
  shape and depth, motion, glass and effects levels, icons and Hairline, components) and bumped to v2.0 when the
  refresh is complete; the constitution's technology table MUST be amended for the new fonts in its own commit.
- **FR-045**: Each phase MUST be shippable on its own: after any phase, `main` builds and launches on Windows, every
  test passes, and the app is consistent (no half-old, half-new component on one screen).
- **FR-046**: The admin console restyle (US7) MUST reuse the same token values and bundled fonts, and MAY be skipped
  without affecting the app.

### Key Entities

- **Design token set**: the named colours (per theme), gradients, radii, depths, motion durations and curves, type
  styles and Hairline colours; one source of truth read by every component.
- **Visual effects level**: Automatic, Full, Light or Off, kept per PC; with the level Automatic last decided and why.
- **Motion preference**: the system's reduce-motion flag combined with the app's own switch, per PC.
- **Frame sample**: build and raster durations of recent frames, used by Automatic and the frame meter; never stored
  beyond the session except the decided level.
- **Hairline figure**: a kind (terrain, vault, phone, hub, plot), intensity, whether it plays, its description, and
  its colours.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% of token colour pairs pass WCAG AA in both themes (automated), and a manual audit of the four
  mock-up screens finds no failing pair.
- **SC-002**: On the reference low-end PC at Automatic, the scripted scenario meets the frame budget of FR-020; on the
  same PC at Off, at least 99% of frames are within 16.7 ms.
- **SC-003**: App start to first screen grows by at most 300 ms and memory by at most 30 MB compared with before the
  refresh, on the reference PC.
- **SC-004**: Zero screen files need edits to compile after phases 1 to 4 (tokens, fonts, components, shell).
- **SC-005**: Every golden picture (173 today plus the new ones) is regenerated and signed off by a reviewer, with
  zero clipped Arabic glyphs found at 80%, 100% and 125% display size.
- **SC-006**: In a hallway test, the owner and at least two receptionists describe the app as "premium" or "modern"
  in their own words, and a receptionist completes register → book → check in → collect without help, as before.
- **SC-007**: After a full 8-hour shift in the dark theme, receptionists rate eye comfort at least as good as the old
  light theme (3 of 3 asked), or switch to light themselves without help.
- **SC-008**: Each of the five Hairline figures answers the pointer within one frame and uses no measurable CPU at
  rest.
- **SC-009**: Each phase is released to the pilot clinics separately with no rollback.

## Assumptions

- The reference low-end PC is the weakest reception PC in the pilots: about Core i3 (7th generation), Intel HD/UHD 620
  graphics, 8 GB RAM, 1366 × 768, Windows 10; the owner provides one (or its exact model) for measurement.
- The owner's choice of direction 2 is final; values in the direction page are adopted as they are except where this
  spec narrows them for readability or performance (no chip glow, a neon budget of three, solid data surfaces, blur
  only on floating layers, overshoot only on sheets and dialogs).
- Space Grotesk, Inter, Noto Kufi Arabic and JetBrains Mono are used under the SIL Open Font License; Hairline under MIT
  with attribution.
- Linux PCs are supported with the same rules; window-level translucency (Mica, acrylic, transparent windows) is not
  used on any platform.
- Western digits stay the default in both languages; the clinic's Arabic-Indic setting still works.
- Phones are out of scope as today; tablet density is unchanged.
- Spec 019 (Reports) is being built in parallel; it uses token names only, and any colour it adds is mapped by this
  refresh.

## Dependencies

- Spec 019 components (KPI tiles, delta chips, funnel, rating card, suggestion card) are restyled through the same
  tokens; if 019 merges after a phase of this refresh, its goldens are regenerated in the next phase.
- The owner provides the reference PC (or its model) and access to a pilot reception for the Arabic and eye-comfort
  checks.

## Out of Scope

- Printed documents, receipts and PDFs (stay on the current system).
- New screens, new navigation items or new behaviour; renaming any component or token.
- Phone layouts; window-level transparency effects of the operating system.
- Hairline figures beyond the first five, and drawing custom figures (later, through the same engine).
- The marketing website and the app icon (unchanged brand mark).

## Owner decisions and actions (for Karim)

### أ. قرارات محتاجين تأكيدك (المقترح بين القوسين)

1. **الغامق هو الافتراضي:** أي جهاز عمره ما اختار ثيم يفتح غامق؛ الأجهزة اللي اختارت فاتح تفضل فاتح، وأي حد يغيّر من «الإعدادات › الجهاز ده». **(موافق)**
2. **الزجاج بحساب:** الكروت والبانلز «زجاج» شفاف على التوهّج من غير blur حقيقي (شكله نفس الشيء وتمنه صفر). الـ blur الحقيقي بس في الحاجات اللي بتطلع فوق الشاشة (النوافذ الجانبية، الـ dialogs، القوايم، البحث، الـ toast، كارت شاشة القفل)، ومش أكتر من اتنين في نفس الوقت. **الجداول والقوايم الطويلة والفورمز والطابور والكاشير دايماً صلبة.** **(موافق)**
3. **إعداد «المؤثرات» في «الجهاز ده»:** تلقائي (الافتراضي) · كامل · خفيف · من غير. «تلقائي» بيقيس سرعة الجهاز نفسه وينزل لوحده لو الجهاز بيقطّع، ويفتكر ده على الجهاز. لو حد اختار بإيده، البرنامج عمره ما يغيّر اختياره. **(موافق)**
4. **«تقليل الحركة»:** بنحترم إعداد ويندوز، وكمان نحط مفتاح «قلّل الحركة» في «الجهاز ده» للي بيدوخ من الحركة. **(موافق)**
5. **الخطوط:** Space Grotesk للعناوين والأرقام الكبيرة، Inter للنص الإنجليزي، Noto Kufi Arabic للعربي، كلهم جوه البرنامج (من غير نت). **لو الكوفي طلع متعب في النص الطويل بعد تجربة الاستقبال، نرجع IBM Plex Sans Arabic للنص بس ونسيب الكوفي للعناوين.** **(موافق)**
6. **الأرقام والفلوس:** Space Grotesk بأرقام متساوية العرض (tabular). لو الخط طلع مفيهوش الخاصية دي، الجداول تاخد أرقام Inter والكروت الكبيرة تفضل Space Grotesk. **(موافق)**
7. **الطباعة والإيصالات:** زي ما هي (IBM Plex أبيض وأسود)، لأن النيون والزجاج ما بيتطبعوش. **(موافق)**
8. **«ميزانية النيون»:** التوهّج لـ ٣ حاجات بس في الشاشة: الزرار الأساسي، العنصر النشط في الشريط، وحلقة التركيز بالكيبورد. **الشيبس (الحالات والحرارة) من غير توهّج** عشان الشاشة المليانة تنبيهات ما تبقاش «دوشة». ده أهدى من صفحة الاتجاه. **(موافق)**
9. **الحركة:** النوافذ الجانبية والـ dialogs بس بتدخل بـ overshoot خفيف؛ القوايم والبيانات عمرها ما «تنط». الـ blur-in للصفحات في «كامل» بس. **(موافق)**
10. **رسومات Hairline:** terrain (أعمدة) للـ onboarding وأبطال الأقسام، vault (خزنة بقرص) لشاشة القفل، phone للرسايل لما واتساب مش متربط، hub للأتمتة لما مفيش flows، plot للتقارير لما الفترة فاضية. **بتتحرك لوحدها بس في شاشة القفل والـ onboarding وأبطال الأقسام؛ في الحالات الفاضية بترد على الماوس بس.** ممنوعة في الجداول والطابور والكاشير وأي شاشة فيها بيانات. **(موافق)**
11. **Hairline جوه البرنامج:** البرنامج بيرسم الرسومات الخمسة بنفسه (رسم مباشر، من غير متصفح جوه البرنامج ومن غير نت)، مع ذكر صاحبها وترخيص MIT في صفحة التراخيص. **(موافق؛ التفاصيل في research.md)**
12. **الكروت المميزة:** كارت واحد بس في الشاشة ياخد «خيط التدرّج» (زي «Synapse كسّبك»)، وتذكرة «اللي جوه دلوقتي» وأعمدة القمع بالتدرّج. باقي الحاجات من غير تدرّج. **(موافق)**
13. **شريط عنوان ويندوز** يمشي مع ثيم البرنامج (غامق مع الغامق). **(موافق)**
14. **ترتيب المراحل:** التوكنز ← الخطوط ← المكوّنات ← الشريط والإطار ← تظبيط الشاشات ← رسومات Hairline ← الـ goldens والمراجعة. **كل مرحلة تتنزل للعيادات لوحدها.** أول نسخة نوصي إنها تنزل: الألوان + الخطوط مع بعض. **(موافق)**
15. **لوحة الأدمن (admin):** مرحلة اختيارية في الآخر، بعد ما التطبيق يخلص. **(موافق)**

### ب. مطلوب منك (مش كود)

1. **جهاز استقبال ضعيف للقياس** (أضعف جهاز في عيادات التجربة، حوالي Core i3 وكارت Intel HD وشاشة 1366)، أو موديله بالظبط، عشان نقيس ميزانية الفريمات (FR-020) قبل ما ننزّل الزجاج.
2. **تجربة الكوفي مع الاستقبال:** نص يوم على نسخة فيها الخطوط الجديدة، ونسأل سؤالين: «القراية مريحة؟» و«عينك تعبت آخر اليوم؟» (SC-007، بند ٥).
3. **مراجعة الـ goldens:** في آخر كل مرحلة بنبعتلك صفحة فيها كل صورة قديم/جديد جنب بعض؛ توافق أو تعلّق.
4. **الموافقة على التراخيص:** الخطوط الأربعة (OFL) وHairline (MIT) بيتذكروا في صفحة التراخيص جوه البرنامج.
5. **اختبار «premium» في الممر** (SC-006): إنت واتنين من الاستقبال تقولوا رأيكم بكلامكم بعد أول مرحلتين.
