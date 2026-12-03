# Spec 026 · Art direction: a design language for clinic sites

**Status**: accepted and implemented as the foundation (2026-12-03; owner decisions: five themes, Clinical default, Western digits default with a per-site switch, old library and templates retired, AI hard-blocked from gradients / glows / centred-everything, art plates for empty slots, Unsplash starter photos via the API). Built on `research.md`. Implementation in `redesign-plan.md`.
**Constraint**: the builder has no free CSS for owners and the AI. Everything below is a **token, a named theme, a
fixed class, or a widget variant** that the renderer (`sites/src`) compiles. Owners choose; they never type CSS.

**See it first**: three hand-built mockups of a dental home page (hero + services + doctors, Arabic, RTL) in three of the
themes — `/tmp/claude-0/-home-user/89523e0c-46cd-54ac-b1b8-8854f39ec028/scratchpad/design-research/mockups-sheet.jpg`,
side by side with today's output in `…/design-research/compare-current-vs-proposed.jpg`; sources in `…/design-research/mock/src/`
(`atelier.html`, `clinical.html`, `noir.html`), renders in `…/mock/out/` (desktop 1440 and phone 390, full page and first screen).

---

## 1. Principles (the ten rules every theme, design and AI answer obeys)

1. **Say one specific thing per screen, big.** H1 ≤ 8 words, display size, one accent word. The first screen always
   carries: what (service), who (doctor / clinic), where (district), how to act (WhatsApp / call / book), one proof
   (rating, years, installments). Nothing else.
2. **Neutral surfaces, one accent.** Backgrounds are tinted neutrals derived from the brand hue at very low chroma. The
   brand colour is used for: primary button, one word per heading at most, links, focus ring, small rules. Never for a
   section fill on more than one section per page; never as a two-colour gradient hero.
3. **Start-aligned by default.** Centring is allowed for one statement band per page and inside small components
   (stat, chip). Section headers are *split*: title at the start, intro/CTA at the end.
4. **Lines before boxes.** Group with 1 px hairlines, numbers and whitespace first; use a card only when the content is
   a thing you can tap (doctor, offer, branch, treatment with a photo).
5. **Real photography or honest abstraction.** A photo slot shows the clinic's photo, graded by the theme. With no
   photo, the slot shows an **art plate** (generated from the brand colour: arches, rings, grid, grain, a big Arabic
   letter or numeral) — never a cartoon, never a stock person posing as staff.
6. **Asymmetry and one overlap per section at most.** 7/5 or 5/7 splits, an image that bleeds to the edge, a small card
   overlapping an image corner. Never three overlaps fighting.
7. **Rhythm changes.** Alternate dense and airy sections (§ 3.3). Two consecutive sections never share the same
   composition (e.g. two 3-column card grids).
8. **Egyptian conversion is designed, not bolted on.** WhatsApp, hotline, prices, installments, branches and the
   doctor's name are first-class components with premium styling, present on phone at all times via the action bar.
9. **Motion is quiet.** Fade/rise 12 px once on entry, 400 ms, stagger 60 ms; no parallax, no counters that start at 0
   for more than 800 ms, nothing that blanks content until scroll. `prefers-reduced-motion` → no motion at all.
10. **Light and fast.** ≤ 2 font files above the fold (subset WOFF2), ≤ 150 KB fonts per page, images AVIF/WebP with
    `srcset`, first load ≤ 1.5 MB on phone, LCP image preloaded, no layout shift from fonts (`size-adjust` fallbacks).

---

## 2. Themes

Five named themes. A theme is a **bundle of tokens** (fonts, scale, colour roles, radius, elevation, borders, image
treatment, icon weight, motion, composition defaults) plus the clinic's brand colour. The owner picks a theme in the
editor (thumbnail of the same page in each), then the brand colour; designs in the library are authored per theme.
Arabic names are the ones shown to owners.

