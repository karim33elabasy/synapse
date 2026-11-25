# Research: Obsidian Glass (020)

Each entry: **Decision**, **Rationale**, **Alternatives considered**. Sources read: Direction 2 of
`docs/design/design-directions.html` (data `id: 'd2'`, CSS `.d2`), `docs/DESIGN_SYSTEM.md` v1.0, the constitution
1.4.0, `lib/core/theme/*.dart`, `lib/core/widgets/` (≈60 `App*` components), `lib/features/dev_gallery/`,
`tool/check_ui_rules.dart`, `test/goldens/` (11 files, 173 pictures), `test/flutter_test_config.dart` (loads every
font in `FontManifest.json`, 1% tolerant comparator), `pubspec.yaml` (fonts and assets), `windows/runner/` and
`linux/runner/`, `lib/core/theme/app_zoom.dart` and `density.dart`, and the `@lucasmarkes/hairline` 0.5.1 package
(README, `dist/index.js`, MIT licence).

---

## R1. Bringing Hairline figures into Flutter

**Decision**: Port the engine and the five chosen figures (terrain, vault, phone, hub, plot) to Dart as a small
`CustomPainter` engine in `lib/core/widgets/hairline/`, with pointer, touch and focus response, one shared ticker, and
the MIT licence and author credited (file headers, `assets/licenses/hairline-LICENSE.txt`, registered with
`LicenseRegistry` so it shows on the app's licences page). Parity with the original is checked by fixtures generated
from the real package in Node (R2).

**Rationale**:

- The library is small and pure geometry. `dist/index.js` is ≈5,900 lines for all 33 figures; the shared core is
  ≈640 lines (`src/core/iso.ts` projection `proj`/`unproj`/`fit`, `rrect`, `circ`, `hull`, `run`, `prism`,
  `extremes`, `fillet`, `ghost`; `src/core/motion.ts` critically damped springs `k=100, c=18`, 240 Hz sub-steps and
  a cubic-bezier solver; `src/core/stage.ts` one shared `requestAnimationFrame` loop, wake/sleep, pointer mapping and
  the self-playing `tour`; `src/intensity.ts`; `src/mount.ts`). The five figures are 96 (terrain), 192 (vault), 183
  (phone), 178 (hub) and 94 (plot) lines. Every frame they produce only straight-line SVG paths (`M … L … Z`), a few
  circles and one ellipse, in a fixed 400 × 320 view box: this maps one-to-one onto `Path.moveTo/lineTo/close`,
  `drawCircle` and `drawOval`.
- The paint model is five colours and six stroke classes (plate fill `--hairline-plate`; default stroke `mid`;
  `.sil` edge; `.hi` lit; `.lo` recede; `.dash` 1-3 dash; `.dot` filled lit, `.dot.m` edge, `.dot.off` lo; `.nf` no
  fill; `.fo` no stroke), round joins and caps, a stroke width in logical pixels at any size (non-scaling), and a
  260 ms stroke-colour transition on curve (0.5, 0, 0.1, 1). All of it is a `Paint` per class.
- Painting back-to-front is the library's own occlusion method (plates are filled with the plate colour), so a
  painter that draws the same list in the same order gives the same picture with no depth buffer.
- Native drawing works offline, in goldens (deterministic at rest), in RTL (figures are not mirrored: they are
  objects, like the phone icon), under `AppZoom` and at every display size, costs about one millisecond per frame for
  terrain's 81 prisms, and stops completely at rest. No new package (constitution VIII).
- MIT allows porting with the copyright notice kept.

**Alternatives considered**:

- *Embedded web view* (WebView2 on Windows through a plugin, WebKitGTK on Linux): a second browser process
  (≈100 MB+), a runtime that is not guaranteed on every reception PC (WebView2 is missing on some Windows 10
  installs), transparent-background and focus problems over Flutter content, theme and language sync through a
  channel, no golden tests, a new package, and on Linux a heavy system dependency. Rejected: heavy and not offline-safe
  on Windows/Linux, as the owner suspected.
- *Pre-rendered animation* (Lottie, Rive, video or sprite sheets): loses the pointer response that is the point of
  Hairline (Rive could do it, but every figure would be redrawn by hand in another tool), adds a package and binary
  assets, and goes blurry at 125% display size. Rejected.
- *Static SVG snapshots* (the direction's Signal fallback): needs `flutter_svg` or a hand converter and still no
  motion. Not needed, because the Dart painter at rest *is* the static version (effects Off and reduce motion).
- *Port all 33 figures*: out of scope (spec, Out of Scope); the engine makes adding one later a ≈150-line task.

## R2. Proving the port matches the original

**Decision**: A developer-only Node script, `tool/hairline/reference.mjs`, loads the real package (installed with
`npm i @lucasmarkes/hairline@0.5.1` into a scratch folder, never into the app) under a ≈120-line DOM shim
(`createElementNS`, `setAttribute`, `appendChild`, `after/before`, `classList`, `replaceChildren`,
`getBoundingClientRect` 400 × 320, `IntersectionObserver` always visible, `matchMedia` reduce off,
`requestAnimationFrame` driven by the script). For each figure it records every element's tag, class and geometry at
rest and after a fixed pointer script (5 positions, 1.5 s of 1/60 s steps each), and writes
`test/fixtures/hairline/<figure>.json`. `test/core/widgets/hairline/hairline_parity_test.dart` runs the Dart engine
through the same script and compares every point within 0.05 view-box units.

**Rationale**: Node 22 is on the developer machine; the shim is tiny because the library only touches the DOM through
`mk`, `setAttribute`, class toggles and ordering. Numeric parity is stronger than eyeballing and is CI-friendly
(fixtures are committed; Node is not needed in CI).

**Alternatives considered**: comparing goldens against browser screenshots (anti-aliasing differs, flaky);
eyeballing against `docs/design/design-directions.html` (kept only as the final visual check).

## R3. Hairline engine shape in Dart

**Decision**:

- `HairlineCamera` (azimuth, k, scale, origin) with `project`, `unproject`, `fit`; geometry helpers `rrect`, `circ`,
  `hull`, `run`, `prism`, `extremes`, `fillet` as pure functions on `Offset`/`(double, double, double)` records.
- `HairlineSpring` (value, velocity, target, k, c, m, eps) with `step(dt)`; under reduce motion it snaps.
- `HairlineScene`: an ordered list of `HairlineMark` (kind: plate path, open path, circle, ellipse; class set) rebuilt
  by the figure each tick; a figure implements `HairlineFigureSpec` (`build(intensity)`, `pointer(Offset?)`,
  `tick(dt) → bool moving`, `tour` stops, `description` string keys).
- `HairlineFigure` widget: `AspectRatio(5/4)` → `RepaintBoundary` → `CustomPaint(painter: HairlinePainter(scene,
  colours, stroke))`; `MouseRegion.onHover/onExit` and `Listener` for touch drags map local positions to the view
  box; a `Focus` node (focus pauses self-play, as in the original); `Semantics(image: true, label: …)`.
- One `HairlineClock` (a single `Ticker` from the app's `TickerProvider` via an `InheritedNotifier`) ticks every awake
  figure and stops when none moves. `TickerMode` (route not visible) and `Visibility` stop it; at rest it is idle, as
  the original's `IntersectionObserver` + sleeping loop.
- `play: true` runs the figure's `tour` (stops visited with the original's timing; resumes after the pointer leaves).
- Colours come from `AppColors.hairline` (hi, edge, mid, lo) and `plate` = the solid colour of the surface beneath
  (FR-035); stroke 0.8 logical px, scaled with the figure only through `AppZoom`.

**Rationale**: mirrors the JS module boundaries so the port reads side by side with the original; keeps every figure
independent; deterministic for goldens (tests set `HairlineClock.debugFreeze = true` and pump at rest).

**Alternatives considered**: `AnimationController` per figure (wasteful; many tickers); `CustomPainter` with
`repaint: Listenable` per spring (more allocations than rebuilding one scene list per tick).

## R4. Glass and blur strategy (performance)

**Decision**: three levels of glass plus an adaptive governor.

| Level | Canvas | Cards, panels, KPI, top bar, rail sheen | Floating layers (dialog, side sheet, menu, search, toast, lock card) | Figures | Page entry |
| --- | --- | --- | --- | --- | --- |
| **Full** | two static light pools | translucent fill + 1-px top light line + long soft shadow, **no blur** | translucent fill + **real background blur** (σ 18 + saturation 1.6) | play where allowed | fade + 8-px rise + blur-in 8→0 |
| **Light** | two static light pools | same as Full | the same fill made 92% opaque, **no blur** | play where allowed | fade + 8-px rise |
| **Off** | flat `canvas` | solid `surface`, 1-px border, the solid shadow set | solid `surfaceRaised` | rest | fade only |

Automatic chooses between Full and Light (and Off, R5). Tables, long lists, forms, the queue, the calendar grid, the
cash desk and the medical alert strip are solid at every level (FR-014). At most two blurred regions are visible at
once, and they share one backdrop read through `BackdropGroup` + `BackdropFilter.grouped` (available in the pinned
Flutter, ≥ 3.47 per `pubspec.lock`).

**Rationale**:

- In the app the top bar and cards sit **beside** content, not over scrolling content; what is behind them is only the
  canvas, a smooth gradient. Blurring a smooth gradient changes nothing visible, so "glass" there is a translucent fill
  over the glow, at zero per-frame cost. That is why cards never need `BackdropFilter`.
- Real blur shows only when something detailed is behind: the page under a dialog or side sheet, the figure behind the
  lock card. Those are transient overlays, usually one at a time.
- `BackdropFilter` re-reads and blurs the backdrop every frame the layer is composited; the direction itself flags it
  as the highest risk on Intel HD reception PCs. Limiting it to overlays, grouping, and an automatic fallback keeps the
  frame budget.
- The canvas light pools are painted once inside a `RepaintBoundary` (static gradients, no animation), so they cost
  nothing after the first frame.
- CSS `blur(22px)` is a standard deviation of 22; σ 18 gives the same look at a lower cost on a 1366-wide window (tuned
  by eye against the mock-up in T043).

**Result (T043)**: σ stays **18** (the page's CSS blur(22px) is a CSS blur radius; Flutter's σ 18 looks the same at 1366
wide). Measured by eye on the glass goldens (`test/goldens/images/glass_*`) against the mock-up: dialogs, sheets and the
search overlay read as frosted at Full, and the frame cost is one grouped backdrop read. `GlassGuard` refuses a third
blurred region (it draws as Light), so at most two blurs run at once. The reference-PC frame numbers are T051 (owner).

**Alternatives considered**:

- Blur on every card and the top bar as in the HTML page: visible cost with no visible benefit in the app's layout.
- OS window materials (Mica, acrylic, transparent window through a plugin such as `flutter_acrylic`): new package,
  Windows 11 only, unreliable on Linux and remote desktop, and transparency behind data hurts contrast. Rejected.
- Pre-blurred snapshot of the page when a sheet opens (blur once, then static image): cheaper, but stale when live
  queries update the page behind (constitution II, live lists). Kept as a fallback idea only if Full fails the budget
  on the reference PC.

## R5. Frame budget and the Automatic governor

**Decision**:

- Budget (FR-020): at 60 Hz, at least 95% of frames ≤ 16.7 ms total; p90 raster ≤ 12 ms; p90 build ≤ 8 ms; opening a
  side sheet drops ≤ 2 frames; on the reference PC (Core i3 7th gen, Intel HD/UHD 620, 8 GB, 1366 × 768, Windows 10).
- Measurement: `SchedulerBinding.instance.addTimingsCallback` (`FrameTiming.buildDuration`, `rasterDuration`,
  `totalSpan`), available in release builds. Only frames that belong to activity are counted (the app does not
  produce frames when idle).
- Governor (`lib/core/theme/effects/effects_governor.dart`): ignores the first 5 s after start and frames while the
  window is unfocused; keeps a rolling window of the last 120 active frames; steps Full → Light when, over ≥ 2 s of
  activity, p90 raster > 12 ms or more than 10% of frames exceed 16.7 ms; steps Light → Off on the same rule; never
  steps up during a session; stores the decided level and the reason under the per-PC key `effects_auto` and starts
  the next session one level above the stored one only if the stored reason is older than 7 days (a re-check).
- Frame meter in the gallery (always available, constitution XIII): runs the scripted scenario (scroll a 500-row
  `AppTable` sample, open/close an `AppSideSheet` 10 times, switch 10 rail items in a sample shell, open the search
  overlay) at the current level and shows p50/p90/p99 build and raster, % over 16.7 ms, and dropped frames per sheet
  open, with a "copy results" button for the owner's report.

**Rationale**: the measure is the PC's own reality, including remote desktop and software rendering on Linux; the
owner can read the numbers on a clinic PC without developer tools; hand choices always win (FR-017).

**Alternatives considered**: a start-up micro-benchmark (adds start time, unrepresentative); GPU name allow-lists
(brittle, no API on Linux); DevTools-only profiling (not available on clinic PCs).

## R6. Reduce motion

**Decision**: `MotionScope` (inherited) = system `MediaQuery.disableAnimations` OR the per-PC app switch
`reduce_motion`. `AppMotion.of(context, d)` returns zero when reduced (unchanged contract); new
`AppMotion.fade(context, d)` keeps opacity fades; `AppMotion.curveOf(context, c)` returns linear under reduce. Figures
rest; no overshoot, no blur-in, no glow pulse.

**Rationale**: Flutter reports the Windows "Show animations" setting through `disableAnimations`, but not every Linux
desktop exposes one, and some staff want less motion without changing Windows. Both are honoured.

**Alternatives considered**: only the system flag (misses Linux and personal preference); a global animation speed
slider (more than anyone asked for).

## R7. Fonts: families, files and licences

**Decision**: bundle static TTFs under `assets/fonts/` (each family with its `OFL.txt`), declared in `pubspec.yaml`:

| Family (pubspec name) | Weights | Used for | Source |
| --- | --- | --- | --- |
| `SpaceGrotesk` | 400, 500, 600 | display, headline, figure, numerals | the family's official GitHub release (static TTF) |
| `Inter` | 400, 500, 600 | Latin title, subtitle, body, label, caption | the family's official release (static TTF), subset to Latin + Latin-1 + punctuation with `pyftsubset`, keeping `tnum`, `case`, `kern` |
| `NotoKufiArabic` | 400, 500, 600 | all Arabic text | Noto Arabic official release (static TTF) |
| `JetBrainsMono` | 400, 500 | patient codes, device codes, key hints | the family's official release |
| `IBMPlexSans`, `IBMPlexSansArabic` | as today | printed documents (`lib/core/documents/document_fonts.dart`), and the emergency fallback | unchanged |

Budget: the new files total ≤ 2.5 MB. Nothing is fetched at runtime (`google_fonts` is not used).
The constitution's technology table ("IBM Plex Sans and IBM Plex Sans Arabic, bundled") is amended in its own commit
(T032).

**As built (T001)**: 11 TTFs, 1.47 MB with the licences. Sources: Space Grotesk Regular/Medium from `floriankarsten/space-grotesk` (`fonts/ttf/static`); its SemiBold is instanced at wght 600 from the official variable file in `google/fonts` (`ofl/spacegrotesk`) because the repository ships no static SemiBold; Inter 4.1 static Regular/Medium/SemiBold from the `rsms/inter` release, subset with `pyftsubset` (U+0020-007E, U+00A0-017F, U+2000-206F, U+20A0-20CF, arrows, minus, times, bullet; features `kern liga calt ccmp locl mark mkmk case tnum zero ss01 cv11`; no hinting); Noto Kufi Arabic Regular/Medium/SemiBold from `notofonts/noto-fonts` (`unhinted/ttf`); JetBrains Mono Regular/Medium from `JetBrains/JetBrainsMono`. All verified with fontTools as TrueType; Space Grotesk and Inter carry the `tnum` feature.

**Rationale**: static files render identically on every renderer and in goldens (`flutter_test_config.dart` already
loads every family in the font manifest); OFL allows bundling; Plex stays because printing must not change (FR-011).

**Alternatives considered**: variable fonts (smaller, but weight mapping through `FontVariation` is uneven across
renderers and in goldens); `google_fonts` package (runtime download, violates offline).

## R8. Arabic metrics and line height

**Decision**: every `AppTypography` style sets `leadingDistribution: TextLeadingDistribution.even`; Arabic adds +4 to
the line height of body, bodyStrong and subtitle and +2 to the others (FR-009); controls keep their heights (40/48)
and the label style (13/18 + 2 = 20) fits inside them. Goldens at 80/100/125% display size in Arabic check clipping
(T030).

**Rationale**: Noto Kufi Arabic has tall ascenders and deep descenders; with Flutter's default proportional leading
the glyphs sit low and can touch the bottom of a 40-px control. Even leading centres the glyph box in the line box.
The direction asks for +4 on running text.

**Alternatives considered**: raising control heights (breaks density, FR-007); keeping IBM Plex Sans Arabic for body
(kept as the owner-approved fallback, decision 5, behind one constant in `AppTypography`).

## R9. Tabular numerals

**Decision**: `AppTypography.numeric(base)` uses `SpaceGrotesk` with `FontFeature.tabularFigures()` and
`fontFamilyFallback: [Inter, NotoKufiArabic]`. Task T025 checks the shipped Space Grotesk file's GSUB for `tnum`
(`fontTools`); if absent, `numeric` switches to `Inter` + `tnum` for tables and money, and `figure` (KPI) keeps Space
Grotesk proportional, exactly as owner decision 6 says. A widget test measures that "1,111.11" and "8,888.88" have the
same width in `numeric(body)`.

**Rationale**: aligned money is a hard requirement (DESIGN_SYSTEM §6.3); the fallback is decided now so the plan does
not stall.

**As verified (T025)**: fontTools reads a `tnum` GSUB feature in all three shipped Space Grotesk files (Regular, Medium,
SemiBold; also `pnum`). Applying its lookup substitutes all ten digits, and every digit then has the same advance
(620 units in all three weights; without it the digits range 418-646). Inter also carries `tnum` (1328 / 1327 / 1325).
**Chosen**: `numeric()` and `figure` use Space Grotesk + `tnum`; the Inter fallback is not needed. Noto Kufi Arabic and
JetBrains Mono have equal-width digits by design (572 / 600).

## R10. Token architecture: same names, new values

**Decision**: keep every existing `AppColors` field and value name (screens and components already use them); change
values; add new fields (data-model §1): `accent` (cyan; `signal` stays as an alias returning the same colour),
`glassFill`, `glassFillStrong`, `glassHighlight`, `glassBorder`, `glow`, `ambientA`, `ambientB`, `brandGradient`,
`primaryGradient`, `chart` (6), `temperature` (6 pairs), `hairline` (4 + plate rule), `focusHalo`, `shadowTint`. Add
`AppEffects` (inherited, not a theme extension) carrying the effects level and reduce motion. Keep `AppSizes.r6/r8/
r12/r16` as aliases of new semantic names `rSm` 9, `rMd` 12, `rLg` 18, `rXl` 26 (+ `rXs` 5, `rFull` 999) so all 140
uses follow at once. `AppShadows.level1/2/3(c)` keep their signatures with new values; new `glow`, `focusRing`,
`topHighlight`. `AppMotion` keeps `instant/quick/gentle/easeOut/emphasized/of` with new values, `emphasized` becomes
the non-overshoot decelerate (0.22, 1, 0.36, 1) because 14 files use it for non-sheet motion; the overshoot curve is a
new `AppMotion.sheet` used only by `AppSideSheet` and `AppDialog`.

**Rationale**: FR-022 (screens need no rewrite); radius names that lie ("r6" = 9) are tolerated as deprecated aliases
with a doc comment, and core widgets move to the semantic names.

**Alternatives considered**: renaming tokens to the direction's names (`--r-md` …) everywhere: touches ~300 lines in
features for no user value.

## R11. Gradients and the "neon budget"

**Decision**: gradients only on the primary button (`primaryGradient`, 135°), the one hero card's thread or border
(`brandGradient` 120°: #9A8CFF → #5AB8FF 60% → #22D3EE), the "now" queue ticket, funnel bars, and KPI figure text
(text → 65% text + 35% primary, via `ShaderMask`). Glow (coloured shadow) only on the primary button, the active rail
item and the keyboard focus halo: at most three per view. Status and temperature chips get a tinted fill and a 35%
border, no glow (narrowing the page's dark-mode chip glow, owner decision 8).

**Rationale**: the direction's own shift notes say neon chips get noisy by 17:00 on a full screen; the design system's
"nothing shouts" stays true.

## R12. Window chrome

**Decision**: add a method channel `synapse/window` with `setDarkTitleBar(bool)`: on Windows,
`DwmSetWindowAttribute(DWMWA_USE_IMMERSIVE_DARK_MODE)` in `windows/runner/flutter_window.cpp` (the runner already
links `dwmapi.lib` and sets it from the OS theme at start); on Linux, set `gtk-application-prefer-dark-theme` on the
default `GtkSettings` in `linux/runner/my_application.cc` so the GNOME header bar follows. Called whenever the theme
changes. No window transparency.

**Rationale**: a light OS title bar over an obsidian app breaks the "night cockpit" at the first glance; no package
needed.

## R13. Icons

**Decision**: `AppIcons` switches from `LucideIcons` to the Lucide weight library whose rendered stroke at 20 px is
nearest 1.5 px (expected `w300`; T045 compares w300 and w400 at 20 and 24 px in the gallery and records the choice).
Active rail icon: `accent` with `Icon.shadows` glow (cheap). Status icons in chips sit in a 12%-tinted circle.

**Result (T045)**: `w300` chosen. Lucide's stroke is 2 px at 24 px for w400 (1.67 px rendered at 20 px) and 1.5 px at 24 px
for w300 (1.25 px at 20 px); at the 20 px the app uses everywhere w300 keeps the hairline feel of the direction page
and stays legible, while w400 looks heavy beside Inter. The gallery's Glass section shows both weights at 20 and 24 px
so the owner can overrule on the reference PC (one import and the `LucideIcons300.` prefix in `app_icons.dart`).

**Rationale**: `lucide_icons_flutter` 4.0.3 already ships weights 100–600; one-place change in `AppIcons`.

## R14. Goldens: regenerate and review

**Decision**: each phase regenerates the goldens its change moves (`flutter test --update-goldens test/goldens`),
then `dart run tool/golden_review.dart` writes `build/golden_review/index.html` showing every changed picture old
(from `git show HEAD:<path>`) beside new, with a filter by subject; a person reviews and signs the phase's PR. The test
helper `pumpComponent` gains `effects:` (default Full) and the glass components get extra goldens at Light and Off.
Hairline figures get goldens at rest in both themes. The 1% tolerance stays.

**Rationale**: 173 pictures change in phase 1 alone; a side-by-side page makes review possible in minutes (SC-005).

## R15. Admin console (optional US7)

**Decision**: a `admin/tokens.css` generated from the same values (`tool/gen_admin_tokens.dart` reads a JSON export of
the tokens written by a test), `@font-face` pointing to copies of the bundled fonts placed by
`tool/build_admin_site.py`, and the original Hairline JS (it is a web page) vendored under `admin/vendor/hairline/`
with its licence. No behaviour change.

**Rationale**: one source of truth; the console is a browser page, so the real library fits it.

## R16. Phasing and shippability

**Decision**: phases follow the owner's order and each ends green (`dart format`, `flutter analyze`, `flutter test`,
`dart run tool/check_ui_rules.dart`) and releasable: 1 tokens (US1) → 2 typography and fonts (US2) → 3 core components,
glass and effects (US3) → 4 shell and rail (US4) → 5 screens polish (US5) → 6 Hairline figures (US6) → 7 goldens and
QA (polish phase) → optional admin console (US7). Recommended first release to clinics: phases 1 + 2 together (owner
decision 14). Hairline (US6) depends only on phase 1 tokens and can run in parallel with phases 3–5.
