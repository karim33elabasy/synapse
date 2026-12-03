# Noir — needs from the integrator and the platform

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
