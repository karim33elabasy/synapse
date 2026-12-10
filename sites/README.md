# sites (spec 024)

Section library, renderer and form script (`src/`), the visual builder (`editor/`, React + its own canvas) and the
Cloudflare Worker `synapse-sites` (`worker/`) that serves `*.bondxtech.com` and, at `/_editor/`, the editor. Contracts: `specs/024-sites-pages-booking/contracts/`.

## Cloudflare resources

| Resource | Name |
|---|---|
| Worker | `synapse-sites`, route `*.bondxtech.com/*` (no `workers.dev`) |
| Route without Worker | `www.bondxtech.com/*` (keeps `www` on the Pages project; the apex is not matched) |
| Apex route | `bondxtech.com/admincontrol*` → this Worker: the platform-admin console from R2 `platform/admincontrol/` (admin/README.md, `tool/publish_admin.sh`); other apex paths it catches pass through to Pages |
| DNS | proxied wildcard `AAAA * → 100::` |
| R2 | bucket `synapse-sites` (`sites/<slug>/<n>/…`, `previews/<token>/…`, `media/<slug>/<file>` editor images and their `-480/-960/-1600.webp` sizes, `platform/library/<key>.webp` library thumbnails; lifecycle: previews deleted after 1 day) |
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

The Worker cannot be deployed without `editor/dist/assets.ts` (`npm run build`). Editor bundle: see "Editor" below;
Worker upload about 1.5 MB with the editor chunks (2026-12-02 Phases C–D, version 65f9e820).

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

## Editor (spec 024 US5, rebuilt for builder v2 in spec 025 Phase B)

`editor/` is the visual builder served by the Worker at `https://<subdomain>.bondxtech.com/_editor/` to a valid editor
session only: React 18.3.1 and our own canvas (no Puck since Phase B), built with esbuild into an ES module entry, lazily
loaded chunks and one CSS file (`editor/build.mjs` prints every file's size; the Worker serves them from
`editor/dist/assets.ts` → `EDITOR_FILES`).

- **Canvas** (`engine.ts`, `Canvas.tsx`): the open page rendered by the published renderer in editor mode
  (`editorCanvas` in `src/render.ts`: every node carries `.i-<id>`, empty nodes keep a placeholder, custom code is not
  framed) inside a same-origin frame at the device's width (desktop 1024–1280, tablet 768, phone 390, or any width by
  dragging the frame's edge; scaled to fit), so the page's own media queries apply. Only sections whose node changed are
  rendered again (immutable tree). Outlines, the drop line / zone and error marks live in an overlay inside the frame;
  the toolbar, the text toolbar, the right-click menu and the "add section" pill live in the editor page.
- **Tree operations** (`tree.ts`, unit-tested in `test/editor.test.ts`): insert / move / remove / duplicate / layouts /
  styles per breakpoint; a node dropped where it cannot live is wrapped (an element on the page gets a section, a row and
  a column) or lifted, so `bad_nesting` / `bad_layout` / `empty_section` are unreachable; ids re-minted on paste,
  duplicate, library sections, saved blocks and AI answers; section anchors kept unique.
- **Panels**: dark left panel (`Left.tsx`: «أدوات البناء | ويدجتس العيادة» from `paletteOf`, search, ready sections with
  live thumbnails, my blocks, «ابنيلي سكشن», a virtualised layers tree), the inspector (`Inspector.tsx`: Content / Style /
  Advanced; every STYLE_KEY per breakpoint with override dots and reset; checks before publish when nothing is selected),
  Pages (`PagesPanel.tsx`: pages, landing pages, templates, SEO with a Google snippet, global header / footer), Theme
  (`ThemePanel.tsx`: brand palette, tonal scales, contrast with auto-fix, light / dark, colours from a logo, fonts,
  corners, buttons; `palette_locked` respected), Settings (languages, storage meter), the picture library
  (`MediaDialog.tsx`), AI (`ai.tsx`), custom code with CodeMirror 6 (`CodeEditor.tsx`, lazy).
- **Saving** (`save.ts`): each changed page (the open page; the home page when the site header / footer changed) is
  checked with `validateSite` (errors on the node and in the checks list; nothing is sent) and saved after a pause with
  its rev (409 → reload or save my version as a new page). History (undo / redo) is a list of immutable snapshots.
