# SYNAPSE Design System

Nov 25, 2026 · v2.0 (Obsidian Glass, specs/020; v1.0 was Nov 11, 2026)

The single source for how SYNAPSE looks, moves and speaks. Every screen is built from the tokens and
components here. If a screen needs something that is missing, the token or component is added here
first, then used. The constitution (Principle VI) makes this file binding.

## 1. Character

SYNAPSE is a night cockpit, calm in the details: a precise medical instrument drawn on dark glass.
Dark is the default (a PC that never chose opens dark) and light is its matching twin. A receptionist
looks at it for ten hours a day, so nothing shouts: depth comes from a few glass layers over a quiet
ambient canvas, data sits on solid surfaces, and the details (tabular numbers, a glowing active item,
a halo on focus, one figure that follows the pointer in an empty moment) carry the premium feel.

| Principle | What it means on screen |
| --- | --- |
| Calm | Neutral surfaces, one accent colour. Colour is used for meaning (status, money owed, alerts), never for decoration |
| Clear hierarchy | One primary action per view. The eye lands on it first, then on the data, then on everything else |
| Generous, not empty | Dense tables and schedules, but with steady rhythm: 4-point grid, aligned edges, consistent gaps |
| Crafted details | Tabular numbers, optical alignment, real empty states, focus rings, smooth 200 ms motion. Details are where "premium" lives |
| Honest feedback | Every action answers within 100 ms: pressed state, saved tick, sync dot. No spinner on local work |
| Bilingual by design | Arabic is not a translated English layout. Both directions are designed and reviewed |

What we avoid: gradients on controls (narrowed by Obsidian Glass: only the primary button, the hero card's thread, the gradient badge and funnel bars carry one, section 2.2a; none in a feature, only through `AppGlass`, `AppGradients` and the components, enforced by `tool/check_ui_rules.dart`), blur anywhere but a floating layer, overshoot anywhere but a side sheet or dialog entering, neon beyond the budget of three (the primary button's glow, the active rail item, the keyboard focus ring), drop shadows on flat lists, more than one accent colour on a
view, centred body text, icon-only buttons without labels for daily actions, modal on top of modal.

## 2. Colour tokens

**Obsidian Glass (specs/020, Direction 2 of `docs/design/design-directions.html`).** Colours are semantic
tokens in a `ThemeExtension` (`context.colors.surface`), never raw hex in a screen. **Dark is the default
theme**: a PC that never chose opens dark; a PC that chose light stays light (Settings › This PC). Light is a
full theme through the same tokens (bright receptions, printed slips beside the screen). Every token name
from v1.0 is kept; only values changed, and new tokens were added.

The values below live in `lib/core/theme/app_colors.dart` and are checked by
`test/core/theme/token_contrast_test.dart` (every pair listed in section 2.4).

### 2.1 Neutrals and brand

| Token | Light | Dark | Use |
| --- | --- | --- | --- |
| `canvas` | `#E8EAF1` | `#05060B` | App background behind cards and panels (with the ambient light pools) |
| `surface` | `#FAFAFD` | `#0E1019` | Solid cards, tables, forms, dialogs at the Off effects level |
| `surfaceSunken` | `#EFF0F6` | `#090A11` | Table header, disabled input fill, wells |
| `surfaceRaised` | `#FFFFFF` | `#161927` | Menus, popovers, dragged items, solid floating layers |
| `border` | `#D6D9E4` | `#23263A` | Dividers, card outlines |
| `borderControl` | `#7F859C` | `#5D6385` | Input and checkbox outlines (3:1 against surface) |
| `textPrimary` | `#0A0B14` | `#F4F5FB` | Names, amounts, headings |
| `textSecondary` | `#41465C` | `#ABB0C6` | Labels, supporting text |
| `textMuted` | `#5C6178` | `#868CA6` | Hints, placeholders, timestamps |
| `primary` | `#5B47E0` | `#9A8CFF` | Links, selection, checked controls (violet) |
| `primaryHover` | `#4A37C8` | `#B0A5FF` | Hover |
| `primaryPressed` | `#3D2BAE` | `#C4BBFF` | Pressed |
| `primarySoft` | `#ECE9FF` | `#1D1A40` | Selected row, active chip, soft button |
| `onPrimary` | `#FFFFFF` | `#0B0820` | Text and icons on the primary button |
| `accent` | `#0891B2` | `#22D3EE` | **The one accent** (cyan): focus ring, active rail icon, selected tab underline, Hairline lit stroke. Never body text in light (3.5:1) |
| `signal` | = `accent` | = `accent` | Kept as an alias: brand dot, illustrations |
| `rail` | `#0B0C16` | `#07080F` | Navigation rail background |
| `onRail` | `#B7BCD2` | `#A3A9C0` | Rail icons and labels |
| `onRailStrong` | `#FFFFFF` | `#FFFFFF` | Active and hovered rail item, brand name |
| `railActive` | `#249A8CFF` | `#249A8CFF` | The translucent violet pill behind the active rail item (was a solid primary pill) |

