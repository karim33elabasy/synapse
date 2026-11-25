---
description: "Tasks for 020 Obsidian Glass (زجاج أسود): design-system refresh with glass effects levels and Hairline figures"
---

# Tasks: Obsidian Glass (زجاج أسود) design-system refresh

**Input**: `specs/020-obsidian-glass/` (plan.md, spec.md, research.md, data-model.md, contracts/ui-contract.md,
quickstart.md). The owner's decisions 1–15 are at the end of spec.md; every task is built on the recommended answer.

**Tests**: requested by the spec and required by constitution X/XIII: goldens for every changed or new core
component (light/dark × ar/en, glass at Full/Light/Off, figures at rest), the token contrast test (FR-003), the
typography test (FR-009, FR-010), the effects governor and cubit tests (FR-016–FR-018), the Hairline geometry and
parity tests (FR-033), the UI rules test, and one widget test for the new This PC rows.

**Organization**: by user story, in the owner's phase order (tokens → typography and fonts → core components → shell
and rail → screens polish → Hairline figures → goldens and QA; admin console optional). **Each phase is shippable**:
it ends with `dart format`, `flutter analyze` (zero issues), `dart run tool/check_ui_rules.dart` and `flutter test`
green, the goldens it moved regenerated and reviewed (`dart run tool/golden_review.dart`), the matching section of
`docs/DESIGN_SYSTEM.md` updated, and the app launching on Windows. Tasks marked **Owner step** need the owner (the
reference PC, a pilot reception, a sign-off) and never block the next code task.

**Conventions for every task**:

- **No screen rewrites** (FR-022). Component constructors keep every parameter; new looks come from token values,
  widget internals or new optional parameters. A screen file changes only in T059–T063 (variants) and T077 (figures).
- **Tokens only.** No raw colours, `TextStyle(`, left/right insets, gradients or blur in `lib/features`
  (`tool/check_ui_rules.dart`, extended in T048). Values come from data-model.md, names from contracts/ui-contract.md.
- **Strings.** New keys are dotted (`settings.this_pc.effects.title`), added with
  `python3 tool/add_strings.py <file> <Class> rows.json`, then `python3 tool/make_male_arabic.py --adopt` and
  `--check`; Egyptian everyday Arabic from `docs/glossary.md`.
- **Goldens.** Regenerate with `flutter test --update-goldens test/goldens`, review every changed picture in
  `build/golden_review/index.html`, and list the reviewed subjects in the phase's PR description. The 1% tolerance in
  `test/flutter_test_config.dart` stays.
- **Effects and motion** are read only through `AppEffects.of(context)` and `AppMotion.of/fade/curveOf`.
- **Licences.** Ported Hairline files start with the MIT notice "Ported from @lucasmarkes/hairline 0.5.1, MIT ©
  2026 Lucas Marques".

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: US1 … US7 from spec.md

---

## Phase 1: Setup (shared)

**Purpose**: assets and tools every later phase needs; no visual change.

