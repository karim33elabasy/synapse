# Spec 026 · Redesign plan: implementing the design language in the builder

**Status**: Phase 1 (foundation) built 2026-12-03 — theme engine (`sites/src/themes/`), fonts and icons, composition primitives, every widget rebuilt (`sites/src/widgets3.ts`, `css3.ts`), art plates, Unsplash starter photos, migration (`20270501010000/010100`), AI design pass, library skeleton with 15 reference designs + 5 home templates (`sites/src/library/<theme>/`, guide `sites/src/library/README.md`). Next: library fill per theme (12 designs each), thumbnails per theme, editor theme UX (Phase 5), Unsplash search in the editor. Inputs: `research.md` (what the best Egyptian clinics do, why ours looks
AI-made) and `art-direction.md` (themes, tokens, components, landing recipes). Target code: `sites/src` (renderer,
style compiler, themes, catalogue, library, templates, AI), `sites/editor` (owner UI), `sites/worker` (fonts, assets).

**Non-goals**: free CSS for owners or the AI; a framework in the published output; changing the tree model, the
validator contract (`validateSite`) or the security model (CSP `style-src 'self'`, no inline styles, sandboxed code).

---

## 0. What exists today (anchors in the code)

| Area | File | Today | Problem it causes |
| --- | --- | --- | --- |
| Theme | `sites/src/theme.ts` | `PALETTES` (6 saturated presets), `FONTS` = system stacks, `CORNERS`, `STYLES` classic/bold/landing, `ResolvedTheme` colours + `webFonts` | No display face, no type scale, no neutrals derived from brand, pastel `tint` |
| Fonts | `sites/fonts/`, `catalog.ts WEB_FONTS` | Cairo, Tajawal, IBM Plex Sans Arabic, Almarai at 400/700 | "Default Egyptian site" faces; no 300/500/600; no Latin display |
| Stylesheet | `sites/src/css.ts` (v1 widgets, `STYLE_CSS`), `sites/src/css2.ts` (v2 layer) | `.st-classic` soft alternate sections, gradient hero, `.svc/.card/.doc` boxes, `.glass .glow .dots .grid .split` | Tinted cards, glows, centred stacks |
| Style model | `catalog.ts STYLE_KEYS`, `style.ts` | spacing, size, align, type (fs/fw/lh/color), bg (colour/grad/img/overlay), border, radius, shadow | No aspect ratio, mask, image treatment, font role, letter-spacing, numerals |
| Classes | `catalog.ts CLASSES` | lift, glass, pill, balance, …, dots, grid, glow, split, flat, raised | Decoration without meaning |
| Library | `src/library/index.ts` (16 + `more.ts` 34 = 50 designs), `dsl.ts` (`head()`, `card()`, `GRAD()`, `pic()`), `FAMILY_OF` clean/bold/soft | Designs centred, gradient heroes, icon cards, sample cartoons |
| Samples | `src/samples.ts`, `samples/svg/*.svg` | 19 cartoon illustrations + 6 fake insurer logos | The "cartoon placeholder" look |
| Templates | `src/templates/v2.ts` (general, dental, landing_offer), `library/pages.ts` (9 page templates) | Built from the above | Inherit everything |
| AI | `src/ai2.ts` `aiSystemV2` | Prompt literally asks for *"a soft or gradient background on hero and call-to-action sections … cards (bg surface, r lg, sh md) … a badge above big headings"*; few-shot `AI_PAGE_EXAMPLES` = `features_icons`, `services_cards`, `cta_centered`… | The AI is instructed to produce the generic look |
| Thumbnails | `sites/test/browser/library_thumbs.mjs` → R2 `platform/library/<key>.webp` → Worker `/_lib/<key>.webp` | One thumbnail per design | Need one per theme |
| Mobile dock | `css.ts .dock`, `render2.ts` (on unless `page.dock === false`) | Three equal buttons in a card strip | Works, but looks generic; no WhatsApp prefill per page |

---

## 1. Phases

Each phase ends with screenshots (Playwright, the existing browser test harness) checked against the acceptance
criteria in § 3. Phases 1–3 are the core; 4–6 can overlap.

### Phase 1 — Tokens and themes (foundation, no visual regressions for existing sites)

