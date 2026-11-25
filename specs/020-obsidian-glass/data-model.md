# Data Model: Obsidian Glass (020)

This feature stores almost nothing: it is a token set, two per-PC settings and a figure model. Colours are written as
`#RRGGBB` or `#AARRGGBB` (alpha first, as Flutter's `Color(0xAARRGGBB)`). Every value comes from Direction 2 of
`docs/design/design-directions.html` unless marked *derived* (chosen here to fill a token the page does not define,
checked for contrast with the same WCAG 2.x formula the page uses).

## 1. Colour tokens (`AppColors`, `lib/core/theme/app_colors.dart`)

### 1.1 Existing tokens: same names, new values

| Token | Light | Dark | Page name / note |
| --- | --- | --- | --- |
| `canvas` | `#E8EAF1` | `#05060B` | canvas |
| `surface` | `#FAFAFD` | `#0E1019` | surface |
| `surfaceSunken` | `#EFF0F6` | `#090A11` | sunken |
| `surfaceRaised` | `#FFFFFF` | `#161927` | raised |
| `border` | `#D6D9E4` | `#23263A` | border |
| `borderControl` | `#7F859C` | `#5D6385` | borderStrong (3.5:1 / 3.2:1 on surface) |
| `textPrimary` | `#0A0B14` | `#F4F5FB` | text |
| `textSecondary` | `#41465C` | `#ABB0C6` | text2 |
| `textMuted` | `#5C6178` | `#868CA6` | muted (5.1:1 / 5.3:1 at worst) |
| `primary` | `#5B47E0` | `#9A8CFF` | primary |
| `primaryHover` | `#4A37C8` | `#B0A5FF` | primaryHover |
| `primaryPressed` | `#3D2BAE` | `#C4BBFF` | *derived* (one step past hover) |
| `primarySoft` | `#ECE9FF` | `#1D1A40` | primarySoft |
| `onPrimary` | `#FFFFFF` | `#0B0820` | onPrimary |
| `rail` | `#0B0C16` | `#07080F` | rail |
| `onRail` | `#B7BCD2` | `#A3A9C0` | onRail |
| `onRailStrong` | `#FFFFFF` | `#FFFFFF` | onRailStrong |
| `railActive` | `#249A8CFF` | `#249A8CFF` | rail `a.on` background rgba(154,140,255,.14) (was a solid primary pill) |
| `signal` | `#0891B2` | `#22D3EE` | kept as an alias of `accent` (brand dot, illustrations) |
| `success` / `successSoft` | `#0F7A4D` / `#E2F6EC` | `#34E39A` / `#0B2A1F` | |
| `warning` / `warningSoft` | `#965800` / `#FCF0DA` | `#FFC857` / `#2C2210` | |
| `danger` / `dangerSoft` | `#C0264A` / `#FCE8EE` | `#FF6B81` / `#2E1119` | |
| `info` / `infoSoft` | `#1C64C2` / `#E5EEFB` | `#5AB8FF` / `#0C2236` | |
| `scrim` | `#660A081E` | `#8C000000` | rgba(10,8,30,.4) / rgba(0,0,0,.55) |
| `shadow` | `#281E78` | `#000000` | shadow tint: rgba(40,30,120,…) in light, black in dark |
| `care` / `careSoft` | `#0E7490` / `#E0F4F8` | `#22D3EE` / `#0A2A33` | care from the page; soft *derived* (= temperature "new" bg) |
| `sales` / `salesSoft` | `#A21C86` / `#FBE7F5` | `#FF8BE0` / `#2E1028` | *derived* magenta (violet is now the primary, so sales moves off it) |

`tagPalette` (eight `{fg, bg}`, patient flags' `color_index` 0–7; *derived* from the chart and temperature hues):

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

`departmentHues` (static, both themes, ≥ 3:1 on light surface, dark surface and dark raised; *derived*):
`#6A57E8 #0891B2 #C026A0 #0F9F62 #B87800 #3B82F6 #7A8098 #D6334F`. Indexes keep their meaning (stored
`color_index`), only the hue changes.

### 1.2 New tokens

| Token | Light | Dark | Use |
| --- | --- | --- | --- |
| `accent` | `#0891B2` | `#22D3EE` | the one accent: focus ring, active rail icon, selected tab underline, Hairline lit stroke (dark). Never body text in light (3.5:1) |
| `glassFill` | `#9EFFFFFF` | `#8C141624` | cards, panels, KPI tiles at Full/Light (rgba(255,255,255,.62) / rgba(20,22,36,.55)) |
| `glassFillStrong` | `#B3FFFFFF` | `#0AFFFFFF` | input fill on glass (.7 / .04) |
| `glassHighlight` | `#CCFFFFFF` | `#12FFFFFF` | the 1-px top light line (.8 / .07) |
| `glassBorder` | `#99FFFFFF` | `#0FFFFFFF` | outline of glass surfaces (.6 / .06), drawn over `border` in light |
| `topBarFill` | `#8CFFFFFF` | `#800A0B14` | top bar (.55 / rgba(10,11,20,.5)) |
| `paneFill` | `#8CFFFFFF` | `#8C0E101A` | side panes (Inbox person pane, coach panel) |
| `overlayFill` | `#B8FFFFFF` | `#A6101220` | floating layers with blur (Full) — *derived* |
| `overlayFillOpaque` | `#EBFFFFFF` | `#EB101220` | floating layers at Light (92% opaque, no blur) — *derived* |
| `ambientA` | `#387C6CFF` | `#4D7C6CFF` | violet light pool, top-start (α .22 / .30) |
| `ambientB` | `#2E22D3EE` | `#3322D3EE` | cyan light pool, bottom-end (α .18 / .20) |
| `glow` | `#995B47E0` | `#A69A8CFF` | coloured shadow under the primary button (α .60 / .65) |
| `focusHalo` | `#730891B2` | `#7322D3EE` | 18-px halo around the focus ring (accent at 45%) |
| `primaryGradient` | `#6B57F0 → #4E3BD8` | `#A396FF → #7C6CFF` | primary button, 135° |
| `primaryGradientHover` | `#715EF2 → #5B47E0` (page has `#7A68F5` first stop: white on it is 4.10:1, so it is darkened to 4.58:1 by the token contrast test, T021) | `#B4A9FF → #8E80FF` | primary button hover |
| `brandGradient` | `#9A8CFF → #5AB8FF (60%) → #22D3EE` | same | hero card thread, "now" ticket, funnel bars, 120°; text on it `#0B0820` |
| `onBrand` | `#0B0820` | `#0B0820` | text and icons on `brandGradient` (≥ 4.5 on every stop) |
| `chart` (6) | `#5B47E0 #0891B2 #C026A0 #0F9F62 #B87800 #3B82F6` | `#9A8CFF #22D3EE #FF6BD6 #34E39A #FFC857 #5AB8FF` | series colours in order (≥ 3:1 on surface) |
| `hairline` | hi `#5B47E0`, edge `#8E92A8`, mid `#C4C6D4`, lo `#E1E3EB` | hi `#22D3EE`, edge `#8B7CFF`, mid `#3A3560`, lo `#1B1A30` | figure strokes; plate = the solid colour beneath |

`temperature` (six `{fg, bg}` pairs, `AppTemperatureChip`):

| Temperature | Light fg / bg | Dark fg / bg |
| --- | --- | --- |
| ready (جاهز) | `#BE1E3C` / `#FCE8EC` | `#FF7A8A` / `#331019` |
| interested | `#945700` / `#FCF0DA` | `#FFC857` / `#2E2310` |
| quiet | `#1C64C2` / `#E5EEFB` | `#6CC4FF` / `#0D2538` |
| not interested | `#555A6E` / `#ECEDF2` | `#A4A9BD` / `#1B1D29` |
| can't reach | `#8A2FB8` / `#F4E8FB` | `#D59CFF` / `#27153A` |
| new | `#0E6F8A` / `#E0F4F8` | `#22D3EE` / `#0A2A33` |

### 1.3 Solid equivalents (effects Off, and printing never uses glass)

| Glass token | Solid at Off |
| --- | --- |
| `glassFill`, `paneFill`, `topBarFill` | `surface` |
| `glassFillStrong` | `surface` (inputs as today) |
| `overlayFill`, `overlayFillOpaque` | `surfaceRaised` |
| `ambientA`, `ambientB` | not painted (flat `canvas`) |
| `glow`, `focusHalo` | glow not painted; focus ring stays (FR-019) |
| `glassHighlight` | `border` top line in light; kept in dark |

### 1.4 Contrast rules (validated by `test/core/theme/token_contrast_test.dart`)

- Text pairs (≥ 4.5): `textPrimary`, `textSecondary`, `textMuted` on `canvas`, `surface`, `surfaceSunken`,
  `surfaceRaised` and on the **worst glass composite** (`glassFill` over `canvas` blended with the strongest ambient
  pool; light worst = darkest composite, dark worst = brightest); `primary` on `surface`, `canvas`, `primarySoft`;
  `onPrimary` on both `primaryGradient` stops and both hover stops; each meaning colour on its soft and on `surface`;
  each `temperature` fg on its bg; each `tagPalette` fg on its bg; `onRail` and `onRailStrong` on `rail` and on
  `railActive` over `rail`; `care`/`sales` on their soft; `#0B0820` on every `brandGradient` stop.
- Non-text pairs (≥ 3): `borderControl` on `surface`; `accent` on `surface` and `rail`; every `chart` colour on
  `surface`; every `departmentHues` colour on `surface` (light) and `surface`/`surfaceRaised` (dark); `focusRing`
  (`accent`) on `surface`.
- Measured while planning (WCAG 2.x): lowest text ratio light 4.71 (`care`/`careSoft`), dark 5.25 (`textMuted` on
  `surfaceRaised`); light glass composite `#F6F7FA`, dark `#0D0F19`; all listed pairs pass.

## 2. Shape, depth and motion tokens

### 2.1 Radius (`AppSizes`)

| New name | Value | Old alias (kept, deprecated) | Use |
| --- | --- | --- | --- |
| `rXs` | 5 | — | progress bars, small marks |
| `rSm` | 9 | `r6` | tags, tooltips, small chips' inner marks |
| `rMd` | 12 | `r8` | buttons, inputs, rail items, segmented |
| `rLg` | 18 | `r12` | cards, panels, tables, KPI tiles |
| `rXl` | 26 | `r16` | dialogs, side sheets, lock card |
| `rFull` | 999 | — | chips and pills, avatars, dots |

Spacing `s2…s64`, control and row heights, icon sizes, breakpoints and shell sizes are unchanged.

### 2.2 Depth (`AppShadows`, `#AARRGGBB` colours from the `shadow` tint)

| Level | Light | Dark |
| --- | --- | --- |
| top highlight (all glass levels) | 1-px top line `glassHighlight` | 1-px top line `glassHighlight` |
| `level1` (cards) | `0 10 30 -18` α .35 | `0 20 40 -24` α .90 |
| `level2` (menus) | `0 24 50 -24` α .45 | `0 30 60 -24` α .90 |
| `level3` (sheets, dialogs) | `0 40 90 -30` α .55 | `0 40 100 -20` α .95 + 1-px ring `#0FFFFFFF` |
| `glow` (primary button) | `0 8 22 -8 glow` + inner top line α .30 | `0 0 0 1 #809A8CFF` + `0 10 30 -8 glow` + inner top line α .35 |
| `focusRing` | `0 0 0 2 surface`, `0 0 0 4 accent`, `0 0 18 2 focusHalo` | same with dark values |

Format: `x y blur spread`, in logical pixels. Flutter has no inset shadow: the inner top line is a top `BorderSide` or
a 1-px foreground line (contracts §3). At Off, levels 1–3 use the solid set (light `0 1 2 0` α .06 / `0 8 24 0` α .12
/ `0 24 48 0` α .18 of `#101828`, as today; dark none, raised surfaces only).

### 2.3 Motion (`AppMotion`)

| Token | Value | Use |
| --- | --- | --- |
| `instant` | 140 ms | hover, press, checkbox, glow growth |
| `quick` | 240 ms | menus, chips, row flash, toast, page entry |
| `gentle` | 420 ms | side sheet, dialog, panel resize |
| `easeOut` | `Cubic(0.22, 1, 0.36, 1)` | standard |
| `emphasized` | `Cubic(0.22, 1, 0.36, 1)` | kept name, no overshoot (used by 14 files) |
| `sheet` (new) | `Cubic(0.34, 1.3, 0.64, 1)` | side sheet and dialog entering only |
| `pressScale` (new) | 0.97 | pressed buttons |
| `pageRise` (new) | 8 px | page entry |
| `blurIn` (new) | σ 8 → 0 over `quick` | page entry at Full only |

Reduce motion: every duration is zero except opacity fades; curves become linear; no overshoot, blur-in, glow pulse or
figure play.

## 3. Type tokens (`AppTypography`)

| Style | Size / line | Weight | Latin family | Arabic family | Arabic extra line |
| --- | --- | --- | --- | --- | --- |
| `display` | 40 / 46 | 600 | Space Grotesk | Noto Kufi Arabic | +2 |
| `headline` | 26 / 34 | 600 | Space Grotesk | Noto Kufi Arabic | +2 |
| `title` | 18 / 26 | 600 | Inter | Noto Kufi Arabic | +2 |
| `subtitle` | 16 / 24 | 500 | Inter | Noto Kufi Arabic | +4 |
| `body` | 14 / 24 | 400 | Inter | Noto Kufi Arabic | +4 |
| `bodyStrong` | 14 / 24 | 600 | Inter | Noto Kufi Arabic | +4 |
| `label` | 13 / 18 | 500 | Inter | Noto Kufi Arabic | +2 |
| `caption` | 12 / 16 | 400 | Inter | Noto Kufi Arabic | +2 |
| `figure` (new) | 44 / 48 | 500 | Space Grotesk, `tnum` | (digits only) | 0 |
| `mono` (new) | 13 / 18 | 400 | JetBrains Mono | fallback Noto Kufi Arabic | +2 |

All styles: `leadingDistribution: even`. `numeric(base)`: Space Grotesk + `tnum` (fallback rule R9), left-to-right.
Fallback chains: Latin locale `[NotoKufiArabic, IBMPlexSans]`; Arabic locale `[Inter, IBMPlexSansArabic]`.

## 4. Per-PC settings (local `device_settings` key–value table, never synced)

| Key | Values | Default | Written by |
| --- | --- | --- | --- |
| `theme_mode` (existing) | `light`, `dark` | **`dark`** when missing (was light) | Settings › This PC |
| `effects_level` (new) | `auto`, `full`, `light`, `off` | `auto` when missing | Settings › This PC |
| `effects_auto` (new) | JSON `{"level":"full"|"light"|"off","reason":"p90_raster"|"over_budget"|"none","at":"<ISO time>"}` | missing = start at `full` | the governor only |
| `reduce_motion` (new) | `0`, `1` | `0` | Settings › This PC |

Validation: an unknown stored value reads as the default; `effects_auto` is ignored while `effects_level` is not
`auto`; the governor never writes `effects_level`.

State transitions of the Automatic level (within one session):

```text
start ─► stored effects_auto.level (or full; one step up if the stored reason is older than 7 days)
full  ──(≥2 s activity over budget)──► light ──(≥2 s activity over budget)──► off
(no transition upward during a session; a hand choice replaces Automatic entirely)
```

## 5. Runtime entities (not stored)

- **`EffectsLevel`** enum `full`, `light`, `off` (resolved) and **`EffectsSetting`** enum `auto`, `full`, `light`,
  `off` (chosen), each with a stored text code.
- **`AppEffects`** (inherited widget): `level`, `reduceMotion`, `blurAllowed` (= level is full and not reduce),
  `ambientAllowed` (level is not off).
- **`FrameStats`**: rolling 120 active frames of `(build, raster, total)`; p50/p90/p99, share over 16.7 ms.
- **`HairlineFigureKind`** enum `terrain`, `vault`, `phone`, `hub`, `plot`; **`HairlineFigure`** widget props:
  `kind`, `intensity` (0–1, clamped; defaults terrain/phone/hub/plot 0.8, vault 0.7), `play` (bool), `label` (string
  key), `plate` (optional colour; default the nearest solid surface).
- **`HairlineMark`**: kind (plate path, open path, circle, ellipse), points, classes (`sil`, `hi`, `lo`, `dash`, `dot`,
  `m`, `off`, `nf`, `fo`).
