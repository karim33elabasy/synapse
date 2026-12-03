# Bold (جريء): what the library needs from outside `library/bold/`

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
9. **Header in minimal chrome.**
   - Problem: the hamburger still shows with `chrome:"minimal"` and `menu:"none"`, and it opens an empty or utility menu.
   - Fix: hide it when there are no links.
   - Seen on every landing at 390px.

## 4. Thin data

- Stat bands (`proof`, `statBand`) show «1 الأطباء» when a clinic has one doctor and one branch.
- The widget should drop a stat whose value is 1, or less than 2, or say «طبيب واحد متخصص».
- Designs: `bold_hero_ba`, `bold_trust_band`, `bold_trust_reviews_numbers`.