1. **`theme.ts`: add `THEMES`** (`atelier`, `clinical`, `warm`, `bold`, `noir`), each:
   `{ fonts: { head, body, num, latinHead?, latinBody? }, scale: Record<role,{d:number,p:number,w:number|[number,number],lh:[ar,lat]}>,
   container, gutter, rhythm: {tight,normal,airy}, radius: {sm,md,lg,btn,arch?}, line: {alpha,width}, elevation: {float,card},
   neutrals: {hueBias, chroma, bg, surface, sunken, ink, ink2, muted}, defaults: {brand, accent}, image: {grade, overlay, grain, mask},
   icons: 'light'|'regular'|'duotone'|'bold', motion: 'quiet'|'none', buttons: 'pill'|'soft-rect'|'rect' }`.
   `resolveTheme()` gains `theme.pack` (default `null` = today's behaviour, so live sites do not change until the owner
   opts in or republishes from a new template).
2. **Colour derivation in OKLCH** (`theme.ts`): neutrals from brand hue at chroma 0.006–0.014 with the pack's hue bias;
   `brand` contrast clamp (≥ 4.5:1 for button text on `brand`, else ink buttons); `brand-soft` 8 %; dark pack (noir)
   inverts roles. Reuse the existing `tonalScale()` and luminance helpers; add `oklch()` conversion (≈ 40 lines, no lib).
3. **CSS variables** written by `css2.ts` for a pack: `--bg --surface --sunken --ink --ink-2 --muted --line --line-2
   --brand --brand-ink --brand-soft --accent --wa`, `--f-head --f-body --f-num`, `--fs-display… --fs-small` (clamp from
   d→p), `--lh-*`, `--r-sm --r-md --r-lg --r-btn`, `--el-float --el-card`, `--pad-tight --pad-normal --pad-airy`,
   `--maxw`, `--gut`. Map the old tokens onto them (`--p` → `--brand`, `--fg` → `--ink`, `--card` → `--surface`,
   `--soft` → `--sunken`) so v1 widgets keep working.
4. **Fonts** (`sites/fonts/`, `catalog.ts WEB_FONTS`, Worker `/_fonts/`): add Readex Pro (var), Alexandria (var),
   Noto Naskh Arabic (var, subset), Baloo Bhaijaan 2 (var), Rubik (var), Fraunces (var), Instrument Serif (400),
   IBM Plex Sans Arabic 300/500/600. Subset Arabic files to Arabic + Arabic presentation forms + digits + punctuation
   with `subset-font` (BSD-3) at build time; generate `size-adjust` fallback `@font-face` per family. Budget check in a
   test: fonts referenced by a page ≤ 150 KB.
5. **Style model additions** (`catalog.ts STYLE_KEYS`, `style.ts`, `schema2.ts` checks, `ai2.ts` prompt line):
   - `ff`: `head | body | num` (font role, not a family name);
   - `ar`: aspect ratio enum `1:1 | 4:5 | 3:4 | 3:2 | 4:3 | 16:9 | 16:10 | 9:16 | 5:4`;
   - `mask`: `none | arch | round | blob`;
   - `treat`: `none | natural | mono | duotone | cinematic` (image grade + overlay recipe from the pack);
   - `ls`: `tight | normal | wide` (Latin only; ignored for Arabic text runs);
   - `tw`: `balance | pretty`;
   - `nums`: `tabular` (prices and stats);
   - `pad`: `tight | normal | airy | bleed` on sections (pack rhythm; overrides `pt/pb` when set);
   - `rule`: `top | bottom | both` hairline in `--line` (replaces most `bw/bc` uses).
   All enums, so the CSP-safe compiler stays the same pattern (one class per node).
6. **Classes** (`catalog.ts CLASSES`, `css2.ts`): add `hairline-list`, `numbered`, `eyebrow-rule`, `overlap-corner`,
   `bleed-start`, `bleed-end`, `sticky-intro`, `grain`, `snap-row` (phone carousel), `price` (numeral styling),
   `chip`, `split-head`. **Deprecate** `glass`, `glow`, `dots`, `grid`, `split` (keep rendering for old trees, hide in
   the editor, refuse from the AI).
7. **Icons**: replace the hand-drawn set in `src/icons.ts` with Phosphor SVGs extracted at build time from
   `@phosphor-icons/core` (MIT) in the pack's weight; keep `ICON_NAMES` keys stable (map `whatsapp` → `whatsapp-logo`, `pin` → `map-pin`, …) and add
   `credit-card`, `seal-check`, `calendar-check`, `translate`, `baby`, `syringe`, `eye`, `drop`, `person-simple-walk`.