**Accent rule (FR-004).** There is one accent. Violet (`primary`) is the brand and the selection colour; cyan
(`accent`) marks focus and "where you are". A view uses the accent for those and nothing else. Colour is for
meaning, never decoration.

### 2.2 Meaning

Each has a strong tone (text, icon, solid fill) and a soft tone (background of chips and banners).

| Meaning | Light strong / soft | Dark strong / soft | Use |
| --- | --- | --- | --- |
| `success` | `#0F7A4D` / `#E2F6EC` | `#34E39A` / `#0B2A1F` | Paid, saved, synced, completed |
| `warning` | `#965800` / `#FCF0DA` | `#FFC857` / `#2C2210` | Balance owed, waiting, offline for long |
| `danger` | `#C0264A` / `#FCE8EE` | `#FF6B81` / `#2E1119` | Medical alert strip, void, refund, error |
| `info` | `#1C64C2` / `#E5EEFB` | `#5AB8FF` / `#0C2236` | Hints, guided steps, neutral notices |
| `scrim` | `#660A081E` | `#8C000000` | Behind dialogs and side sheets |
| `shadow` | `#281E78` | `#000000` | The tint of shadows (violet in light, black in dark) |

Flow kinds (specs/017, decision 3) have their own pair, used only for the Care and Sales marks of Automation.
Sales moved off violet (violet is now the brand) to magenta:

| Kind | Light strong / soft | Dark strong / soft |
| --- | --- | --- |
| `care` | `#0E7490` / `#E0F4F8` | `#22D3EE` / `#0A2A33` |
| `sales` | `#A21C86` / `#FBE7F5` | `#FF8BE0` / `#2E1028` |

Lead temperatures (`AppTemperatureChip`, `AppColors.temperature`, in the order of `AppTemperature`; words and
icons unchanged):

| Temperature | Light fg / bg | Dark fg / bg |
| --- | --- | --- |
| hot (ready) | `#BE1E3C` / `#FCE8EC` | `#FF7A8A` / `#331019` |
| warm (interested) | `#945700` / `#FCF0DA` | `#FFC857` / `#2E2310` |
| cold (quiet) | `#1C64C2` / `#E5EEFB` | `#6CC4FF` / `#0D2538` |
| not interested | `#555A6E` / `#ECEDF2` | `#A4A9BD` / `#1B1D29` |
| unreachable | `#8A2FB8` / `#F4E8FB` | `#D59CFF` / `#27153A` |
| not yet (new) | `#0E6F8A` / `#E0F4F8` | `#22D3EE` / `#0A2A33` |

Patient tags (`tagPalette`, eight pairs, `color_index` 0 to 7):

| # | Light fg / bg | Dark fg / bg |
| --- | --- | --- |
| 0 | `#4A37C8` / `#ECE9FF` | `#B0A5FF` / `#1D1A40` |
| 1 | `#0E6F8A` / `#E0F4F8` | `#22D3EE` / `#0A2A33` |
| 2 | `#A21C86` / `#FBE7F5` | `#FF8BE0` / `#2E1028` |
| 3 | `#945700` / `#FCF0DA` | `#FFC857` / `#2E2310` |
| 4 | `#BE1E3C` / `#FCE8EC` | `#FF7A8A` / `#331019` |
| 5 | `#0F7A4D` / `#E2F6EC` | `#34E39A` / `#0B2A1F` |
| 6 | `#555A6E` / `#ECEDF2` | `#A4A9BD` / `#1B1D29` |
| 7 | `#1C64C2` / `#E5EEFB` | `#6CC4FF` / `#0D2538` |

Chart series (`AppColors.chart`, in order, 3:1 or more on `surface`): light `#5B47E0 #0891B2 #C026A0 #0F9F62
#B87800 #3B82F6`; dark `#9A8CFF #22D3EE #FF6BD6 #34E39A #FFC857 #5AB8FF`.

Rules:

- Every text and icon pair meets WCAG AA (4.5:1; 3:1 for large text, control outlines and chart colours).
  `token_contrast_test.dart` checks every pair of section 2.4 in both themes; a new pair is added to that test
  before it is added here.