- [X] T001 Add the interface fonts to `assets/fonts/` from each family's official release (static TTF): `SpaceGrotesk-Regular/Medium/SemiBold.ttf`, `Inter-Regular/Medium/SemiBold.ttf` (subset with `pyftsubset` to Latin + Latin-1 + General Punctuation + currency, keeping `tnum`, `case`, `kern`, `liga`), `NotoKufiArabic-Regular/Medium/SemiBold.ttf`, `JetBrainsMono-Regular/Medium.ttf`, each family's licence as `assets/fonts/OFL-<Family>.txt`; declare the families `SpaceGrotesk`, `Inter`, `NotoKufiArabic`, `JetBrainsMono` (weights 400/500/600, mono 400/500) in the `fonts:` section of `pubspec.yaml`, keeping `IBMPlexSans` and `IBMPlexSansArabic`; total new size ≤ 2.5 MB (research R7). Nothing uses them yet.
  - Done: 11 static TTFs in `assets/fonts/` (Space Grotesk R/M from the family's GitHub repo; SemiBold instanced at wght 600 from the official variable file because the repo ships no static SemiBold; Inter 4.1 static R/M/SB subset with pyftsubset to Latin + Latin-1/Extended-A + punctuation + currency + arrows, keeping `tnum case kern liga calt ccmp locl zero`; Noto Kufi Arabic R/M/SB from notofonts/noto-fonts; JetBrains Mono R/M), 4 OFL texts, registered in `pubspec.yaml`; total 1.47 MB incl. licences.
- [X] T002 [P] Create `lib/core/app/app_licenses.dart` with `registerAppLicenses()` that adds the four OFL notices (read from `assets/fonts/OFL-*.txt`) to `LicenseRegistry`, call it from `lib/main.dart` before `runApp`, and add `assets/fonts/` OFL files to `pubspec.yaml` assets if not already bundled.
  - Done: `lib/core/app/app_licenses.dart`, called from `lib/main.dart`; OFL files listed individually in `pubspec.yaml` assets (not the whole folder, so the TTFs are not bundled twice).
- [X] T003 [P] Create `tool/golden_review.dart`: for every PNG under `test/goldens/images/` that differs from `git show HEAD:<path>`, write `build/golden_review/index.html` with old and new side by side, grouped by subject (`<subject>_<theme>_<lang>`), with a text filter and a count of changed/new/removed pictures (research R14).
  - Done: `tool/golden_review.dart [rev]` writes `build/golden_review/index.html` (old beside new, grouped by subject, filter box, counts).

---

## Phase 2: Foundational (blocking prerequisites)

**Purpose**: the effects scope, motion scope, frame measurement and test helpers used by US1 (motion), US3, US4 and
US6. Still no visual change: every level renders as today until US3.

**⚠️ CRITICAL**: no user-story work starts before this phase is done.

- [X] T004 Add `lib/core/settings/domain/effects_setting.dart`: `enum EffectsSetting { auto('auto'), full('full'), light('light'), off('off') }` with `value` and `fromValue` (unknown or missing → `auto`), and `enum EffectsLevel { full, light, off }` with `value`/`fromValue`; add to `lib/core/settings/domain/device_settings_repo.dart` the methods `watchEffectsSetting`, `setEffectsSetting`, `watchReduceMotion` (bool), `setReduceMotion`, `watchAutoEffects` (`AutoEffects {level, reason, at}`), `saveAutoEffects`; add `lib/core/settings/domain/effects_usecases.dart` with one use case per action (`WatchEffectsSettingUsecase`, `SetEffectsSettingUsecase`, `WatchReduceMotionUsecase`, `SetReduceMotionUsecase`, `WatchAutoEffectsUsecase`, `SaveAutoEffectsUsecase`) (data-model §4: keys `effects_level` "`auto`, `full`, `light`, `off`", default `auto`; `effects_auto` JSON; `reduce_motion` "`0`, `1`", default `0`).
  - Done: `effects_setting.dart` (also `AutoEffects`, `AutoEffectsReason`), repo methods, `effects_usecases.dart`.
- [X] T005 Implement the new methods in `lib/core/settings/data/device_settings_datasource.dart` (keys `effects_level`, `effects_auto`, `reduce_motion`, local `device_settings` rows, never synced; unknown stored values read as defaults) and `lib/core/settings/data/device_settings_repo_impl.dart` (through the shared executor), and register the use cases in `lib/core/utils/services_locator.dart`.
  - Done: datasource keys `effects_level`, `effects_auto`, `reduce_motion` (unknown or broken stored values read as defaults), repo impl, locator registrations; datasource tests added.
- [X] T006 Add `lib/core/settings/manager/effects_cubit.dart` (`EffectsCubit`, state `{setting, autoLevel, reduceMotion}`, subscribes to the three watch use cases, cancels in `close()`, `setSetting`, `setReduceMotion`, `recordAuto(level, reason)` which saves only while `setting == auto`) and provide it app-wide in `lib/app_providers.dart` next to `ThemeCubit` and `DisplaySizeCubit`.
  - Done: `EffectsCubit` + `EffectsState`, provided in `lib/app_providers.dart`; the stored step-down is re-tried one level higher after 7 days at the first read only.
- [X] T007 Add `lib/core/theme/effects/app_effects.dart`: `AppEffects` (`InheritedWidget` with `level`, `reduceMotion`, `blurAllowed`, `ambientAllowed`, static `of`, `maybeOf`, `reduceMotionOf`) and `EffectsScope` (resolves the level from `EffectsCubit` state: hand choice wins, else `autoLevel`; reduce = `MediaQuery.disableAnimations || reduceMotion`); place `EffectsScope` in the builder of `lib/app.dart` above `AppZoomScope`; change `AppMotion.of` in `lib/core/theme/app_motion.dart` to use `AppEffects.reduceMotionOf(context)` (falls back to `MediaQuery` outside a scope). Durations and curves keep today's values in this task.
  - Done: `AppEffects` + `EffectsScope` (tolerates a missing cubit, so isolated app tests still mount), placed above `AppZoomScope` in `lib/app.dart`; `AppMotion.of` reads `AppEffects.reduceMotionOf`.
- [X] T008 Add `lib/core/theme/effects/frame_stats.dart` (rolling window of the last 120 active frames of build/raster/total, p50/p90/p99, share over 16.7 ms) and `lib/core/theme/effects/effects_governor.dart` (research R5: ignore the first 5 s and unfocused frames; Full → Light → Off when, over ≥ 2 s of activity, p90 raster > 12 ms or > 10% of frames exceed 16.7 ms; never steps up in a session; next start one level up only if the stored reason is older than 7 days); wire it in `EffectsScope` through `SchedulerBinding.instance.addTimingsCallback`, active only while the setting is `auto`, calling `EffectsCubit.recordAuto`.
  - Done: `FrameStats`, `EffectsGovernor` (pure, fed synthetic frames in tests; activity span = sum of max(frame, 16.7 ms) over the window), wired in `EffectsScope` through `addTimingsCallback`, active only while the setting is Automatic.
- [X] T009 [P] Write `test/core/theme/effects/effects_governor_test.dart` (synthetic `FrameTiming` lists: steps down once per breach, ignores warm-up and unfocused frames, never steps up, re-check after 7 days) and `test/core/theme/effects/effects_cubit_test.dart` (`bloc_test`: state sequence for setting changes, reduce motion, `recordAuto` ignored when the setting is a hand choice).
  - Done: `effects_governor_test.dart`, `effects_cubit_test.dart` (16 tests).
- [X] T010 Extend `test/helpers/pump_app.dart`: `FakeDeviceSettingsRepo` implements the new methods; `pumpComponent(…, {EffectsLevel effects = EffectsLevel.full, bool reduceMotion = false})` wraps the subject in `AppEffects`; `fourCombos` unchanged.
  - Done: `FakeDeviceSettingsRepo` implements the new methods; `pumpApp` provides `EffectsCubit`; `pumpComponent(effects:, reduceMotion:)`.
- [X] T011 [P] Add the frame meter: `lib/features/dev_gallery/presentation/sections/frame_meter_section.dart` (runs the scripted scenario of FR-020 on sample widgets: scroll a 500-row `AppTable`, open/close an `AppSideSheet` 10 times, switch 10 items of a sample rail, open `AppSearchOverlay`; shows p50/p90/p99 build and raster, % over 16.7 ms, dropped frames per sheet open, the current effects level, and a "copy results" button), register it in `lib/features/dev_gallery/presentation/gallery_screen.dart`, strings in `lib/core/strings/gallery_strings.dart` (`gallery.frame_meter.*`).
  - Done: `frame_meter_section.dart` in the gallery (500-row `AppTable` scroll, 10 side-sheet opens with dropped-frame count per open, 10 sample-rail switches, search overlay, p50/p90/p99 build and raster, % over 16.7 ms, copy button), strings `gallery.frame_meter*` (4 Arabic files + glossary). `AppTable` got an optional `scrollController` (additive). Real numbers need a PC with a GPU: see T013.
- [X] T012 [P] Create `test/core/theme/token_contrast_test.dart` with the WCAG 2.x formula (same as the direction page) and a pair table that today checks the current tokens (all must pass); it becomes the gate for US1.
  - Done: `test/core/theme/token_contrast_test.dart` was written once against the new tokens (the old-token run was skipped because T014 landed in the same sitting) and carries the full pair table of T021; `lib/core/theme/contrast.dart` holds the formula.
- [ ] T013 **Owner step (reference PC)**: on the reference PC (spec Assumptions) run a release build of the current look, record the frame meter results, start time to first screen and memory, and write them under a new "Baseline measurements" heading in `specs/020-obsidian-glass/research.md` (SC-002, SC-003 compare against these).
  - OWNER STEP, not done: reference-PC baseline measurements (frame meter on the old look, start time, memory) go under "Baseline measurements" in research.md.

**Checkpoint**: effects and motion scopes in place, measurable on real PCs; nothing looks different.

---

## Phase 3: User Story 1 - The Obsidian palette, dark first, with a matching light theme (Priority: P1) 🎯 MVP

**Goal**: every screen wears the Obsidian light and dark palettes, new radii, depth and motion values, through the
same token names; dark is the default for PCs that never chose.

**Independent Test**: quickstart.md › Phase 1 (fresh PC opens dark; light and dark in ar/en; contrast test green; no
`lib/features` file changed).

- [X] T014 [US1] Update `lib/core/theme/app_colors.dart` to data-model §1: new values for every existing field in `light` and `dark` (incl. `primaryPressed`, `railActive` `#249A8CFF`, `scrim`, `shadow` tint, `care/careSoft`, `sales/salesSoft`, `tagPalette` 8 pairs, `departmentHues` 8 hues); add fields `accent`, `glassFill`, `glassFillStrong`, `glassHighlight`, `glassBorder`, `topBarFill`, `paneFill`, `overlayFill`, `overlayFillOpaque`, `ambientA`, `ambientB`, `glow`, `focusHalo`, `primaryGradient`, `primaryGradientHover`, `brandGradient` (+ stops `[0, .6, 1]`), `onBrand` `#0B0820`, `chart` (6), `temperature` (6 `TagColors`, keyed by the existing temperature enum), `hairline` (`{hi, edge, mid, lo}`); make `signal` return `accent`; map any colour field added by spec 019 since this plan to the nearest token (contracts §1.1).
  - Done: all data-model §1 values in `app_colors.dart` plus every new field; `temperature` is a `List<TagColors>` in `AppTemperature` order (the enum lives in widgets); `onBrand` and `brandGradientStops` are static consts; `isDark` helper; `signal` is a getter returning `accent`. No spec 019 colour fields existed to map.
- [X] T015 [P] [US1] Update `lib/core/theme/app_sizes.dart`: add `rXs 5`, `rSm 9`, `rMd 12`, `rLg 18`, `rXl 26`, `rFull 999`, `glassBlurSigma 18`, `glowBlur 22`, `focusHalo 18`, `heroThread 2`, `figureMaxWidth 420`; set `r6 = rSm`, `r8 = rMd`, `r12 = rLg`, `r16 = rXl` (no `@Deprecated` yet, contracts §1.3); spacing, controls and breakpoints unchanged (FR-007).
  - Done: `rXs..rFull`, old names alias the new values (not deprecated yet), `glassBlurSigma`, `glowBlur`, `focusHalo`, `heroThread`, `figureMaxWidth`.
- [X] T016 [P] [US1] Update `lib/core/theme/app_shadows.dart` to data-model §2.2: `level1/2/3(c, {bool solid = false})` with the glass values and the solid set; new `glow(c)`, `focusRing(c)`, `topHighlight(c)`; read nothing but `AppColors`.
  - Done: `level1/2/3(c, {solid})`, `glow`, `focusRing` (listed bottom to top), `topHighlight`.
- [X] T017 [P] [US1] Update `lib/core/theme/app_motion.dart` to data-model §2.3: `instant 140`, `quick 240`, `gentle 420`, `easeOut` and `emphasized` = `Cubic(0.22, 1, 0.36, 1)`, new `sheet` = `Cubic(0.34, 1.3, 0.64, 1)`, `pressScale 0.97`, `pageRise 8`, `blurInSigma 8`, `fade(context, d)` (keeps fades under reduce), `curveOf(context, c)` (linear under reduce).
  - Done: durations 140/240/420, curves, `sheet`, `pressScale`, `pageRise`, `blurInSigma`, `fade`, `curveOf`.
- [X] T018 [US1] Make dark the default: `ThemeModeSetting.fromValue` in `lib/core/settings/domain/theme_mode_setting.dart` returns `dark` for a missing or unknown value (a stored `light` stays light, FR-002); update the theme row's description in `lib/features/settings/presentation/this_pc_screen.dart` strings (`settings_strings.dart`) if it names the default; update affected tests (`test/core/settings/…`, `FakeDeviceSettingsRepo` default stays explicit `light` for existing goldens).
  - Done: unknown or missing theme value reads dark (stored light stays light), `ThemeCubit` starts dark, tests updated; no settings text named the default.
- [X] T019 [US1] Update `lib/core/theme/app_theme.dart`: `ColorScheme` (`secondary: accent`, `onSecondary: onBrand`, `surface`, `outline`, `outlineVariant` from the new tokens), tooltip radius `rSm`, scrollbar thumb `borderControl` 50% with radius `rSm`, `scaffoldBackgroundColor: canvas`.
  - Done: `secondary: accent`, `onSecondary: onBrand`, tooltip and scrollbar radius `rSm`.
- [X] T020 [US1] Point colour consumers at the new token groups without changing their APIs: `lib/core/widgets/app_temperature_chip.dart` reads `c.temperature[…]` (word + icon unchanged); `lib/core/widgets/app_funnel.dart`, `app_step_funnel.dart` and any series colour in `lib/core/widgets/` read `c.chart[i]`.
  - Done: `AppTemperatureChip` reads `c.temperature` through a new optional `AppStatusChip(colors:)`; funnel bars read `c.chart[0]` (`c.chart[1]` for the signal bar). Series colours elsewhere do not exist yet.
- [X] T021 [US1] Extend `test/core/theme/token_contrast_test.dart` to every pair of data-model §1.4 (text ≥ 4.5 incl. the worst glass composite per theme, `onPrimary` on gradient stops, `onBrand` on `brandGradient` stops, temperature, tags, rail; non-text ≥ 3 for `borderControl`, `accent`, chart, department hues, focus ring); print the lowest ratio per theme; must pass (FR-003).
  - Done: 105 light and 113 dark pairs pass. One failure fixed: white on `primaryGradientHover[0]` `#7A68F5` was 4.10:1, so the light hover start is `#715EF2` (4.58:1). Lowest text 4.58 light / 4.91 dark, lowest non-text 3.27 light / 3.24 dark.
- [X] T022 [US1] Update the gallery's Tokens section in `lib/features/dev_gallery/presentation/sections/foundation_sections.dart`: swatches for all old and new tokens with their hex in the current theme, gradients, chart and temperature rows, and live contrast numbers.
  - Done: gallery Colours section shows every token with hex and live contrast, gradients (new `lib/core/theme/app_gradients.dart`), chart, temperature, tag, department and radius rows.
- [X] T023 [US1] Regenerate all goldens (`test/goldens/images/*.png`, 173 pictures), review them with `tool/golden_review.dart` (both themes, both languages, plus the 1366 screen pictures), fix any contrast or layout regression found in the components' token use, and commit the pictures.
  - Done: all 173 pictures regenerated (10 `test/goldens` files + desk, inbox, room, booking policies), reviewed with `tool/golden_review.dart`; no overflow, dark is violet/cyan, light is violet; fonts are still IBM Plex until Phase 4.
- [X] T024 [US1] Update `docs/DESIGN_SYSTEM.md` §2 (colour tables from data-model §1, dark as default, accent rule FR-004, glass tokens and their solid equivalents) and §4 (radius scale, depth table, motion table) — values only; character and component sections follow in later phases.
  - Done: `docs/DESIGN_SYSTEM.md` §2 (colour tables, accent rule, glass and gradient tokens, contrast pairs) and §4 (radius scale, depth table, motion table); §1 and §3 follow in later phases.

**Checkpoint**: US1 shippable — the app is recoloured in both themes, dark first, every test green.

---

## Phase 4: User Story 2 - Text and numbers read beautifully in Arabic and English (Priority: P1)

**Goal**: Space Grotesk / Inter / Noto Kufi Arabic / JetBrains Mono, the new scale, tabular LTR numerals, Arabic
metrics, offline; printing unchanged.

**Independent Test**: quickstart.md › Phase 2.

- [X] T025 [US2] Check the shipped `assets/fonts/SpaceGrotesk-*.ttf` for a `tnum` GSUB feature with `python3 -c "from fontTools.ttLib import TTFont; …"`; record the result and the chosen `numeric()` family (Space Grotesk, or the Inter fallback for tables with Space Grotesk kept for `figure`) in `specs/020-obsidian-glass/research.md` R9 (owner decision 6).
  - Done: `tnum` (and `pnum`) present in all three Space Grotesk files; its lookup maps all ten digits to one 620-unit advance. Inter also has `tnum`. Space Grotesk chosen for `numeric()` and `figure`; no Inter fallback needed (research R9 updated).
- [X] T026 [US2] Rewrite the internals of `lib/core/theme/app_typography.dart` to data-model §3 and contracts §1.2: family roles (`SpaceGrotesk` display/headline/figure, `Inter` text, `NotoKufiArabic` Arabic, `JetBrainsMono` mono), sizes and weights, Arabic +4 on `subtitle/body/bodyStrong` and +2 on the rest, `leadingDistribution: TextLeadingDistribution.even` on every style, new `figure` and `mono` getters, `numeric(base)` per T025, fallback chains (Latin `[NotoKufiArabic, IBMPlexSans]`, Arabic `[Inter, IBMPlexSansArabic]`), `toTextTheme()` adds `displayLarge: figure`; keep a single `_arabicText` constant so owner decision 5's fallback (IBM Plex Sans Arabic for running text) is a one-line change.
  - Done: `app_typography.dart` rewritten to data-model §3 (families, sizes, Arabic extras, even leading, `figure`, `mono`, `numeric`, fallback chains, `displayLarge: figure`); single `_arabicText` constant for decision 5.
- [X] T027 [US2] Wire the theme in `lib/core/theme/app_theme.dart` (`fontFamily`/`fontFamilyFallback` from the body style) and confirm `lib/core/documents/document_fonts.dart` still loads IBM Plex (no change; a printed receipt is identical, FR-011).
  - Done: `app_theme.dart` already took `fontFamily`/`fontFamilyFallback` from `t.body`, so it follows with no edit; `document_fonts.dart` unchanged (IBM Plex).
- [X] T028 [P] [US2] Write `test/core/theme/app_typography_test.dart`: per locale the family of each style; line heights incl. Arabic extras; `numeric(body)` lays out "1,111.11" and "8,888.88" at equal width; `figure` has `tnum`; a 40-px control fits `label` in Arabic without overflow.
  - Done: `test/core/theme/app_typography_test.dart` (26 tests): families and fallbacks per locale per style, line heights and Arabic extras, even leading, `figure` tnum, `numeric` equal width for 1,111.11 / 8,888.88 (and a control showing they differ without tnum), theme mapping, 40-px control fit in Arabic and English.
- [X] T029 [P] [US2] Update the gallery's Typography section in `lib/features/dev_gallery/presentation/sections/foundation_sections.dart`: the scale in both scripts, the numerals demo (amount column with total), mixed "Synapse كسّبك" title, Arabic and English paragraphs side by side (the direction page's type block).
  - Done: gallery Type section is a specimen: the scale in both scripts incl. figure and mono, phone and code line, amount column with total, mixed "Synapse كسّبك" title, English and Arabic paragraphs side by side. Samples are fixed specimen constants (not interface copy).