| Key | Owner name | For | One line |
| --- | --- | --- | --- |
| `atelier` | «أتيليه — راقي وهادي» | cosmetic dentistry, derma, plastic, single-doctor premium | Editorial: ivory paper, Naskh display headings, hairline lists, arched photos, numbers in a serif. |
| `clinical` | «عيادة — نظيف وواضح» | multi-specialty centres, chains, hospitals, IVF, eye, physio | Systematic: white + cool neutrals, Readex headings, booking widget first, bento services, doctor cards with next slot. |
| `warm` | «دافي — عائلي» | pediatrics, family dentistry, physio, nutrition | Soft cream, rounded geometric headings, sage/terracotta accents, big radius, hand-drawn underline — friendly without cartoons. |
| `bold` | «جريء — عروض وإعلانات» | ad landing pages, laser/whitening offers, hair transplant | High contrast black/white + one saturated accent, oversized prices, sticker badges, before/after first. |
| `noir` | «نوار — فخم» | luxury dental/derma, Hollywood smile, hair & plastic | Near-black, champagne accent, Alexandria thin/bold contrast, cinematic monochrome photos with grain. |

### 2.1 Fonts (all SIL OFL 1.1, verified on npm `@fontsource*` 5.3.0, self-hosted from `/_fonts/`)

| Theme | Arabic display (headings) | Arabic text (body, UI) | Latin display | Latin text | Numerals |
| --- | --- | --- | --- | --- | --- |
| atelier | **Noto Naskh Arabic** 500–700 (variable; Arabic subset 94 KB — subset to used glyphs ≈ 45 KB) | **IBM Plex Sans Arabic** 400 / 500 (43 KB each) | **Fraunces** (variable, 37 KB; italic for accents) | IBM Plex Sans Arabic's Latin | Fraunces lining, `tnum` |
| clinical | **Readex Pro** 500–600 (variable, Arabic 23 KB + Latin 31 KB) | IBM Plex Sans Arabic 400 / 500 | Readex Pro | Readex Pro / Plex | Readex `tnum` |
| warm | **Baloo Bhaijaan 2** 600–700 (variable, 38 KB) | **Rubik** 400 / 500 (variable, Arabic 32 KB) | Baloo Bhaijaan 2 | Rubik | Rubik |
| bold | **Alexandria** 700–900 (variable, Arabic 31 KB + Latin 30 KB) | IBM Plex Sans Arabic 400 / 600 | Alexandria | Plex Latin | Alexandria 800, `tnum` |
| noir | **Alexandria** 200 + 700 (thin/bold contrast in one variable file) | IBM Plex Sans Arabic 300 / 400 | Alexandria + **Instrument Serif** (21 KB) for numerals and small caps | Plex Latin | Instrument Serif |

Why these: the strongest Egyptian sites use a display face with character and a neutral body (research § 2.3);
Cairo / Tajawal / Almarai — today's builder fonts — are what the *average* Egyptian clinic uses (Cleopatra, Dent Pro,
Jasmin, Ashraf Sabry, Altibbi), so they read as default. They stay available as owner overrides, not theme defaults.
Noto Naskh gives the editorial, book-like voice no Egyptian clinic site has yet (verified in the Atelier mockup);
Readex Pro is compact, modern and very light in bytes; Alexandria is a contemporary Egyptian-designed geometric Kufi
with a usable 100–900 axis; Baloo Bhaijaan 2 is rounded and friendly but grown-up. Also checked (OFL): Noto Kufi
Arabic (good, but 124 KB variable), El Messiri (decorative, 22 KB — offered as "ornamental heading" override), Vazirmatn
(46 KB, neutral), Reem Kufi, Changa, Amiri (108 KB per weight — too heavy).

Font loading: `font-display: swap`, `unicode-range` split Arabic/Latin, preload only the display file used by the H1,
metric-compatible fallbacks (`size-adjust`, `ascent-override`) so the swap does not move the hero.

### 2.2 Type scale (desktop → phone; Arabic line-heights; px)

| Role | atelier | clinical | warm | bold | noir | Line-height (AR / Latin) | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `display` (H1) | 84 → 40, 600 | 60 → 34, 600 | 64 → 38, 700 | 88 → 44, 900 | 116 → 44, 200 + 700 | 1.22 / 1.05 | `text-wrap: balance`; one accent word (`{primary:…}` span) |
| `h2` | 50 → 30, 600 | 40 → 28, 600 | 44 → 28, 700 | 56 → 32, 800 | 60 → 32, 300 + 700 | 1.3 / 1.1 | max 22 ch |
| `h3` | 26 → 22, 600 | 19 → 17, 600 | 22 → 19, 600 | 24 → 20, 800 | 30 → 24, 600 | 1.4 | |
| `lead` | 19 → 17, 400 | 18 → 16 | 19 → 17 | 20 → 17, 500 | 19 → 16, 300 | 1.75 | max 32 em |
| `body` | 17 → 16 | 16 | 17 → 16 | 16 | 16 | 1.75 / 1.6 | Arabic never below 15 px |
| `small` | 14 → 13 | 13 | 14 | 13 | 14 | 1.6 | |
| `label` / eyebrow | 14 + leading rule (no pill) | 13 / 600 brand colour | 14 / 600 | 13 / 800 uppercase Latin | 15 Instrument Serif, tracking .2em | | Arabic eyebrows never letter-spaced |
| `num` (stats, prices) | Fraunces 30–64 | Readex 600 22–56 | Rubik 600 | Alexandria 900 40–96 | Instrument Serif 48–72 | 1 | `font-variant-numeric: tabular-nums lining-nums` |

