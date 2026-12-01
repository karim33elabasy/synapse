# Contract: page JSON and section library v1

Source of truth: `sites/src/schema.ts` (`validateSite`). The Worker refuses to render anything that fails it.

## Page draft

```json
{ "v": 1, "sections": [ { "id": "s1", "type": "hero", "version": 1,
    "content": { "title": {"ar": "…", "en": "…"} },
    "settings": { "desktop": {}, "tablet": {}, "mobile": {"hidden": false} } } ] }
```

- At most 30 sections per page; ids unique, `^[a-z0-9]{1,12}$`.
- Text is a map by language code (`{"ar": "…", "en": "…"}`); texts in the site's languages must be plain strings
  within the field's limit; a missing language falls back to the default one. A well-formed code the site does not
  publish (a template carries ar and en for an Arabic-only site) is ignored, not refused; a malformed key is
  `unknown_language`. No HTML anywhere.
- Row columns of the site and page snapshots that the renderer does not read (`id`, `state`, `position`, …) are
  ignored. `site.settings` is checked only for `show_prices` (bool); unusable phone or WhatsApp numbers are left out.
- Clinic data (`_site_data`) is never validated: the renderer cleans it (control characters removed, texts cut at
  160, rows without id or name dropped, at most 200 rows per list, bad hours dropped, prices ≤ 0 or not numbers
  hidden, first usable phone wins, a missing clinic name becomes the subdomain). Only owner content can fail.
- Tokens allowed in text: `{clinic}`, `{phone}`, `{branch}`. Nothing else is expanded.
- Links: `https:`, `tel:`, `mailto:`, `https://wa.me/…` only.
- `settings.<breakpoint>`: `hidden` (bool), `space` (`s`/`m`/`l`), `text` (`s`/`m`/`l`), `cols` (1–4), `align`
  (`start`/`center`). Unknown keys are refused.

## Section types (v1, phase 1)

| Type | Content | Reads clinic data |
|---|---|---|
| `hero` | title (80), subtitle (200), primary button (`form` / `whatsapp` / `call`) | name, logo |
| `text` | title (80), body (1200) | — |
| `services` | title, `items`: `"all"` or ids (≤ 60), `group_by_specialty` | services (price only if allowed) |
| `doctors` | title, `items`: `"all"` or ids | doctors, specialty |
| `hours` | title, `show_map_link` | branches, hours, address, phone |
| `offer` | title (80), body (300), note (120), until (date) | — |
| `faq` | title, items ≤ 12 of question (120) / answer (600) | — |
| `form` | title, intro (200), `ask_doctor`, `ask_service`, `ask_day`, button label (30), consent text id | shown doctors / services |
| `whatsapp` | label (30), prefilled text (160) | clinic WhatsApp number, page code |
| `contact` | call button, directions button | phone, branch address |
| `footer` | small text (160), privacy link, "Report this page" link | name |

| `gallery` (phase 2) | title, intro, `images` ≤ 12 of `src` (image) / `alt` (120) | — |

Image fields (`hero.image`, `gallery.images[].src`) take only a media path of the site: `^/media/[0-9a-f]{32}\.(webp|jpg|png)$`
(uploaded through the editor, R2 `media/<subdomain>/…`); anything else is `bad_image`. Slugs `_editor` and the other
Worker paths are refused.

| `booking` (phase 3) | title (80), intro (200), `items`: `"all"` or doctor ids (≤ 60), button label of the fallback (30), consent text id | nothing in the page: doctors, services and free days come from `/_api/booking/*` when the page runs |

`booking`: the page holds a hidden container (`data-syn-booking`, configuration in `data-config`) and a working request
form (doctor, service, day) as the fallback. `assets/booking.js` shows the steps doctor → branch → service → day →
period or time (per the doctor's effective pick; "urgent visit today" with its fee first when the clinic offers it,
US10) → name, phone with country code, consent and Turnstile → a
confirmation (day, time or period, number and estimated time, doctor, branch with a map link, "call or write on
WhatsApp to cancel or change"). It builds its interface from text nodes only. When booking is closed, no doctor is
offered, or the script does not run, the request form stays. Hero, menu and dock "book" buttons lead to it.

| `testimonials` (phase 2) | title, intro, `items` ≤ 12 of `text` (300), `name` (first name or initials: ≤ 20, no digits, no `@`), `consented` (bool) | — |
| `before_after` (phase 2) | title, intro, `pairs` ≤ 8 of `before` / `after` (image), `caption` (120), `consent` (UUID of a `site_consents` row) | — |

Consent (SEC-022, T040): the page shows a testimonial only with `consented: true` and a pair only with both pictures and
a consent id; it never prints the consent id or anything about the person beyond the name field. Publishing is refused
(`422 {code: "consent_missing", items: [{page, section, type, item, code}], detail}`) while any testimonial lacks
`consented: true` (`consent_missing`) or any pair lacks a recorded, not withdrawn consent of kind `before_after` of this
site (`consent_missing` / `consent_unknown`). Same rule in `consentGaps` (schema.ts), SQL `_site_consent_gaps` (the
Worker asks `site_consent_check` first; `site_publish_commit` refuses `consent_missing` as the backstop).

## Renderer

`render(site, pages, data, opts) → { path, type, body }[]`

- Output per language: the default at `/` (`index.html`, `<slug>/index.html`), every extra language under
  `/<lang>/…`, each with `lang` and `dir`, a language switcher and `hreflang` (+ `x-default`) links; shared
  `assets/site.css`, `assets/form.js`. System font stack; no web font, no framework.
- Every text goes through one escape function per context (HTML text, attribute, URL). JSON for the form script is
  a `data-*` attribute, never inline script.
- A section whose clinic data is empty (address, phone, logo, map link) leaves that block out.
- Same input → same bytes (no dates, no random values; codes and ids come from the input).
- The Worker adds headers: CSP (`default-src 'none'; style-src 'self'; script-src 'self'
  https://challenges.cloudflare.com; frame-src https://challenges.cloudflare.com; img-src 'self' data:;
  connect-src 'self'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'`), `X-Content-Type-Options`,
  `Referrer-Policy: strict-origin-when-cross-origin`.