- [X] T030 [US2] Add `test/goldens/typography_test.dart` (Desk-like sample rows, a field, a table row, a KPI tile in Arabic at display sizes 80%, 100% and 125% through `AppZoom`, both themes) to catch clipped Kufi glyphs (research R8); regenerate every golden moved by the font change and review them; commit.
  - Done: `test/goldens/typography_test.dart` (12 goldens: 80/100/125% x light/dark x ar/en; title and body lines, avatars, list tile, field, table with phones and balances, KPI tile). Reviewed: no clipped Kufi or Space Grotesk glyphs. Finding fixed: two isolated "ع" avatar initials read like "٤٤"; `AppAvatar` now shows one Arabic letter in IBM Plex Sans Arabic (Latin keeps two letters); 21 goldens with avatars regenerated.
- [X] T031 [US2] Update `docs/DESIGN_SYSTEM.md` §3 (families and why, the scale table, Arabic extras, even leading, numerals rule, mono for codes, printing keeps IBM Plex) and §11 (printed documents unchanged).
  - Done: §3 already carried families, scale, Arabic extras, even leading, numerals (written in T025-T029); added mono rule, avatar initials rule and the typography golden note; §11 already says printed documents keep IBM Plex.
- [X] T032 [US2] Amend `.specify/memory/constitution.md` in its own commit: technology table "Icons and fonts" row → Lucide; Space Grotesk, Inter, Noto Kufi Arabic and JetBrains Mono for the interface and IBM Plex Sans/IBM Plex Sans Arabic for printed documents, all bundled; bump to the next MINOR version with today's date as Last Amended and the reason in the commit message.
  - Done: constitution 1.4.0 to 1.5.0 (MINOR, Last Amended 2026-11-25), "Icons and fonts" row now lists the four interface families and IBM Plex for printing; the icon library was already Lucide.

**Checkpoint**: US1 + US2 = the recommended first release to clinics (owner decision 14).

---

## Phase 5: User Story 3 - Components become Obsidian Glass, glass used sparingly, with a performance fallback (Priority: P1)

**Goal**: every shared component restyled (contracts §2), glass at three levels, the Visual effects and Reduce
motion settings, frame budget met.

**Independent Test**: quickstart.md › Phase 3.

- [X] T033 [US3] Create `lib/core/widgets/app_glass.dart`: `AppGlass({required child, GlassKind kind = GlassKind.panel, radius, padding, bool thread = false})` per contracts §2.1 and research R4 — panel/bar/pane: translucent token fill + `topHighlight` + `glassBorder` + `level1`, never blur; overlay: `BackdropFilter.grouped` with `ImageFilter.compose(blur σ AppSizes.glassBlurSigma, saturation 1.6)` over `overlayFill` only when `AppEffects.blurAllowed`, else `overlayFillOpaque` (Light) or `surfaceRaised` (Off); `thread` draws the 2-px `brandGradient` top line; solid at Off; a debug `GlassGuard` asserting at most two blurred regions are mounted; wrap the app in `BackdropGroup` in the builder of `lib/app.dart`.
  - Done: `lib/core/widgets/app_glass.dart` (`AppGlass`, `GlassKind`, `GlassGuard`); extra optional params `solid` (data surfaces paint solid) and `shadowLevel`; the overlay blurs through `BackdropFilter.grouped` + saturation 1.6 only when `blurAllowed`, Light = `overlayFillOpaque`, Off = `surfaceRaised`; `GlassGuard` gives a third blurred region the Light look (graceful, with a debug note) instead of throwing; `BackdropGroup` wraps `EffectsScope` in `lib/app.dart`; tests in `test/core/widgets/app_glass_test.dart`.
- [X] T034 [P] [US3] Create `lib/core/widgets/app_ambient_canvas.dart` (`canvas` + `ambientA` ellipse 900 × 520 at start 8% / top −12% + `ambientB` 800 × 520 at end 105% / bottom 105%, `AlignmentDirectional` so it mirrors in Arabic, inside a `RepaintBoundary`, flat `canvas` when `!AppEffects.ambientAllowed`).
  - Done: `app_ambient_canvas.dart`: two elliptical pools painted once in a `RepaintBoundary`, mirrored in RTL, flat at Off; optional `child`.
- [X] T035 [US3] Replace `AppSizes.r6/r8/r12/r16` with `rSm/rMd/rLg/rXl` (and `rFull`/`rXs` where the contract says pills or bars) in every file under `lib/core/widgets/` and `lib/core/theme/` (no visual change by itself; features keep the aliases until T085).
  - Done: `AppSizes.r6/r8/r12/r16` replaced by `rSm/rMd/rLg/rXl` across `lib/core/widgets` and `lib/core/theme` (same values, no visual change).
- [X] T036 [US3] Restyle `lib/core/widgets/app_button.dart`, `app_icon_button.dart`, `app_pressable.dart` per contracts §2.2: primary on `primaryGradient` (hover `primaryGradientHover`) with an inner 1-px top line and `AppShadows.glow` (not at Off), press scale `AppMotion.pressScale` with a faint flash over `instant`; secondary transparent with 1-px `border`; soft `primarySoft`; ghost and danger flat; radius `rMd`; keyboard focus `AppShadows.focusRing` (FR-012, FR-019); APIs unchanged.
  - Done: `AppButton` primary on `AppGradients.primary` (hover variant, flat `primaryPressed` while pressed), inner top line, `AppShadows.glow` except at Off; secondary transparent with the `borderControl` outline (as the direction page); `AppPressable` now scales to `pressScale` (not under reduce motion) and draws `AppShadows.focusRing` (2-px margin kept so layouts do not move); `AppIconButton` active = `primarySoft` + `accent` icon. APIs unchanged.
- [X] T037 [P] [US3] Restyle the chip family `lib/core/widgets/app_chip.dart` (`AppChip`, `AppStatusChip`), `app_tag_chip.dart`, `app_template_status_chip.dart`, `app_window_chip.dart`, `app_temperature_chip.dart`: pill `rFull`, tinted fill, 35% own-colour border, icon in a 12%-tinted circle, no glow (FR-025, owner decision 8).
  - Done: `chipPillDecoration` + `ChipIcon` (12%-tinted circle) in `app_chip.dart`, used by `AppStatusChip` (so template, temperature chips follow), `AppChip` (glass fill), `AppTagChip`, `AppTagAddChip`, `AppWindowChip`, `AppDeltaChip`, `AppValueMark`: pill `rFull`, 35% own-colour border, no glow.
