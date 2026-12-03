# Noir — needs from the integrator and the platform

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
| N1 | Image focal point (`fx`/`fy`, 0–100) on image elements, so a cinematic cover can keep the face on the side opposite the text (today only branch / doctor photos have focal classes). | P1 photography | open |
| N2 | Contact `sticky-intro` photo column (5/12) rendered blank in one 1440 full-page shot — likely lazy-loading under `position: sticky`; consider `loading="eager"` for sticky media or an IntersectionObserver margin. | — | check |
| N3 | Doctor spotlight in an 8/12 column with one doctor and no portrait: let the text card use two columns (bio · credentials) so it does not read as a sparse list. | P1 sparse doctor | open |

---


Written by the Atelier/Noir library agent. Each need says the exact primitive, why, and which design is waiting on it.
Everything in the library works today without these; they are what stands between it and the mockups.

## Integration (blocking a green `deno test` once merged)

1. **Merge `noir/photos.json` into `starter-photos.json`** (6 photos: `ySYocl8xMj4` hero_portrait, `Ecky4VA_iss`
   offer_band, `0H-wN7m9y0k` services_ledger, `PclViERjVHU` contact_night, `4pWMzaiw4ek` trust_proof, `z54nAaP_lu8`
   content_light), then fire each `download_location` once (not fired yet
   because of the shared hourly quota; `ySYocl8xMj4` was already fired by another agent). Until then `design.test.ts`
   › «every design's starter photo is in the reviewed manifest» fails for these ids. After the merge `kit.ts › pic()`
   can become `photo()`.
2. **Regenerate the design-language SQL seed** (`deno run --allow-read build_sql.ts design`).
3. **Wire `LANDINGS` (exported from `noir/index.ts`) into `PAGE_TEMPLATES`**: `p_noir_hollywood` (slug `hollywood`,
   veneers offer → «ابعت صورة ابتسامتك» on WhatsApp) and `p_noir_laser` (slug `laser`, laser hair-removal package →
   call-back form). Same shape as the auto landing, `draft.page.chrome = "minimal"`.
4. **`noir_home` now carries six pages** (home, about, services, doctors, contact, privacy) with an overlay header and a
   custom menu. The «use this template» flow must create every page.
5. The old home band used manifest photo `MCSmR0mw1CU`; it is replaced by `noir_content_light` (`z54nAaP_lu8`).
   `MCSmR0mw1CU` stays in the manifest for other users of it.

## Primitives that would lift the designs

6. **A soft champagne light behind the offer price** — the mockups' «glow» is forbidden, rightly, as a class; Noir needs
   a *token-driven* `surface: "spot"` (a single radial of `--accent` at ~6% behind one element) for `noir_offer_band` and
   `noir_hero_offer`, where the price is the hero. Today the offer sits flat on black.
7. **An overlay header with the wordmark centred and the links either side** — the luxury convention of the Noir mockup.
   `centered` puts the links under the logo on a solid bar and `overlay` keeps the wordmark at the start, so
   `noir_header_overlay` uses `overlay`.
9. **Payment-partners row** (valU, Contact, Souhoola, bank instalments with logos) for `noir_hero_offer`,
   `noir_offer_band`, `noir_hero_package`: every price says «تقسيط» but cannot show with whom.
10. **A testimonials variant without a rating requirement** in three columns (`cards` today) that can show the
    treatment under the first name — `noir_trust_voices`.
11. **`{doctor}` text token** — `noir_doctors_spotlight` / `noir_hero_portrait` would name the lead doctor in the H1.
12. **Phone-only aspect and hide for `photo()` inside a sticky intro** — `noir_contact_night` hides its photo column on
    phone with the column style; a picture inside a mixed column cannot,
    so `noir_trust_slider` ships without its side photo.
13. **A filled WhatsApp button.** Every `@whatsapp` link renders as `.btn-wa` (outline) whatever its variant, so the
    WhatsApp-first `noir_hero_offer` and the landings' closing statements have no filled WhatsApp button; the champagne
    fill goes to the offer card's button. Needed: a primary WhatsApp variant for ad landings.

## Tablet and touch (owner rule: phone, tablet AND desktop — measured at 360, 390, 768, 1024, 1440)

No horizontal scroll at any of the five widths, on every design, page and landing, with full, empty, thin and no-photo
data. What still needs core CSS (not fixable from a library folder):

- **Doctors at 768**: `.dr-grid.snap-m` turns into a snap row with 80% columns up to 820 px, so a tablet shows one
  ~600 px-tall portrait card (art plate or photo) per screen. Needed: 2 columns (or 45% snap columns) from 640 to 820.
- **Tap targets under 44 px on touch** (measured at 390): services `tabs` buttons are 42 px tall; branch cards'
  «المواعيد» summary is 23 px and their `btn-sm` directions / WhatsApp buttons 42 px; the doctors carousel's
  `btn-sm` «احجز» is 61x42. The core's touch rule (`@media (pointer:coarse)…`) covers footer links and `.btn-l`
  but not `.btn-sm`, `.sv-tabs button` or `.br-card summary` in every state.
- **Offer card at 768**: the card stacks its photo full width (container rule ~720 px), which makes the photo the
  biggest thing on a tablet screen; a 16:9 crop for the stacked media would keep the price in view.
- The pass in `kit.ts › tablet()` keeps photo | text rows (7-5, 5-7, 6-6, 1-1 with a picture-only column) side by side
  on tablet and gives a stacked tall picture a 3:2 crop; once the core has a per-design «keep columns on tablet» rule
  this pass can go.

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
