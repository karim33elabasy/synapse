# Contract: Worker `synapse-sites`

Route `*.bondxtech.com/*` (wildcard DNS, proxied). Site = the first label of the hostname. The apex, `www` and
reserved names answer 404 without touching KV or R2.

## Visitor

| Route | Answer |
|---|---|
| `GET /`, `GET /<page>/`, `GET /<lang>/…`, `GET /assets/*` | file of the live version from R2; edge cache keyed by version; `Cache-Control: public, max-age=60, s-maxage=86400, no-transform` for HTML (`no-transform`: Cloudflare injects nothing, e.g. no Web Analytics beacon, which the CSP would block), one hour for assets; `x-sites-cache: hit | miss` says whether the edge cache or R2 answered (T070). The live pointer is read from KV at most every 10 s per isolate. `GET /media/<file>`: edge-cached too, nothing for a `taken_down` site. Unknown path: the site's 404 page. No live version or `taken_down`: a neutral "not available" page (`noindex`) |
| `GET /_preview/<token>/…` | preview files, `noindex`, `no-store`, 404 after 1 hour and for a `taken_down` site |
| `GET /_api/state` | `{form: "open" | "closed", turnstile: "<site key>"}` from the KV pointer (no database) |
| `POST /_api/form` | JSON ≤ 4 KB, same-origin (`Origin` = the site), `Content-Type: application/json`. Checks in order: size, origin, honeypot field empty, time since page load ≥ `min_seconds`, Turnstile token (always required), IP limit. Then `sites-public`. Answers `{ok}` or `{ok:false, code}`; 429 for `limited` |

| `GET /_api/booking/options` | `site_booking_options` through `sites-public`; edge cache 60 s per site and version; a closed form or a site not live: `{ok: true, open: false, doctors: []}` |
| `GET /_api/booking/slots?doctor=&branch=&service=&from=&to=` | `site_booking_slots`; ids and dates checked by pattern first, `from` / `to` within yesterday … 120 days ahead (`400 invalid`); edge cache 15 s per site and query |
| `POST /_api/booking/book` | JSON ≤ 4 KB, `Origin` = the site. Same order as the form: size, origin, site live and form open, honeypot (`website`) and `elapsed_ms` (else a silent neutral answer), Turnstile token (always), IP limit; then `site_book` (phone, site, monthly cap and the rest in SQL). Never cached. Answers the neutral result `{ok, kind, confirm, code_fallback?, doctor_id, branch_id, day, time? / period?, number?, est?, neutral?, ref?}` (T070 F1: where `online_who` is existing / new, the same `{kind: requested, confirm: reception, neutral: true, ref}` for everyone) or `{ok: false, code}` (`taken`, `invalid`, `closed`, `limited` 429, `origin` 403) |

