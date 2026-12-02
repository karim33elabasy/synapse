# sites (spec 024)

Section library, renderer and form script (`src/`), the drag-and-drop editor (`editor/`, Puck + React) and the
Cloudflare Worker `synapse-sites` (`worker/`) that serves `*.bondxtech.com` and, at `/_editor/`, the editor. Contracts: `specs/024-sites-pages-booking/contracts/`.

## Cloudflare resources

| Resource | Name |
|---|---|
| Worker | `synapse-sites`, route `*.bondxtech.com/*` (no `workers.dev`) |
| Route without Worker | `www.bondxtech.com/*` (keeps `www` on the Pages project; the apex is not matched) |
| DNS | proxied wildcard `AAAA * → 100::` |
| R2 | bucket `synapse-sites` (`sites/<slug>/<n>/…`, `previews/<token>/…`, `media/<slug>/<file>` editor images; lifecycle: previews deleted after 1 day) |
| KV | namespace `SITES_KV` (`site:<slug>` → live pointer `{v, state, form, langs, at}`) |
| Turnstile | widget `synapse-sites` (site key in `wrangler.toml`) |
| Rate limit | binding `FORM_LIMIT` (5 per minute per IP on `/_api/form` and `/_api/booking/book`); booking reads 60 per minute per IP in the Worker |

## Deploy

```sh
cd sites && npm ci
npm run build                             # editor → editor/dist (assets.ts is imported by the Worker)
npm test                                  # renderer (Deno: deno test --no-check test/)
npm run test:worker                       # guards, uploads, editor session (Node 22)
CLOUDFLARE_API_TOKEN=… npm run deploy     # build + wrangler deploy from worker/
```

The Worker cannot be deployed without `editor/dist/assets.ts` (`npm run build`). Bundle: about 510 KB JS (166 KB gzip)
and 50 KB CSS; Worker upload about 707 KB (216 KB gzip).

Secrets (once, or to rotate; generate on the machine, never write them to a file):

- `SITES_SECRET`: random 32 bytes hex, `wrangler secret put SITES_SECRET`; store its SHA-256 hex in
  `public.site_secrets` key `worker` (docs/SUPABASE.md). `sites-public` refuses the Worker until both match.
- `IP_SALT`: random 32 bytes hex.
- `TURNSTILE_SECRET`: the secret of widget `synapse-sites` (Cloudflare API `GET …/challenges/widgets/<sitekey>`),
  piped straight into `wrangler secret put`.

## Routes for the app (`/_admin/*`)

`POST https://<subdomain>.bondxtech.com/_admin/{preview|publish|rollback|unpublish}` with `Authorization: Bearer <member
JWT>` and JSON `{org_id}` (`rollback` also `number`). Answers: preview `{url, expires_in}`, publish and rollback
`{number, url}`, unpublish `{state: "draft", url}` (the KV pointer is deleted; the versions stay); errors `{code}`:
`unauthorized` 401, `not_allowed` 403, `needs_site` / `not_found` 404,
`version_conflict` 409, `invalid_site` 422 (+ `errors: [{path, code}]` and a short `detail`), `invalid_value` 400/422. Browser origins must be listed in
`ADMIN_ORIGINS`; the desktop app sends no `Origin`.

## The platform's controls (admin console › Sites)

Take down / restore (reason required), close or reopen the form, the monthly cap, a new subdomain and reserved names,
through `platform-admin` (`sites_list`, `site_set`, `site_reserved`) over `platform_site_set` /
`platform_site_reserved`. The Worker learns a change from `site_resolve` within about a minute (no purge needed). A new
subdomain serves nothing until the clinic publishes again: the live version's files sit under `sites/<old>/<n>/`.

## Editor (spec 024 US5)

`editor/` is a Puck (MIT, pinned `@measured/puck` 0.20.2, React 18.3.1) app built with esbuild into one JS and one CSS
file and served by the Worker at `https://<subdomain>.bondxtech.com/_editor/` to a valid editor session only. One Puck
component per section type of `LIBRARY`, fields generated from the schema (no HTML / CSS / JS fields); the canvas and
the preview show the renderer's own HTML (`previewSections`, `previewPage`) with the site's stylesheet. Drafts are
validated with `validateSite` in the browser (errors on the field) and again in the Worker and SQL; autosave keeps the
draft, publishing stays in the app.

- Open: the app calls `POST /_admin/editor-session` (member JWT, `{org_id}`) → one-time `url` (2 minutes) → the
  WebView opens it → session cookie (`__Host-…`, HttpOnly, Secure, SameSite=Strict, 4 hours, that site and member) and
  `x-csrf` on every call. Routes, shapes and the JS bridge: `specs/024-sites-pages-booking/contracts/worker-http.md`
  ("Editor").
- Images: picked in the editor, resized and re-encoded to WebP in the browser, sent to a signed upload URL (5 minutes,
  bound to session, file, type and size); the Worker accepts JPEG / PNG / WebP by their bytes only, ≤ 5 MB, strips
  metadata and trailing bytes, stores in R2 `media/<subdomain>/<file>` and serves `/media/<file>`. Quota 300 files /
  300 MB per site (SQL).
- The Worker reaches the editor's SQL functions through PostgREST with the publishable key and its `SITES_SECRET` in
  the `x-sites-secret` header (no new secret).
- Local run against a fixture (no database): `npm run build && npm run dev:editor`, then
  `http://localhost:8787/_editor/` (fake Elmagd-like clinic from `test/fixtures/elmagd.ts`).

## Online booking (spec 024 US9)

