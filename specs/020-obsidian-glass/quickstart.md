# Quickstart: validating Obsidian Glass (020)

How to prove each phase works. Values and names are in [data-model.md](data-model.md) and
[contracts/ui-contract.md](contracts/ui-contract.md); this guide only says what to run and what you should see.

## Prerequisites

- Flutter as pinned by the repository (`pubspec.lock`: Flutter ≥ 3.47, Dart ≥ 3.13).
- The new fonts committed under `assets/fonts/` with their `OFL.txt` files (phase 2).
- For the Hairline parity fixtures only (developer machine, not CI): Node 22 and a scratch folder with
  `npm i @lucasmarkes/hairline@0.5.1`.
- For the frame budget: the reference low-end PC (spec Assumptions) with a release build.

## Checks that run after every phase

```sh
dart format --set-exit-if-changed lib test tool
flutter analyze                       # zero issues
dart run tool/check_ui_rules.dart     # "UI rules: OK"
flutter test                          # includes goldens, token contrast, typography, effects, hairline tests
```

Goldens moved by the phase:

```sh
flutter test --update-goldens test/goldens
dart run tool/golden_review.dart      # writes build/golden_review/index.html (old beside new)
```

Open `build/golden_review/index.html`; every changed picture is reviewed and signed in the phase's PR description.

## Phase 1 · Tokens (US1)

1. `flutter test test/core/theme/token_contrast_test.dart` → every pair passes (prints the lowest ratio per theme:
   about 4.7 light, 5.2 dark).
2. Run the app on a PC with no saved theme (`flutter run -d windows` or `-d linux`, or delete the `theme_mode` row on a
   test PC): it opens **dark**. Settings › This PC › Theme → Light → the Obsidian light palette; back to Dark.
3. Gallery (`/dev/gallery`) › Tokens: swatches match data-model §1 in both themes, with live contrast numbers.
4. `git diff --stat main -- lib/features` shows no screen file changed.

## Phase 2 · Typography and fonts (US2)

1. Disconnect the network; start the app; Gallery › Typography: every style renders in Space Grotesk / Inter / Noto
   Kufi Arabic / JetBrains Mono; no boxes.
2. `flutter test test/core/theme/app_typography_test.dart` → the shipped Space Grotesk has `tnum` (or the test records
   the Inter fallback in use); "1,111.11" and "8,888.88" have equal width in `numeric(body)`.
3. Settings › This PC › Display size 80%, 100%, 125% in Arabic: Desk, Patients, Inbox: no clipped Arabic in 40-px
   controls and 44-px rows.
4. Print a receipt from a visit: identical to before (IBM Plex, black and white).

## Phase 3 · Components, glass and effects (US3)

1. Gallery › Glass: four kinds × Full / Light / Off. At Full the side-sheet and dialog samples blur the page behind;
   at Light they are 92% opaque with no blur; at Off everything is solid and the canvas glow is gone.
2. Settings › This PC › Visual effects: Automatic (default) · Full · Light · Off apply at once; Reduce motion switch:
   a side sheet appears with a fade only.
3. Gallery › every component in default, hover, focus (Tab), pressed and disabled; the focus ring is a cyan ring with a
   halo; the primary button has the gradient and glow; chips are pills with no glow.
4. Open Patients (a long table) with a side sheet: the table stays solid behind the sheet.
5. `flutter test test/core/theme/effects` → governor steps Full → Light → Off on synthetic slow frames, never steps up
   in a session, ignores the first 5 s, never overrides a hand choice.
6. Gallery › Frame meter on the reference PC, release build, Automatic: ≥ 95% frames ≤ 16.7 ms, p90 raster ≤ 12 ms,
   p90 build ≤ 8 ms, ≤ 2 dropped frames per sheet open (FR-020). Copy the results into the phase PR. Repeat at Off:
   ≥ 99% within budget (SC-002).

## Phase 4 · Shell and rail (US4)

1. Rail: active item = soft violet pill with a luminous edge and a cyan icon; Arabic puts the rail on the right.
2. Resize 1366 → 900 → 800: labels collapse to icons, nothing overflows.
3. Windows: switch theme in This PC: the title bar follows (dark with dark). Linux GNOME: the header bar follows.
4. Frame meter: the canvas glow adds no per-frame work (raster time with an idle screen is unchanged by moving the
   mouse over empty canvas).

## Phase 5 · Screens polish (US5)

1. Open `docs/design/design-directions.html` › 02 › Screens beside the app at 1366 × 768 for Desk, Inbox, Reports ›
   Growth and the lock/PIN screen, in both themes and languages. Layout, hierarchy and colour roles match; the primary
   action is visible without scrolling.
2. At most one gradient-thread card per screen (debug builds assert it).
3. DESIGN_SYSTEM §13 checklist passes for the four screens.

## Phase 6 · Hairline figures (US6)

1. `node tool/hairline/reference.mjs <scratch>/node_modules/@lucasmarkes/hairline/dist/index.js test/fixtures/hairline`
   (only when fixtures change) then `flutter test test/core/widgets/hairline` → parity within 0.05 view-box units for
   terrain, vault, phone, hub, plot at rest and along the pointer script.
2. Inbox with WhatsApp not connected → phone figure; Automation with no flows → hub; a report period with no figures →
   plot; lock screen → vault playing; setup wizard welcome → terrain playing. Each answers the mouse and touch drags.
3. Reduce motion on: figures rest and still answer the pointer. Effects Off: the same.
4. Leave the lock screen idle 1 minute with Task Manager open: no CPU use from the app while the screen is covered or
   the window is minimised.
5. Settings › About › Licences lists Hairline (MIT, Lucas Marques) and the four font families (OFL).
6. Desk, Queue, Patients list, Money with data: no figure anywhere.

## Phase 7 · Goldens and QA (polish)

1. `flutter test --update-goldens test/goldens` from a clean tree produces no changes (all were regenerated and
   committed in their phases); the review page for the full set is signed by the owner (SC-005).
2. Arabic review at 80/100/125%: zero clipped glyphs.
3. Reference PC: frame meter at Automatic and Off meets SC-002; start time and memory within SC-003 (compare with the
   numbers recorded in T013 before phase 1).
4. Hallway test (SC-006) and the 8-hour eye-comfort check (SC-007) recorded in research.md.
5. `docs/DESIGN_SYSTEM.md` is v2.0; the constitution's technology table names the new fonts.

## Optional · Admin console (US7)

1. `python3 tool/build_admin_site.py` → open `admin/index.html` locally: Obsidian tokens in both themes, fonts served
   from the site (DevTools › Network shows no third-party font host), Hairline figures in the console's empty states.
