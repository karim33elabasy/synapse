# Warm — needs from the integrator and the platform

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
| W1 | Hand-drawn underline: draw the squiggle as a background of the accent `<em>` itself (not an absolutely-placed pseudo-element), with heading `line-height` ≥ 1.35 so it never crosses the next line even when an owner puts the accent word mid-heading. The library now always puts `{accent:…}` on the last line. | P1-9 | open |
| W2 | `services` **`menu` variant** (S6) — today the price board is `list_ruled` inside a surface card with `r: "xl"`. | P1-7 | open |
| W3 | Item-level `vertical` on FAQ / list items (so one FAQ can mix neutral and vertical questions instead of `by_vertical` replacing the whole list). | P0-3 | open (nice to have) |
| W4 | Doctors text card (`.dr-text`) inside a 4/8 split: check the card grid at 1024 (two columns in 8/12). | P1-12 | open |

---


Written by the Clinical/Warm library agent. Each need names the exact primitive, why, and which design waits on it.
Everything here renders and validates today without these; they are the gap between the library and the mockups.

## Integration (blocking a fully green `deno test` once merged)

1. **Merge `warm/photos.json` into `starter-photos.json`** and its `alt` into `PHOTO_ALT` (12 photos: `eGe_StrCPo4`,
   `IZSiqU7CwEA`, `1BeIqdYh68w`, `BiFMiJR1o2E` (also in Atelier's file — dedupe), `plo9YNiyBho`, `3lyDYaYj3pQ`,
   `V2UzEUfMo2M`, `bTMTggEt5s4`, `m56-PAdMhM0`, `oaJaBFVMUQ4`, `p5MLLRApwFI`, `DLD5LvnFblU`). Two show a child's hand
   only (`people: true`, no face). Then fire each `download_location` once (`download_fired: false` today).
2. **Regenerate the design-language SQL seed.**
3. **Wire `TEMPLATES` into `THEME_TEMPLATES`**: `warm_home` (family medicine, 6 pages), `warm_pediatrics` (pediatrics),
   `warm_physio` (physio).
4. **Wire `LANDINGS` into `PAGE_TEMPLATES`**: `p_warm_pediatrics_visit` (slug `kids-visit`) and
   `p_warm_physio_assessment` (slug `physio-assessment`), `kind: "landing"`, `chrome: "minimal"`.
5. **`warm_home` carries six pages** with a custom header menu; the «use this template» flow must create every page.

## Primitives that would lift the designs

6. **testimonials `cards` in the Warm pack:** the `.ts-list` cards render as plain text blocks (no card surface, no
   quote mark, name not set apart). Wanted: the Warm card style (soft radius, sunken-on-plain or plain-on-sunken).
   Affects `warm_trust_reviews` and the physio reviews section.
7. **A `steps` widget** (number, title, muted line, duration). `warm_content_first_visit` and the physio programme use an
   ordered `list`, so each step is one sentence.
8. **An `example: true` flag** for offer prices, testimonials and insurance payers (pre-publish warning). Affects
   `warm_offer_followup`, `warm_trust_reviews`, `warm_stats_promises`, both landings.
9. **doctors `spotlight`:** grey scrim without a signature; quote overlaps the plate at 390 px (same as Clinical).
10. **Picture column side in RTL:** in `warm_hero_physio` the photo sits on the end side while `warm_hero_pediatric` puts
    it at the start; a `reverse` row flag that is honoured on desktop only would let a page alternate deliberately.
11. **A child-safe photo filter in «صور جاهزة»** (people → hands/objects only for pediatrics), so a clinic replacing a
    starter photo is not offered a child's face as a «patient».

## Tablet (768 / 1024) — found in the owner's phone/tablet/desktop pass

12. **Two-column rows collapse at 820 px in core CSS** (`.l-7-5 … {grid-template-columns:1fr}`), so a 768 px tablet got
    a stretched phone column. Worked around in this folder: `_tab.ts › tablet2()` sets `tablet: { stack: false }` and
    `phone: { stack: true }` on every two-column row of the theme's designs, templates and landings. Better in core: move
    the collapse to the phone breakpoint (640 px) for 7-5 / 5-7 / 8-4 / 4-8 and give tablet a tighter column gap.
13. **Tap targets under 44 px inside widgets** (core CSS, measured at 360–1440): `.btn-sm` in doctors cards and branch
    cards (Clinical 38 px, Warm 42 px), the branch «المواعيد» `<summary>` (22–25 px) and the branch directions/map link
    (22–25 px). Wanted: `min-height: 44px` for `.btn-sm` and branch summaries on touch (`@media (pointer: coarse)`).
14. **doctors `grid` between 641 and 1023 px**: two columns of 4:5 plates make each card very tall at 768 (one card
    fills the screen). Wanted: three columns, or a 1:1 plate on tablet. Affects `warm_doctors_grid`.
15. **Phone action bar shows at 768 / 1024** (it is a ≤1023 px rule). On a tablet the header already carries the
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
