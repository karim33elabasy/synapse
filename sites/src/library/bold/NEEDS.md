# Bold (جريء): what the library needs from outside `library/bold/`

## FIX ROUND 2 (design-director critique, 2026-12-03) — what the library needs from core

Written by the library fix-round agent. Shared items S1–S10 are identical in all five `NEEDS.md`; theme items follow.
Status column is for the core agent (`open` / `done → CORE-NOTES §…` / `won't — reason`). The library is written so that
it degrades safely if an item is not done (it simply leaves the claim out instead of faking it).

| # | Need | Why (critique) | Status |
|---|---|---|---|
| S1 | **Generic `example: true` on any node** (element, list item, stat item, offer, testimonial, payer, eyebrow `tag`, callout): kept in editor/preview with a «مثال» ribbon, **dropped by `render()` on publish**; a row/column/section whose content all dropped collapses. | P0-3/4/5, lever #1 | done → CORE-NOTES §1 (used: `ex()` / auto-marking) |
| S2 | **`hint` (I18n) on any node** — editor-only authoring note, never in `render()` output. Replaces «اكتب سعر عيادتك قبل النشر», «ضع صور حالاتك هنا». | P0-5 | done → §1 (used: `hint()`) |
| S3 | **`requires: string[]` on any node** — render only when the clinic data has it: `offer` (owner offer with `until`), `payments` (clinic payment methods), `instalments` (≥1 service with instalments), `rating`, `reviews` (≥1 consented testimonial), `cases` (≥1 consented before/after pair), `insurers`, `portrait` (a doctor photo), `doctors:2` (≥2 doctors), `hours`. | P0-4, P0-6, P1-12 | done → §1 (keys used: `instalments`, `insurers`, `doctors2`) |
| S4 | **Vertical variants of copy and photos** — I18n may carry `v: { dental, derma, pediatrics, general, physio, polyclinic }` (each `{ar,en}`), and an image may carry `byVertical: { <vertical>: Stock }`; the clinic's vertical picks one, the neutral base is the default. Library writes neutral base copy everywhere. | P0-3 vertical | done → §1 (`v` text maps + `by_vertical`; used via `clinical/_vert.ts`) |
| S5 | **Hero portrait slot** — image prop `source: "doctor"` (first doctor with a portrait, else the given stock / plate) so a hero can lead with the clinic's own doctor. | P1-3 | **open** — library still uses stock / plate in hero photo slots |
| S6 | **services widget**: the `installments` line only on services flagged with instalments; hide the category when it is «عام»/default or shared by all; Clinical bento **without icon tiles** (`icons: false`); a **Warm `menu` variant** (horizontal rows: name, one line, big price, optional age/duration, soft colour band, no icons). | P0-4, P1-7, P2-4 | partly: `icons:false` ✔, category hide ✔, instalments gate ✔; Warm `menu` variant **open** (library: `list_ruled` on a surface board) |
| S7 | **offer widget honesty**: sticker / «لفترة محدودة» / countdown only with an owner `until`; `installments` only when the clinic has instalments; with `example` prices it is preview-only (S1). | P0-4 | partly: typed price → example ✔; sticker / `until` without an owner date **open** |
| S8 | **Payments / insurers from data**: `insurance` variant `payments` reads clinic payment methods; `source: "insurers"` reads proof; empty → nothing. | P0-4 | done → §1 (`payments()` with no items, `source: "insurers"`) |
| S9 | **Empty states in widgets**: testimonials with 0 consented → one-line Google strip or nothing; before_after with 0 pairs → nothing on publish; doctors without portraits → text card (no letter plates side by side). | P0-6, P1-1, P1-12 | done → §2 |
| S10 | **`people: true` stock** must be allowed in image/background slots (with the editor's person-photo warning) but refused in doctor / testimonial / before-after slots. | product policy | unknown — not in CORE-NOTES |

### Theme-specific (fix round 2)

| # | Need | Why (critique) | Status |
|---|---|---|---|
| S11 | Doctor spotlight / doctor hero: the library removed every invented `quote`, `signature` («Consultant») and `creds` list; please treat a typed `quote` as an example (badged, dropped on publish) and fill the card from the doctor's own `bio` / credentials (already done for `bio`). | P1-2, P0-5 | open |
| B1 | A `requires` key for consented before/after pairs (e.g. `ba_pairs`) so `bold_hero_ba` (an H1 hero, never collapses) can require them; today its copy would promise cases the clinic has not added. | P0-6 | open |
| B2 | Offer `sticker` («عرض») and countdown only with the owner's own `until` (S7). | P0-4 | open |
| B3 | Services `bento` at 390: two 50 % tiles wrap long names to four lines («ليزر إزالة الشعر — الرجلين كاملة»); one column under ~420 px, or a smaller h3 in tiles. | P1 phone | open |

---


This folder only adds designs and templates. These items need files the Bold author may not edit.
Each one names the primitive or file, why it is needed, and which design shows the problem.

## 1. Integrator switch (needed before the new designs ship)

- `DESIGNS` and `home` in `index.ts` are unchanged, so the SQL seed test stays in sync.
- The new library is exported next to them:
  - `NEXT_DESIGNS`: 22 designs, including the three existing ones.
  - `NEXT_HOME`: the Bold home.
  - `LANDINGS`: 6 ad landings and a thank-you page.
- To ship them:
  1. Set `DESIGNS = NEXT_DESIGNS` and `home = NEXT_HOME`.
  2. Add `LANDINGS` to `PAGE_TEMPLATES`. The `phase_c` test expects 5 landings today, so update its count.
  3. Merge `bold/photos.json` (5 photos) into `starter-photos.json` and `PHOTO_ALT`. Until then `_kit.ts` resolves them locally. After the merge, `_kit.photo()` falls through to the shared `photo()` on its own.
  4. Regenerate the seed: `deno run --allow-read build_sql.ts design`.
- The landings use `page.chrome: "minimal"`, so there is no menu and the site footer is kept.
  - `bold_header_landing` and `bold_footer_offer` stay in the library for sites that turn chrome off.

## 2. Theme and CSS (`themes/bold.ts`, `css3.ts`)

1. **Eyebrow on dark sections.**
   - Problem: `.th-bold .eb` is ink on bg, so on `sf-dark` it renders as white on white.
   - Workaround: dark sections use a plain bold `label()` from `_kit.ts`.
   - Fix: add `.th-bold .sf-dark .eb{background:var(--bg);color:var(--ink)}` or invert it.
   - Designs: `bold_hero_doctor`, `bold_trust_band`, `bold_trust_ba_band`, `bold_cta_price_strip`.
2. **In-flow offer sticker width.**
   - Problem: the sticker stretches to the full card width as a yellow bar when it sits in flow instead of on a photo.
   - Fix: it should be `width:max-content`.
   - Seen in: the existing `bold_hero_offer` and `bold_home`.
   - Workaround in `bold_offer_packages`: one eyebrow per package.
3. **WhatsApp handoff chips have a double border.**
   - Problem: `.sv-chips li a, .sv-chips li span` gives both the link and the span inside it a border.
   - Fix: target `li > a, li > span`.
   - Designs: `bold_contact_whatsapp` and every landing's contact section.
4. **Doctors `row` variant with one doctor on phone.**
   - Problem: the card keeps its carousel width (about 30%), so «د. أحمد المجد» wraps one word per line.
   - Fix: a single card should span the full width.
   - Design: `bold_doctors_rows` with thin data.
5. **The WhatsApp button has no filled variant.**
   - Today, primary on `@whatsapp` becomes `btn-wa`, an outline button with a green icon.
   - Ad landings want a filled WhatsApp primary, for example `variant: "wa"` with a WhatsApp-green fill that passes AA with white text.

## 3. Widgets (`widgets3.ts`, `catalog.ts`)

1. **Stripe plate numeral.**
   - Problem: the plate shows at most 4 characters, so 16000 renders as "1600".
   - Fix: allow 5–6 digits, or drop the numeral.
   - Workaround: `bold_offer_instalments` uses a photo instead.
2. **Image `letter` max length is 2.**
   - Problem: «قبل» and «بعد» are 3 letters.
   - Workaround: the before/after labels sit above the plates as eyebrows.
   - Fix: a `before_after` placeholder state (two plates, قبل / بعد, the consent line) for when no `/media/` pair exists yet. Then `bold_trust_ba_pairs`, `bold_trust_ba_band` and `bold_hero_ba` could use the real widget from the start instead of image plates.
3. **Testimonials placeholders.**
   - The templates ship 3 items with `consented:false`, so nothing invented is published.
   - The editor should show these as "write a real review here" slots. The published page skips them.
   - Design: `bold_trust_reviews_numbers`.
4. **`faq.title` is plain text.**
   - `{accent:}` markup inside it renders literally. The FAQs now use plain titles.
   - Either support accent there or document that it is plain.
5. **`offer.example` flag.**
   - Every template price is an example, marked by visible fine print (`EXAMPLE_NOTE`).
   - Better: an `example: true` prop that the publish checklist blocks on until the owner edits the price.
6. **Payment methods label.**
   - `insurance` with `inline` is labelled «بنتعامل مع:».
   - That works for valU / InstaPay / فيزا / كاش, but a `label` prop (for example «طرق الدفع:») would read better.
   - Designs: `bold_offer_price_table`, `bold_trust_band`.
7. **Per-page dock.**
   - The phone dock (call / WhatsApp / book) is site-wide.
   - Ad landings would convert better with the offer in the dock, for example «1,800 ج.م — احجز». That needs `page.dock_label` or `page.dock_offer`.
8. **Offer snap row on phone.**
   - `bold_offer_packages` stacks its 3 packages on phone, which makes them long.
   - Fix: a `row` style `snap: true`, a horizontal scroll-snap on phone.
9. **Offer card with a photo on desktop.**
   - Problem: at 1440px, a card with `stock` lays the photo beside the price. The oversized price («16,000») runs under the photo, and the sticker covers the title.
   - Workaround: `bold_offer_instalments` now puts the photo above the card, not inside it.
   - Fix: stack photo, then text, when the card is narrower than about 720px, or clamp the price size to the text column.
10. **Header in minimal chrome.**
   - Problem: the hamburger still shows with `chrome:"minimal"` and `menu:"none"`, and it opens an empty or utility menu.
   - Fix: hide it when there are no links.
   - Seen on every landing at 390px.

## 4. Thin data

- Stat bands (`proof`, `statBand`) show «1 الأطباء» when a clinic has one doctor and one branch.
- The widget should drop a stat whose value is 1, or less than 2, or say «طبيب واحد متخصص».
- Designs: `bold_hero_ba`, `bold_trust_band`, `bold_trust_reviews_numbers`.

## 5. Tablet and tap targets (checked at 360, 390, 768, 1024 and 1440)

There is no horizontal scroll at any width. The sticky phone dock (68px, ≤1023px) does not cover the last content at the page end.
These remain, and each needs a core change:

1. **Small buttons are 42px tall.**
   - `.btn-sm` is 42px, under the 44px touch minimum.
   - Seen in the doctor-card «احجز» (61×42), branch «واتساب» / «الاتجاهات», and the header «احجز موعد».
   - Fix: `min-height:44px` on `.btn-sm` for touch (`@media (pointer:coarse)`).
2. **Branch hours toggle is 22px tall.**
   - The `<summary>` «المواعيد» in the branches widget is a 22px-tall tap target.
   - Fix: pad it to 44px.
3. **Header phone link is 26px tall.**
   - `.top-tel` in the desktop header is 26px tall at 1024px, a touch laptop.
4. **Tablet columns.**
   - Uneven layouts (`7-5`, `5-7`, `8-4`, `4-8`) stack at ≤820px. That is right at 768.
   - The Bold photos in stacked heroes get a tablet crop through `_kit.photo({ tabletAr })`: 16:9 or 21:9 instead of 1:1 or 4:5.
   - The doctors widget (spotlight) has no tablet crop. At 768, its portrait or plate is a 4:5 card the width of the column.
   - Fix: give the image of a `doctors` spotlight a tablet aspect, or a `max-height:70vh`.
   - Designs: `bold_hero_doctor`, `bold_doctors_spotlight`.
5. **`1-1-1` rows at 768.**
   - At 768, `1-1-1` rows show 2 + 1, which leaves an orphan card.
   - `bold_offer_packages` keeps its 3 across on tablet with `stack:false`.
   - Fix: a core option, `cols` on tablet = 3, would be cleaner.

## Integrator status (2026-12-03)

Done: photos merged into `starter-photos.json` (alt texts, downloads fired once); seed regenerated
(`20270503010100_design_library_seed.sql`); `TEMPLATES` / `LANDINGS` wired into `THEME_TEMPLATES` / `PAGE_TEMPLATES`;
«use this template» creates every page with its menu; `whatsapp_fill`, `steps` (`stepsOf`), `{doctor}`, testimonials
`single`, insurance `label` / `payments` used where designs worked around them; `example: true` on typed prices, quotes and
payers with a pre-publish warning; offer pill (eyebrow `tag`); calm before / after frames (editor only); no menu button
in minimal chrome; 5-digit price plates; 44 px targets at every width; letter plates composed per theme.
Not done (needs a primitive or a decision): Noir `surface: "spot"` light (glow is forbidden — needs a token rule),
Noir centred-wordmark overlay header, Bold per-page dock offer and phone offer snap row, Warm child-safe photo filter,
Warm RTL `reverse` row flag, phone-only hiding of a photo in a sticky intro, an accent word in FAQ titles. Kits still read
their own `photos.json` copies (works; optional cleanup).