The two reads refuse a browser request marked `Sec-Fetch-Site: cross-site` (403) and allow 60 per minute per IP and
data centre. T070 F2: over the monthly view cap (pointer `vo`, or `vl` used up by the isolate's own visit count) the
form and booking answer `closed` (`/_api/state` → `form: closed`), pages are still served, and `/media/*` answers 404 to
obvious bots (`BOT` user agents) (rate-limit binding `READ_LIMIT`, shared by the data centre's isolates; `/q/<code>.svg` and `/_api/wa-code`
use it too). Everything else: 404. `robots.txt` and `sitemap.xml` are generated per version.

## Member (`Authorization: Bearer <member JWT>`; CORS for the app only)

| Route | Does |
|---|---|
| `POST /_admin/preview` `{org_id}` | `site_publish_begin(preview)` → validate → render → `previews/<token>/…` → `{url}` |
| `POST /_admin/publish` `{org_id}` | `site_publish_begin` → validate → render → write every file under `sites/<slug>/<n>/` → `site_publish_commit` → write the KV pointer → `{number, url}` |
| `POST /_admin/rollback` `{org_id, number}` | `site_rollback` → write the KV pointer |
| `POST /_admin/unpublish` `{org_id}` | `site_unpublish` → delete the KV pointer → `{state: "draft", url}` (the site shows the neutral "not available" page; other data centres within about a minute) |

`org_id` here only tells SQL which of the member's clinics is meant; SQL checks the membership and the key.
Errors: `not_allowed` (403), `invalid_site` (422) as `{code, errors: [{path, code}] (≤ 50), detail}` where
`detail` names the first three, e.g. `pages[0].draft.sections[2].content.title.ar too_long`, `version_conflict` (409),
`consent_missing` (422, publish only) as `{code, items: [{page, section, type, item, code}], detail}` naming each
testimonial without consent or before / after pair without a recorded consent (T040).

## Bindings and secrets

`SITES` (R2 bucket `synapse-sites`), `SITES_KV` (hostname → live pointer); vars `SUPABASE_URL`, `SUPABASE_ANON_KEY` (publishable), `ROOT_DOMAIN`,
`TURNSTILE_SITE_KEY`; secrets `SITES_SECRET` (shared with `sites-public`), `TURNSTILE_SECRET`, `IP_SALT`.

## Edge Function `sites-public` (`verify_jwt` off; header `x-sites-secret`)

`POST {action: "resolve" | "form" | "stats" | "booking_options" | "booking_slots" | "book", …}` → the public SQL
functions. `booking_slots` takes `host, doctor_id, branch_id?, item_id?, from?, to?` (uuids and dates by pattern);
`book` takes `host, payload, ip_hash, ua` and forwards only the payload keys of `site_book`, strings within their limits
(anything else: `invalid`). A wrong secret: 404.

## Editor (phase 2, US5; `sites/worker/editor_routes.ts`)

### Opening the editor (the app)

`POST /_admin/editor-session` with `Authorization: Bearer <member JWT>` and JSON `{org_id, page?}` → `200 {url, expires_in: 120}`
where `url` is `https://<subdomain>.bondxtech.com/_editor/?s=<64 hex>[&page=<slug>]`: a one-time link. `page` (optional; absent
or `""` = home) is a slug `[a-z0-9-]{1,40}` of one of the site's pages, checked with the member's JWT before the link is
made (`invalid_value` 400 for a bad slug, `page_not_found` 404 for an unknown one); the editor then opens on that page (SQL `site_editor_link_create`,
`sites.edit`; only its SHA-256 is stored), single use, 2 minutes, bound to the member, the clinic and the site. Errors
`{code}`: `unauthorized` 401, `not_allowed` 403, `needs_site` 404, `limited` 429 (20 links per member per 10 minutes),
`invalid_value` 400. The JWT never appears in a URL.

`GET /_editor/?s=<link>[&page=<slug>]` (the WebView opens it) → SQL `site_editor_open` (link → session, 4 hours) → `303` to
`/_editor/` (`/_editor/?page=<slug>` when `page` is a slug; the editor falls back to the first page when the site has no such page)
with `Set-Cookie: __Host-synapse_editor=<64 hex>; Path=/; Max-Age=14400; Secure; HttpOnly; SameSite=Strict` (host-only:
that subdomain only). A used, expired or foreign link: `403` page. `GET /_editor/` and `/_editor/assets/<file>` (the ES
module entry `editor.js`, its lazily loaded chunks `c-<hash>.js` and `editor.css`; names fixed by the build, anything
else 404) without a valid session: `401` page (the cookie is cleared). The editor page: `Cache-Control: no-store`,
`X-Robots-Tag: noindex, nofollow`, `Referrer-Policy: no-referrer`, `X-Frame-Options: DENY`, CSP
`default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self' data:;
connect-src 'self'; frame-src 'self' blob:; child-src 'self' blob:; worker-src 'none'; manifest-src 'none';
form-action 'none'; base-uri 'none'; frame-ancestors 'none'`; the CSRF token is in `<meta name="synapse-csrf">`.

### Editor API

With the cookie, every call also needs `x-csrf: <meta value>` (HMAC of the session under the Worker secret), `Origin`
absent or the site and `Sec-Fetch-Site: same-origin`; the Worker calls `site_editor_call(session, host, action, args)`
with its secret in the header `x-sites-secret` (SQL checks the session, its site = the host, the member is active and
holds `sites.edit`, then acts as that member). The app may call the same routes with its JWT instead (`org_id` in the
body or `?org_id=`). Uploads take the cookie only.

| Route | Body → answer |
|---|---|
| `GET /_admin/pages` | → `{site: {id, subdomain, root_domain, default_lang, extra_langs, theme, settings, state, live_version, draft_rev}, languages: [{code, dir, name}], pages: [{id, slug, kind, title, position, draft, rev, draft_at}], data, page_codes, media: [Media], limits, online_booking: {doctors, instant, request}}` |
| `PUT /_admin/pages/<id>` | `{rev, draft, title?, slug?}` → `{id, rev, slug, title, draft_at}` |
| `POST /_admin/pages` | `{site_rev, kind: "page"\|"landing", slug, title, draft?}` → `201 {id, rev, slug, kind, title, position, draft, site_rev}` |
| `DELETE /_admin/pages/<id>?site_rev=N` | → `{site_rev}` (home refused: `not_allowed`) |
| `PUT /_admin/pages/order` | `{site_rev, ids: [every page id]}` → `{site_rev}` |
| `PUT /_admin/theme` | `{site_rev, theme: {palette?, font?, corners?, style?}}` → `{site_rev, theme}` |
| `GET /_admin/media` | → `[Media]` |
| `POST /_admin/media/upload-url` | `{type: "image/webp"\|"image/jpeg"\|"image/png", bytes ≤ 5242880}` → `{url: "/_admin/media/upload?t=…", file, expires_in: 300, max_bytes}` |
| `PUT /_admin/media/upload?t=…` | raw image bytes (`x-csrf`) → `201 Media` |
| `POST /_admin/editor-session/end` | → `{ok: true}`, cookie cleared |
| `GET /_admin/consents` | → `{consents: [{id, kind, subject_label, scope: {what, how}, recorded_at, recorded_by, withdrawn_at}]}` (T040) |
| `POST /_admin/ai` | cookie only: `{action: "draft_page", kind: "page"\|"landing", prompt ≤ 500}` → `{ok, title, draft, notes, quota}`; `{action: "rewrite_section", mode: "improve"\|"shorten"\|"translate", from?, to?, section}` → `{ok, section, notes, quota}` (forwarded to `sites-ai`; errors `invalid_input` 400, `quota_day` / `quota_month` 429, `try_again` 502, `ai_off` / `ai_busy` 503) |
| `GET /_admin/ai/quota` | cookie only → `{quota: {day_used, day_max, month_used, month_max, left}}` |
| `GET /_admin/code-check` | cookie only (spec 025) → `{ok: true}`, or `not_allowed` 403 (no `sites.custom_code`) / `custom_code_off` 403; the editor hides the custom code element and ready sections holding one when refused |
| `POST /_admin/consents` | `{kind: "before_after"\|"testimonial"\|"photo", subject_label (initials / first name ≤ 40, no digits), what ≤ 200, how: "paper"\|"whatsapp"\|"verbal"\|"form"}` → `201` the row |

Spec 025 Phases C–D add picture delete / folders / size variants, version history and `GET /_lib/<key>.webp`: see
`builder-v2.md` (Worker HTTP). `GET /media/<32 hex>-<480|960|1600>.webp` serves a picture's size variants.

`Media = {file, url: "/media/<32 hex>.<ext>", type, bytes, width, height}` (spec 025 adds `alt, fx, fy, folder, variants,
variant_bytes, refs, derived_from, by`). Drafts are checked with `validateSite` before
SQL sees them (`422 {code: "invalid_site", errors: [{path: "sections[2].content.title.ar", code}], detail}`; paths are
relative to the page). Errors `{code}`: `unauthorized` 401, `origin` / `csrf` / `not_allowed` / `upload_expired` 403,
`not_found` / `needs_site` 404, `version_conflict` / `slug_taken` 409, `too_large` 413, `not_image` / `bad_image` /
`animated` / `too_big_side` / `type_mismatch` 415, `slug_invalid` / `slug_reserved` / `too_many` / `quota` /
`invalid_value` 422. `version_conflict` means the page (rev) or the page list / theme (`site_rev`) changed meanwhile:
reload, or save the draft as a new page; nothing is overwritten.

Uploads: the type comes from the bytes (JPEG, PNG, WebP only; no SVG / GIF / animation), at most 5 MB and 8000 px a
side, metadata (EXIF, XMP, ICC, comments, text chunks) and trailing bytes removed, the clinic's 100 MB quota (spec 025;
size variants count) (`site_media_quota`). Stored in R2 `media/<subdomain>/<file>` (never Supabase Storage). `GET /media/<file>` serves it
publicly (unguessable name; `immutable`; `Content-Security-Policy: default-src 'none'; sandbox`; 404 while the site is
taken down).