- Section `booking` (`src/sections/booking.ts`) + `assets/booking.js` (`src/client/booking.ts`, bundled into
  `src/client/booking_js.ts` by `npm run build:client`). The page carries no availability: the script reads
  `GET /_api/booking/options` (cached 60 s at the edge) and `GET /_api/booking/slots` (15 s), then
  `POST /_api/booking/book` (same guards as the form: size, origin, honeypot, minimum time, Turnstile, IP limit; never
  cached). The request form inside the section stays when booking is closed, no doctor is offered or the script fails.
- `sites-public` actions `booking_options`, `booking_slots`, `book` → SQL `site_booking_options`, `site_booking_slots`,
  `site_book` (`supabase/migrations/20270322010000_site_booking_core.sql`; contracts/sql-functions.md "Phase 3").
  What a doctor offers follows the clinic's online settings (Settings › Booking): `request` → a held request
  reception confirms; `instant` → a booking (`exact_time` times, `day_period` periods, `queue_number` number and
  estimated time, `day` days). WhatsApp code (`wa_code`) is not sent yet: such bookings are confirmed by reception.
- The three templates put a `booking` section where the request form was. A site already published keeps its pages:
  the owner adds the section in the editor (component "Online booking") or applies a template again, then publishes.
- Tests: `npm test` (renderer), `npm run test:worker` (guards), `supabase/tests/024_site_book.test.sql` (pgTAP through
  `tool/pgtap_wrap.py`).

## Landing pages measured to the cash drawer (spec 024 US6)

- **QR / short links**: `/q/<code>` → the code's page with `utm_source=qr&utm_campaign=<code>` (scan counted in
  `site_qr_daily`); `/q/<code>.svg` is drawn here (`src/qr.ts`, checked against an independent encoder in
  `test/us6.test.ts`). Codes: SQL `site_qr_create` / `site_qr_rename` / `site_qr_retire` / `site_qr_list`.
- **A / B**: a landing page's variant B (`site_variant_create`) is a page of its own (`<a>-b`); the Worker splits page A's
  visitors 50/50 with the cookie `sv_<slug>` and serves B at A's address (`guards.ts` `splitPage`). The report judges by
  bookings (`site_report` → `ab`); `site_variant_pick` archives the loser; publish afterwards.
- **Pixel**: `sites.settings.meta_pixel` (`site_pixel_set`), in force only while the clinic's ads connection is live;
  `src/pixel.ts` writes `assets/px.js` and the per-page CSP; the form shares `event_id` with the server event. The health
  words are one list in `supabase/functions/_shared/health_terms.ts` (pages and subdomains holding one never load it).
- **WhatsApp per campaign**: `GET /_api/wa-code` → the form script swaps the page's code for the campaign's.
- **Templates for platform-admin**: `npm run build:schema` bundles `validateSite` into
  `supabase/functions/platform-admin/site_schema.js` (ASCII only); redeploy `platform-admin` after a schema change.
- Tests: `npm test` (`deno test --allow-read`) and `npm run test:worker` include `us6.test.ts`; SQL:
  `supabase/tests/024_site_reports.test.sql`.

## Sites more (spec 024: T040, US7, US10)

- **Testimonials / before-after** (`src/sections/testimonials.ts`, `before_after.ts`): a testimonial is shown only with
  `consented: true`; a pair needs a recorded consent (`site_consents`, recorded from the field in the editor:
  `GET|POST /_admin/consents`). Publishing is refused with `consent_missing` naming each item (`consentGaps` +
  SQL `site_consent_check`, backstop in `site_publish_commit`).
- **Editor chrome**: the editor composes Puck's parts (`Puck.Components`, `Puck.Outline`, `Puck.Preview`,
  `Puck.Fields`) under its own top bar, so every label is in the editor's language and the panels follow `dir`.
- **AI drafts**: `src/ai.ts` (fixed instructions, the answer check) is bundled with the schema into
  `supabase/functions/sites-ai/site_ai.js` by `npm run build:schema`; redeploy `sites-ai` after changing either.
  The editor calls `POST /_admin/ai` (cookie); the Worker forwards to `sites-ai` with its secret and the session.
- **Urgent visit**: options / slots carry `urgent {fee, left, until}`; the widget sends `urgent: "1"`. Off until the
  owner applies `20270324010300_sites_more_urgent_keys.sql` and sets the keys.
- Tests: `npm test` (`test/more.test.ts`), SQL `supabase/tests/024_sites_more.test.sql`.

## Builder v2 (spec 025)

- **One catalogue**: `src/catalog.ts` (node types, groups, icons, labels, props, defaults, styles, limits). Editor,
  validator (`src/schema2.ts`), renderer (`src/render2.ts`, `style.ts`, `css2.ts`), AI (`src/ai2.ts`) and SQL read it.
- **After changing the catalogue / library / templates**: `deno run -A build_sql.ts > sql/builder_v2_generated.sql`
  (a test fails until it is in sync; ship it as a new migration) and `node build_schema.mjs` (Edge bundles
  `supabase/functions/sites-ai/site_ai.js`, `platform-admin/site_schema.js`; redeploy both, verify_jwt off).
- **Fonts**: `fonts/*.woff2` (OFL) are uploaded once to R2 `synapse-sites/fonts/` and served at `/_fonts/`.
- **Custom code origin**: `<sub>--code.<root>` serves only `_code/` files of the live version (labels never contain
  `--`). The wildcard route already covers it; no DNS change.
- **Tests**: `deno test -A test/` (renderer, schema, upgrade, AI, SQL sync), `npm run test:worker` (incl.
  `worker/v2.test.ts`), `PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/code_sandbox.mjs` (sandbox in
  Chromium), pgTAP `supabase/tests/025_builder_v2.test.sql`.
