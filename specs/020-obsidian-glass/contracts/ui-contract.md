# UI Contract: Obsidian Glass (020)

The contract between the design tokens, the shared components and the screens. Values are in
[data-model.md](../data-model.md); this file says **which code name carries each value** and **what changes inside
each component**. The rule behind every line: **public APIs stay; values and widget internals change** (FR-022). A
screen file under `lib/features/` changes only in US5 (variant choices) and US6 (placing a figure), never to compile.

## 1. Token map (direction page → code)

### 1.1 `AppColors` (`lib/core/theme/app_colors.dart`, `ThemeExtension`)

| Page variable (`.d2`) | `AppColors` field | Change |
| --- | --- | --- |
| `--canvas` | `canvas` | value |
| `--surface` | `surface` | value |
| `--sunken` | `surfaceSunken` | value |
| `--raised` | `surfaceRaised` | value |
| `--border` | `border` | value |
| `--border-strong` | `borderControl` | value |
| `--text` / `--text-2` / `--muted` | `textPrimary` / `textSecondary` / `textMuted` | values |
| `--primary` / `--primary-hover` / `--primary-soft` / `--on-primary` | same names | values |
| — | `primaryPressed` | value (derived) |
| `--rail` / `--on-rail` / `--on-rail-strong` | `rail` / `onRail` / `onRailStrong` | values |
| `.rail a.on` background | `railActive` | translucent violet (was solid primary) |
| `--accent` | **`accent`** (new) and `signal` (alias getter, same colour) | new field |
| `--success…--info`, `*-soft` | same names | values |
| `--care` | `care`, `careSoft` | values |
| — | `sales`, `salesSoft` | values (derived magenta) |
| `--scrim` | `scrim` | value |
| shadow rgba(40,30,120) / black | `shadow` | value (tint) |
| `--card-bg` | **`glassFill`** (new) | |
| `--input-bg` | **`glassFillStrong`** (new) | |
| `inset 0 1px 0 …` in `--sh1/2` | **`glassHighlight`** (new) | |
| rgba(255,255,255,.06) borders | **`glassBorder`** (new) | |
| `--tbar-bg` / `--pane-bg` | **`topBarFill`** / **`paneFill`** (new) | |
| — | **`overlayFill`**, **`overlayFillOpaque`** (new) | derived |
| `--app-canvas` radial pools | **`ambientA`**, **`ambientB`** (new) | |
| `--btn-sh` colour | **`glow`** (new) | |
| `--ring` halo | **`focusHalo`** (new) | |
| `--btn-bg` / `--btn-bg-h` | **`primaryGradient`**, **`primaryGradientHover`** (new, `List<Color>`) | |
| `--grad` | **`brandGradient`** (new, `List<Color>` + stops `[0, .6, 1]`) | |
| `--c1…--c6` | **`chart`** (new, `List<Color>`, 6) | |
| `--t-<k>` / `--t-<k>-bg` | **`temperature`** (new, `Map<AppTemperatureKind, TagColors>` or six `TagColors` fields) | |
| `--hairline-hi/edge/mid/lo` | **`hairline`** (new record `{hi, edge, mid, lo}`) | |
| tag colours | `tagPalette` | values |
| department hues | `AppColors.departmentHues` | values |

`AppColors.lerp` keeps snapping at t = 0.5; `copyWith` unchanged. If spec 019 adds colour fields before this work
lands, each is mapped to the nearest token above (chart series → `chart[i]`) in T014.

### 1.2 `AppTypography` (`lib/core/theme/app_typography.dart`)

| Code | Change |
| --- | --- |
| `_latin` / `_arabic` constants | split into `_display = 'SpaceGrotesk'`, `_text = 'Inter'`, `_arabic = 'NotoKufiArabic'`, `_mono = 'JetBrainsMono'`; `_printLatin/_printArabic` stay IBM Plex for `document_fonts.dart` (no change there) |
| `_s(size, height, w)` | takes a family role; Arabic extra is +4 for `subtitle/body/bodyStrong`, +2 otherwise; sets `leadingDistribution: TextLeadingDistribution.even` |
| `display, headline, title, subtitle, body, bodyStrong, label, caption` | same getters, new sizes (data-model §3) |
| `figure` (new) | 44/48 w500 Space Grotesk `tnum` |
| `mono` (new) | 13/18 JetBrains Mono |
| `numeric(base)` | Space Grotesk + `tnum` (or Inter fallback, research R9); same signature |
| `toTextTheme()` | adds `displayLarge: figure` |