### Bridge (editor ⇄ app)

Editor → app: `window.flutter_inappwebview.callHandler("synapseEditor", msg)`, `msg` one of
`{v: 1, type: "ready", site}`, `{v: 1, type: "saved", page, rev, at}`, `{v: 1, type: "publish"}` (Publish pressed: the
app calls `POST /_admin/publish` with its JWT — the editor session cannot publish), `{v: 1, type: "close", saved}`.
App → editor: `window.synapseEditorHost({type: "published", number, url})` or
`window.synapseEditorHost({type: "publish_failed", code})` (evaluateJavascript). Spec 025 T304: editor → app
`{v: 1, type: "rollback", number}` (the app confirms and calls `POST /_admin/rollback` with its JWT), app → editor
`{type: "rolled_back", number, url}` / `{type: "rollback_failed", code}`. The host allows navigation only to
`https://<subdomain>.bondxtech.com/_editor/…` and handles only these messages.

Files (every upload; the editor never activates an `<input type=file>` inside the app — the macOS web view's open
panel crashed the app). App → editor right after `ready`: `{type: "host", v: 1, caps: {pick: true, maxBytes: 26214400,
maxFiles: 12}, platform}`; the editor may also ask `{v: 1, type: "caps"}` (the same object is the handler's return value;
an older app answers nothing → no `caps.pick`). Editor → app: `{v: 1, type: "pick", id, accept: ["image/jpeg",
"image/png", "image/webp"], multiple}` (`id` `[A-Za-z0-9_-]{1,64}`); the handler returns `{accepted: true}` at once and the
app opens the device's own picker (`file_selector` on Windows / macOS / Linux, `image_picker` for pictures on Android /
iOS). App → editor, one `evaluateJavascript` each, in order: `{type: "picked", id, index, total, name, mime, size, seq,
chunks, last, skipped, chunk}` (`chunk`: base64 of ≤ 384 KiB of file `index`; `skipped`: files left out for size > 25 MB,
type, count > 12 or > 100 MB in all), or `{type: "pick_cancelled", id}`, or `{type: "pick_failed", id, code}` with `code`
`too_large` | `not_allowed` | `busy` (a picker is open, or one was cancelled < 1 s ago) | `unavailable` | `unreadable`.
The editor turns the pieces into `File`s and uploads them as usual (resize → WebP sizes → signed upload). In a browser
`pickFiles()` uses a transient file input. Every web view of the app also gets a guard script at document start (all
frames) that sends any file input's activation to the app's picker through the handler `synapseFiles` (same `pick`
request; answers to `window.__synapseHostFiles`), sets the input's files and fires `input` / `change`.

