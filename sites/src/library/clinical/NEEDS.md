# Clinical — needs from the integrator and the platform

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
| C1 | Booking card at 390: the fifth day chip and the third time-chip column are clipped at the card's end (seen on the derma fixture); the rating chip still overlaps the card's top label (P2-5). | P0-7, P2-5 | open |
| C2 | Doctor row cards without portraits still show a letter tile beside the name; the critique asks for no letter squares in Clinical (text card only, or a hairline initial). | P1-8 | open |
| C3 | Insurance `grid` variant: show the `label` prop as a small caption (the library passes «التأمين اللي بنتعامل معاه»). | P2-11 | open |

---


Written by the Clinical/Warm library agent. Each need names the exact primitive, why, and which design waits on it.
Everything here renders and validates today without these; they are the gap between the library and the mockups.

## Integration (blocking a fully green `deno test` once merged)

1. **Merge `clinical/photos.json` into `starter-photos.json`** and its `alt` into `PHOTO_ALT` (9 photos: `b3pjauNTbMw`,
   `oSvU6uLkXPI`, `EKPk2Z9G6CU`, `Wk1iiNtYAvE`, `L_2gVd8o8WY`, `iYI6enoUEZg`, `GYL--gnjtAE`, `Pk-KuizxQv8`,
   `0U1UsmQYTDw`). Then fire each `download_location` once (Unsplash guideline; not fired yet, `download_fired: false`,
   to spare the shared hourly quota). Until then `design.test.ts` › «every design's starter photo is in the reviewed
   manifest» fails for these ids. `_pics.ts › pic()/stockOf()/altOf()` read this file directly; after the merge they
   can be replaced by `photo()`.
2. **Regenerate the design-language SQL seed** (new designs, the multi-page `clinical_home`, the extra templates).
3. **Wire `TEMPLATES` into `THEME_TEMPLATES`** (`library/index.ts` takes only `home` today):
   `clinical_home` (general, 6 pages), `clinical_polyclinic` (general), `clinical_dental` (dental),
   `clinical_internal` (internal medicine). Each is a normal `ThemeTemplate` with a `vertical`.
4. **Wire `LANDINGS` into `PAGE_TEMPLATES`**: `p_clinical_dental_offer` (slug `dental-offer`) and
   `p_clinical_internal_visit` (slug `internal-medicine`), both `kind: "landing"`, `chrome: "minimal"`. The automatic
   `p_clinical_landing` (every design stacked) can stay or be replaced; the hero anchors are now unique per design so it
   validates.
5. **`clinical_home` carries six pages** (home, services, doctors, about, contact, privacy) and a custom header menu
   (`/services`, `/doctors`, `/about`, `/contact`). The «use this template» flow must create every page.

## Primitives that would lift the designs

6. **before_after: an honest empty state.** The widget renders nothing without `/media/` pairs, so
   `clinical_trust_before_after` carries a checklist (consent, same light, no retouching) in the widget column to stay
   whole. Wanted: a `plate` / «pairs coming soon» placeholder drawn by the widget itself, hidden on publish.
7. **An `example: true` flag** on offer prices, testimonials items and insurance payers, so the pre-publish check warns
   «these are example prices / quotes / payers — replace or remove». Today the copy says «الأسعار أمثلة» but nothing
   enforces replacement. Affects `clinical_offer_checkup`, `clinical_trust_reviews`, `clinical_stats_trust`, both landings.
8. **doctors `row`: real next free slot.** The «أقرب ميعاد» line falls back to a generic «احجز في دقيقة» because there is
   no slot data in the render context. Wanted: `next_slot` per doctor from the booking calendar (or hide the line).
   Affects `clinical_doctors_row`, `clinical_hero_doctor` (its callout).
9. **doctors `spotlight`:** the plate keeps a grey bottom gradient even with no signature, and at 390 px the quote card
   overlaps the plate's bottom edge. Wanted: no scrim without a signature; stack the quote below the plate on phone.
10. **Stats band in RTL:** numbers sit at the cell's end edge while labels sit at the start; wanted: number and label on
    the same edge (start). Affects `clinical_stats_trust`.
11. **insurance `grid`: an «example payers» default** that is never published as fact (see 7).
12. **A `steps` widget** (number, bold title, muted line, optional duration). The visit steps in
    `p_clinical_internal_visit` / `clinical_internal` and the dental «included» list use an ordered `list` +
    `hairline-list`, so each step is one sentence without a title/line hierarchy.
13. **`{doctor}` text token** (first doctor's name) so `clinical_hero_doctor`'s CTA can read «احجز مع د. …».

## Tablet (768 / 1024) — found in the owner's phone/tablet/desktop pass

14. **Two-column rows collapse at 820 px in core CSS** (`.l-7-5 … {grid-template-columns:1fr}`), so a 768 px tablet got
    a stretched phone column. Worked around in this folder: `_tab.ts › tablet2()` sets `tablet: { stack: false }` and
    `phone: { stack: true }` on every two-column row of the theme's designs, templates and landings. Better in core: move
    the collapse to the phone breakpoint (640 px) for 7-5 / 5-7 / 8-4 / 4-8 and give tablet a tighter column gap.
15. **Tap targets under 44 px inside widgets** (core CSS, measured at 360–1440): `.btn-sm` in doctors cards and branch
    cards (Clinical 38 px, Warm 42 px), the branch «المواعيد» `<summary>` (22–25 px) and the branch directions/map link
    (22–25 px). Wanted: `min-height: 44px` for `.btn-sm` and branch summaries on touch (`@media (pointer: coarse)`).
16. **doctors `grid` between 641 and 1023 px**: two columns of 4:5 plates make each card very tall at 768 (one card
    fills the screen). Wanted: three columns, or a 1:1 plate on tablet. Affects `clinical_doctors_row` less (rows), but the same on the spotlight plate.
17. **Phone action bar shows at 768 / 1024** (it is a ≤1023 px rule). On a tablet the header already carries the
    book / WhatsApp buttons, so the bar duplicates them; wanted: show it ≤639 px only (body bottom padding follows).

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
