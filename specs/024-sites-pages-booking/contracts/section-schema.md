# Contract: page JSON and section library v1

Source of truth: `sites/src/schema.ts` (`validateSite`). The Worker refuses to render anything that fails it.

## Page draft

```json
{ "v": 1, "sections": [ { "id": "s1", "type": "hero", "version": 1,
    "content": { "title": {"ar": "…", "en": "…"} },
    "settings": { "desktop": {}, "tablet": {}, "mobile": {"hidden": false} } } ] }
```

- At most 30 sections per page; ids unique, `^[a-z0-9]{1,12}$`.
- Text is a map by language code (`{"ar": "…", "en": "…"}`); keys must be the site's languages; each value a
  plain string within the field's limit; a missing language falls back to the default one. No HTML anywhere.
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

Later: `testimonials`, `before_after`, `gallery` (phase 2, need images and consent), `booking` (phase 3).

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