## Landing pages measured to the cash drawer (phase 2, US6)

| Route | Answer |
|---|---|
| `GET /q/<code>` (6 of `[a-z0-9]`) | `302` to the code's page `?utm_source=qr&utm_medium=print&utm_campaign=<code>` and one scan counted (`sites-public` `qr` → `site_qr_hit`; crawlers redirected, not counted; 30 / minute per IP); a retired code → `/`; unknown code, other shape or a site not live → `404` |
| `GET /q/<code>.svg` | the QR image of `https://<host>/q/<code>`, drawn by the Worker (`src/qr.ts`, level M, no third party); `image/svg+xml`, a day's cache; site not live → `404` |
| `GET /_api/wa-code?page=&c=` | `{ok, wa}`: the page's WhatsApp code for campaign `c` (T043), cached a day; the form script swaps it into `wa.me` links when the address has `utm_campaign` |

A / B: a page A under test (KV pointer `ab`, from `site_resolve`) gets a first-party cookie `sv_<slug|home>=a|b`
(30 days, `Secure; HttpOnly; SameSite=Lax`, no personal data); a new visitor is split 50/50; B's file is served at A's
address, `Cache-Control: private, max-age=0`, `Vary: Cookie`. Visits are counted under the slug served (B's own slug).
B's page is `noindex`, its canonical is A, it is not in the sitemap.

Pixel: when the pointer's `px` is set (a valid id and the clinic's ads connection live and connected), HTML answers carry
a CSP with `https://connect.facebook.net` (script, connect) and `https://www.facebook.com` (img, connect) only; the
page loads `assets/px.js` (our loader: `autoConfig` off, `PageView`, and the generic event `sites.meta_event` with the
form's `event_id` and no parameters). Never on a preview, a 404 page or a page / subdomain holding a health word. The
form sends `event_id` (UUID) to `/_api/form`. Publish and rollback write the full pointer from `site_resolve`; the
renderer gets `pixel` and `variants` from `site_publish_extras`.

Urgent visit (US10): `GET /_api/booking/options` branches and `GET /_api/booking/slots` may carry
`urgent: {fee, left, until}`; `POST /_api/booking/book` accepts `urgent: "1"` (only that value) and answers
`{…, urgent: true, fee}` when booked. The widget lists "كشف مستعجل النهارده" first among the days with the fee and the
hour it is offered until.

## Edge Function `sites-ai` (US7; `verify_jwt` off, callers checked inside)

`POST https://<project>.supabase.co/functions/v1/sites-ai`. The app: `Authorization: Bearer <member JWT>` and
`org_id` in the body (SQL `site_ai_begin` / `site_ai_quota` check `sites.edit` / `sites.view`). The editor: through the
Worker (`/_admin/ai`) with `x-sites-secret`, `x-editor-session`, `x-site-host` (SQL `site_editor_more`). Neither → `401`.
Bodies as `/_admin/ai` above plus `{action: "quota"}`. The Gemini key is read from Vault (`ai_key`) by the function only;
the model's answer is checked by `cleanAiDraft` / `cleanAiSection` (sites/src/ai.ts) and `validateSite`; nothing is
saved or published by the function. Allowance: per clinic per day / month (`sites.ai_daily` 10, `sites.ai_monthly` 40),
rows in `site_ai_usage`; each call also counts in `ai_usage` and is logged in `ai_calls` (purpose `site_draft` /
`site_rewrite`).