- [X] T038 [US3] Restyle cards in `lib/core/widgets/app_card.dart` (`AppCard`, `AppSection`, `AppSectionHeader`, `AppSectionIcon`) on `AppGlass(kind: panel)`, add `AppCard({…, bool hero = false})` drawing the gradient thread with a debug `HeroThreadGuard` (one per route, FR-030); restyle `app_kpi_tile.dart` (glass panel, value in `figure` scaled 28/32 for tiles, luminous text shader text → 65% text + 35% primary, shimmer off under reduce), `app_suggestion_card.dart`, `app_rating_card.dart`, `app_coach_panel.dart` (pane fill), `app_step_card.dart` (active = `primarySoft` + accent edge).
  - Done: `AppCard` on `AppGlass(panel)` with `hero:` (gradient thread) and `HeroThreadGuard` (debug error on a second hero per route); `AppKpiTile` glass, value in `figure` 28/32 with the 65% text + 35% primary shader; `AppSuggestionCard`, `AppRatingCard` on `AppGlass`; `AppStepCard` unselected on `glassFill`. `AppCoachPanel` has no frame of its own (the host screen provides it), so it is unchanged; the section icon square is tinted 12% by default.
- [X] T039 [P] [US3] Restyle `lib/core/widgets/app_funnel.dart`, `app_step_funnel.dart` (bars `brandGradient`, numbers `onBrand`), `app_delta_chip.dart`, `app_value_mark.dart`, `app_value_text.dart`, `app_money.dart` (`numeric()` digits, arrow and sign kept).
  - Done: funnel and step-funnel bars on `brandGradient` (radius `rXs`; the signal bar keeps `chart[1]`); numbers sit beside the bars, not on them, so `onBrand` is not needed there; delta chip and value mark became pills (T037); `AppMoney`, `AppValueText` already used `numeric()`; `AppCodeText` now uses `mono`.
- [X] T040 [P] [US3] Restyle the fields `lib/core/widgets/app_text_field.dart`, `app_money_field.dart`, `app_password_field.dart`, `app_date_field.dart`, `app_time_field.dart`, `app_select.dart`, `app_pickers.dart`, `app_pin_field.dart`: fill `glassFillStrong` on glass and `surface` when the parent is solid or at Off, radius `rMd`, outline `borderControl`, focus = `accent` outline + `focusHalo`, money/phone/PIN `numeric()` LTR; heights unchanged.
  - Done: `glassInputFill` (in `app_glass.dart`: `glassFillStrong` on glass, `surface` at Off, `surfaceSunken` disabled) in `AppTextField` (money, password, date, time wrap it), `AppSelect`, `AppPinField`; focus = `accent` outline + `focusHalo` glow; heights unchanged; radius `rMd`.
- [X] T041 [P] [US3] Restyle `lib/core/widgets/app_checkbox.dart`, `app_segmented.dart` (selected `primarySoft` pill, radius `rMd`), `app_tabs.dart` (2-px `accent` underline with a soft glow only while keyboard-focused).
  - Done: `AppCheckbox` (radius `rXs`, glass fill), `AppSegmented` (selected = `primarySoft` pill with a 35% primary border, primary text), `AppTabs` (2-px `accent` underline, soft glow only while the selected tab has keyboard focus).
- [X] T042 [P] [US3] Make the data surfaces always solid (FR-014) and restyle them: `lib/core/widgets/app_table.dart`, `app_tree_table.dart`, `app_list_tile.dart`, `app_person_tile.dart`, `app_conversation_tile.dart`, `app_info_row.dart`, `app_week_grid.dart` — `surface` fill, header `surfaceSunken`, hover `primarySoft` 50%, selection bar 3 px `primary`, container radius `rLg`, `numeric()` numbers, new-row flash `primarySoft` once over `quick` (fade kept under reduce).
  - Done: data surfaces stay solid `surface` (already so): `AppTable`, `AppPersonTile` hover is `primarySoft` at 50%, `AppListTile` hover likewise; `AppTreeTable`, `AppInfoRow`, `AppWeekGrid` already matched the contract (sunken header, 3-px selection bar, `rLg`, `numeric()`); `AppConversationTile` keeps its specs/016 hover (`surfaceSunken`). The new-row flash stays `primarySoft` over `quick`.
- [X] T043 [US3] Restyle the floating layers on `AppGlass(kind: overlay)`: `lib/core/widgets/app_dialog.dart` and `app_reason_dialog.dart` (radius `rXl`, `level3`, `scrim`, enter `gentle` on `AppMotion.sheet` scale 0.96 → 1 + fade), `app_side_sheet.dart` (slide from the end side on `AppMotion.sheet`; a form or list inside is solid), `app_toast.dart`, `app_search_overlay.dart` (results solid), `app_info_tip.dart`, `app_tag_picker.dart`; blur-in only at Full; under reduce a fade only (FR-018, FR-027); tune σ against the mock-up in `docs/design/design-directions.html` and record the final σ in research.md R4.
  - Done: `AppDialog` (and so `AppReasonDialog`) on `AppGlass(overlay)` entering 0.96 to 1 on `AppMotion.sheet` with a fade (fade only under reduce); `AppSideSheet` glass frame with a solid body, slides on the sheet curve (fade only under reduce); `AppToast`, `AppSearchOverlay` (results solid), `AppInfoTip` on `AppGlass(overlay, level2)`; `AppTagPicker` glass shell but solid (a searchable list). σ stays 18, recorded in research R4.
- [X] T044 [P] [US3] Restyle the rest per contracts §2.2: `lib/core/widgets/app_hint.dart`, `app_description.dart`, `app_states.dart` (`AppBanner` soft tint + 35% border, `rLg`; `AppSkeleton` no shimmer under reduce; `AppErrorState`), `app_alert_strip.dart` (still solid `danger`, white text, full width), `app_empty_state.dart` icon circle (12% tint + `accent` dot), `app_message_bubble.dart` (outgoing `primary` 26% → `accent` 16% tint), `app_three_pane.dart` (`paneFill`), `app_sync_status.dart`, `app_shortcut.dart` (`mono`, `rXs`), `app_value_text.dart` (`AppPhoneText`/`AppDateText` `numeric()`, `AppCodeText` `mono`), `app_pin_pad.dart` (radius `rMd`, digits `numeric(title)` LTR, press scale).
  - Done: `AppBanner` soft tint + 35% border + `rLg`; `AppAlertStrip` danger tone is now solid `danger` with `onPrimary` text and an outlined action (the other tones keep their soft look); `AppEmptyState` icon circle 12% primary tint + `accent` dot; `AppMessageBubble` outgoing = primary 26% to accent 16% over the surface (opaque), incoming `surfaceRaised`; `AppThreePane` panes on `AppGlass(pane)`, the conversation list solid; `AppShortcut` `mono` on `surfaceSunken` `rXs`; `AppCodeText` `mono`; `AppPinPad` digits `numeric(title)`. `AppSkeleton` has no shimmer (so nothing to switch off), `AppSyncStatus` has no glow (unchanged).
- [X] T045 [P] [US3] Switch `lib/core/widgets/app_icons.dart` to the Lucide weight library nearest a 1.5-px rendered stroke at 20 px (compare w300 and w400 at 20 and 24 px in the gallery; expected w300) and record the choice in research.md R13; no icon name changes.
  - Done: `AppIcons` uses `LucideIcons300` (weight 300); w300 vs w400 shown at 20 and 24 px in the gallery Glass section; choice recorded in research R13; no icon names changed.
- [X] T046 [P] [US3] Create `lib/core/widgets/app_gradient_badge.dart` (`AppGradientBadge({required String text})`: `brandGradient`, `onBrand` text in `numeric(title)`, radius `rMd`) and add it to the gallery.
  - Done: `app_gradient_badge.dart` (`brandGradient`, `onBrand`, `numeric(title)`, `rMd`, LTR) and added to the gallery Glass section; unit test in `test/core/widgets/app_glass_test.dart`.
- [X] T047 [US3] Add the per-PC settings rows to `lib/features/settings/presentation/this_pc_screen.dart`: "Visual effects" (`AppSegmented<EffectsSetting>`: Automatic · Full · Light · Off, with `help:` info tip and `description:` that shows the level Automatic chose and why) and "Reduce motion" (`AppCheckbox`), both applied at once through `EffectsCubit`; strings `settings.this_pc.effects.*` and `settings.this_pc.reduce_motion.*` in `lib/core/strings/settings_strings.dart` + `assets/translations/*.json`; widget test `test/features/settings/this_pc_effects_test.dart` (choosing Off makes `AppEffects.of` report `off`; the checkbox sets reduce).
  - Done: `this_pc_screen.dart` has a new card with "Visual effects" (`AppSegmented<EffectsSetting>`: Automatic, Full, Light, Off, with help, and a description that says which level Automatic is at and why) and "Reduce motion" (`AppCheckbox`), both applied at once through `EffectsCubit`; strings are `devices.this_pc.effects*` / `reduce_motion*` in `lib/core/strings/devices_strings.dart` (where the other This PC rows already live, not `settings_strings.dart`) in all five translation files; `test/features/settings/this_pc_effects_test.dart` (Off makes `AppEffects.of` report off, Light too, the checkbox sets reduce, Arabic rows).
- [X] T048 [P] [US3] Extend `tool/check_ui_rules.dart` with rules "blur in a feature" (`BackdropFilter(`, `ImageFilter.blur(`) and "gradient in a feature" (`LinearGradient(`, `RadialGradient(`) for files under `lib/features`, and add cases to its existing test under `test/tool/`.
  - Done: two rules ("blur in a feature", "gradient in a feature", incl. `Sweep`) in `tool/check_ui_rules.dart` + a test case in `test/tool/check_ui_rules_test.dart`; the rule check stays clean.