### 1.3 `AppSizes` (`lib/core/theme/app_sizes.dart`)

Add `rXs 5`, `rSm 9`, `rMd 12`, `rLg 18`, `rXl 26`, `rFull 999`. Keep `r6 = rSm`, `r8 = rMd`, `r12 = rLg`,
`r16 = rXl` with `@Deprecated('Use rSm/rMd/rLg/rXl (specs/020)')` **only after** `lib/core/widgets` is migrated
(T035), so `flutter analyze` stays at zero issues (features keep using the old names without deprecation warnings
until then: the annotation is added in the polish phase, T085, together with a scripted rename in features). Add
`glassBlurSigma 18`, `glowBlur 22`, `focusHalo 18`, `heroThread 2`, `figureMaxWidth 420`. Spacing, controls,
breakpoints, shell and sheet sizes: unchanged.

### 1.4 `AppShadows` (`lib/core/theme/app_shadows.dart`)

| API | Change |
| --- | --- |
| `level1(c)`, `level2(c)`, `level3(c)` | same signatures; values per data-model §2.2; read `AppEffects` only through a new overload `levelN(c, {bool solid = false})` so Off can ask for the solid set |
| `glow(c)` (new) | primary-button glow list |
| `focusRing(c)` (new) | the three-ring focus list |
| `topHighlight(c)` (new) | `BorderSide(color: c.glassHighlight, width: 1)` |

### 1.5 `AppMotion` (`lib/core/theme/app_motion.dart`)

| API | Change |
| --- | --- |
| `instant`, `quick`, `gentle` | 140 / 240 / 420 ms |
| `easeOut`, `emphasized` | `Cubic(0.22, 1, 0.36, 1)` (emphasized keeps its name, no overshoot) |
| `sheet` (new) | `Cubic(0.34, 1.3, 0.64, 1)`, only `AppSideSheet` and `AppDialog` |
| `of(context, d)` | zero when `AppEffects.reduceMotionOf(context)` (system or app switch) |
| `fade(context, d)` (new) | keeps opacity fades under reduce |
| `curveOf(context, c)` (new) | linear under reduce |
| `pressScale`, `pageRise`, `blurInSigma` (new consts) | 0.97, 8, 8 |

### 1.6 New theme-level pieces

| Code | Kind | Contract |
| --- | --- | --- |
| `lib/core/theme/effects/app_effects.dart` | `InheritedWidget` `AppEffects` + `EffectsScope` (stateful) | `AppEffects.of(context)` → `{level, reduceMotion, blurAllowed, ambientAllowed}`; placed in `lib/app.dart` builder **above** `AppZoomScope`, fed by `EffectsCubit` and `MediaQuery.disableAnimations` |
| `lib/core/theme/effects/effects_governor.dart` | plain class | consumes `FrameTiming`s, emits step-downs (research R5) |
| `lib/core/settings/domain/effects_setting.dart` | enum + stored codes | `auto/full/light/off`, `fromValue` defaults to `auto` |
| `lib/core/settings/manager/effects_cubit.dart` | Cubit | state `{setting, autoLevel, reduceMotion}`; use cases `WatchEffectsSettingUsecase`, `SetEffectsSettingUsecase`, `WatchReduceMotionUsecase`, `SetReduceMotionUsecase`, `SaveAutoEffectsUsecase` |
| `lib/core/theme/window_chrome.dart` | method-channel wrapper | `WindowChrome.setDark(bool)`; no-op on unsupported platforms and in tests |

## 2. Component-by-component changes (`lib/core/widgets/`)

"API" = constructor parameters, enums and public statics. "Inside" = paint, tokens and motion.

### 2.1 New components

