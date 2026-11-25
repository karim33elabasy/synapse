# Implementation Plan: Obsidian Glass (زجاج أسود) design-system refresh

**Branch**: `020-obsidian-glass` | **Date**: 2026-11-25 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/020-obsidian-glass/spec.md`

## Summary

Move SYNAPSE's design system from v1.0 (calm blue, IBM Plex, flat) to Direction 2 "Obsidian Glass" chosen by the
owner: dark-first obsidian palette with a matching light theme, Space Grotesk + Inter + Noto Kufi Arabic (bundled),
larger radii and pill chips, glass depth, a coloured glow on the one primary action, a cyan focus halo, new motion,
and interactive Hairline line figures in empty moments. The technical approach (research.md):

- **Same token names, new values** in `AppColors`, `AppTypography`, `AppSizes`, `AppShadows`, `AppMotion`, plus new
  tokens (accent, glass fills, glow, ambient pools, gradients, chart, temperature, Hairline). Component APIs stay;
  screens compile untouched (FR-022).
- **Glass without the cost**: cards and bars are translucent fills over a static canvas glow (no blur); real
  `BackdropFilter` blur only on floating layers at effects Full, grouped, at most two at once; tables and data stay
  solid. A per-PC "Visual effects" setting (Automatic · Full · Light · Off) and an Automatic governor driven by the
  PC's own `FrameTiming` keep the frame budget (FR-020) on low-end reception PCs; reduce motion from the system or an
  app switch.
- **Hairline in Flutter by a Dart port**: a small `CustomPainter` engine and five figures (terrain, vault, phone, hub,
  plot) ported from the MIT package, checked point-by-point against fixtures generated from the original in Node; no
  web view, no new package.
- **Phased delivery**, each phase shippable: tokens → typography/fonts → core components + effects → shell/rail →
  screens polish → Hairline → goldens/QA; admin console optional last. Goldens regenerated and reviewed in every phase
  with a side-by-side review page.

## Technical Context

**Language/Version**: Dart ≥ 3.13, Flutter ≥ 3.47 (as pinned by `pubspec.lock`); C++ (Windows runner) and C (Linux
GTK runner) for the title-bar method channel; Node 22 for a developer-only fixture script.

**Primary Dependencies**: existing only — `flutter_bloc`, `get_it`, `dartz`, `easy_localization`,
`lucide_icons_flutter` 4.0.3 (its weight libraries), `flutter_test`. **No new package** (constitution VIII). New
bundled assets: four OFL font families (≈ 2.5 MB budget) and the Hairline MIT licence text.

**Storage**: the local `device_settings` key–value table (per PC, never synced): new keys `effects_level`,
`effects_auto`, `reduce_motion`; `theme_mode` default becomes `dark`. No Supabase, PowerSync or migration changes.

**Testing**: `flutter_test` goldens (light/dark × ar/en, plus effects levels for glass and figures at rest); unit
tests for token contrast (WCAG 2.x), typography (tabular width, line heights), effects governor and cubit, Hairline
geometry and parity fixtures; widget tests for the effects setting rows. `tool/check_ui_rules.dart` gains two rules.

**Target Platform**: Windows 10/11 desktop first; Linux desktop; tablet density unchanged.

**Project Type**: desktop app (Flutter, single project at the repository root).

**Performance Goals**: frame budget FR-020 on the reference PC (Core i3 7th gen, Intel HD/UHD 620, 8 GB, 1366 × 768):
≥ 95% frames ≤ 16.7 ms, p90 raster ≤ 12 ms, p90 build ≤ 8 ms, ≤ 2 dropped frames per side-sheet open; start time
+≤ 300 ms and memory +≤ 30 MB (SC-003); a figure at rest costs nothing.

**Constraints**: offline (fonts bundled, nothing fetched); WCAG AA in both themes including over glass; Arabic first
(Kufi metrics, even leading, +4/+2 line height); public component APIs unchanged; printing unchanged; local actions
respond within 100 ms (constitution XIII); each phase leaves `main` releasable.

**Scale/Scope**: 8 theme files, ≈ 60 shared components, 6 shell widgets, ≈ 10 screen files touched for variants and
figures, 173 existing goldens (56 subjects) regenerated plus ≈ 40 new, 5 Hairline figures, 1 settings screen, 2
runners, `docs/DESIGN_SYSTEM.md` v2.0, an optional admin console restyle.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-checked after Phase 1 design (result below each line).*

| Principle | Status | Notes |
| --- | --- | --- |
| I. Runnable vertical slices | **Pass** | Every phase ends with the running Windows app visibly changed and demonstrable in Arabic and English (the gallery and real screens). Tasks are grouped by user story (US1–US7), each a visible increment; no "all tokens, then all widgets" layering across stories beyond the thin foundational effects scope that US3, US4 and US6 share. `main` builds after every phase (FR-045). |
| II. Offline-first | **Pass** | Fonts and figures are bundled and drawn locally; no network use added. Settings are local per-PC rows. No data written that syncs, so the offline write test does not apply (no synced writes). |
| III. Money is append-only | **N/A** | No money data. Money *display* keeps tabular, LTR digits (FR-010). |
| IV. The database is the authority | **N/A** | No server tables, policies or functions; `docs/SUPABASE.md` unchanged. Local `device_settings` keys only. |
| V. Nothing is lost | **N/A** | No sensitive actions. |
| VI. Reception UX contract | **Pass** | Same layouts, words, shortcuts and hit targets; density unchanged; one primary action per view kept (and the only glowing control). The new setting has an info tip and a description. The hallway test (SC-006) repeats the acceptance test. |
| VII. Arabic and English | **Pass** | All new strings are dotted keys in `settings_strings.dart` / `gallery_strings.dart` / a new `hairline` group in `common_strings.dart`, in `ar.json` and `en.json` through `tool/add_strings.py` and `tool/make_male_arabic.py`; RTL mirrors the canvas pools and rail; figures are objects and are not mirrored (like the phone icon); numbers stay LTR. |
| VIII. Feature-first clean architecture | **Pass** | Effects setting follows domain (enum, repo interface, use cases) → data (datasource keys) → manager (cubit) in `lib/core/settings/`, like the existing theme and display-size settings. Theme code stays in `lib/core/theme`, components in `lib/core/widgets`. Screens stay under 300 lines. No new package. |
| IX. Generic core | **Pass** | No vertical-specific code. |
| X. Tests are part of the slice | **Pass** | Goldens for every changed and new core component (required by XIII); unit tests for contrast, typography, governor, cubit, Hairline geometry and parity; `dart format`, `flutter analyze` zero issues and `flutter test` before each task is done. |
| XI. Scope discipline | **Pass** | Only the five figures, only the four mock-up screens polished; other ideas (more figures, pre-blurred snapshots) go to `docs/backlog.md` (T091). |
| XII. Phase 2 guard rails | **N/A** | |
| XIII. Premium, consistent design | **Pass with a governed change** | `docs/DESIGN_SYSTEM.md` is updated in the same phase as each change and becomes v2.0; two of its v1.0 rules are narrowed on purpose — "no gradients on controls" (now: only the primary button) and "no bounce" (now: a slight overshoot only on sheets and dialogs entering) — recorded in Complexity Tracking and in the document. WCAG AA enforced by an automated test; meaning never by colour alone; keyboard parity; light and dark, Arabic and English for every component; gallery first. |
| Technology table | **Amendment** | The table names "IBM Plex Sans and IBM Plex Sans Arabic, bundled" for fonts. US2 amends it (own commit, MINOR bump, T032) to Space Grotesk, Inter, Noto Kufi Arabic and JetBrains Mono for the interface, IBM Plex kept for printed documents. |

**Post-design re-check (after research.md, data-model.md, contracts/)**: all gates still pass. The design adds no
package, no network use and no synced data; the only governed changes are the two DESIGN_SYSTEM narrowings and the
fonts row of the technology table, both handled by documented amendments.

## Project Structure

### Documentation (this feature)

```text
specs/020-obsidian-glass/
├── spec.md              # Feature spec + owner decisions (Egyptian Arabic)
├── plan.md              # This file
├── research.md          # Phase 0: R1–R16 (Hairline port, blur strategy, frame budget, fonts, …)
├── data-model.md        # Phase 1: tokens (light/dark), shape/depth/motion, type, per-PC settings, runtime entities
├── quickstart.md        # Phase 1: how to validate each phase
├── contracts/
│   └── ui-contract.md   # Token map to AppColors/AppTypography/AppSizes/AppShadows/AppMotion + component changes
├── checklists/
│   └── requirements.md  # Spec quality checklist
└── tasks.md             # Phase 2 (/speckit-tasks)
```

### Source Code (repository root)

```text
assets/
├── fonts/                         # + SpaceGrotesk-*, Inter-*, NotoKufiArabic-*, JetBrainsMono-* (+ OFL files)
└── licenses/                      # + hairline-LICENSE.txt (MIT), fonts' OFL notices
lib/
├── app.dart                       # EffectsScope + BackdropGroup in the builder; WindowChrome on theme change
├── core/
│   ├── settings/
│   │   ├── domain/                # effects_setting.dart, effects_usecases.dart (+ repo interface methods)
│   │   ├── data/                  # datasource keys effects_level / effects_auto / reduce_motion
│   │   └── manager/               # effects_cubit.dart
│   ├── strings/                   # settings_strings.dart, gallery_strings.dart, common_strings.dart (+ keys)
│   ├── theme/
│   │   ├── app_colors.dart        # new values + new tokens
│   │   ├── app_typography.dart    # new families, scale, figure, mono, numeric
│   │   ├── app_sizes.dart         # rXs…rFull (+ aliases)
│   │   ├── app_shadows.dart       # glass depth, glow, focusRing, topHighlight
│   │   ├── app_motion.dart        # new durations/curves, sheet, fade, curveOf
│   │   ├── app_theme.dart         # scheme and component themes from the tokens
│   │   ├── window_chrome.dart     # title bar follows the theme
│   │   └── effects/               # app_effects.dart, effects_governor.dart, frame_stats.dart
│   └── widgets/
│       ├── app_glass.dart, app_ambient_canvas.dart, app_gradient_badge.dart   # new
│       ├── hairline/              # engine (geometry, motion, scene, painter, clock) + figures (5) + widget
│       └── app_*.dart             # internals restyled (contracts §2.2)
├── features/
│   ├── shell/presentation/        # AppScaffoldShell, AppRail, AppTopBar restyle (US4)
│   ├── settings/presentation/this_pc_screen.dart   # Visual effects + Reduce motion rows
│   ├── dev_gallery/presentation/sections/          # tokens, typography, glass, motion, hairline, frame meter
│   ├── desk/, queue/, growth/, reports/, inbox/, automation/, setup/   # variant choices and figures (US5, US6)
windows/runner/flutter_window.cpp  # synapse/window channel: dark title bar
linux/runner/my_application.cc     # synapse/window channel: prefer dark theme
tool/
├── check_ui_rules.dart            # + BackdropFilter / blur / LinearGradient forbidden in features
├── golden_review.dart             # old-vs-new review page
├── hairline/                      # dom_shim.mjs, reference.mjs (developer-only fixtures)
└── gen_admin_tokens.dart          # optional US7
test/
├── core/theme/                    # token_contrast_test, app_typography_test, effects/ (governor, cubit)
├── core/widgets/hairline/         # geometry, parity tests
├── fixtures/hairline/             # reference JSON from the original package
├── goldens/                       # all regenerated; + glass_components_test, typography_test, hairline_test
└── helpers/pump_app.dart          # effects: parameter
docs/DESIGN_SYSTEM.md              # updated per phase → v2.0
.specify/memory/constitution.md    # technology table: fonts (own commit)
admin/                             # optional US7: tokens.css, fonts, vendor/hairline
```

**Structure Decision**: single Flutter project at the repository root (constitution). Theme code stays in
`lib/core/theme`, shared components in `lib/core/widgets` (Hairline in its own subfolder because it has an engine and
five figures), per-PC settings beside the existing theme and display-size settings in `lib/core/settings`.

## Phases (delivery order, each shippable)

| # | Phase | User story | Ships | Depends on |
| --- | --- | --- | --- | --- |
| 0 | Setup + foundational (effects scope, governor, frame meter, test helper, contrast harness, baseline numbers) | — | gallery frame meter (no visual change) | — |
| 1 | Tokens | US1 (P1) | obsidian palette, radii, depth, motion values; dark default | 0 |
| 2 | Typography and fonts | US2 (P1) | new faces, tabular numerals, Arabic metrics | 1 |
| 3 | Core components, glass and effects | US3 (P1) | glass, glow, focus halo, pills; Visual effects + Reduce motion settings | 1, 2 |
| 4 | Shell and rail | US4 (P2) | night-cockpit rail, top bar, canvas pools, title bar | 3 |
| 5 | Screens polish | US5 (P2) | Desk, Inbox, Growth, lock/PIN matched to mock-ups | 3, 4 |
| 6 | Hairline figures | US6 (P2) | five figures in empty states, lock, heroes, onboarding | 1 (parallel to 3–5) |
| 7 | Goldens and QA | polish | full review, perf sign-off, DESIGN_SYSTEM v2.0 | 1–6 |
| 8 | Admin console (optional) | US7 (P3) | console restyle | 1, 2, 6 |

Recommended first release to clinics: phases 1 + 2 together (owner decision 14). Effects Automatic must be measured on
the reference PC before phase 3 ships to clinics (T051, an owner step for the PC).

## Risks and mitigations

| Risk | Level | Mitigation |
| --- | --- | --- |
| Blur stutters on Intel HD PCs | High → Low | Blur only on overlays at Full; Automatic governor; Light/Off levels; frame meter on real PCs before release |
| Kufi harder to read in long text | Medium | Reception half-day test; one-constant fallback to IBM Plex Sans Arabic for running text (owner decision 5) |
| Neon fatigue over a shift | Medium | Neon budget of three; chips without glow; eye-comfort check SC-007; light theme one click away |
| Space Grotesk lacks `tnum` | Low | Checked in T025; Inter fallback for tables decided in advance |
| Port drifts from the original figures | Medium | Numeric parity fixtures from the real package (R2) |
| 173+ goldens drown review | Medium | Review page old-beside-new per phase; regenerate per phase, not at the end only |
| Spec 019 lands components mid-way | Low | 019 uses token names; its goldens are regenerated in the next phase; colour fields mapped in T014 |
| Light theme feels second-class | Medium | Same token discipline and goldens for light; owner reviews light in every phase |

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
| --- | --- | --- |
| DESIGN_SYSTEM v1.0 "no gradients on controls" narrowed: the primary button carries `primaryGradient` | It is the direction's signature and the single focal point per view; the owner chose this direction | A flat primary loses the "premium/futuristic" feel the owner asked for; the rule still forbids gradients on every other control |
| DESIGN_SYSTEM v1.0 "no bounce" narrowed: sheets and dialogs enter on a slight overshoot curve | The direction's emphasized curve; limited to two components | Applying it everywhere makes data jump; removing it entirely loses the direction's character; reduce motion removes it |
| Constitution technology table: interface fonts change | The direction's typography (FR-008) | Keeping IBM Plex keeps the old look; Plex stays for printing, so print is unchanged |
| A method channel in both runners (title bar) | A light OS title bar over a dark app breaks the look on Windows | A plugin package adds a dependency for two API calls |