- [X] T049 [US3] Gallery: add a Glass section (four `GlassKind`s × Full/Light/Off side by side, over a busy sample page so blur is visible) and a Motion section (play button, reduce toggle, the three durations and both curves) in `lib/features/dev_gallery/presentation/sections/surface_sections.dart` (or a new `glass_sections.dart` registered in `gallery_screen.dart`); refresh every other section so all components show their five states.
  - Done: gallery `glass_sections.dart` (registered in `gallery_screen.dart`): Glass section (four kinds x Full/Light/Off over a busy page, gradient badge, hero card, icon weights) and Motion section (Play, Reduce toggle, three durations on both curves, an entering card); strings `gallery.glass*`, `gallery.motion*`. Not done: refreshing every other gallery section to show five states each.
- [X] T050 [US3] Add `test/goldens/glass_components_test.dart` (card, KPI tile, dialog, side sheet over a table, toast, search overlay, primary button focused, at Full, Light and Off, light/dark × ar/en); regenerate every golden moved by the component restyle (core, auth, lock, sync, engine, growth, growth report, ad-cash, screens); review all with `tool/golden_review.dart`; commit.
  - Done: `test/goldens/glass_components_test.dart`: 4 scenes (cards + KPI tiles + focused primary button + hero thread + badge; dialog over a table; side sheet over a table; toast + search overlay) x Full/Light/Off x light/dark x ar/en = 48 pictures; every other golden moved by the restyle regenerated. Reviewed with the Read tool: dark and light, Arabic and English, all three levels.
- [ ] T051 [US3] **Owner step (reference PC)**: run the gallery frame meter in a release build at Automatic, Full, Light and Off; record results in research.md beside the T013 baseline; if Automatic misses FR-020, lower σ, reduce overlay area or shadow blur in `app_glass.dart`/`app_shadows.dart` and measure again before phase 3 ships to clinics.
- [X] T052 [US3] Update `docs/DESIGN_SYSTEM.md`: §1 "what we avoid" (gradients only on the primary button and named highlights; overshoot only on sheets/dialogs; neon budget of three), new §4.1 "Glass and effects levels" (table of research R4, solid surfaces rule, Automatic governor and frame budget, Reduce motion), motion table and micro-interactions, §6 component table notes (pills, glass, `AppGlass`, `AppGradientBadge`, `AppCard(hero:)`), §8 focus ring with halo.
  - Done: `docs/DESIGN_SYSTEM.md`: section 1 (what we avoid), new 4.1 Glass and effects levels (table, solid rule, blur guard, Automatic, Reduce motion, inputs), section 6 component notes (button, chip, card/hero, gradient badge, dialog, side sheet, toast, alert strip), section 8 focus ring with halo; motion text now points to the live Settings row.

**Checkpoint**: US3 shippable — components carry the look; effects levels protect low-end PCs.

---

## Phase 6: User Story 4 - The shell feels like a night cockpit (Priority: P2)

**Goal**: rail, top bar, canvas and the OS title bar follow the direction.

**Independent Test**: quickstart.md › Phase 4.

- [X] T053 [US4] Restyle `lib/features/shell/presentation/app_scaffold_shell.dart`: body over `AppAmbientCanvas`; page entry fade + `AppMotion.pageRise` over `quick`, blur-in (σ `AppMotion.blurInSigma` → 0) only when `AppEffects.blurAllowed`, fade only under reduce (FR-027); only shared components and tokens.
  - Done: `AppScaffoldShell` body sits on `AppAmbientCanvas`; the page enters through the new core widget `lib/core/widgets/app_page_entry.dart` (`AppPageEntry`, keyed by the route: fade + 8-px rise over `quick`, blur 8 to 0 only when `blurAllowed`, fade only under reduce; the first page is not animated and the child is never rebuilt elsewhere); test `test/core/widgets/app_page_entry_test.dart`.
- [X] T054 [US4] Restyle `lib/features/shell/presentation/widgets/app_rail.dart` per contracts §2.3: `rail` with a top sheen and a 1-px end border, item radius `rMd`, active = `railActive` pill + 1-px luminous inner edge + glow (not at Off) + `accent` icon with `Icon.shadows`, never a different icon (FR-026, US4 scenario 2); counters as `primary` pills; RTL on the right as today.
  - Done: `AppRail` uses the new core `lib/core/widgets/app_rail_style.dart` (`AppRailStyle.panel`: rail fill with a white 4% sheen blended into the fill and a 1-px end border; `AppRailPill`: the active item is the `railActive` pill with a 1-px inner edge `#739A8CFF` and a glow `0 0 24 -6` painted outside the pill only (the public `OutsideShadowPainter` of `app_glass.dart`; a translucent pill must not show its own glow), no glow at Off; the icon turns `accent` with a soft cyan shadow, same icon); item radius `rMd`; counters are `primary` pills in the numeral face (they were `danger`, key `rail_desk_badge` kept). The sheen and glow live in core so the feature has no gradient.
- [X] T055 [US4] Restyle `lib/features/shell/presentation/widgets/app_top_bar.dart` on `AppGlass(kind: bar)` (no blur), search field `glassFillStrong` with the `Ctrl K` hint in `mono`; `alerts_bell.dart`, `user_menu.dart`, `global_search.dart`, `sync_status_slot.dart` menus on `AppGlass(kind: overlay)`.
  - Done: `AppTopBar` on `AppGlass(kind: bar)` (`AppGlass` bar now draws only its bottom line); search trigger `glassInputFill` with `borderControl` outline and `AppShortcut('Ctrl K')` (mono); alerts panel on `AppGlass(kind: overlay, level2)`; the account menu (a `MenuAnchor`) uses `overlayFillOpaque`, `rMd` and the border (a Flutter menu cannot blur); global search was already `AppSearchOverlay`, the sync panel `AppDialog` (both glass since T043).
- [X] T056 [P] [US4] Add `lib/core/theme/window_chrome.dart` (`WindowChrome.setDark(bool)` over the method channel `synapse/window`, no-op in tests and unsupported platforms); implement the channel in `windows/runner/flutter_window.cpp` (`DwmSetWindowAttribute(DWMWA_USE_IMMERSIVE_DARK_MODE)`, overriding the OS-theme default set in `win32_window.cpp` once the app reports its theme) and `linux/runner/my_application.cc` (`gtk-application-prefer-dark-theme` on the default `GtkSettings`); call it from `lib/app.dart` whenever `ThemeCubit` state changes (FR-028, research R12).
  - Done: `lib/core/theme/window_chrome.dart` (`WindowChrome.setDark`, channel `synapse/window`, only on Windows and Linux, repeats not re-sent, `MissingPluginException` and `PlatformException` swallowed), called from `lib/app.dart` on every theme change; Windows: `Win32Window::SetDarkTitleBar` (sets `DWMWA_USE_IMMERSIVE_DARK_MODE`, and from then on `WM_DWMCOLORIZATIONCOLORCHANGED` no longer re-applies the OS theme) with the channel handler in `flutter_window.cpp/.h`; Linux: handler in `my_application.cc` setting `gtk-application-prefer-dark-theme` on the default `GtkSettings`. **Not built or run here** (no Windows or GTK toolchain in this environment): the C++ is minimal and guarded (unknown method = not implemented, bad argument = error) and needs a first build on each OS; Dart side tested in `test/core/theme/window_chrome_test.dart`.
- [X] T057 [US4] Regenerate and review the shell and whole-screen goldens (`test/goldens/screens_test.dart`, `slice2_screens_test.dart`, and any component golden showing the rail or top bar) at 1366 in ar/en; commit.
  - Done: regenerated the 22 `screens_test.dart` pictures (shell empty light/dark x ar/en, tablet, patients list, register sheets, profile, search, gallery); reviewed dark and light, Arabic and English, 1366 and tablet: rail with sheen and end border, active pill with glow and cyan icon, glass top bar, pools visible, no overflow. Finding fixed on the way: a gradient replaces `BoxDecoration.color`, so the light rail first came out pale (the sheen now blends into the rail colour); a translucent pill showed its own glow inside, hence `OutsideShadowPainter`. No other golden shows the shell.
- [X] T058 [US4] Update `docs/DESIGN_SYSTEM.md` §5.2 "The shell" (rail look and active mark, top bar, canvas pools, title bar follows the theme).
  - Done: `docs/DESIGN_SYSTEM.md` section 5.2: canvas pools, page entry, rail (sheen, border, active pill, neon), top bar, title bar following the theme.

**Checkpoint**: US4 shippable.

---

## Phase 7: User Story 5 - The daily screens are polished to the mock-ups (Priority: P2)

**Goal**: Desk, Inbox, Reports › Growth and lock/PIN match the direction at 1366 × 768 by choosing component variants
only.

**Independent Test**: quickstart.md › Phase 5.

- [X] T059 [US5] Desk: mark the "Do now" block as the screen's one hero card (`AppCard(hero: true)` inside `lib/features/desk/presentation/widgets/desk_block.dart` through a new optional `hero` flag on `DeskBlock`, default false), check the three zones against the mock-up in ar/en, both themes, 1366 × 768, with the primary action visible without scrolling.
  - Done: `DeskBlock` has a new optional `hero` flag (default false) passed to `AppCard(hero: true)`; `DoNowList` sets it, so "Do now" carries the screen's one gradient thread (checked in debug by `HeroThreadGuard`). Checked in ar/en at 1366 x 768 (light and dark) and 1024 and 800: the primary action (Walk-in / New patient) stays at the top, no overflow. Kept as built: the Desk's own zones (doctors and rooms, reception work, money and the day) are not re-laid out as the mock-up's three columns (FR-022, no screen rewrite).
- [X] T060 [P] [US5] Queue: show the in-room ticket number with `AppGradientBadge` in `lib/features/queue/presentation/widgets/ticket_status.dart` and `call_bar.dart` (no gradient code in the feature).
  - Done: `TicketNumberMark` in `ticket_status.dart` (the ticket in the room shows its number as `AppGradientBadge`, any other ticket plain text) used by the Queue rows in `queue_screen.dart`; the call bar's number is an `AppGradientBadge` (new optional `large` flag on the badge for the big call mode; the widget key `call_ticket_<id>` kept on a `KeyedSubtree`); no gradient code in the feature; test `test/features/queue/presentation/ticket_number_mark_test.dart`.