- Open: the app calls `POST /_admin/editor-session` (member JWT, `{org_id}`) → one-time `url` (2 minutes) → the
  WebView opens it → session cookie (`__Host-…`, HttpOnly, Secure, SameSite=Strict, 4 hours, that site and member) and
  `x-csrf` on every call. Routes, shapes and the JS bridge (ready / saved / publish / close, unchanged):
  `specs/024-sites-pages-booking/contracts/worker-http.md` ("Editor").
- Files inside the app: the editor never opens an `<input type=file>` in the app's web view (on macOS the web view's
  open panel crashed the app). Every upload goes through `pickFiles()` (`editor/src/pick.ts`): with the app's
  `caps.pick` (bridge `host` / `caps`) the app opens the device's own picker (`file_selector`; `image_picker` on
  Android / iOS), caps a file at 25 MB and a pick at 12 files, and sends the bytes back in base64 pieces
  (`picked` … `last`); a browser uses a transient file input; an older app on a Mac shows "update the app". The app
  also injects a guard script in every frame (`lib/core/widgets/app_web_view_guard.dart`) that routes any stray file
  input to the same picker. `confirm` / `prompt` are the editor's own dialogs (`ask.tsx`). Dropped files that a web
  view does not hand over are refused with a hint to use the Upload button.
- Images: resized and re-encoded to WebP in the browser (`media.ts`), sent to a signed upload URL (5 minutes, bound to
  session, file, type and size); the Worker accepts JPEG / PNG / WebP by their bytes only, ≤ 5 MB, strips metadata and
  trailing bytes, stores in R2 `media/<subdomain>/<file>` and serves `/media/<file>`. Quota: the clinic's 100 MB
  (`quota`).
- The Worker reaches the editor's SQL functions through PostgREST with the publishable key and its `SITES_SECRET` in
  the `x-sites-secret` header (no new secret).
- Local run against a fixture (no database): `npm run build && node editor/dev.ts`, then
  `http://localhost:8787/_editor/` (fake Elmagd-like clinic from `test/fixtures/elmagd.ts`; library, blocks, storage,
  media details, code preview and «ابنيلي سكشن» answered from memory). The server reads `editor/dist/assets.ts` at start:
  restart it after a build.
- Browser runs (Playwright, Chromium): `PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/editor_e2e.mjs <dir>`
  (build a page by drag, inline text, rows, upload, background, palette, phone hide, widget, library, undo / redo,
  autosave, reload, `validateSite`, render) and `test/browser/editor_tour.mjs <dir>` (AI, custom code, menus, pages,
  settings, onboarding, templates, English, file drop, layers, preview); restart the fixture server before each.
- Bundle (2026-12-02): loads at start about 525 KB (172 KB gzip) including 35 KB CSS; CodeMirror (468 KB, 163 KB gzip),
  AI, media library, theme, pages and settings load when first used.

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
- **Templates for platform-admin**: `npm run build:schema` bundles `validateSite` into `edge/site_schema.<sha16>.js`
  (an R2 platform file, see "Edge bundle delivery" below); `platform-admin/site_schema.js` holds only its URL, SHA-256 and
  size. Upload the file, then redeploy `platform-admin` after a schema change.
- Tests: `npm test` (`deno test --allow-read`) and `npm run test:worker` include `us6.test.ts`; SQL:
  `supabase/tests/024_site_reports.test.sql`.

## Sites more (spec 024: T040, US7, US10)

- **Testimonials / before-after** (`src/sections/testimonials.ts`, `before_after.ts`): a testimonial is shown only with
  `consented: true`; a pair needs a recorded consent (`site_consents`, recorded from the field in the editor:
  `GET|POST /_admin/consents`). Publishing is refused with `consent_missing` naming each item (`consentGaps` +
  SQL `site_consent_check`, backstop in `site_publish_commit`).
- **Editor chrome**: every label is the editor's own (Arabic first, English), the panels follow `dir`.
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
  `supabase/functions/sites-ai/site_ai.js`, `platform-admin/site_schema.js`: upload both new `edge/` files to R2, then
  redeploy both, verify_jwt off).