| Component | File | Contract |
| --- | --- | --- |
| `AppGlass` | `app_glass.dart` | `AppGlass({required child, GlassKind kind = GlassKind.panel, BorderRadiusGeometry? radius, EdgeInsetsGeometry? padding, bool thread = false})`. `GlassKind.panel` (cards: fill + highlight + `level1`, never blur), `.bar` (top bar), `.pane`, `.overlay` (dialog, sheet, menu, toast, lock card: blur at Full via `BackdropFilter.grouped`, `overlayFillOpaque` at Light, `surfaceRaised` at Off). `thread: true` draws the 2-px `brandGradient` top line (FR-030). Solid at Off. Gallery section "Glass" shows the four kinds × three levels |
| `AppAmbientCanvas` | `app_ambient_canvas.dart` | Paints `canvas` + `ambientA` (ellipse 900 × 520 at start 8%, top −12%) + `ambientB` (800 × 520 at end 105%, bottom 105%), mirrored in RTL, inside a `RepaintBoundary`; flat `canvas` at Off |
| `HairlineFigure` | `hairline/hairline_figure.dart` (+ engine files) | `HairlineFigure({required HairlineFigureKind kind, double? intensity, bool play = false, String? label, Color? plate})`; 5:4 box; see research R1–R3 and FR-033–FR-040 |
| `HairlineClockScope` | `hairline/hairline_clock.dart` | one ticker for all figures; `debugFreeze` for tests |
| `AppGradientBadge` | `app_gradient_badge.dart` | `AppGradientBadge({required String text})`: a number on `brandGradient`, text `#0B0820` (`onBrand` constant in `AppColors`), `numeric(title)`, radius `rMd`; for the "now" ticket and similar single highlights |
| `AppFrameMeter` | `lib/features/dev_gallery/presentation/sections/frame_meter_section.dart` (gallery only) | runs the scripted scenario, shows percentiles, copy button (FR-021) |

### 2.2 Changed components