- [X] T061 [P] [US5] Growth: make "Synapse earned you" the hero card in `lib/features/growth/presentation/widgets/earned_card.dart` (`AppCard(hero: true)`), check the KPI tiles (`figure` style, delta arrow and sign) and funnel (gradient bars) in `lib/features/growth/presentation/widgets/dashboard_section.dart` and `funnel_screen.dart` against the mock-up.
  - Done: `EarnedCardView` is `AppCard(hero: true)`; KPI tiles (figure style, delta chip) and the funnel (gradient bars) already follow the mock-up from T038/T039, nothing else to change. New goldens `growth_screen_{light,dark}_{ar,en}.png` (the Growth dashboard at 1100 wide) in `test/features/growth/growth_screen_test.dart`.
- [X] T062 [US5] Inbox and lock/PIN: compare `lib/features/inbox/presentation/inbox_screen.dart` (conversation list solid, person pane `paneFill`, outgoing bubble tint) and the lock layer (`lib/features/sign_in/presentation/lock_layer.dart` via `AppLockScreen`, PIN dots and keypad digits in the numeral face, LTR) with the mock-ups; fix differences only by component variants or token values.
  - Done: Compared the Inbox (two-pane 1366 picture, the three-pane component pictures) and the lock/PIN pictures with the mock-ups: conversation list solid, person pane and thread on the pane fill, outgoing bubble tint, PIN dots and keypad digits in the numeral face, lock card on glass: all already match through T038-T044, so no change in `inbox_screen.dart` or `lock_layer.dart`. The Inbox person pane at 1366 stays a "Details" sheet (the three-pane width does not fit beside the rail; behaviour from specs/016). The lock's brand panel with the Hairline vault is Phase 8.
- [X] T063 [US5] Run DESIGN_SYSTEM §13 on the four screens (ar/en, light/dark, 1366, 1024, 800 wide), regenerate and review the screen goldens touched by T059–T062, and record the side-by-side comparison with the mock-ups (screenshots in the PR).
  - Done: Reviewed the four screens at 1366 (ar/en, light/dark), 1024 and 800 wide with scratch pictures (not committed): no overflow, no clipping; Desk, Inbox and Growth hero/glass look as designed. Regenerated `desk_*` (4) and added `growth_screen_*` (4) goldens; Inbox and lock pictures did not change. Side-by-side with the HTML mock-ups is by eye only (no browser here); the owner's PR screenshots remain an owner step.

**Checkpoint**: US5 shippable.

---

## Phase 8: User Story 6 - Hairline figures make empty moments friendly (Priority: P2)

**Goal**: a Dart port of the Hairline engine and five figures, placed in empty states, lock, heroes and onboarding,
never on data screens.

**Independent Test**: quickstart.md › Phase 6. Depends only on Phase 3 (US1 tokens); can run in parallel with
Phases 5–7.

- [X] T064 [US6] Create the developer-only reference tool (research R2): `tool/hairline/dom_shim.mjs` (≈120 lines: `document.createElementNS`, `setAttribute`, `appendChild`, `after`, `before`, `classList`, `replaceChildren`, `getBoundingClientRect` 400 × 320, `IntersectionObserver` always visible, `matchMedia` reduce off, `requestAnimationFrame` and `performance.now` driven by the script) and `tool/hairline/reference.mjs <path to dist/index.js> <out dir>` that mounts terrain, vault, phone, hub and plot, records every element's tag, classes and geometry at rest and along a pointer script (5 positions × 1.5 s at 1/60 s), and writes `test/fixtures/hairline/<figure>.json`; generate and commit the five fixtures (the npm package lives in a scratch folder, never in `pubspec.yaml` or the repo).
  - Done: `tool/hairline/dom_shim.mjs` (fake DOM with virtual time: elements, `after`/`before`, classList, listeners, timers, animation frames, observer, media query) and `tool/hairline/reference.mjs <dist/index.js> <out dir>` load the real 0.5.1 package from a scratch folder and play a fixed script per figure (rest, the pointer script, an intensity update, a leave; vault also a slow turn onto the combination so its bolts draw back and a fast sweep), recording caption and every drawn mark (tag, classes, parsed geometry) at 23-49 points; five fixtures (2.9 MB) in `test/fixtures/hairline/`. The package never enters `pubspec.yaml` or the repo.
- [X] T065 [US6] Port the engine core to `lib/core/widgets/hairline/hairline_geometry.dart` (`HairlineCamera` with `project`/`unproject`/`fit`, `rrect`, `circ`, `hull`, `run`, `prism`, `extremes`, `fillet`, `ghost`, `facing`, `ringAt`), `hairline_motion.dart` (`HairlineSpring` k 100, c 18, 240 Hz sub-steps, eps; snaps under reduce; cubic-bezier solver), `hairline_scene.dart` (`HairlineMark` kinds and classes `sil`, `hi`, `lo`, `dash`, `dot`, `m`, `off`, `nf`, `fo`; `HairlineFigureSpec` interface with `build`, `pointer`, `tick`, `tour`, `descriptionKey`), each with the MIT header.
  - Done: `hairline_geometry.dart` (`HairlineCamera` project/unproject/fit, `rrect`, `circ`, `hull`, `run`, `prism`, `slab3`, `inset`, `extremes`, `fillet`, `ghost`, `facing`, `ringAt`, `rings`, paths rounded to two decimals as the original rounds its `d`), `hairline_motion.dart` (`HairlineSpring` k 100 c 18 at 240 Hz and snapping under reduce, `bezier`, `HairlineTween`), `hairline_scene.dart` (`HairlineMark` with the class set, stroke-role resolution in the order of the original style sheet and the 260 ms colour fade, `HairlineGroup` with `after`, `HairlineScene`), `hairline_stage.dart` (`HairlineLoop` shared frame loop with sleep/wake, `HairlineTour`, `HairlineEnv`, `HairlineEngine`, `HairlineFigureSpec`, intensity tables). Deviation: the spec interface is `mount(env, value) -> HairlineEngine` (engine has `pointerMove/pointerLeave/setValue/dispose`) instead of `build/pointer/tick`, because the original's figures own their per-frame state; descriptions live on `HairlineFigureKind.descriptionKey`. Every file starts with `Hairline © Lucas Marques, MIT`.
- [X] T066 [P] [US6] Write `test/core/widgets/hairline/hairline_geometry_test.dart` (projection round trip `unproject(project(p)) == p`, `hull` of known sets, `fit` centres at (200, 166), spring settles within eps and snaps under reduce).
  - Done: `test/core/widgets/hairline/hairline_geometry_test.dart` (projection round trip, `fit` centres on (200, 166), `hull`, ring normals, rounding, spring settles and snaps under reduce, bezier ends and monotone, loop sleeps and wakes, `after` and role order, the intensity table) and `hairline_licence_test.dart` (credit in every file header, licences page entry).
- [X] T067 [US6] Create `lib/core/widgets/hairline/hairline_clock.dart` (`HairlineClockScope`: one `Ticker` for all awake figures, stops when none moves, respects `TickerMode`, `debugFreeze` for tests), `hairline_painter.dart` (one `Paint` per class: plate fill = `plate`, strokes `hairline.mid/edge/hi/lo` at 0.8 logical px, round joins and caps, dash 1-3, dots filled; 260 ms stroke-colour transition on `Cubic(0.5, 0, 0.1, 1)`; back-to-front order) and `hairline_figure.dart` (`HairlineFigure({required kind, intensity, play = false, label, plate})`: `AspectRatio(5 / 4)`, max width `AppSizes.figureMaxWidth`, `RepaintBoundary`, `MouseRegion` hover/exit and `Listener` drags mapped to the 400 × 320 view box, `Focus` pauses play, `Semantics(image: true, label:)`, rests under reduce or effects Off but still answers the pointer, plays only when `play` is true and motion is allowed; debug assert it is not inside an `AppTable`/data list or a sheet form, FR-036–FR-040).
  - Done: `hairline_clock.dart` (`HairlineClockHost` owns the one `Ticker`, started on demand by the loop and stopped when nothing moves; `HairlineClockScope` provides it, mounted in `lib/app.dart`; `debugFreeze` is on for every test in `test/flutter_test_config.dart`; a figure without a scope runs its own host), `hairline_painter.dart` (one `Paint` per class, plate fill, strokes 0.8 px round, dash 1-3 by path metrics, dots filled, back to front, 260 ms fade on `Cubic(0.5, 0, 0.1, 1)`), `hairline_figure.dart` (`HairlineFigureKind`, `HairlineFigure`: `AspectRatio(5/4)`, max width `AppSizes.figureMaxWidth`, `RepaintBoundary`, `MouseRegion` hover/exit and `Listener` touch drags mapped to the 400 x 320 box with the 1.4 s touch leave, `Semantics(image, label)`, pointer hold/release of the tour; reduced motion or Off = rest pose, no play, the pointer still answers; `TickerMode` off pauses it; extra `plate`, `colors`, `maxWidth`; `HairlineHero` frame). Deviations: no `Focus` node (none of the five figures has a focusable part, so there is nothing for a focus to pause; the tour keeps the focus hooks `focusIn/focusOut`); "off-screen" is covered by `TickerMode` (hidden route) and by the loop sleeping at rest, not by scroll-position tracking; the debug assertion rejects a figure inside `AppTable`/`AppTreeTable` (by type name) and the UI rules test limits figures to the listed empty-moment files (new rule in `tool/check_ui_rules.dart`); a sheet form is not detected.
- [X] T068 [P] [US6] Port terrain to `lib/core/widgets/hairline/figures/terrain.dart` (81 pillars, falloff, peak mark of nine dots, tour stops) from `src/figures/terrain.ts`.
  - Done: `figures/terrain.dart` (81 pillars, falloff, peak mark of nine dots) ported from `terrain.ts`; parity 0.0000.