### Phase 2 — Widgets rebuilt (the components of art-direction § 4)

Widgets keep their data contracts (`reads`) and v1 markup compatibility flags; each gets a `variant` prop and
pack-aware CSS. Order by impact:

| # | Widget (catalog key) | Work | Variants |
| --- | --- | --- | --- |
| 1 | `header` | rebuild | `bar`, `overlay`, `centered-logo`; utility bar option; scrolled state; full-screen phone menu |
| 2 | mobile action bar (`.dock`) + `whatsapp` | restyle per pack (already on by default) | 2–3 actions; floating (noir); prefilled WhatsApp text per page/service |
| 3 | `hero` (v1) + library heroes | six hero designs as library entries (not one widget) | `hero_editorial`, `hero_booking`, `hero_cinematic`, `hero_doctor`, `hero_offer`, `hero_statement` |
| 4 | `services` | rebuild | `list_ruled`, `bento`, `photo_cards`, `chips`, `tabs_by_concern`; prices typeset; "اسأل عن السعر" fallback |
| 5 | `doctors` / `doctor` | rebuild | `grid` (4:5 portrait), `row` (clinical, next slot), `spotlight`, `carousel`; `mono` plate when no photo |
| 6 | `booking` / `form` | restyle + add `slot_picker` look, `short_lead`, `whatsapp_handoff` | success card, error states, `inputmode=tel` |
| 7 | `offer` | rebuild | `card` (sticker, old/new price, installments, validity), `price_table`, `compare`; payment partners row |
| 8 | `testimonials` | rebuild | `google_strip`, `quote_large`, `video_reels` |
| 9 | `before_after` | rebuild | `pairs`, `slider` (accessible range input) |
| 10 | `stats` | restyle | `proof_row`, `band` (numeral face, hairlines) |
| 11 | `faq` | restyle | `split` (title + WhatsApp start, accordion end) |
| 12 | `logos` (insurance) | restyle | `grid` hairline cells, `marquee` |
| 13 | `branches` / `contact` / `hours` | rebuild | `cards` (district, open-now, rating, directions, WhatsApp per branch) + one map |
| 14 | `footer` | rebuild | `dark`, `sunken`; phone accordions |
| 15 | art plates (new, internal) | new | `arch`, `rings`, `grid`, `mono`, `grain`, `stripe` — rendered as inline SVG/CSS for any empty image slot, seeded by site id |

Implementation notes: widgets are pure functions of data + theme in `sites/src/sections/*.ts`; keep markup semantic
(`article`, `figure`, `details`), RTL with logical properties only, no inline style. Scripts stay in the existing `ui`
client bundle: scroll-snap arrows (≈ 1 KB), before/after slider (≈ 1 KB), entry motion via one IntersectionObserver
(≈ 0.6 KB). No carousel library needed.

### Phase 3 — Library and templates re-authored per theme

- **Library**: replace `FAMILY_OF` clean/bold/soft with `pack`. Re-author designs so each pack has its own: target
  **12 designs per pack × 5 = 60** (hero ×3, services ×2, doctors ×2, proof/stats ×1, offer ×1, testimonials ×1,
  contact/branches ×1, CTA ×1), plus **8 shared** (FAQ, insurance, before/after, steps, video, text+image, header,
  footer) that read pack tokens. Retire the 50 current designs from the picker (keep them loadable for old pages;
  move to an «تصميمات قديمة» tab for one release, then delete).
- **`dsl.ts`**: delete `GRAD()` from heroes, change `head()` to produce a *split* or *stacked-start* header by default,
  replace `card()` (icon-in-circle) with `row()`-based ruled items, add `plate()` for art plates and `photoSlot(ar, mask)`.
- **Page templates**: per pack, **home ×1, inner page ×2 (service, about/doctor), landing ×3** (recipes A/B/C from
  art-direction § 5) = **30 templates**; verticals (dental, derma, IVF, eye, pediatrics, physio, general) change copy
  and section choice, not the design. Priority order: atelier + clinical + bold first (covers ~80 % of clinics and ads),
  then noir and warm.
- **Thumbnails**: extend `test/browser/library_thumbs.mjs` to render every design × its pack (and the shared ones × 5
  packs) at 1440 and 390, upload `platform/library/<pack>/<key>.webp` and `…-phone.webp`; the editor shows the pack's
  thumbnail and a phone toggle. Same script renders template covers.