| Component | API change (all optional, additive) | Inside |
| --- | --- | --- |
| `AppButton` | none | primary: `primaryGradient` fill (hover `primaryGradientHover`), inner top line, `AppShadows.glow` (not at Off), press scale 0.97 + faint flash (`instant`); secondary: transparent fill on glass, 1-px `border`; soft: `primarySoft`; ghost and danger flat; radius `rMd`; focus `AppShadows.focusRing` |
| `AppIconButton` | none | radius `rMd`; active = `primarySoft` + `accent` icon; focus ring |
| `AppPressable` | none | press scale 0.97, `instant` |
| `AppChip`, `AppStatusChip`, `AppTagChip`, `AppTagAddChip`, `AppTemplateStatusChip`, `AppWindowChip` | none | pill (`rFull`); tinted fill + 35% own-colour border; icon in a 12%-tinted circle; no glow |
| `AppTemperatureChip` | none | reads `c.temperature[kind]` instead of `AppTone` mapping (word + icon unchanged) |
| `AppDeltaChip`, `AppValueMark`, `AppValueText`, `AppMoney` | none | `numeric()` digits; arrow + sign kept |
| `AppCard`, `AppSection`, `AppSectionHeader`, `AppSectionIcon` | `AppCard({…, bool hero = false})` (draws the gradient thread; at most one per screen, checked in debug by `HeroThreadGuard`) | `AppGlass(kind: panel)`; radius `rLg`; section icon square radius `rMd` with 12% tint |
| `AppKpiTile` | none | glass panel; value in `figure` (scaled to tile: 28/32 inside tiles via `figure.copyWith`), luminous text shader (text → 65% text + 35% primary), loading shimmer respects reduce motion |
| `AppSuggestionCard`, `AppRatingCard`, `AppCoachPanel`, `AppStepCard` | none | glass panel / pane fill; radius `rLg`; step "active" uses `primarySoft` + accent edge |
| `AppFunnel`, `AppStepFunnel` | none | bars `brandGradient`, numbers in `#0B0820` on the gradient, `chart` colours for series |
| `AppTextField`, `AppMoneyField`, `AppPasswordField`, `AppDateField`, `AppTimeField`, `AppSelect`, `AppPickers`, `AppPinField` | none | fill `glassFillStrong` on glass (solid `surface` at Off; always solid inside forms longer than one screen through the parent `AppGlass` being solid), radius `rMd`, outline `borderControl`, focus = `accent` outline + halo; money/phone/PIN `numeric()` |
| `AppCheckbox`, `AppSegmented`, `AppTabs` | none | checked fill `primary`; segmented selected = `primarySoft` pill; tab underline `accent` 2 px with a soft accent glow (counts toward the neon budget only while focused) |
| `AppTable`, `AppTreeTable`, `AppListTile`, `AppPersonTile`, `AppConversationTile`, `AppInfoRow`, `AppWeekGrid` | none | **always solid** `surface`; header `surfaceSunken`; hover `primarySoft` at 50%; selected bar 3 px `primary`; radius `rLg` on the container only; numbers `numeric()`; new-row flash `primarySoft` once (`quick`) |
| `AppDialog`, `showAppConfirm`, `AppReasonDialog` | none | `AppGlass(kind: overlay)`, radius `rXl`, `level3`, `scrim`; entry `gentle` + `AppMotion.sheet` (scale 0.96 → 1 + fade); blur-in only at Full |
| `AppSideSheet` | none | `AppGlass(kind: overlay)`, slide from end side `gentle` + `AppMotion.sheet`; content area solid when it holds a form or list |
| `AppThreePane` | none | panes `paneFill` (solid at Off); conversation list solid |
| `AppToast` | none | `AppGlass(kind: overlay)`, radius `rLg`, `quick` |
| `AppBanner`, `AppHint`, `AppDescription` | none | soft tint + 35% border, radius `rLg`; no glass |
| `AppAlertStrip` | none | **unchanged rule**: solid `danger`, white text, full width; only radius and font follow |
| `AppEmptyState` | `figure: HairlineFigureKind?`, `figurePlays: bool = false` | when `figure` is set it replaces the icon circle with a `HairlineFigure` (max width 420, `HairlineFigure` plate = surface beneath); otherwise icon in a 12%-tinted circle with the `accent` dot |
| `AppStates` (`AppSkeleton`, `AppErrorState`) | none | skeleton shimmer on `surfaceSunken`, no shimmer under reduce; error state as today |
| `AppPageHeader` | `hero: Widget?` (optional, a section hero slot shown only when the screen has no data, e.g. `HairlineFigure(kind: terrain, play: true)`) | title `headline` Space Grotesk; primary action keeps one-per-view |
| `AppSearchOverlay` | none | `AppGlass(kind: overlay)`, `level2`, results list solid |
| `AppInfoTip`, `AppTagPicker` | none | overlay glass at Full, `level2`, radius `rLg` |
| `AppMessageBubble` | none | outgoing: `primary` 26% → `accent` 16% tint gradient (the page's `.bub.out`), incoming `surfaceRaised`; text contrast checked |
| `AppLockScreen` | none | brand panel: `AppAmbientCanvas` + `HairlineFigure(kind: vault, play: true)`; PIN card `AppGlass(kind: overlay)` (blur over the figure at Full), radius `rXl` |
| `AppPinPad` | none | keys radius `rMd`, digits `numeric(title)`, LTR, press scale |
| `AppSyncStatus` | none | dot + word unchanged; dot glow none |
| `AppShortcut` | none | key hint in `mono` on `surfaceSunken`, radius `rXs` |
| `AppCodeText`, `AppPhoneText`, `AppDateText` | none | `numeric()` / `mono` for codes |
| `BrandSymbol`, `BrandLockup`, `BrandWordmark` | none | unchanged (never recoloured) |
| `AppActivityDetector`, `DraftScope`, `LanguagePickerButton`, `PhoneCountryButton`, `AppConditionBuilder`, `AppDescription` | none | tokens only |

### 2.3 Shell (`lib/features/shell/presentation/`)

| Widget | Change |
| --- | --- |
| `AppScaffoldShell` | body over `AppAmbientCanvas`; page entry transition fade + `pageRise` (`quick`), blur-in at Full |
| `AppRail` | `rail` fill + top sheen (white 4% → 0) + 1-px end border `#0FFFFFFF`; item radius `rMd`; active = `railActive` pill + 1-px inner edge `#739A8CFF` + glow `0 0 24 -6 #B39A8CFF` (not at Off) + `accent` icon with `Icon.shadows` glow; inactive `onRail`; counters pill `primary` |
| `AppTopBar` | `AppGlass(kind: bar)` (translucent, no blur: nothing scrolls under it); search field `glassFillStrong`, `Ctrl K` hint `mono` |
| `AlertsBell`, `UserMenu`, `GlobalSearch`, `SyncStatusSlot` | menus `AppGlass(kind: overlay)`; tokens only |

### 2.4 Screens touched (US5, US6) — variant choices only

| Screen (file) | Change |
| --- | --- |
| Desk (`lib/features/desk/presentation/`) | one `AppCard(hero: true)` at most (the "Do now" block in `widgets/desk_block.dart`) |
| Queue (`lib/features/queue/presentation/widgets/ticket_status.dart`, `call_bar.dart`) | the in-room ticket number uses the new `AppGradientBadge` (no gradient code in the feature) |
| Inbox (`lib/features/inbox/presentation/inbox_screen.dart`, `widgets/conversation_list.dart`) | `AppEmptyState(figure: phone)` for "WhatsApp not connected" and first use (search "no results" keeps its icon) |
| Automation (`lib/features/automation/presentation/flows/flows_list.dart`) | `AppEmptyState(figure: hub)` for no flows |
| Reports and Growth (`lib/features/growth/presentation/widgets/earned_card.dart`, `growth_screen.dart`, `funnel_screen.dart`, `lib/features/reports/presentation/report_page.dart`) | `AppCard(hero: true)` on "Synapse earned you"; `AppEmptyState(figure: plot)` for a period with no figures |
| Setup wizard and practice run (`lib/features/setup/presentation/setup_screen.dart`, `pages/ready_page.dart`, `practice/`) | the wizard's opening step, the ready page and the practice-run welcome use `AppPageHeader(hero: HairlineFigure(kind: terrain, play: true))` |
| Lock (`lib/features/sign_in/presentation/lock_layer.dart` via `AppLockScreen`) | none (component carries it) |
| Settings › This PC (`lib/features/settings/presentation/this_pc_screen.dart`) | new rows: Visual effects (`AppSegmented`: Automatic · Full · Light · Off, with `AppInfoTip` and `AppDescription`), Reduce motion (`AppCheckbox`, applies at once); theme row default text says dark |

## 3. Behavioural contracts

- **Solid surfaces** (FR-014): `AppTable`, `AppTreeTable`, `AppListTile` lists, `AppWeekGrid`, forms inside
  `AppSideSheet`, the queue and cash desk widgets never sit inside `AppGlass(kind: overlay)` blur directly; an
  `AppGlass` whose child is one of them paints solid. A debug assertion (`GlassGuard`) reports nesting of blur
  regions deeper than 2.
- **Neon budget** (R11): glow is painted only by `AppButton.primary`, the active `AppRail` item and the keyboard focus
  ring.
- **Effects levels** (R4) are read only through `AppEffects.of(context)`; components never read the governor.
- **Reduce motion** (R6) is read only through `AppMotion.of/fade/curveOf` and `AppEffects.reduceMotionOf`.
- **Figures** (FR-040): `HairlineFigure` asserts in debug that no ancestor is an `AppTable`, `Scrollable` with more
  than one screen of content, or `AppSideSheet` form.
- **Gallery** (FR-023): sections Tokens (swatches + live contrast numbers), Typography (scale, numerals, AR/EN side by
  side), Glass (kinds × levels), Motion (play button, reduce toggle), Hairline (five figures, intensity slider),
  Frame meter.
- **UI rules check** (`tool/check_ui_rules.dart`): unchanged rules; plus a new rule that `BackdropFilter(` and
  `ImageFilter.blur(` are forbidden inside `lib/features` (glass only through `AppGlass`), and `LinearGradient(` is
  forbidden inside `lib/features` (gradients only through tokens and components).