Numerals: one system per site (owner setting «أرقام عربية ٣٠٠ / أرقام 300»; default Western digits for prices and
phones, which Egyptian clinics and Vezeeta use). Phone numbers always `dir="ltr"`.

### 2.3 Spacing, grid, rhythm

- Base unit 8. Container 1240 (clinical) / 1280 (atelier, warm, bold) / 1320 (noir). Gutter `clamp(16px, 4vw, 64px)`;
  **16 px minimum on phone**.
- 12-column grid; preferred splits 7/5, 5/7, 8/4, 6/6 (only for comparisons), 4/4/4 only for tappable cards.
- Section padding tokens: `tight` 40/28, `normal` 96/64, `airy` 144/88, `bleed` 0 (photo bands). Default rhythm for a
  home page: hero (airy) → proof strip (tight) → services (normal) → statement or photo band (bleed/airy) → doctors
  (normal) → offer (normal) → testimonials (normal) → branches (normal) → CTA (airy) → footer.
- Section separators: none or a 1 px hairline (`line` colour). No wave/curve dividers.

### 2.4 Radius, elevation, borders

| Token | atelier | clinical | warm | bold | noir |
| --- | --- | --- | --- | --- | --- |
| `r-sm` (chips, inputs) | 999 / 12 | 12 | 16 | 8 | 999 / 14 |
| `r-md` (cards) | 20 | 18 | 28 | 12 | 26 |
| `r-lg` (images) | 28; arch `999 999 28 28` | 28 | 40; blob mask | 0–12 | 28 |
| button | pill | 12 | pill | 10 | pill |
| `line` | ink at 10 % | ink at 9 % | ink at 10 % | ink at 100 % (2 px rules) | ink at 12 % |
| elevation | only on floating cards: `0 30px 60px -30px rgb(40 30 20 / .35)` | card `0 1px 0 rgb(13 23 38/.04), 0 24px 48px -24px rgb(13 23 38/.28)` | soft `0 18px 40px -24px` warm | none (borders instead) | none; glow `radial-gradient` of accent at 28 % on one feature card |

Rule: at most **two** elevations on a page (floating card + action bar). Cards are bordered, not shadowed.

### 2.5 Colour roles and how brand colour is applied

Roles (CSS variables the renderer writes; owners edit only `brand`, optionally `accent`):