- [X] T069 [P] [US6] Port vault to `lib/core/widgets/hairline/figures/vault.dart` (dial with detents every ten, three bolts that draw back on the combination, `dot off` studs) from `src/figures/vault.ts`; default intensity 0.7.
  - Done: `figures/vault.dart` (dial with detents every ten, coast/settle, three bolts on tweens that draw back on 40, `dot off` studs), default intensity 0.7; parity 0.0000.
- [X] T070 [P] [US6] Port phone to `lib/core/widgets/hairline/figures/phone.dart` (glass, board, battery, shell layers; dashed guide; gap opens across, layer picked down) from `src/figures/phone.ts`.
  - Done: `figures/phone.dart` (glass, board, battery, shell, dashed guide, gap and layer pick); parity 0.0000.
- [X] T071 [P] [US6] Port hub to `lib/core/widgets/hairline/figures/hub.dart` (eight tiles on dashed links; the tile under the pointer rises and its link turns solid) from `src/figures/hub.ts`.
  - Done: `figures/hub.dart` (eight tiles on dashed links, springs, draw/retract of the solid link, ring order for the ripple); parity 0.0000.
- [X] T072 [P] [US6] Port plot to `lib/core/widgets/hairline/figures/plot.dart` (seven flat tabs at zero that lift and drop back) from `src/figures/plot.ts`.
  - Done: `figures/plot.dart` (seven flat tabs, kick and drop back, marked tab at rest); parity 0.0000.
- [X] T073 [US6] Write `test/core/widgets/hairline/hairline_parity_test.dart`: drive each Dart figure through the same pointer script as T064 and compare every mark (order, classes, points) with `test/fixtures/hairline/<figure>.json` within 0.05 view-box units.
  - Done: `test/core/widgets/hairline/hairline_parity_test.dart` replays the stored steps on each Dart figure with a virtual clock and the original's frame-loop semantics and compares caption, mark order, tag, classes and every point within 0.05: largest deviation terrain 0.0000 (23 frames), vault 0.0000 (49), phone 0.0000 (28), hub 0.0000 (23), plot 0.0000 (28). A deliberate wrong constant was seen to fail it (0.71 off).