- **Edge bundle delivery** (`sites-ai` AI check + design data, `platform-admin` schema check): neither fits an inline
  deploy, so each goes to `edge/<name>.<sha16>.js` (`site_ai`, `site_schema`; IIFE, globals `__siteAi`, `__siteSchema`);
  the build prints the `wrangler r2 object put synapse-sites/platform/edge/…` upload for each (do it BEFORE redeploying
  the function; only the current file of each kind is kept in `edge/`). The Worker serves them at
  `https://static.<root>/_edge/` (immutable, text; `EDGE_FILE` in `worker/guards.ts` allows `site_ai` and `site_schema`
  names, so a new kind of file needs a Worker deploy first). Each function deploys only small ASCII files and the shared
  loader `supabase/functions/_shared/edge_asset.ts`, which fetches the file (5 s, one retry), checks size and SHA-256
  against the generated module and only then evaluates it; any mismatch is refused, never a fallback.
  - `sites-ai`: `index.ts`, `load.ts`, `site_ai.js` (+ `_shared/cors.ts`, `_shared/edge_asset.ts`); fetched on a cold
    start; unavailable -> 503 `design_data_unavailable`.
  - `platform-admin`: `index.ts`, `load.ts`, `site_schema.js` (+ `_shared/cors.ts`, `_shared/edge_asset.ts`,
    `_shared/wa_nightly.ts`, `_shared/wa_health.ts`); fetched lazily, only by `template_save` (every other admin action
    never touches R2), cached per isolate; unavailable -> 503 `schema_unavailable`.
  - `test/edge_bundle.test.ts` checks hashes, ASCII and size of what is deployed, and the loaders (`SITE_AI_LIVE=1`
    also checks the published copies).
- **Fonts**: `fonts/*.woff2` (OFL) are uploaded once to R2 `synapse-sites/fonts/` and served at `/_fonts/`.
- **Custom code origin**: `<sub>--code.<root>` serves only `_code/` files of the live version (labels never contain
  `--`). The wildcard route already covers it; no DNS change.
- **Tests**: `deno test -A test/` (renderer, schema, upgrade, AI, SQL sync), `npm run test:worker` (incl.
  `worker/v2.test.ts`), `PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/code_sandbox.mjs` (sandbox in
  Chromium), pgTAP `supabase/tests/025_builder_v2.test.sql`.

## Builder v2 Phases C–D (2026-12-02)

- **Picture library** (`editor/src/MediaDialog.tsx`, `medialib.ts`): folders, sort / filter, bulk select, crop and
  rotate (a new file; `derived_from`), delete of unused pictures: SQL `site_media_delete` refuses a picture used by a
  draft, a version that can still be rolled back to (live + last 20), the theme or a saved block (and says where);
  otherwise the row is marked deleted (quota freed) and the Worker deletes its R2 objects (edge copies expire within a
  day). Size variants 480 / 960 / 1600 px WebP are made in the browser at upload and stored on the same item
  (`variants`, counted in the 100 MB); the renderer writes `srcset` / `sizes`, real width / height, `fetchpriority=high`
  on the first picture only and `image-set()` for backgrounds (`src/sizes.ts`, `RenderOptions.media` from
  `site_publish_extras.media`).