- **Samples**: delete the cartoon SVGs and fake insurer logos (`samples/svg/*`, `samples.ts` entries) once no design
  references them; `sampleOf()` keeps recognising old paths (warns «بدّل الصورة دي» as today). The «checks before
  publish» list gains "empty photo slot shows an art plate" as an *info* (not a warning).

### Phase 4 — AI stops producing the generic look

Changes in `sites/src/ai2.ts` (and `ai.ts` where shared):

1. **Rewrite the design paragraph of `aiSystemV2`.** Remove "soft or gradient background on hero and CTA", "cards
   (bg surface, r lg, sh md)", "a badge above big headings". Replace with the ten principles of art-direction § 1 in
   compact form, e.g. *"Start-aligned headings; at most one centred section per page; no gradient backgrounds; group
   with hairlines (`rule`) and numbers, cards only for doctors/offers/branches; one accent word per heading via
   {accent:…}; heroes need H1 ≤ 8 words + lead + @book + @whatsapp + one proof; prices and numbers use `nums:tabular`
   and `ff:num`; vary rhythm with `pad` tight/normal/airy."*
2. **THEME in the user turn becomes the pack** (`{pack:"atelier", brand:"#1f4a43"}`) and the prompt includes the
   pack's allowed variants/classes only (smaller vocabulary = less generic output).
3. **Few-shot**: `AI_PAGE_EXAMPLES` and `aiLibraryExamples()` pull 4–6 designs **from the same pack** (compact
   structure, placeholders) instead of the current `features_icons` / `services_cards` / `cta_centered`.
4. **Refuse deprecated vocabulary** in the cleaner: drop `glass`, `glow`, `dots`, `grid`, `split`, `bg.grad` on
   sections (allowed only as photo overlay), `sh` ≥ md on more than 2 nodes, `align:center` on more than one section;
   each drop adds a note so the owner sees why.
5. **"Design lint" after cleaning** (new, pure function, also used by tests and the editor): scores a page on the
   acceptance rules (§ 3.1) — centred sections, gradient fills, consecutive identical compositions, icon-card grids,
   H1 length, missing WhatsApp/proof in hero, phone action bar — and, if the score is below a threshold, asks the model
   once to fix the listed issues (one retry, budgeted).
6. **Copy rules**: require at least one specific fact from CLINIC DATA in the hero (district, years, rating, doctor
   name, installments flag); keep the existing ban on invented numbers and medical promises; add a ban on
   «رقم ١ في مصر» / «الأفضل» style claims.
7. **Restyle prompt** (`aiSystemRestyle`): same vocabulary; "make it more premium" maps to known moves (switch services to
   `list_ruled`, add `rule`s, raise `pad`, reduce colours) rather than "add gradient and shadow".
8. **Evaluation set**: 20 fixed prompts (Arabic, 5 verticals × hero/page/landing/restyle) rendered to PNG in CI-like
   runs; lint score and screenshot diff tracked per prompt change.

### Phase 5 — Editor UX for the new language

- Theme picker: five cards showing the clinic's own home page rendered in each pack (live, using its data), then brand
  colour (with the contrast clamp preview), then numerals setting. Old palettes/fonts move to «تخصيص متقدم».
- Image slots show the art plate and a «حط صورة حقيقية» chip; the media panel gets the photo shot list (art-direction
  § 3.1) and, optionally, an Unsplash/Pexels API search (interiors/objects only, hotlinked + attributed) — gated on the
  licence decision (§ 5, decision 3).
- Style panel exposes the new enum keys (`ar`, `mask`, `treat`, `pad`, `rule`, `ff`, `nums`) in plain Arabic.

### Phase 6 — Cleanup

Delete after one release with both systems: cartoon samples and fake insurer logos; `glass glow dots grid split`
classes from the editor palette (renderer keeps them for old trees until a migration rewrites them); `PALETTES`
presets as defaults (kept as legacy); `STYLE_CSS.classic` soft alternate sections for pack-based sites; the 50 legacy
library designs; `FAMILIES` / `FAMILY_OF` and their test in `test/phase_c.test.ts` (replaced by a per-pack count test).

---

## 2. Size budget (published page)