- Meaning is never carried by colour alone: a status chip has an icon or a word as well.
- The medical alert strip is always `danger` strong with white text, full width, and cannot be
  dismissed.

### 2.2a Glass tokens and their solid equivalents

Glass is a translucent fill over the canvas's light pools (cards, panels, the top bar), plus real background
blur on floating layers only (specs/020 research R4). Every glass token has a solid equivalent for the **Off**
effects level; printing never uses glass.

| Token | Light | Dark | Use | Solid at Off |
| --- | --- | --- | --- | --- |
| `glassFill` | `#9EFFFFFF` | `#8C141624` | Cards, panels, KPI tiles | `surface` |
| `glassFillStrong` | `#B3FFFFFF` | `#0AFFFFFF` | Input fill on glass | `surface` |
| `glassHighlight` | `#CCFFFFFF` | `#12FFFFFF` | The 1-px light line along the top of glass | `border` (light), kept (dark) |
| `glassBorder` | `#99FFFFFF` | `#0FFFFFFF` | Outline of glass | `border` |
| `topBarFill` | `#8CFFFFFF` | `#800A0B14` | Top bar | `surface` |
| `paneFill` | `#8CFFFFFF` | `#8C0E101A` | Side panes (person pane, coach panel) | `surface` |
| `overlayFill` | `#B8FFFFFF` | `#A6101220` | Floating layers with blur (Full) | `surfaceRaised` |
| `overlayFillOpaque` | `#EBFFFFFF` | `#EB101220` | Floating layers at Light (92%, no blur) | `surfaceRaised` |
| `ambientA` / `ambientB` | `#387C6CFF` / `#2E22D3EE` | `#4D7C6CFF` / `#3322D3EE` | The violet pool (top start) and cyan pool (bottom end) of the canvas | not painted (flat `canvas`) |
| `glow` | `#995B47E0` | `#A69A8CFF` | Coloured shadow of the primary button | not painted |
| `focusHalo` | `#730891B2` | `#7322D3EE` | Halo around the keyboard focus ring | halo dropped; ring stays |

Gradients (the neon budget, specs/020 research R11; only these five uses, built by `AppGradients`):