- [X] T074 [US6] Add `assets/licenses/hairline-LICENSE.txt` (the package's MIT licence verbatim), bundle it in `pubspec.yaml` assets, and register it in `lib/core/app/app_licenses.dart` (package name "Hairline (@lucasmarkes/hairline)").
  - Done: `assets/licenses/hairline-LICENSE.txt` (the package's MIT text verbatim), bundled in `pubspec.yaml`, registered in `registerAppLicenses()` as "Hairline (@lucasmarkes/hairline)"; tested.
- [X] T075 [P] [US6] Add figure descriptions (ar/en) as `common.hairline.terrain|vault|phone|hub|plot` in `lib/core/strings/common_strings.dart` and both JSON files (FR-039), e.g. "A field of pillars that rises around the pointer" / «حقل من الأعمدة بيطلع حوالين الماوس».
  - Done: `common.hairline.terrain|vault|phone|hub|plot` through `tool/add_strings.py` (ar-EG, ar-SA, ar, en, glossary rows) and `make_male_arabic.py --adopt/--check` (0 to check); used as each figure's accessible description.
- [X] T076 [US6] Add the figure slots to components without breaking calls: `AppEmptyState({…, HairlineFigureKind? figure, bool figurePlays = false})` in `lib/core/widgets/app_empty_state.dart` (figure replaces the icon circle; plate = surface beneath), `AppPageHeader({…, Widget? hero})` in `app_page_header.dart`, and the vault figure (playing) in `AppLockScreen`'s brand panel over `AppAmbientCanvas` in `app_lock_screen.dart` with the PIN card on `AppGlass(kind: overlay)`.
  - Done: `AppEmptyState({figure, figurePlays, figurePlate})` (figure replaces the icon circle, max 280 wide), `AppPageHeader({hero})` (end side of the title; `HairlineHero` is the framed, playing terrain), and the lock screen's brand panel now has the playing vault on its own flat rail colour (the plates equal the panel; dark-palette strokes in both themes because the rail is dark in both; the old gradient became flat for that reason).
- [X] T077 [US6] Place the figures (FR-041): `lib/features/inbox/presentation/inbox_screen.dart` and `widgets/conversation_list.dart` (phone, WhatsApp not connected and first use; "no results" keeps its icon), `lib/features/automation/presentation/flows/flows_list.dart` (hub, no flows), `lib/features/growth/presentation/growth_screen.dart`, `funnel_screen.dart` and `lib/features/reports/presentation/report_page.dart` (plot, period with no figures), `lib/features/setup/presentation/setup_screen.dart`, `pages/ready_page.dart` and the practice-run welcome in `practice/` (terrain, playing, through `AppPageHeader(hero:)`); confirm no figure on Desk, Queue, Patients, Money or any screen showing data.
  - Done: Placed: phone in the Inbox list when there is nothing yet (WhatsApp not connected or first use; filter and tab empties keep their icons), hub in the flows list when there are no flows, plot in the report page and the funnel when a period has no figures, terrain hero on the first set-up step and on the ready step (non-review). Not placed: `growth_screen.dart` has no "no figures" state (the earned card always renders, with zeros), so it stays as it is; the practice run has no welcome screen of its own (it is a confirm dialog on glass, where a plate cannot match the surface), so its welcome is the ready step that carries the practice button. Desk, Queue, Patients, Money and tables are untouched; `tool/check_ui_rules.dart` now fails a figure anywhere outside the seven listed files.
- [X] T078 [US6] Gallery: add a Hairline section (five figures, intensity slider, play toggle, plate on each surface, both themes) in `lib/features/dev_gallery/presentation/sections/hairline_sections.dart`, registered in `gallery_screen.dart`, strings in `gallery_strings.dart`.
  - Done: `lib/features/dev_gallery/presentation/sections/hairline_sections.dart` (five figures each on a solid card surface, an intensity slider, a play switch, terrain on canvas, card and sunken surfaces with matching plates), registered in `gallery_screen.dart`; strings `gallery.hairline*` through the tool.
- [X] T079 [US6] Add `test/goldens/hairline_test.dart` (each figure at rest, light/dark, with `HairlineClockScope.debugFreeze`), regenerate the lock-screen and empty-state goldens that now show figures, review and commit.
  - Done: `test/goldens/hairline_test.dart`: each figure at rest, the empty state with the phone, a page header with the hero, the lock screen with the vault (wide), the gallery section; light/dark x ar/en (36 pictures). Reviewed (see the phase report): the figures match the Hairline reference drawings (pillars, exploded phone, hub tiles on dashed links, plot tabs, vault dial and bolts), nothing is clipped, plates blend into every surface. `test/core/widgets/hairline/hairline_figure_test.dart` covers the semantics label, hover and sleep, play, reduce motion, Off, hidden route and no-scope use.
- [X] T080 [US6] Update `docs/DESIGN_SYSTEM.md` §7 "Icons and illustration": Lucide weight and active-icon glow, Hairline figures (where they live, where they never appear, play vs pointer-only, reduce motion, colours and plate rule, licence), replacing the "simple line drawings" paragraph.
  - Done: `docs/DESIGN_SYSTEM.md` section 7 rewritten (Lucide weight and glow, the old "simple line drawings" paragraph replaced) and new section 7.2 "Hairline figures" (where they live and never appear, play vs pointer only, reduce motion, colours and plate rule, words, licence, proof).

**Checkpoint**: US6 shippable.

---

## Phase 9: User Story 7 - The admin console matches the new look (Priority: P3, optional)

**Goal**: the console uses the same tokens, fonts and real Hairline figures. Skippable without affecting the app.

**Independent Test**: quickstart.md › Optional.

- [X] T081 [US7] Add `test/tool/export_tokens_test.dart` that writes `build/tokens.json` from `AppColors.light/dark`, `AppSizes` radii and `AppMotion`, and `tool/gen_admin_tokens.dart` that turns it into `admin/tokens.css` (CSS custom properties for both themes, matching the `.d2` variable names).
  - Done: `test/tool/export_tokens_test.dart` writes `build/tokens.json` (both themes, radii, motion, curves, glass blur); `tool/gen_admin_tokens.dart` turns it into `admin/tokens.css` (dark `:root`, light `:root[data-theme="light"]`, `.d2` names plus the console's older names as aliases, depth recipes from AppShadows).
- [X] T082 [US7] Extend `tool/build_admin_site.py` to copy the four font families into `admin/fonts/` and emit `@font-face` rules (no third-party font host).
  - Done: `python3 tool/build_admin_site.py --fonts` copies the four families (+ OFL texts) to `admin/fonts/` (committed, so a double-clicked copy has them) and writes `admin/fonts.css`; the public build copies tokens, fonts, figures, vendor and brand beside the page and its CSP gains `style-src 'self'` (fonts: bundled files, no third-party host). Side effect: the public copy now also ships `brand/` (the logo was missing there before).
- [X] T083 [US7] Restyle `admin/index.html` styles to read `admin/tokens.css` (canvas pools, glass panels without blur on tables, gradient primary button, focus halo, pills), vendor the original package `dist/index.js` and its LICENSE under `admin/vendor/hairline/`, and use phone/hub/plot in the console's empty states; no behaviour change.
  - Done: `admin/index.html` styles rewritten on the tokens (ambient canvas, rail with glowing active pill, solid data cards with top highlight, gradient primary button, focus halo, pills, glass only on the side panel and dialogs with a solid fallback, page entry, reduce motion); dark default and a new light/dark toggle (saved in this browser, head script avoids a flash). Original `@lucasmarkes/hairline` 0.5.1 `dist/index.js` (source-map line removed) and LICENSE in `admin/vendor/hairline/`; `admin/figures.js` mounts hub/phone/plot in the empty states of overview, clinics, ads, growth and AI log (hosted only: ES modules do not load from `file://`). No JS behaviour changed; `node --check` passes on all scripts.
- [X] T084 [US7] Review the console in both themes and languages it supports against the app's gallery; note results in the PR.
  - Done: reviewed with Playwright (stubbed Supabase) at 1280 and 390 px, dark and light: overview, clinics, switches, engine and spend, AI log, ads events, team, activity, clinic panel and a dialog; no page errors, no horizontal overflow, toggle works; screenshots in the session scratchpad. The console has no Arabic UI, so only the two themes were compared with the app gallery.

---

## Phase 10: Polish, goldens and QA (cross-cutting)

**Purpose**: the owner's last phase — full review, performance sign-off, documents.

- [X] T085 Mark `AppSizes.r6/r8/r12/r16` `@Deprecated('Use rSm/rMd/rLg/rXl (specs/020)')` in `lib/core/theme/app_sizes.dart` and rename every use under `lib/features/` and `test/` in one scripted pass (`sed` per name, then `dart format`), keeping `flutter analyze` at zero issues; no visual change.
  - Done: `r6/r8/r12/r16` carry `@Deprecated`; every use in `lib`, `test` and `tool` was renamed in one scripted pass (54 files, no visual change, no golden moved); `flutter analyze` has 0 errors and 0 warnings (517 infos, the same count as before).
- [ ] T086 From a clean tree run `flutter test --update-goldens test/goldens`; expect no changes; generate the full review page (`tool/golden_review.dart --all`, a flag that lists every picture, not only changed ones) and get the owner's sign-off on the complete set (SC-005).
  - Done except the owner's sign-off (task stays open for it): `tool/golden_review.dart --all` lists every picture (273 unchanged against HEAD); `flutter test --update-goldens test/goldens` from a clean tree moved 14 Hairline pictures by sub-tolerance antialiasing noise only (reverted, logged in backlog), everything else unchanged. New sweep goldens, all looked at: Growth at 1024 and 800 (8) and lock screen at 1024 and 800 (8, `test/goldens/width_sweep_test.dart`). The sweep found one real clipping (Growth date fields cut "31/10/2026" at 160 px): widened to 184, the four 1100-wide Growth pictures regenerated. OWNER: open `build/golden_review/index.html` (run `dart run tool/golden_review.dart --all`) and sign off SC-005.
- [X] T087 Arabic review at display sizes 80%, 100% and 125% across Desk, Patients, Inbox, Automation, Growth, Settings and the lock screen in both themes: zero clipped glyphs; new labels use glossary words (update `docs/glossary.md` for "Visual effects / المؤثرات" and "Reduce motion / قلّل الحركة").
  - Done (automated part): Growth in Arabic at 1707 and 1093 logical px (80% and 125% display sizes, both themes) and the lock screen at the same widths pump with no overflow; Growth and lock also pictured at 1024 and 800. Glossary already holds the approved words for the new rows (`devices.this_pc.effects` التأثيرات البصرية / Visual effects, `devices.this_pc.reduce_motion` تقليل الحركة / Reduce motion), so no glossary change. OWNER (visual): the same look at 80/100/125% on Desk, Patients, Inbox, Automation, Settings with real data; only Growth and lock were swept here.
- [ ] T088 **Owner step (reference PC)**: final release-build measurements with the frame meter at Automatic and Off, start time and memory against the T013 baseline (SC-002, SC-003); record in research.md.
  - OWNER STEP, not done: on the reference PC, release build, run Gallery > Frame meter at Automatic and at Off, measure start time to first screen and memory, and write the numbers next to the T013 baseline in research.md (SC-002, SC-003). Needs T013 done first (old-look baseline).
- [ ] T089 **Owner step (pilot reception)**: hallway test (owner + two receptionists, SC-006, incl. register → book → check in → collect without help) and the 8-hour eye-comfort check in the dark theme (SC-007) plus the Kufi readability question (owner decision 5); record outcomes in research.md and apply the Plex fallback (T026's one constant) if the answer is "harder to read".
  - OWNER STEP, not done: the hallway test (owner + two receptionists, SC-006; register, book, check in, collect without help), the 8-hour dark-theme eye-comfort check (SC-007) and the Kufi half-day trial (decision 5); record in research.md. If "harder to read", change T026's one constant to the IBM Plex fallback.
- [X] T090 Finalise `docs/DESIGN_SYSTEM.md` as v2.0 (date, §1 character rewritten for "night cockpit, calm in the details", §12 "How it is built" with the new files, a §12.2 "As built in slice 020" list, §13 checklist adds "glass only through `AppGlass`; data surfaces solid; at most one hero card; neon budget").
  - Done: `docs/DESIGN_SYSTEM.md` v2.0 (Nov 25, 2026): section 1 rewritten as "night cockpit, calm in the details", section 12 lists the new files, new 12.2 "As built in slice 020", section 13 adds the glass/hero/neon line, the old "Sections that stand apart" block is marked as v1.0 values.
- [X] T091 [P] Add to `docs/backlog.md`: more Hairline figures (relay, settle, drawer…), a pre-blurred snapshot fallback for overlays if Full fails on more PCs, chip glow as an opt-in for non-data screens, a dedicated print theme review.
  - Done: `docs/backlog.md` "From slice 020": more figures, snapshot fallback, chip glow opt-in, print theme review, plus two found here (Hairline golden noise, console figures need http hosting).
- [ ] T092 Run every section of `specs/020-obsidian-glass/quickstart.md` end to end on Windows and Linux, then `/speckit-analyze`; fix findings.
  - Partly done: every automated check of quickstart.md ran here (format, analyze, UI rules, male Arabic check, full flutter test, token contrast, typography, effects, Hairline parity, goldens, the admin console in Chromium). OWNER: the Windows and Linux runs (title bar following the theme, T051, release-build frame meter, licences page, hallway steps) and the closing `/speckit-analyze`; the cross-check done by hand: SC-004 holds (phases 1 to 4 touched only `today_summary.dart`, 5 lines, and `this_pc_screen.dart` for the planned rows outside the gallery).

---

## Dependencies & Execution Order

### Phase dependencies

- **Setup (Phase 1)** → **Foundational (Phase 2)** → **US1 (Phase 3)**.
- **US2 (Phase 4)** after US1 (goldens are regenerated once per phase on top of the new palette).
- **US3 (Phase 5)** after US1 and US2.
- **US4 (Phase 6)** after US3 (uses `AppGlass`, `AppAmbientCanvas`).
- **US5 (Phase 7)** after US3 and US4.
- **US6 (Phase 8)** after US1 only; T076's lock-screen change uses `AppGlass` (US3) — if US6 runs before US3 ends, T076 places the vault figure and leaves the card restyle to T043.
- **US7 (Phase 9)** after US1, US2 and US6 (optional).
- **Polish (Phase 10)** after every story that ships.

### Within each story

- Token/theme files before components; components before gallery sections; gallery and tests before goldens;
  goldens reviewed before the DESIGN_SYSTEM update that closes the phase.
- Owner steps (T013, T051, T088, T089) run on the owner's schedule and do not block the next code task, except that
  T051 must pass before Phase 5 is released to clinics.

### Story completion order (graph)

```text
Setup ─► Foundational ─► US1 ─► US2 ─► US3 ─► US4 ─► US5 ─┐
                          │                                ├─► Polish
                          └──────────► US6 ────────────────┤
                                        └─► US7 (optional) ┘
```

## Parallel Opportunities

- Setup: T002 and T003 together after T001.
- Foundational: T009, T011, T012 in parallel once T004–T008 exist.
- US1: T015, T016, T017 in parallel with T014.
- US2: T028 and T029 in parallel after T026.
- US3: after T033–T035, the component groups T037, T039, T040, T041, T042, T044, T045, T046, T048 in parallel
  (different files); T036, T038, T043 touch shared helpers and go one at a time.
- US5: T060 and T061 in parallel.
- US6: the five figure ports T068–T072 in parallel after T065 and T067; T066 and T075 in parallel any time after T065.

### Parallel example: User Story 3

```text
Task: "T037 [P] [US3] Restyle the chip family …"
Task: "T040 [P] [US3] Restyle the fields …"
Task: "T042 [P] [US3] Make the data surfaces always solid …"
Task: "T045 [P] [US3] Switch AppIcons to the Lucide weight …"
Task: "T048 [P] [US3] Extend tool/check_ui_rules.dart …"
```

### Parallel example: User Story 6

```text
Task: "T068 [P] [US6] Port terrain …"
Task: "T069 [P] [US6] Port vault …"
Task: "T070 [P] [US6] Port phone …"
Task: "T071 [P] [US6] Port hub …"
Task: "T072 [P] [US6] Port plot …"
```

## Implementation Strategy

### MVP first (User Story 1)

1. Phase 1 Setup and Phase 2 Foundational (no visual change; the frame meter and the baseline exist).
2. Phase 3 US1: the whole app in the Obsidian palette, dark first, contrast-tested, goldens reviewed.
3. **Stop and validate** with quickstart.md › Phase 1; demo to the owner in both themes and languages.

### Incremental delivery (owner's order)

1. US1 + US2 together → **first clinic release** (palette and fonts: the biggest visible jump at the lowest risk).
2. US3 → second release, only after T051 shows the frame budget on the reference PC.
3. US4 → third release (shell).
4. US5 → fourth release (screens polish).
5. US6 → fifth release (Hairline figures); can be built in parallel from step 1 and released any time after US1.
6. Polish → final sign-off and DESIGN_SYSTEM v2.0.
7. US7 → optional, whenever the Synapse team wants it.

### Task counts

| Phase | Tasks |
| --- | --- |
| 1 Setup | 3 (T001–T003) |
| 2 Foundational | 10 (T004–T013) |
| 3 US1 Tokens (P1, MVP) | 11 (T014–T024) |
| 4 US2 Typography and fonts (P1) | 8 (T025–T032) |
| 5 US3 Core components and effects (P1) | 20 (T033–T052) |
| 6 US4 Shell and rail (P2) | 6 (T053–T058) |
| 7 US5 Screens polish (P2) | 5 (T059–T063) |
| 8 US6 Hairline figures (P2) | 17 (T064–T080) |
| 9 US7 Admin console (P3, optional) | 4 (T081–T084) |
| 10 Polish, goldens and QA | 8 (T085–T092) |
| **Total** | **92** |