| Item | Budget | How |
| --- | --- | --- |
| Fonts | ≤ 150 KB per page, ≤ 2 files preloaded | subset + variable files; Latin loaded only if Latin text exists |
| CSS | ≤ 35 KB min+gzip | pack CSS only for the chosen pack |
| JS | ≤ 12 KB gzip (ui bundle) | snap arrows, slider, motion observer, booking |
| Icons | inline, ≤ 15 KB total | only used icons |
| Hero image | ≤ 180 KB AVIF at 1440, ≤ 90 KB at 390 | existing size variants + `fetchpriority=high` |
| First load (phone) | ≤ 1.5 MB | measured in the screenshot run |

---

## 3. Acceptance criteria (checkable from screenshots and the design lint)

### 3.1 Per page (every template × pack, desktop 1440 and phone 390)

1. No section background is a two-colour gradient (photo overlays and art plates excepted). *(lint + visual)*
2. At most **one** section has centred headings. *(lint)*
3. No grid of ≥ 3 cards whose only content is icon + title + ≤ 2 lines. *(lint)*
4. H1 ≤ 8 words, rendered ≥ 2.5× body size on desktop and ≥ 2.1× on phone. *(lint + computed style)*
5. Hero shows, without scrolling at 1440 × 900 **and** 390 × 844: H1, primary CTA, WhatsApp or call, one proof item.
   *(screenshot of the first screen)*
6. Phone: a fixed action bar with WhatsApp is visible on every page; it never covers the primary form submit.
7. Two consecutive sections never share the same composition key. *(lint)*
8. Every empty image slot shows an art plate, never a cartoon sample; no `/_lib/samples/` path left in new templates. *(test)*
9. Headings use the pack's display face; body the text face; prices/stats the numeral face with tabular numerals. *(computed style)*
10. Contrast: body ≥ 4.5:1, large text ≥ 3:1, buttons ≥ 4.5:1 in all packs × 8 sample brand colours. *(test)*
11. Page weight on phone ≤ 1.5 MB, fonts ≤ 150 KB, CLS < 0.05 with fonts swapping. *(Playwright metrics)*
12. RTL: no left/right physical properties in pack CSS; English pages mirror correctly. *(grep + screenshot)*
13. `prefers-reduced-motion`: no transforms/animations run. *(emulated screenshot run)*

### 3.2 Side-by-side review

Render the three reference compositions from `art-direction.md` § 6 (dental home: hero + services + doctors) with the
real renderer in atelier, clinical and noir, and place each next to the matching hand-made mockup PNG
(`/tmp/…/design-research/mock/out/*`). Pass = a reviewer cannot tell which is the mockup at thumbnail size, and the
`design:design-critique` skill (below) reports no "generic/template" finding.

### 3.3 Library and templates

- 5 packs × ≥ 12 designs + 8 shared; 5 packs × 6 page templates (≥ 30); thumbnails exist for every design × pack at
  desktop and phone; the picker filters by pack.
- AI eval set: median lint score ≥ the hand-made templates' minimum; zero gradient fills; zero cartoon samples.

---

## 4. Packages and tools to add

