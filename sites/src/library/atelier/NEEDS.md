# Atelier — needs from the integrator and the platform

Written by the Atelier/Noir library agent. Each need says the exact primitive, why, and which design is waiting on it.
Everything in the library works today without these; they are what stands between it and the mockups.

## Integration (blocking a green `deno test` once merged)

1. **Merge `atelier/photos.json` into `starter-photos.json`** (2 photos: `uaD-0u_DwQw` for `atelier_content_quote`,
   `Mxy5gokl8mE` for `atelier_offer_skin`), then fire each photo's `download_location` once (Unsplash API guideline; not fired yet because of the
   shared hourly quota). Until then `design.test.ts` › «every design's starter photo is in the reviewed manifest» fails
   for these ids. `kit.ts › pic()` reads the theme file directly, so after the merge `pic()` can become `photo()`.
2. **Regenerate the design-language SQL seed** (`deno run --allow-read build_sql.ts design`): new designs, the
   multi-page `atelier_home` template, and the two landings.
3. **Wire `LANDINGS` (exported from `atelier/index.ts`) into `PAGE_TEMPLATES`** in `library/index.ts`:
   `p_atelier_whitening` (slug `whitening`, dental offer → WhatsApp) and `p_atelier_skin_price` (slug `skin`, derma price
   request → form). Each is `{ key, name, description, kind: "landing", slug, title, theme, keys, draft }` with
   `draft.page.chrome = "minimal"` — the same shape as the auto landing. The auto landing built from every Atelier design
   can stay or be replaced by these.
4. **`atelier_home` now carries six pages** (home, about, services, doctors, contact, privacy) and a custom header menu
   (`/services`, `/doctors`, `/about`, `/contact`). The editor's «use this template» flow must create every page, not only
   home and privacy.

## Primitives that would lift the designs

5. **A `testimonials` variant that does not need a Google rating** (e.g. `quote_large` already works, but a `single`
   variant with one long quote, a first name and the treatment, start-aligned). For `atelier_trust_reviews`, which today
   relies on `quote_large` and shows only the Google link when the clinic has no consented quotes.
6. ~~A steps / process widget~~ — landed in core (`steps`); `atelier_content_steps` now uses it.
7. **`{doctor}` text token** (the first doctor's name). `atelier_hero_doctor` and `atelier_doctors_letter` would name the
   doctor in the headline («دكتورة سارة هتتابعك من الكشف للنتيجة») instead of a generic «دكتور واحد».
8. **Payment-partners row** (`insurance` variant or a new `payments` widget: valU, Contact, Souhoola, bank instalments
   with their logos). Every offer here says «تقسيط» but cannot show *with whom*; Egyptian patients look for the logo.
   For `atelier_offer_card`, `atelier_offer_skin`, `atelier_hero_offer`.
9. **`offer.price_from`** (a «من» prefix) — `atelier_hero_lead` writes «الجلسة من 650 ج.م» as a muted paragraph
   because the offer widget always renders a fixed price.
10. **Muted text on the sunken surface is 4.45:1** in the Atelier tokens (measured at 1440 on `atelier_services_index`):
    a hair under AA. `atelier_services_index` was moved to the default surface to avoid it; the token should darken
    `--muted` on sunken by ~3% so sunken sections (footer included) pass.
11. **Image `hide` on phone for a picture inside a sticky intro.** A photo under the intro of a 4/8 or 5/7 sticky split
    (tried on `atelier_content_steps` and `atelier_trust_ledger`) pushes the list a full screen down on phone, so both
    designs ship without it; `pic()`/`photo()` accept only `cls`, not a phone style.
12. **The single `doctor` widget on phone** renders as a one-item `grid`, which becomes the phone snap row: one card at
    ~45% of the width, hugging the start edge. `atelier_hero_doctor` therefore hides its doctor column on phone (the
    headline still names the promise). Needed: `doctor` rendered as one full-width portrait card at every width.
13. **A filled WhatsApp button.** Every `@whatsapp` link renders as `.btn-wa` (outline) whatever its variant, so a
    WhatsApp-first hero (`atelier_hero_offer`) has no filled button above the fold except the offer card's. Needed: a
    `variant: "primary"` WhatsApp button (solid ink or brand green with a white glyph) for ad landings.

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
