# Warm — needs from the integrator and the platform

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