| Token | Light | Dark | Use |
| --- | --- | --- | --- |
| `primaryGradient` | `#6B57F0 → #4E3BD8` | `#A396FF → #7C6CFF` | The primary button, 135 degrees |
| `primaryGradientHover` | `#715EF2 → #5B47E0` | `#B4A9FF → #8E80FF` | Primary button on hover (first stop darkened from the direction page's `#7A68F5`: white on it was 4.10:1) |
| `brandGradient` | `#9A8CFF → #5AB8FF (60%) → #22D3EE` | same | The one hero card's thread, the "now" ticket, funnel bars; 120 degrees |
| `onBrand` | `#0B0820` | `#0B0820` | Text and icons on `brandGradient` (4.5:1 or more on every stop) |

Hairline figure strokes (`hairline`): light `hi #5B47E0`, `edge #8E92A8`, `mid #C4C6D4`, `lo #E1E3EB`; dark
`hi #22D3EE`, `edge #8B7CFF`, `mid #3A3560`, `lo #1B1A30`.

### 2.4 Contrast pairs checked by the test

Text (4.5:1): `textPrimary`, `textSecondary`, `textMuted` on `canvas`, `surface`, `surfaceSunken`,
`surfaceRaised` and on the worst composite of each glass fill (over the canvas and over each light pool);
`primary` on `surface`, `canvas`, `primarySoft`; `onPrimary` on `primary`, `primaryHover` and every
gradient stop of both primary gradients; each meaning colour on its soft tone and on `surface`; each
temperature and tag pair; `onRail` and `onRailStrong` on `rail` and on `railActive` over `rail`; `onBrand` on every
`brandGradient` stop. Non-text (3:1): `borderControl` on `surface`; `accent` on `surface` and `rail`; every chart
colour on `surface`; every department hue on `surface` (and `surfaceRaised` in dark); the focus ring (`accent`)
on `surface`. The lowest ratios are printed by the test (light 4.58:1 text / 3.27:1 non-text; dark 4.91:1 / 3.24:1).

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

Department colours (calendar columns) come from a fixed set of eight hues defined in the tokens file
(`AppColors.departmentHues`: `#6A57E8 #0891B2 #C026A0 #0F9F62 #B87800 #3B82F6 #7A8098 #D6334F`, 3:1 or more
on every surface in both themes); clinics choose from the set and cannot enter a free colour. The stored
`color_index` keeps its meaning; only the hue changed.

## 3. Typography

| Role | Family | Why |
| --- | --- | --- |
| Display, headline, figures, money | Space Grotesk | Geometric, confident at large sizes; ships a `tnum` feature, so every digit has the same width (620 units) |
| Latin running text (title down to caption) | Inter | Made for screens, clear at 12-14 px |
| Arabic (every style) | Noto Kufi Arabic | Even, modern strokes that sit well beside Space Grotesk and Inter |
| Codes, ids, hex values (`mono`) | JetBrains Mono | Unambiguous 0/O and 1/l |
| Printed documents | IBM Plex Sans, IBM Plex Sans Arabic | Unchanged (section 11); they stay bundled for printing and as the last fallback |

Fallback chains: Latin text `[Noto Kufi Arabic, IBM Plex Sans]`, Arabic text `[Inter, IBM Plex Sans Arabic]`, so a mixed
line like "Synapse كسّبك" never shows a missing glyph. Fonts are bundled in `assets/fonts` (the app works offline;
nothing is fetched at runtime), all open licence (SIL OFL, files beside the fonts). If the pilot finds Kufi harder
to read in running text, `_arabicText` in `lib/core/theme/app_typography.dart` is the one constant that switches
Arabic text back to IBM Plex Sans Arabic.

| Style token | Size / line | Weight | Latin family | Arabic extra line | Use |
| --- | --- | --- | --- | --- | --- |
| `display` | 40 / 46 | 600 | Space Grotesk | +2 | Big queue number, hero amounts |
| `headline` | 26 / 34 | 600 | Space Grotesk | +2 | Screen title |
| `title` | 18 / 26 | 600 | Inter | +2 | Card and dialog title, patient name in header |
| `subtitle` | 16 / 24 | 500 | Inter | +4 | Section header, large button label |
| `body` | 14 / 24 | 400 | Inter | +4 | Default text, table cells, inputs |
| `bodyStrong` | 14 / 24 | 600 | Inter | +4 | Amounts and names inside tables |
| `label` | 13 / 18 | 500 | Inter | +2 | Field labels, chips, button label |
| `caption` | 12 / 16 | 400 | Inter | +2 | Hints, timestamps, table header |
| `figure` | 44 / 48 | 500 | Space Grotesk, `tnum` | 0 | KPI numbers (digits only; also `displayLarge` in the text theme) |
| `mono` | 13 / 18 | 400 | JetBrains Mono | +2 | Codes, ids, hex values |

- Every style uses even leading (`TextLeadingDistribution.even`): the glyph box is centred in the line box, so tall
  Kufi ascenders and deep descenders never touch the edge of a 40-px control. Arabic adds the extra line height in
  the table (+4 on running text, +2 elsewhere). Control heights (40 / 48) do not change.
- `numeric(style)` keeps the size and weight and switches to Space Grotesk with tabular figures. Money, times,
  phone numbers, patient codes and ticket numbers use it and are always laid out left-to-right, in both languages.
  Tabular figures were verified in the shipped files (research R9): all ten digits share one advance width.
- Codes, ids, hex values and shortcut keys use `mono` (JetBrains Mono, 0 and O differ), left-to-right in both languages.
- Avatar initials: Latin names show two letters; Arabic names show one letter in IBM Plex Sans Arabic, because
  two isolated "ع" in Noto Kufi read like the digits "٤٤" at avatar size.
- `test/goldens/typography_test.dart` draws sample Desk rows, a field, a table and a key figure in both scripts and both
  themes at display sizes 80, 100 and 125% to catch clipped glyphs.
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

**Radius (Obsidian Glass):** `rXs` 5 progress bars and small marks · `rSm` 9 tags, tooltips, small inner
marks · `rMd` 12 buttons, inputs, rail items, segmented controls · `rLg` 18 cards, panels, tables, KPI tiles ·
`rXl` 26 dialogs, side sheets, the lock card · `rFull` 999 chips, pills, avatars, dots. The v1.0 names keep
working with the new values (`r6 = rSm`, `r8 = rMd`, `r12 = rLg`, `r16 = rXl`) until the screens move to the
new names. Spacing, control heights, icon sizes and breakpoints are unchanged.

**Depth.** Cards and panels are glass (a translucent fill with a 1-px top light line); separation comes from
the fill, the light line and a long, soft, tinted shadow rather than a hard border. Format `x y blur spread`;
the tint is the `shadow` token (violet in light, black in dark). Flutter has no inset shadow, so the inner top
line is drawn as a top border side (`AppShadows.topHighlight`).

| Level | Light | Dark | Use |
| --- | --- | --- | --- |
| 0 | none, 1 px border | none, 1 px border | Tables, forms, long lists (always solid) |
| 1 | `0 10 30 -18` at 35% | `0 20 40 -24` at 90% | Cards, panels, KPI tiles |
| 2 | `0 24 50 -24` at 45% | `0 30 60 -24` at 90% | Menus, popovers, date pickers |
| 3 | `0 40 90 -30` at 55% + scrim | `0 40 100 -20` at 95%, 1-px ring `#0FFFFFFF`, + scrim | Dialogs, side sheets |
| glow | `0 8 22 -8` `glow` | `0 0 0 1 #809A8CFF` + `0 10 30 -8` `glow` | The primary button only |
| focus ring | `0 0 0 2` surface, `0 0 0 4` accent, `0 0 18 2` `focusHalo` | same with dark values | Keyboard focus (always visible, at every effects level) |

At the Off effects level `AppShadows.level1/2/3(c, solid: true)` returns the solid set: light `0 1 2` at 6%,
`0 8 24` at 12%, `0 24 48` at 18% of `#101828`; dark none (raised surfaces carry the depth).

**Motion**

| Token | Value | Use |
| --- | --- | --- |
| `instant` | 140 ms | Hover, press, checkbox, glow growth |
| `quick` | 240 ms | Menus, chips, row highlight, toast, page entry |
| `gentle` | 420 ms | Side sheet, dialog, panel resize |
| `easeOut`, `emphasized` | `Cubic(0.22, 1, 0.36, 1)` | The standard curve (no overshoot) |
| `sheet` | `Cubic(0.34, 1.3, 0.64, 1)` | A side sheet or dialog entering only (a light overshoot); menus and data never bounce |
| `pressScale` | 0.97 | A pressed button |
| `pageRise` | 8 px | A page rises while it fades in |
| `blurInSigma` | 8 | A page enters from blur 8 to 0, at the Full effects level only |

Reduce motion (the system setting, or the per-PC `reduce_motion` switch in Settings › This PC; both read through `AppEffects`): every
duration is zero except opacity fades (`AppMotion.fade`), curves become linear (`AppMotion.curveOf`), and there
is no overshoot, blur-in, glow pulse or figure play.

### 4.1 Glass and effects levels

`AppGlass` (`lib/core/widgets/app_glass.dart`) is the one glass surface. Four kinds: `panel` (cards, KPI tiles),
`bar` (top bar), `pane` (side panes), `overlay` (dialog, side sheet, menu, search, toast, tip, lock card). A
translucent token fill, a 1-px light line along the top edge, a border and a long soft shadow painted outside the
box only (so the translucent fill never shows it through). Only an overlay can blur, and `AppEffects` decides:

| Level | Canvas | Panel, bar, pane | Floating layer | Page entry |
| --- | --- | --- | --- | --- |
| Full | two static light pools (`AppAmbientCanvas`) | translucent fill, light line, long shadow, no blur | translucent fill, real blur (sigma 18, saturation 1.6) | fade, 8-px rise, blur-in |
| Light | same pools | same | the same fill 92% opaque, no blur | fade, 8-px rise |
| Off | flat `canvas` | solid `surface`, 1-px border, the solid shadow set | solid `surfaceRaised` | fade only |

- **Solid surfaces.** Tables, long lists, forms, the queue, the calendar grid, the cash desk, search results, the
  tag picker and the medical alert strip are solid at every level (`AppGlass(solid: true)` or their own
  `surface`); a side sheet's body is solid, its header and footer are glass.
- **At most two blurred regions at once** share one backdrop read (`BackdropGroup` in `lib/app.dart`,
  `BackdropFilter.grouped`). `GlassGuard` counts them: a third draws as Light.
- **Reduce motion also removes the blur** (`AppEffects.blurAllowed` is Full and motion on).
- **Automatic** (Settings › This PC › Visual effects) starts at Full and the frame governor steps down to Light,
  then Off, when this PC cannot keep up (p90 raster over 12 ms, or over the frame budget); the Settings row says
  which level Automatic is at and why. Full, Light and Off are a hand choice that Automatic never overrides. The
  frame budget scenario is the gallery's frame meter (release build, reference PC).
- **Reduce motion** (the checkbox below it): sliding, zooming, blur-in and figure play stop; opacity fades stay.
- Inputs take `glassInputFill` (`glassFillStrong` on glass, `surface` at Off); focus is the `accent` outline with
  the `focusHalo` glow.

- Motion explains a change (a ticket moves up the queue, a saved row flashes `primarySoft` once); it
  never decorates. Only a side sheet or dialog entering overshoots slightly; no parallax.
- New rows arriving from sync fade in over 240 ms so the list never jumps under the cursor.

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

- **Canvas:** the page sits on `AppAmbientCanvas`: the flat `canvas` with two soft light pools (a
  violet one at the top start, a cyan one at the bottom end, mirrored in Arabic), painted once. Flat
  `canvas` at the Off effects level. A new page enters with a fade and an 8-px rise over `quick`
  (`AppPageEntry`); at Full it also comes into focus from a blur of 8 to 0, under Reduce motion it
  only fades. The first page is not animated.
- **Rail:** dark `rail` in both themes with a faint top sheen and a 1-px border on the end side
  (`AppRailStyle`). Today, Patients, Calendar, Queue, Money, Reports, Settings. The active item is
  marked by its pill, never by another icon: a `railActive` violet pill with a luminous 1-px inner
  edge, a glow around it (not at Off) and an `accent` (cyan) icon with a soft shadow. Items use
  radius `rMd`; counters are small `primary` pills in the numeral face. The glow of the active item
  is one of the three neon places (with the primary button and the keyboard focus ring). In Arabic
  the rail sits on the right.
- **Top bar:** `AppGlass(kind: bar)`: translucent, a 1-px line below, no blur (nothing scrolls
  under it). Branch, global search (a `glassFillStrong` field with `Ctrl K` in `AppShortcut`, mono),
  sync status, alerts bell, theme, and "Lock" and "Switch user" in the account menu at the bottom of
  the rail. The alerts panel is `AppGlass(kind: overlay)`; the account menu uses the opaque overlay
  fill.
- **Title bar:** the operating system's own window title bar follows the app theme, not the system's
  (`WindowChrome.setDark`, method channel `synapse/window`): Windows through
  `DWMWA_USE_IMMERSIVE_DARK_MODE`, Linux through `gtk-application-prefer-dark-theme`. Other
  platforms ignore it.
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
| `AppButton` | primary, secondary (outline), soft, ghost, danger; sizes md, lg; with icon; loading | One primary per view. Loading keeps the width and shows a spinner in place of the icon. Primary: `primaryGradient`, inner top line, glow (not at Off); press scale 0.97; radius `rMd`; focus ring with halo |
| `AppActionTile` | the five large Today actions | 96 high, icon 28, label `subtitle`, shortcut hint (F2…F6) in `caption` |
| `AppTextField` | text, number, money, phone, search, multiline | Label above, hint below, error replaces hint. Money and phone are left-to-right with tabular digits |
| `AppSelect`, `AppCombobox` | single, searchable, with "add new" row | Opens on type; arrow keys and Enter work |
| `AppDateField`, `AppTimeField` | day, range, time | Typing works; picker is optional |
| `AppCheckbox`, `AppSwitch`, `AppRadio`, `AppSegmented` | | Switch only for settings that apply at once |
| `AppChip`, `AppStatusChip` | filter, tag, status | Status chips take a status value, not a colour. Pills (`rFull`): tinted fill, 35% border in the chip's own colour, icon in a 12%-tinted circle, no glow |
| `AppCard`, `AppSection` | plain, clickable, with header action, `hero: true` | Glass panel (`AppGlass`), depth level 1. `hero` draws the 2-px gradient thread; at most one per screen (checked in debug by `HeroThreadGuard`): the Desk's "Do now" and Growth's "Synapse earned you". The ticket in the room and the call bar's number wear `AppGradientBadge` |
| `AppGradientBadge` | a number on the brand gradient | The "now" ticket and similar single highlights; text `onBrand` in aligned digits |
| `AppTable` | sortable, sticky header, row selection, row actions, footer totals | Numbers end-aligned; hover shows row actions; Enter opens the row |
| `AppListTile`, `AppAvatar` | patient row, doctor row | Avatar shows initials on a tinted colour derived from the name |
| `AppPatientHeader` | compact, full | Name, code, age, phone, balance chip, and the alert strip under it |
| `AppAlertStrip` | medical alert, balance owed, licence | Full width, cannot be covered. The danger tone is solid `danger` with light text at every effects level |
| `AppDialog` | confirm, form, reason-required | Glass overlay, radius `rXl`, enters 0.96 to 1 on the sheet curve with a fade (fade only under Reduce motion). Max 560 wide. Destructive confirm repeats the object name; reason dialogs offer preset reasons as chips |
| `AppSideSheet` | 480, 640 | Used for create and edit so the list stays visible behind. Glass header and footer, solid body; slides from the end side on the sheet curve (fade only under Reduce motion) |
| `AppToast` | success, info, warning, error; with Undo | Glass overlay. Bottom start corner, 4 s, never covers the primary action |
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
- Icons are Lucide at weight 300 (20 px and up); the active rail icon gets a soft accent glow, nothing more.
- Illustrations are **Hairline figures** (section 7.2), never ad-hoc line drawings.

### 7.1 The brand mark

The brand kit lives in `assets/images/brandkit/` (read its `README-Brand-Guidelines.md`). The app ships only the trimmed copies in `assets/images/brand/` (1x, 2.0x, 3.0x), drawn through `lib/core/widgets/brand_logo.dart`:

- `BrandSymbol(height:)`: the gradient symbol alone (collapsed rail, narrow lock screen).
- `BrandLockup(height:, onDark:)`: symbol and wordmark (expanded rail, brand panel). `onDark` picks the light lettering.
- `BrandWordmark(height:, onDark:)`: the wordmark alone.

Scale by height only. Never stretch, rotate, recolour, shadow or outline the mark, and never redraw it with icons or text.

Platform icons come from the same kit: Windows `app_icon.ico`, macOS and iOS app icon sets, Android adaptive icon (foreground on #0B0F17, plus a monochrome layer for themed icons), web icons and favicon, Linux window icon, and the admin console favicon. The installed name is SYNAPSE everywhere; the Windows installer script is `windows/installer/synapse.iss`.

### 7.2 Hairline figures (specs/020, US6)

Isometric line figures that answer the pointer, for the quiet moments of the app. They are a Dart port of
the `@lucasmarkes/hairline` 0.5.1 engine (`lib/core/widgets/hairline/`: geometry, springs, scene, one shared
frame loop, painter, widget) with five figures:

| Figure | Used for | How |
| --- | --- | --- |
| `terrain` | onboarding: the first set-up step, the ready step; section heroes | `HairlineHero` through `AppPageHeader(hero:)`, plays by itself |
| `vault` | the lock screen's brand panel | plays by itself, plates are the rail colour, dark strokes in both themes |
| `phone` | Inbox: WhatsApp not connected / first use | `AppEmptyState(figure:)`, rests and answers the pointer |
| `hub` | Automation: no flows yet | `AppEmptyState(figure:)` |
| `plot` | Reports and funnel: a period with no figures | `AppEmptyState(figure:)` |

Rules:

- **Where they live**: empty states whose emptiness is the whole story, the lock screen, onboarding and
  section heroes. **Where they never appear**: any screen that shows data (Desk, Queue, Patients, Money, tables,
  KPI areas), "no results" states (they keep their icon), dialogs and forms. A debug assertion stops a figure
  inside an `AppTable`; the UI rules test lists the only files that may use one.
- **Play or pointer only**: a figure animates by itself (`play: true`) only on the lock screen, in onboarding and in
  section heroes. Everywhere else it rests and answers the pointer (hover, touch drag). The pointer takes over
  from a playing figure and the figure resumes after it leaves.
- **Reduce motion and effects**: with "Reduce motion" on, or the Off effects level, a figure keeps its rest pose,
  never plays, and still answers the pointer without springs (it jumps). A figure under a route that is not on top
  (`TickerMode` off) does not run. At rest no frame is requested at all.
- **Colours and plate**: strokes are the four `hairline` tokens (`hi`, `edge`, `mid`, `lo`) at 0.8 px at any
  size, round joins; a colour change fades over 260 ms. Every plate is filled with the **solid colour of the
  surface beneath** (`plate:`, the card `surface` by default). A figure on glass or on a gradient is wrong:
  give it a solid surface of its own (`HairlineHero` does). Figures are objects and are not mirrored in RTL.
- **Words**: each figure has an accessible description (`common.hairline.<figure>`, Arabic and English) read as an
  image; the figure draws no text.
- **Licence**: Hairline, MIT, (c) Lucas Marques. Every ported file carries the credit in its header and the
  licence text is on the app's licences page (`assets/licenses/hairline-LICENSE.txt`, `registerAppLicenses()`).
- **Proof**: `tool/hairline/reference.mjs` (developer-only, needs Node and the npm package in a scratch folder)
  loads the original under a tiny fake DOM and writes `test/fixtures/hairline/<figure>.json`;
  `hairline_parity_test.dart` replays the same pointer script on the Dart figures and compares every mark and
  every point within 0.05 view-box units (it matches to 0.0000). To add a figure, port its `mount` function the same
  way, add it to the reference script and the enum, and run both.

## 8. Keyboard and focus

- Everything reachable by mouse is reachable by keyboard.
- Focus ring: a 2-px gap of the surface colour, a 2-px `accent` ring and a soft `focusHalo` glow (`AppShadows.focusRing`), visible on keyboard focus only and at every effects level. Inputs show the `accent` outline with the halo.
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

Receipts, visit slips and statements follow the same system but keep IBM Plex Sans and IBM Plex Sans Arabic
(the interface fonts of section 3 never reach print; a printed receipt is identical to before), the clinic logo at the top,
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

Added by Obsidian Glass (specs/020):

```text
lib/core/theme/app_gradients.dart       the only place gradients are built (primary, brand, thread)
lib/core/theme/effects/                 AppEffects scope, FrameStats, EffectsGovernor (Full / Light / Off)
lib/core/theme/window_chrome.dart       the Windows and Linux title bar follows the theme
lib/core/widgets/app_glass.dart         the one door to blur, glass fill, glow and the top highlight
lib/core/widgets/app_ambient_canvas.dart the two soft pools behind the shell
lib/core/widgets/hairline/              the Hairline engine port and the five figures
assets/fonts/                           Space Grotesk, Inter, Noto Kufi Arabic, JetBrains Mono (+ OFL texts)
admin/tokens.css, admin/fonts/          the admin console's tokens (generated) and fonts
tool/golden_review.dart [--all]         old beside new for every changed (or every) picture
tool/gen_admin_tokens.dart              build/tokens.json -> admin/tokens.css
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

## 12.2 As built in slice 020 (Obsidian Glass)

- Tokens: both palettes, glass, gradient, chart, temperature and Hairline colours in `AppColors`; radii
  `rXs..rFull` (the v1.0 names `r6/r8/r12/r16` are deprecated aliases and unused); depth levels with a solid
  set for data surfaces; motion `instant/quick/gentle` with the `sheet` overshoot only for sheets and dialogs.
- Type: Space Grotesk for display and numerals, Inter for text, Noto Kufi Arabic for Arabic, JetBrains Mono for
  codes; tabular LTR numerals; IBM Plex stays bundled as the one-constant fallback if Kufi is judged harder to read.
- Effects: Automatic, Full, Light, Off in Settings > This PC; the governor steps down on slow frames; Reduce motion
  follows the system and the PC choice. Glass is read only through `AppGlass`.
- Shell and screens: ambient canvas, glass top bar and panes, rail with sheen and glowing active pill; Desk "Do
  now" and the Growth "earned" card are the hero cards (one per screen).
- Figures: terrain, vault, phone, hub, plot in empty states, the lock screen and onboarding heroes only.
- Admin console: same tokens and fonts, dark default with a light toggle, Hairline figures in empty states.
- Proof: token contrast test (every pair AA), typography test, effects governor and cubit tests, Hairline parity
  test, UI rules, and goldens (light and dark, Arabic and English; glass at Full, Light and Off; figures at rest;
  Growth and lock at 1100/1024/800).
- Owner steps still open: frame meter on the reference PC (baseline and final), the hallway test, the eye-comfort
  shift and the Kufi readability question, and the Windows/Linux title-bar run (specs/020 tasks T013, T051, T088, T089).

## 13. Screen checklist ("is it premium?")

A screen is not done until every line is true:

- [ ] Built only from `App*` components and tokens; passes the lint check.
- [ ] Glass only through `AppGlass`; data surfaces (tables, forms, lists) are solid; at most one hero card per screen; the neon budget of three is not exceeded.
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

> Values in this section are from v1.0; the current colours and depth are in sections 2, 2.2a and 4. The idea (sections stand apart, named zones, a header on every block) stands.

Reception said the PC screens "run into each other". From now on:

- The page (`canvas`, light `#EDF0F4`) is clearly darker than the cards (`surface`, white). Borders
  are `#DCE1E8`.
- `AppCard` is depth level 1: border plus a soft shadow (`shadow` at 6%, blur 12, y 2).
- Every section header is `AppSectionHeader`: an icon on a soft coloured square (`AppSectionIcon`,
  primary by default or a `tag()` colour), the title, what is beside it, and a line under it.
  `AppSection` and the Desk's `DeskBlock` use it; give each block its own icon and colour.
- A screen with several groups names them: the Desk has three zones, Doctors and rooms, Reception
  work, and Money and the day, each a `title` heading with a primary icon over its cards, 24 apart.