| Package / tool | Use | Licence | Size (published) | Verdict |
| --- | --- | --- | --- | --- |
| `@fontsource-variable/readex-pro` 5.3.0 | clinical display | OFL-1.1 | Arabic 23 KB + Latin 31 KB (variable) | **add** |
| `@fontsource-variable/alexandria` 5.3.0 | bold / noir display | OFL-1.1 | Arabic 31 KB + Latin 30 KB | **add** |
| `@fontsource-variable/noto-naskh-arabic` 5.3.0 | atelier display | OFL-1.1 | Arabic 94 KB (subset → ≈ 40–50 KB) | **add, subset** |
| `@fontsource-variable/baloo-bhaijaan-2` 5.3.0 | warm display | OFL-1.1 | 38 KB | **add** |
| `@fontsource-variable/rubik` 5.3.0 | warm body | OFL-1.1 | Arabic 32 KB | **add** |
| `@fontsource/ibm-plex-sans-arabic` 5.3.0 (300/500/600) | body everywhere | OFL-1.1 | 43–46 KB per weight | **extend** (already 400/700) |
| `@fontsource-variable/fraunces` 5.3.0 | atelier Latin + numerals | OFL-1.1 | 37 KB | **add** |
| `@fontsource/instrument-serif` 5.3.0 | noir numerals | OFL-1.1 | 21 KB | **add** |
| `@fontsource-variable/el-messiri`, `vazirmatn`, `noto-kufi-arabic` | owner overrides | OFL-1.1 | 22 / 46 / 124 KB | optional |
| `@phosphor-icons/core` 2.1.1 | icon set, 6 weights | MIT | build-time only; ≈ 0.4–1 KB per used icon | **add** (dev dependency) |
| `subset-font` 2.10.0 | Arabic/Latin font subsetting at build | BSD-3-Clause | build-time | **add** (dev) |
| `sharp` 0.35 | AVIF/WebP size variants, art-plate rasterising for OG images | Apache-2.0 | server/build | add if the Worker pipeline does not already cover it |
| `thumbhash` 0.1.1 | 25-byte image placeholders (blur-up) | MIT | ≈ 1 KB decoder | **add** |
| `embla-carousel` 8.6 | carousel | MIT | 7.2 KB gzip | **not needed** (CSS scroll-snap + 1 KB script) |
| `img-comparison-slider` 8.0 | before/after web component | MIT | ≈ 4–5 KB gzip | not needed (range input, ≈ 1 KB) |
| `motion` 14 | animation | MIT | large | **no** (CSS + one IntersectionObserver) |
| Playwright (pre-installed) | screenshots, thumbnails, acceptance runs | Apache-2.0 | dev | **use** (`test/browser/`) |

No icon fonts, no Google Fonts CDN, no slider frameworks: the static output stays framework-free.

---

## 5. Skills and MCP tools for the implementation agent

| Tool | Worth it? | How to use it here |
| --- | --- | --- |
| `design:design-system` | **yes** | Phase 1: turn art-direction § 2 into the token table and audit `css.ts`/`css2.ts` for hard-coded values, naming drift and leftover tokens after the mapping. |
| `design:design-critique` | **yes** | After every phase: critique the PNGs of each template × pack (desktop + phone) against the ten principles; paste the mockup PNGs as the reference. Use it as the reviewer for acceptance § 3.2. |
| `design:accessibility-review` | **yes** | Phase 2 widgets (forms, booking slots, slider, accordion, action bar, contrast per pack × brand colour). |
| `ui-ux-behaves:ui-ux-form` / `ui-ux-date` / `ui-ux-passive` | **yes** | Booking `slot_picker`, `short_lead`, success/error states, date chips, loading. |
| `ui-ux-behaves:review` / `copy-check` | yes | Review the rendered pages and the Arabic microcopy (stuttering labels like «احجز / احجز موعد / احجز الآن» on one screen). |
| `ui-ux-behaves:walkthrough` | useful | The owner's flow "choose pack → brand colour → add doctor photo" in the editor (Phase 5). |
| `artifact-design` | useful | Publishing an internal before/after gallery of the packs for the owner's sign-off. |
| `dataviz` | no | No charts in clinic sites. |
| **Figma MCP** | optional | Push the tokens as Figma variables and the six heroes as components for the owner/designer to tweak (`create_new_file`, `use_figma` after loading `/figma-use`); pull back tweaked values. Only worth it if a human designer will iterate in Figma; the HTML mockups already serve review. |
| **Playwright** | **yes** | The evidence and acceptance harness: reuse `/tmp/…/design-research/scripts/capture.js` (site facts) and `mock.js` (render HTML → PNG desktop/phone) patterns in `sites/test/browser/`. |
| Meta Ads MCP (`ads_library_search`) | occasionally | Refresh what EG clinics advertise before authoring landing recipes (read-only). |

---

## 6. Decisions the owner should make

1. **Which packs first?** Proposed: atelier + clinical + bold in the first release (covers premium single-doctor,
   multi-branch centres, and ad landings); noir and warm next.
2. **Default numerals**: Western digits (300, 12,500 — what Vezeeta and most clinics use) or Arabic-Indic (٣٠٠)?
3. **Stock photos**: none bundled (generated art plates only, proposed) — or add an in-editor Unsplash/Pexels **API**
   search for interiors/objects with attribution (needs API keys and production approval), never people?
4. **Retire the 50 current library designs** after one release (proposed), or keep them as a "classic" pack?
5. **AI guardrails strength**: hard-refuse deprecated styles (gradients, glows, centred stacks) in AI output and in the
   editor for new sites (proposed), or allow them for owners who explicitly pick them in advanced mode?
