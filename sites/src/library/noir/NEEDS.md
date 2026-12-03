# Noir — needs from the integrator and the platform

Written by the Atelier/Noir library agent. Each need says the exact primitive, why, and which design is waiting on it.
Everything in the library works today without these; they are what stands between it and the mockups.

## Integration (blocking a green `deno test` once merged)

1. **Merge `noir/photos.json` into `starter-photos.json`** (7 photos: `ySYocl8xMj4`, `Ecky4VA_iss`, `0H-wN7m9y0k`,
   `p5z1v8RWEpM`, `PclViERjVHU`, `4pWMzaiw4ek`, `z54nAaP_lu8`), then fire each `download_location` once (not fired yet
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
8. **Before/after slider caption per pair** (treatment + number of sessions) for `noir_trust_slider`.
9. **Payment-partners row** (valU, Contact, Souhoola, bank instalments with logos) for `noir_hero_offer`,
   `noir_offer_band`, `noir_hero_package`: every price says «تقسيط» but cannot show with whom.
10. **A testimonials variant without a rating requirement** in three columns (`cards` today) that can show the
    treatment under the first name — `noir_trust_voices`.
11. **`{doctor}` text token** — `noir_doctors_spotlight` / `noir_hero_portrait` would name the lead doctor in the H1.
12. **Phone-only aspect and hide for `photo()` inside a sticky intro** — `noir_contact_night` hides its photo column on
    phone with the column style; a picture inside a mixed column (`noir_trust_slider`) cannot be hidden on phone.
13. **A filled WhatsApp button.** Every `@whatsapp` link renders as `.btn-wa` (outline) whatever its variant, so the
    WhatsApp-first `noir_hero_offer` and the landings' closing statements have no filled WhatsApp button; the champagne
    fill goes to the offer card's button. Needed: a primary WhatsApp variant for ad landings.