`bg` page · `surface` raised · `sunken` alternate section · `ink` text · `ink-2` secondary text · `muted` captions ·
`line` hairline · `line-2` input border · `brand` (clinic colour) · `brand-ink` text on brand · `brand-soft` 8 % tint
for chips · `accent` (theme's second colour, optional) · `wa` WhatsApp green `#1fa855` · `ok` / `err` · `price-old`.

Derivation (OKLCH, computed by `theme.ts`):

- Neutrals are the brand hue at chroma 0.006–0.014 (atelier warm-biased: hue shifted toward 70°; clinical cool-biased
  toward 250°). So a teal clinic gets a faintly teal grey, a burgundy clinic a faintly warm grey — tinted neutrals,
  not pastel fills.
- `brand` is clamped so `brand` on `bg` reaches 4.5:1 for button text; if not, the button uses `ink` and the brand
  becomes the accent word colour only.
- Per-theme defaults when the clinic has no colour: atelier `#1f4a43` pine + clay `#b4673e`; clinical `#1747c9` cobalt;
  warm `#3f7d6b` sage + terracotta `#d9774b`; bold `#e0234e` (or brand) on `#0d0d0d`/`#ffffff`; noir champagne
  `#d7b57a` on `#0f0e0d`.
- Gradients: allowed only as (a) photo overlays (directional, ink → transparent), (b) the art-plate mesh, (c) a radial
  glow on one card in noir. Never brand→accent linear fills on sections or buttons.

| Theme | bg | surface | ink | ink-2 | muted | line |
| --- | --- | --- | --- | --- | --- | --- |
| atelier | `#f6f2ec` | `#fffdf9` | `#1d1b18` | `#4a463f` | `#7b756b` | `#e3dcd0` |
| clinical | `#ffffff` (sunken `#f4f6f9`) | `#ffffff` | `#0d1726` | `#3b4658` | `#6b7587` | `#e4e8ee` |
| warm | `#fbf6ef` | `#ffffff` | `#2b2622` | `#55504a` | `#8a837a` | `#eee4d6` |
| bold | `#ffffff` / band `#0d0d0d` | `#f4f4f2` | `#0d0d0d` | `#333` | `#6b6b6b` | `#0d0d0d` |
| noir | `#0f0e0d` | `#1d1b19` | `#f3eee6` | `#c9c1b5` | `#8d857a` | `rgb(243 238 230 / .12)` |

### 2.6 Image treatment

| Theme | Aspect ratios | Mask / frame | Grade (CSS filter, applied by class) | Overlay | Texture |
| --- | --- | --- | --- | --- | --- |
| atelier | hero 4:5, side 3:2, doctor 4:5 | **arch** (top radius 999) or `r-lg` | `saturate(.78) sepia(.08)` "natural" | none; floating card over a corner | none |
| clinical | hero none (widget) or 16:10, doctor 1:1 small | `r-lg` | none (neutral) | none | faint grid on art plates |
| warm | 1:1, 4:3 | blob / large radius | `saturate(.9)` warm | none | paper grain 4 % |
| bold | 1:1 before/after, 9:16 reels, 16:9 | none or 12 | `contrast(1.05)` | duotone (ink + brand) for banners | none |
| noir | full-bleed hero, 4:5 portrait | `r-lg` | `grayscale(1) contrast(1.08) brightness(.8)` | directional ink gradient from the text side | film grain 14 % (`feTurbulence` SVG data URI, ~400 B) |

Rules: images have `object-fit: cover` and a focal point (`fx`/`fy`, already in the style model); faces never cropped
at the eyes; text never sits on a busy part of a photo without the theme overlay; `alt` always.

### 2.7 Iconography

**Phosphor Icons** (`@phosphor-icons/core` 2.1.1, **MIT**): six weights (thin, light, regular, bold, fill, duotone) from
one set, so each theme gets its own stroke — atelier/noir `light`, clinical `regular`, warm `duotone`, bold `bold` —
and the set includes the clinic glyphs we need (`tooth`, `whatsapp-logo`, `stethoscope`, `baby`, `syringe`, `first-aid`,
`calendar-check`, `map-pin`, `credit-card`, `seal-check`, `shield-check`, `translate`…). Build step inlines only the
used icons as SVG (≈ 0.4–1 KB each). Lucide (ISC) was considered: one weight only and no dental glyphs.
Icons are **never** placed in a tinted circle above a heading in a card grid (the #1 AI-template signal); they appear
inline with text, in list rows, in chips, and at 20–24 px in feature tiles.

### 2.8 Motion

- Entry: `opacity 0→1; translateY(12px→0)`, 400 ms `cubic-bezier(.2,.7,.2,1)`, once, triggered at 15 % visibility,
  stagger 60 ms for lists (max 6 items). Content is visible without JS (the class is added by JS only when supported).
- Hover: cards raise 2 px and darken border; arrow icons shift 3 px in reading direction (left in RTL).
- Hero image: optional 1.04 → 1 scale on load (noir, atelier). Carousels: CSS scroll-snap; no autoplay except the
  insurance logo marquee (pauses on hover/focus and under reduced motion).
- Counters: allowed only if they finish in ≤ 800 ms and render the final number without JS.
- `@media (prefers-reduced-motion: reduce)` → all of the above off.

### 2.9 Section composition rules (what the library designs must look like)

- Hero always has: H1 + lead + primary CTA + WhatsApp/call + one proof item; optionally a photo slot or widget.
- At most one centred section per page (usually the final CTA band).
- Card grids: only for doctors, offers, branches, treatments-with-photos. Service lists default to ruled rows or bento.
- Every section header is one of: *split* (title start, intro end), *stacked start* (eyebrow → title → lead), or
  *statement* (one big line, no eyebrow).
- Eyebrows: a short rule + text (atelier), brand-coloured label (clinical), numbered `01 — الخدمات` (atelier/noir). No
  pill badges as eyebrows.
- Prices typeset as numbers in the theme's numeral face with "يبدأ من" above, never inside a coloured circle.
- One photo band or statement band per page minimum (breaks the card rhythm).
- Phone: H1 and primary CTA inside the first 844 px; any 3+ card row becomes a horizontal snap carousel (78–84 % card
  width, next card peeking) or a 2-column compact grid; the action bar is on.

---

## 3. Photography strategy (killing the cartoon look)

### 3.1 Where real photos go (the clinic's own)

The editor asks for these slots during setup, with a short shot list (Arabic, with example images):

1. **Doctor portrait** per doctor — 4:5, waist-up, plain wall or the clinic, natural light, white coat or scrubs.
2. **Doctor at work** (1–2) — treating a patient (consent), hands and instruments, for hero/about.
3. **Reception / waiting area** — wide, 3:2, lights on, no clutter.
4. **Treatment room** — 3:2, the chair/device, for services and branches.
5. **Building / entrance** per branch — 16:9, for branch cards.
6. **Team photo** — 16:9.
7. **Before/after pairs** — same angle and light, consent stored.
8. **Short videos** — 15–40 s vertical doctor talks (YouTube/Instagram embeds).

The canvas marks every empty slot with a quiet «حط صورتك هنا — صورة حقيقية بتفرق» chip and the pre-publish check
lists them (the warning exists today for samples; extend it to art plates in photo-primary slots).

### 3.2 When the clinic has no photos yet: typographic and pattern-led compositions

Every photo slot has a **fallback art plate**, generated at render time as inline SVG/CSS from the brand colour and the
theme — not a stock photo, not an illustration of a person, tooth or bear. Variants:

| Plate | Look | Used for |
| --- | --- | --- |
| `arch` | concentric arches in hairline brand colour on the bg, one filled small arch | atelier hero / side image |
| `rings` | concentric circles + dot (seen in the Clinical mockup behind the booking widget) | clinical hero, contact |
| `grid` | 32 px hairline grid masked radially + mesh gradient of brand at 20–35 % | clinical, bold banners |
| `mono` | a single Arabic initial or numeral in the display face, 150–200 px, on a hatched neutral (see the third doctor card in the Atelier mockup) | doctor without a photo, service without a photo |
| `grain` | dark mesh of accent + film grain | noir hero without a photo |
| `stripe` | bold diagonal band + giant price numeral | bold offer banner without a photo |

Plates are deterministic (seeded by clinic id) so thumbnails and the live page agree. They weigh < 2 KB each, need no
upload, and read as *designed*, so a site with zero photos still looks premium (the Clinical mockup uses no photo at
all). Delete the cartoon samples (`smile`, `kids`, `doctor`, `physio`, `skin`, `before`, `after`, `before_after`,
`clinic_room`, `reception`, `hero_wide`, `certificate`) and the fake insurer logos from the library defaults.

### 3.3 Starter stock photos: what may legally be bundled

| Source | Licence summary (read 2026-12-03) | Bundle in the builder? |
| --- | --- | --- |
| **Unsplash** ([unsplash.com/license](https://unsplash.com/license)) | Free commercial use, no attribution required. **Not allowed**: selling without significant modification; "compiling images from Unsplash to replicate a similar or competing service". The Unsplash **API** guidelines additionally require hotlinking the returned image URLs, attribution of photographer + Unsplash, and triggering the download endpoint. Unsplash+ images are paid. | **Do not bundle a curated pack** in the product (a library of images offered to all clinics is close to the "compiling / competing service" restriction). Acceptable: an in-editor **Unsplash search through the official API** (hotlinked, attributed in the media panel, download event fired), filtered to interiors, objects, textures — not people. Needs an API key and production approval from Unsplash. |
| **Pexels** ([pexels.com/license](https://www.pexels.com/license/)) | Free use; **not allowed**: selling unaltered copies; redistributing on other stock/wallpaper platforms; showing identifiable people in a bad light; implying endorsement by people/brands in the image. | **Do not bundle** (redistribution inside a product that hands images to many customers is a grey zone; people images imply endorsement). Same API-search option as Unsplash (Pexels API, attribution). |
| Generated art plates (§ 3.2) | Ours. | **Yes — the default.** |
| AI-generated photos | Licence depends on the generator; *medical honesty* problem when they show people/clinics that do not exist. | Only abstract textures/objects, never people, never "our clinic". |
| Clinic's own photos | Theirs; consent for patients. | Always preferred; the onboarding shot list (§ 3.1). |

Medical honesty: a stock or generated face presented as a clinic's doctor or patient is misleading; Egyptian
professional rules on medical advertising should be checked with counsel before any "people" imagery is offered as a
default. The builder must never put a stock person in a doctor slot.

Mockups note: the three mockups use a few Unsplash photos (hotlinked/downloaded once for this internal evidence, not
redistributed) purely to show where the clinic's real photos go; the Clinical mockup shows the no-photo state.

---

## 4. Components (widgets) redesigned

Each spec: layout · states · phone · what makes it premium. "Theme variants" means the same widget reads the theme's
tokens; extra variants are explicit `variant` props the owner can choose.

### 4.1 Header / nav
- **Layout**: logo (wordmark in display face, optional Latin sub-name) at start; 4–6 links; end: phone (ltr, tnum) +
  WhatsApp (outline) + primary «احجز موعد». Optional **utility bar** above (clinical): districts · hours · language ·
  hotline. Variants: `bar` (solid), `overlay` (transparent over a photo hero, ink-to-transparent top gradient, becomes
  solid on scroll), `centered-logo` (atelier/noir, links split either side).
- **States**: active link = 1 px underline in ink; scrolled = 72 → 60 px with blur(12) and a hairline.
- **Phone**: logo + one CTA + menu; full-screen menu sheet with large links, branches and the hotline at the bottom.
- **Premium because**: few links, real type, the CTA is the only filled element.

### 4.2 Heroes (six)
1. **`hero_editorial`** (atelier) — 7/5 split: eyebrow rule + H1 + lead + CTA pair + proof row with hairline dividers;
   arched photo/plate with a floating «أقرب ميعاد متاح» card overlapping its corner; vertical Latin caption. Phone: image
   first (5:4, arch top), slot card overlapping its bottom, then H1.
2. **`hero_booking`** (clinical) — H1 + checks + insurers at start; **booking widget card** on an art plate at end
   (service, branch, day chips, time slots, confirm, WhatsApp alternative), rating chip overlapping. Phone: widget
   below the text, full width.
3. **`hero_cinematic`** (noir/bold) — full-bleed graded photo/video poster, directional gradient, offer chip, H1 in two
   weights, CTA pair, 4 stats on hairlines at the bottom. Phone: photo top 470 px fading into the bg, text below.
4. **`hero_doctor`** (single-doctor clinics, any theme) — doctor portrait 4:5 (or `mono` plate), name in display face,
   title + credentials list, quote, «احجز مع د. …» + WhatsApp. Phone: portrait first, credentials as chips.
5. **`hero_offer`** (bold, ads) — price as the headline («3 جلسات ليزر بـ 900 ج.م»), old price struck, % sticker,
   validity date, installments line, WhatsApp primary, 3-field form or button; before/after or treatment photo at end.
   Phone: price first, CTA in thumb zone, form below.
6. **`hero_statement`** (any) — one sentence, display size, max 3 lines, start-aligned on bg, with a proof row; no
   image. For text-only clinics and inner pages.

All heroes: H1 ≤ 8 words with one accent word; ≤ 2 buttons; one proof item visible without scrolling on phone.

### 4.3 Services
- Variants: **`list_ruled`** (atelier: number · name in display face · one line · "from" price · arrow circle; hairlines;
  sticky intro + side photo at start), **`bento`** (clinical: one dark feature tile with installments chips + 4–5 small
  tiles with inline icon, name, price), **`photo_cards`** (derma/noir: 3 tall cards 4:5 with numbered watermark, name,
  price, feature card glowing), **`chips`** (compact list of specialties for hospitals), **`tabs_by_concern`** («عندي
  …» concern chips → treatments, like Ever/Body).
- States: hover arrow shifts; price "on request" shows «اسأل عن السعر» link to WhatsApp with prefilled text.
- Phone: list rows stay rows (price under name); bento → 1 feature + 2-column compact; photo cards → snap carousel.
- Premium because: prices typeset as numbers, rules not boxes, one feature tile breaks the grid.

### 4.4 Doctors
- **Cards** (`grid`): 4:5 portrait (or `mono` plate), rating chip on the image, name (display), role, credentials line
  under a hairline; clinical variant is horizontal: 64 px avatar (photo or gradient monogram), meta row (★ rating ·
  years · branch), **next available slot** + «احجز».
- **Spotlight**: large portrait 5/7 split with a quote in display face, signature line in Latin italic, credentials as a
  ruled 2-column list.
- **Carousel**: scroll-snap row, 78 % cards on phone, arrows on desktop, «كل الأطباء (14)».
- States: no photo → `mono`; no rating → hide chip; on leave → «في إجازة لحد …» chip.
- Premium because: big real faces, names first, credentials specific.

### 4.5 Booking / request form
- Variants: **`slot_picker`** (service, branch, 5-day strip, slot chips, confirm; shows fee and "deducted if you start
  treatment"), **`short_lead`** (name, phone, service select; 3 fields max on landing pages), **`whatsapp_handoff`**
  (pick service → opens WhatsApp with a prefilled message; logs the intent).
- States: focus ring brand 2 px; error under the field in Arabic; success replaces the form with a confirmation card
  (what happens next, the hotline, add-to-calendar); disabled slots struck; loading on the button.
- Phone: full-width fields 52 px, numeric keyboard for phone (`inputmode=tel`, `+20` prefix), sticky submit.
- Premium because: it looks like a product (Vezeeta-grade), not a contact form.

### 4.6 Offers / pricing
- **Offer card**: photo or `stripe` plate · % sticker (rotated −4°, bold theme) · title · sessions/details · ~~old~~ and
  **new price** in numeral face · «أو 450 ج.م شهريًا» installments · validity «لحد 31 ديسمبر» · WhatsApp «احجز العرض».
- **Price table**: ruled rows (service · from · note), payment partners row (valU, Contact, banks, InstaPay as small
  wordmarks the clinic enables), «الأسعار تبدأ من وبتتحدد بعد الكشف» note.
- **Package compare**: 2–3 columns, one highlighted with a brand border (not a gradient), feature checks.
- Countdown only when the clinic sets an end date; renders the date without JS.

### 4.7 Testimonials
- Variants: **`google_strip`** (big rating number + stars + count + 3 short quotes with first name and treatment +
  "Google" source line), **`quote_large`** (one quote in display face, name, treatment, photo optional), **`video_reels`**
  (vertical 9:16 patient/doctor clips, lazy posters).
- Never avatars of stock people; initials or nothing.

### 4.8 Before / after
- Side-by-side pair (labels قبل / بعد as small chips on the images) or slider (range input, keyboard accessible, label
  of the treatment and sessions). 1:1 or 4:3 crops matched; consent note small under the grid. Phone: one pair per
  screen, swipe.

### 4.9 Stats / proof
- **Proof row** (in heroes): 3 items, number in numeral face + one-line label, hairline dividers.
- **Stat band**: 4 numbers on hairlines; noir uses Instrument Serif 64 px with a small accent suffix.
- Only real numbers from clinic data (doctors, branches, years since founding, Google rating) or owner-entered.

### 4.10 FAQ
- Split: title + WhatsApp «لسه عندك سؤال؟» at start; accordion at end with hairlines, `+` rotating to `×`. Max 8 items.
  `details/summary` (no JS), FAQ schema in JSON-LD.

### 4.11 Insurance / partners
- Grid of logos in neutral (grayscale 60 %, colour on hover) inside hairline cells, or a slow marquee; heading
  «بنتعامل مع 12 شركة تأمين»; "الكل" link to a list. Only logos the clinic uploads/approves.

### 4.12 Contact / map / branches
- **Branch cards**: district as title, address, «مفتوح دلوقتي حتى 10 م» status, phone (ltr), Google rating, buttons
  «الاتجاهات» and «واتساب الفرع»; optional photo 16:9.
- One map (consent-gated as today) for the selected branch; hours collapsed per branch.
- Phone: branch cards stacked, map below a «اعرض الخريطة» button.

### 4.13 CTA band
- Statement CTA: one line in display size + CTA pair, on `sunken` or the dark band; the only centred section allowed.
  Optional doctor avatar row («د. منى، د. كريم وفريقهم في انتظارك»).

### 4.14 Footer
- Dark (`ink` bg) or `sunken`: wordmark + one-line positioning; columns: services, branches (with phones), hours,
  social; legal line; SYNAPSE credit (existing). Large hotline. Phone: accordions for columns.

### 4.15 Sticky mobile action bar
- Always on for phone (< 820 px): 2–3 actions — `call` · `whatsapp` · `book` (primary, filled). Height 48 px buttons in a
  bar with blur, safe-area padding; hides while the on-page form is focused; noir uses a floating rounded bar inset 12 px.
- Desktop: no bar; the header carries the actions.

### 4.16 WhatsApp button
- Phone: part of the action bar (no separate floating bubble when the bar is on). Desktop: a 56 px floating green
  button at the inline-end bottom, label on hover «كلّمنا واتساب»; never stacked with a chat bot and a back-to-top.
- Every WhatsApp link carries a prefilled message built from the page/service («أهلاً، عايز أحجز تبييض بالليزر — من
  موقع العيادة») and fires the existing analytics event.

---

## 5. Landing-page recipes for ads

Built only from the components above; each is a page template per theme (bold and noir first).

### A. «عرض → واتساب» (Meta click-to-site for a price offer; matches what EG advertisers run)
1. Header `bar` minimal (logo + WhatsApp).
2. `hero_offer`: price headline, ~~old price~~, % sticker, validity date, installments line, WhatsApp primary + call;
   proof chip (4.9 ★ Google).
3. Before/after (2–3 pairs) or treatment photo band.
4. "إيه اللي في العرض" — ruled list of what's included + conditions in small text.
5. Doctor spotlight (short): photo, name, credentials, 1 line.
6. Testimonials `google_strip`.
7. FAQ (5: pain, sessions, results, payment, location).
8. Branch cards (only branches where the offer is valid).
9. CTA band «العرض لحد 31 ديسمبر — احجز مكانك» + action bar (WhatsApp primary).
Form: none (WhatsApp) or `short_lead` with 2 fields.

### B. «طلب سعر» (Google Search intent: «زراعة أسنان سعر», «تكلفة الحقن المجهري»)
1. `hero_statement` + `short_lead` form beside it (name, phone, service) — above the fold on phone.
2. Price table with "from" prices and installments partners.
3. Process steps (3–4) with durations.
4. Doctor cards (who will treat you) with credentials.
5. Proof: stats band + insurance grid.
6. FAQ focused on cost.
7. Branch cards + map.
8. Repeat form + action bar (call primary for search traffic).

### C. «استشارة مع الدكتور» (doctor-led: derma, IVF, plastic, hair)
1. `hero_doctor`: portrait, name, specialty, «احجز استشارة».
2. Video (doctor explains the treatment, 30–60 s).
3. Concerns → treatments (`tabs_by_concern`).
4. Before/after (where appropriate; not for IVF).
5. Process (consultation → plan → sessions → follow-up).
6. Testimonials `quote_large` + Google rating.
7. Credentials + media appearances (TV logos the doctor provides).
8. Booking `slot_picker` or `whatsapp_handoff` + action bar.

Shared landing rules: no main nav (logo only), one goal, primary CTA visible on every screen on phone (action bar),
UTM-aware prefilled WhatsApp text, pixel events on CTA taps (existing pixel module), page weight ≤ 1 MB.

---

## 6. How the three mockups map to this language

| Mockup | Theme | Shows |
| --- | --- | --- |
| `mock/out/atelier-*` | atelier | Naskh display H1 with one accent word, hairline proof row, arched photo + floating slot card, ruled services list with "from" prices, 4:5 doctor portraits incl. a `mono` plate for a doctor without a photo, phone action bar. |
| `mock/out/clinical-*` | clinical | Utility bar, booking widget on a `rings` art plate (no photo anywhere on the page), checks + insurers, dark bento feature tile with installments chips, doctor cards with next slot, WhatsApp floating button on phone. |
| `mock/out/noir-*` | noir | Monochrome cinematic hero with grain and directional gradient, offer chip, thin/bold Alexandria H1, Instrument Serif stats on hairlines, numbered treatment cards with one glowing feature, doctor spotlight with quote and credentials, floating action bar. |

What makes them "a class above" the current output, checkable on the PNGs: no brand gradient fill; ≤ 1 centred
section; no icon-in-circle cards; real type hierarchy (display ≥ 2.5× body); prices as typography; one overlap per
section; phone has an action bar and the H1 + CTA in the first screen.