- **Library** (`src/library/more.ts`, `pages.ts`): 50 designs by purpose and vertical with search words; page templates
  add a new page. Thumbnails: `PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/library_thumbs.mjs <dir>`
  against the fixture, then `wrangler r2 object put synapse-sites/platform/library/<key>.webp --file <dir>/<key>.webp
  --content-type image/webp --remote` (platform files, not in any clinic's quota); served at `/_lib/<key>.webp`. After
  changing designs: `deno run --allow-read build_sql.ts c` → `supabase/migrations/20270403010100_…` body (test keeps it
  in sync) and `node build_schema.mjs` (the AI examples are precomputed into `sites-ai/site_ai.js`).
- **History** (`editor/src/History.tsx`): checkpoints and autosave snapshots (`site_draft_history`, 20 of each per page),
  compare side by side, restore (undoable), roll back through the app (bridge `rollback`).
- **AI**: «ابنيلي صفحة كاملة», «غيّر ستايل السكشن ده», «اعمل نسخة للموبايل أحسن» (`src/ai2.ts`); redeploy `sites-ai`.
- **Tests**: `deno test -A test/` (incl. `phase_c.test.ts`), `npm run test:worker`, pgTAP
  `supabase/tests/025_builder_v2_c.test.sql`, `test/browser/editor_phase_c.mjs <dir>` (start the fixture with
  `THUMBS_DIR=<thumbs dir>` to see stored thumbnails).

## Library refresh (2026-12-02, migration 20270404010100)

- **Designs**: the fifty ready sections were restyled (layout, background, card style, alignment, density) and each has a
  style family (`clean` / `bold` / `soft`, `FAMILY_OF` in `src/library/index.ts`, column `site_library.family`, filter in
  the editor). Colours are palette tokens only; new classes `dots`, `grid`, `glow`, `split` (backgrounds drawn from the
  palette) and `flat`, `raised` (card looks).
- **Sample pictures** (`src/samples.ts`): abstract SVG illustrations (`samples/build.mjs` → `samples/svg/`,
  `samples/out/<name>.webp`), uploaded to R2 `platform/samples/<name>.webp` (not in any clinic's quota) and served at
  `/_lib/samples/<name>.webp`. Valid wherever a `/media/` picture is (`isImagePath`); the canvas marks them «بدّل الصورة
  دي» and «checks before publish» warns while one is on a page.
- **Thumbnails**: `test/browser/library_thumbs.mjs <dir>` renders each design at 1200 px in a neutral palette, keeps only
  the section's box (cut at 1.3 × width with a fade), writes 640 px WebP plus `library-contact-sheet.png`; upload each to
  `platform/library/<key>.webp`. `site_library_list` adds `?v=<updated_at>` to the address so editors fetch new ones.
- **Editor**: the library opens wide with a masonry grid (name, purpose, family), a larger live preview on hover / focus
  in the clinic's own colours, «شوف على الموبايل» (live phone-width previews) and «بألوان عيادتي».
- **After changing designs**: `deno run --allow-read build_sql.ts refresh` is the body of a new migration (the test keeps
  `20270404010100` in sync), `node build_schema.mjs` (redeploy `sites-ai`, `platform-admin`), regenerate thumbnails.

## Design language (spec 026, 2026-12-03)

- **Themes** (`src/themes/<theme>.ts`, engine `src/themes/index.ts`): atelier, clinical (default), warm, bold, noir — fonts,
  type scale, rhythm, radius, elevation, colour roles (the clinic's brand fitted in OKLCH), image grade, plates, icon weight,
  motion, composition notes and a small scoped stylesheet. `theme.pack` / `theme.numerals` on the site; old `style` maps.
- **Stylesheet** `src/css3.ts` (tokens only, logical properties), **widgets** `src/widgets3.ts`, **art plates** `src/plates.ts`,
  **starter photos** `src/stock.ts` (Unsplash, hotlinked, credited, per-page CSP), **icons** Phosphor (`src/icons_ph.ts`).
- **Fonts** `fonts/v3/` (subset OFL WOFF2 + licences; `tools/fonts_subset.py`), uploaded to R2 `fonts/`.
- **Library** `src/library/<theme>/` + authoring guide `src/library/README.md`; seed `deno run --allow-read build_sql.ts design`.
- **Look at it**: `deno run -A tools/render_themes.ts <dir>/site && PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/design_shots.mjs <dir>`.
- **Tests**: `test/design.test.ts` (themes, budgets, every widget × theme × data, escaping, numerals, photos, AI pass, seed).

## Design gaps and responsive tiers (spec 026, 2026-12-03)

- **Doctors on the site** (editor tab «العيادة» › «الدكاترة على الموقع»): portrait from the library or a starter photo
  with its focal point, title, credentials, languages, bio, featured, order (`site_doctor_profiles`, `sites.edit`). Every
  doctors variant reads them; without a photo the theme's art plate. **Trust data** («بيانات الثقة», `sites.proof`):
  rating with count and source, founding year, treated cases, accreditations, insurers, branch photos; empty parts hide.
- **Live next free slot**: `GET /_api/booking/next` (edge-cached 60 s) fills doctor cards and «أقرب ميعاد» callouts.
- **Photo search «صور جاهزة»**: `GET /_admin/photos/search?q=&orientation=&page=&people=1` and `POST /_admin/photos/use`
  (`worker/photos.ts`). The Worker holds the Unsplash key as the secret `UNSPLASH_ACCESS_KEY`
  (`npx wrangler secret put UNSPLASH_ACCESS_KEY`); Arabic clinic words become English terms, results are cached 6 h,
  each site has 20 searches per 10 min, and when Unsplash's hourly allowance is nearly used a platform-wide cool-down
  answers `try_later` («جرّب بعد شوية»). "No people" is on by default. Photos are hotlinked references (not in the
  100 MB) credited on the page; choosing one fires Unsplash download tracking.
  **Production step**: the key is a *demo* app (50 requests/hour for the whole platform). Apply for production at
  unsplash.com/oauth/applications (screenshots of the search with credits and of a published page footer) to get
  5,000/hour; no code change after approval.
- **Primitives**: `steps` element, `whatsapp_fill` button, `{doctor}` token, testimonials `single` (+ `treatment`),
  insurance `label`, `stats` kinds rating / years / cases.
- **Responsive**: phone < 640, tablet 640–1023 (portrait ≈768 stacks splits under 820), desktop ≥ 1024; header menu
  below 1140; stat bands, offer cards and steps are container-driven; touch targets ≥ 44 px under 1024 / coarse pointers.
  Check: `deno run -A tools/render_themes.ts <dir>/site --gaps && PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/responsive.mjs <dir>`
  (fails on sideways scroll at 360/390/768/1024/1440; screenshots in `<dir>/shots`).
- **Thumbnails per theme** (not run automatically): `node editor/dev.ts &` then
  `PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/library_thumbs.mjs <outdir> [atelier,clinical,…]` and upload
  each `<key>.webp` to R2 `platform/library/` as in the script header.
- **Browser check**: `GAPS=1 PORT=8791 node editor/dev.ts &` then `EDITOR_URL=http://localhost:8791 PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/editor_gaps.mjs <outdir>`.

## Library integration (spec 026, 2026-12-03, migration 20270503010100)

- **Wired**: every theme's `DESIGNS` (Bold's new set replaces the old one), its home and vertical `TEMPLATES` →
  `THEME_TEMPLATES` (10), its `LANDINGS` → `PAGE_TEMPLATES` (14 landings + 2 thanks pages). «Use this template» on the
  home page adds the template's other pages and its menu header (`PagesPanel.addTemplatePages`). Theme `photos.json`
  are merged into `starter-photos.json` with alt texts; each new photo's Unsplash download was fired once.
- **Example values**: typed prices (offers), quotes (testimonials) and payers (insurance / payments) of the library
  carry `example: true` (`src/examples.ts`); editing the value clears it. Before publishing the editor lists what is
  still an example («لسه فيه أسعار/آراء أمثلة — عدّلها أو أكّد») — a warning with «انشر كده», never a block.
- **New primitives**: insurance `variant: "payments"` (text chips, own label «طرق الدفع», `payments()` in the DSL),
  eyebrow `tag` (the offer pill above an H1), plate `frame` (calm before / after frames in the editor; a published
  before / after without pairs renders nothing), `stepsOf()` in the DSL, five-digit stripe numerals, no menu button
  when a header has no links (minimal chrome). Tap targets are ≥ 44 px at every width.
- **Render everything**: `deno run -A tools/render_all.ts <dir>/site` (every template page and landing with the fitting
  fixture: dental `test/fixtures/gaps.ts`, derma / family `test/fixtures/verticals.ts`; no portraits → letter plates).
  `test/browser/serve.mjs` serves it with a booking stub (online booking ON). Checks:
  `PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/responsive.mjs <dir>` (360/390/768/1024/1440: sideways
  scroll, tap targets < 44 px, one h1, alt), `test/browser/booking_hero.mjs <dir>` (the booking-first hero books against
  the stub), `test/browser/final_shots.mjs <dir>` (proof shots), and with `node editor/dev.ts &`:
  `test/browser/template_pages.mjs` (a whole-site template adds its pages).

## Infra round (2026-12-10): redirects, R2 cleanup, custom domains

- **Redirects** (`src/redirects.ts`): editor › Settings › «تحويل العناوين»: `from` (a path of the site) → `to` (a path or
  an absolute `https://` URL), 301 or 302, at most 100. Refused: `from` not starting with `/`, the home page, system paths
  (`/_…` — `/_api`, `/_editor`, `/_files`, `/_admin`, booking —, `/media/`, `/assets/`, `/q/`, `robots.txt`,
  `sitemap.xml`), duplicates (case / trailing slash / percent-encoding folded), loops. Stored in the home page's
  settings (`draft.page.redirects`, like favicon / GA4), published into the version as `_redirects.json` (never served:
  every `/_…` path is refused on the site origin) and answered by the Worker **before** the page lookup (301 `max-age=3600`,
  302 `no-store`; the visitor's query string is kept when the target has none). Changing a page's address on a published
  site offers «حوّل زوار العنوان القديم» (on by default; re-points older rules, no chains). The pre-publish check lists the
  rules and warns about a rule that hides an existing page or points at a page that does not exist. Tests:
  `test/redirects.test.ts`, `worker/infra.test.ts`.
- **R2 cleanup after a clinic is deleted**: triggers on `sites`, `organizations` and `site_domains` (migration
  `20270580010000`) write `platform_r2_cleanups` inside the deleting transaction (never a silent orphan). platform-admin
  `delete_clinic` then deletes the clinic's custom hostnames at Cloudflare and calls the Worker
  `POST https://static.<root>/_internal/purge {clinic_id}` with a 5-minute token (only its SHA-256 is stored in
  `platform_worker_tokens`, migration `20270580010100`; the Worker confirms it through sites-public `worker_token`; the
  Worker secret `PURGE_SECRET` is also accepted for hand runs). The Worker asks sites-public `purge_plan` and deletes
  `clinic/<org>/` (only once the clinic row is gone), `sites/<label>/` and `media/<label>/` (only for labels no site row
  uses), and KV `site:<label>` / `host:<domain>`, page by page (list 1000 → delete), within a budget; `complete: false` =
  call again; a repeat is harmless. Results go back with `purge_done`; the Worker's hourly cron (`17 * * * *`,
  `scheduled`) retries every pending clinic. Admin console › Sites › Storage cleanup: pending / done, **Retry now**, and
  **Orphan check** (`/_internal/orphans`: R2 folders with no clinic or site; **Clean up** turns one into a cleanup row,
  still guarded by the plan). Previews (`previews/<token>/`) expire by the bucket's 1-day lifecycle.
- **Custom domains** (Cloudflare for SaaS; owner steps in `docs/custom-domains-setup.md`): editor › Settings ›
  «دومين خاص بالعيادة» → Worker `/_admin/domain*` (editor session) → Edge Function `site-domain` (session + `sites.publish`
  in SQL `site_domain_door`; the app may call it with a member JWT and `org_id`). It creates the custom hostname (TXT
  validation; optional www ↔ apex partner that only redirects), stores `site_domains` with the records to show
  (`CNAME → sites.bondxtech.com`, ownership TXT, certificate TXT), checks on demand / every minute while the panel is open /
  hourly from the Worker cron, and removes (Cloudflare first). Block list and shape: `supabase/functions/_shared/domain_rules.ts`
  (shared with the Worker). The Worker maps a host outside the zone through `site_domain_resolve` (active rows only; KV
  `host:<host>`, refreshed each minute; unknown hosts cached as "none" for a minute) and serves the site there with the
  same-origin / Turnstile checks on the domain and the database asked with the subdomain. Once active: publish again (the
  canonical origin, sitemap, robots and OG use the domain: `site_canonical_host`), and the subdomain's pages 301 to it
  (pointer `cd` from `site_resolve`, owner toggle `redirect_subdomain`). Admin console › Sites › Custom domains: list and
  remove. Until SSL for SaaS is enabled and `CLOUDFLARE_API_TOKEN` is an Edge secret, the panel says "not available yet".
- **Tests**: `npm run test:worker` (`worker/infra.test.ts`: redirects; purge auth, only that clinic's keys, pagination,
  idempotent; orphans; custom host mapping, unverified hosts, partner 301, subdomain 301, panel auth).
