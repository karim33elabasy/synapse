# Spec 024: security review of the public surface (T070)

Date 2026-12-01. Scope: the Worker `synapse-sites` (`sites/worker/*`), the renderer and page scripts (`sites/src/*`),
the editor (`sites/editor/src/*`), the Edge Functions `sites-public` and `sites-ai`, and every 024 SQL table and
function on project `cusbnavrvygblecvqlcj`. Method: code read as an attacker, catalog queries on the live database,
pgTAP, and a handful of harmless requests against `https://elmagd.bondxtech.com` (no rows written by the live checks).

Tests that prove the items below:

- `sites/worker/guards.test.ts`, `editor.test.ts`, `us6.test.ts`: `npm run test:worker` 17/17
- `sites/test/*.test.ts` (renderer escaping, CSP, schema, pixel, A/B): `deno test --no-check --allow-read test/` 30/30
- `supabase/tests/024_sites_security.test.sql` (new, T062 + T070): 36/36 (run 2026-12-02 against the applied F1/F2 migrations with the no-show change included) (run with `tool/pgtap_wrap.py` + MCP
  `execute_sql`; the whole run is one transaction that is rolled back, so no test rows are kept)
- the existing 024 pgTAP files: `024_sites`, `024_site_book`, `024_online_booking`, `024_site_reports`, `024_sites_more`

## Findings

| # | Severity | Finding | State |
|---|---|---|---|
| F1 | medium | **Patient enumeration through booking answers.** With `online_who` = `existing` / `new`, `site_book` answered `booked` or `requested` depending on whether the phone is a patient of the clinic: anyone passing Turnstile could test a stranger's phone. The no-show rule (`online_no_show_limit`, default 2) likewise revealed whether a phone had recent no-shows. | **Fixed for patient status** (`20270325010000_sites_sec_neutral_answer` + `20270325010200_sites_sec_no_show_answer`, applied): where `online_who` is existing or new every success is the same neutral answer `{ok, kind: requested, confirm: reception, neutral: true, ref, doctor_id, branch_id, day, time / period, urgent?, fee?}` (no number, estimate or code fallback); the server still books the eligible person at once and makes a request + desk task (with the `ref`) for the other; both run the same path to the end. **No-show disclosure accepted by the owner on 2026-12-02** (option C): with `online_who` = all the answer is the real one (instant confirmation with time / number / estimate; a phone over the no-show limit gets the request answer). Proof: `024_sites_security` 24-29 and 36 (patient vs stranger under `existing` and under `new`: byte-identical apart from `ref`; server outcomes still differ; default no-show limit: clean phone instant, phone over the limit request, neither neutral). Residual (low): with who = all, a visitor who already has an appointment that day with that doctor gets a request instead of an instant booking. |
| F2 | medium | **Monthly caps were off**: `submission_cap` / `view_cap` null, `view_cap` read by nothing, no 80 % alert. | **Fixed** (`20270325010100_sites_sec_caps`, applied): defaults 1,000 submissions and 200,000 views per site per month (`platform_settings.sites`, used where the site's own cap is null; new `sites.view_cap`, set per site with `platform_site_set {view_cap}`, audited). Enforcement without a database call per page: the Worker counts views in memory and flushes them with the stats batch; `site_resolve` (≤ once a minute per site and data centre) closes `form` at the cap and gives `vl` (views left, rounded) / `vo`; the Worker also closes as soon as its own count passes `vl`. **Chosen behaviour over the cap**: pages stay up (edge-cached), form and booking answer `closed`, `/media/*` answers 404 to `BOT` user agents; raising the cap reopens at the next refresh. Alerts: one `platform_audit` row per site, kind and month at 80 % and 100 % (`site_cap_80` / `site_cap_100`, the console's existing spend-alert mechanism), listed by `platform_sites` (`alerts`, `month_views`, `views_cap`). Proof: `024_sites_security` 30-35; live: `site_resolve('elmagd…')` → `vl` 199000, `vo` false, form open; `guards.test.ts` view-cap case. Console UI (`admin/`) does not yet show the new `alerts` field (not in this change's paths). |
| F3 | medium (cost) | Every page, asset and image request read the KV pointer (and `/media/*` read R2 every time, with no edge cache): a bot loading pages costs a KV read per request and an R2 read per image. | **Fixed**: pointer kept 10 s per isolate (`index.ts` `readPointer`), `/media/*` edge-cached (`editor_routes.ts` `serveMedia`), `x-sites-cache: hit|miss` on pages, assets and media. Measured live: three page loads and two asset loads all `x-sites-cache: hit`. |
| F4 | low | CSP violation on every page view: Cloudflare Web Analytics auto-injects `static.cloudflareinsights.com/beacon.min.js` into HTML responses, which `script-src` blocks (the beacon never worked; the console shows errors). | **Fixed** without widening the CSP and without zone changes: HTML responses (pages, the not-available page, the A/B pages, the editor) carry `Cache-Control: …, no-transform`, which stops Cloudflare from injecting the beacon (and email obfuscation / Rocket Loader scripts). Verified live with a browser user agent: beacon present before, absent after. The `connect-src data:` violation seen on desktop was not reproduced here; it comes from a third-party script (Turnstile or the beacon); left as is (not widened). |
| F5 | low | Booking reads (`options`, `slots`), `/q/<code>.svg` and `/_api/wa-code` were limited per isolate only (memory), and `slots` accepted any `from` / `to`, so random dates multiplied cache keys into database calls. | **Fixed**: rate-limit binding `READ_LIMIT` (60/min per IP per data centre, shared by isolates) with the memory count as fallback; `slotsQuery` refuses dates before yesterday or more than 120 days ahead (`guards.ts`, test in `guards.test.ts`); the QR image is drawn once per code and data centre (edge cache). |
| F6 | low | `/_preview/<token>/` ignored a platform takedown (previews live 1 hour behind a 128-bit token). | **Fixed**: refused when the pointer is `taken_down`. |
| F7 | low | `sites-public` and `sites-ai` (verify_jwt off) call `sites_secret_ok` in SQL for every request that carries a 32–200 character `x-sites-secret` that is not the cached good one: an outsider can make each request cost one database call (no data exposed: wrong secret = 404). | Open. Proposed fix: compare against a SHA-256 kept in a function secret (env) first and call SQL only on a match, or refuse after N failures per isolate per minute. |
| F8 | low | Desk bookings (app sync) do not take the `site_book` day lock, so a desk write and a website booking in the same instant can both take the last place. The conflict is recorded by the existing `appointments_detect_conflicts_*` triggers (`booking_conflicts`) and shown to the desk; two website visitors cannot both get it (lock + re-check, test 2/3). | Accepted (offline-first desk); documented. |
| F9 | low | Visit and form-open counters can be inflated by a client that sends a browser user agent (stats only, no cost beyond Worker requests; the `Referer` drives form-open counts). | Open; accept or count only after the page's script runs. |
| F10 | low | Login-CSRF style: a member of clinic A can send their own one-time editor link to someone else, who then edits clinic A's site in their browser (host-only cookie: no effect on any other subdomain). | Accepted (no cross-tenant effect). |
| F11 | low | `npm audit` (dev / build only): `ws` via `wrangler`/`miniflare` (high, DoS of the local dev server), `uuid` via `@measured/puck` (moderate; buffer argument not used). Nothing ships in the Worker runtime except the editor bundle's puck code. | Open; upgrade when puck / wrangler release fixes; versions are pinned (`package.json` exact, lockfile). |
| F12 | info | SEC-019 says "re-encoded on the server"; the Worker rebuilds the file from the chunks an image needs (drops EXIF/XMP/ICC/comments and trailing bytes) but keeps the pixel data as sent (the browser re-encodes to WebP before upload). | Accepted; a real re-encode needs an image service. |
| F13 | info | Older tables `booking_conflicts` and `booking_policy_settings` (spec 010) still have default `anon` / `authenticated` write grants; RLS (select-only policies) blocks them. | Outside 024; tidy with a REVOKE migration later. |
| F14 | info | WhatsApp code confirmation (SEC-015 / SEC-025) is not built: `online_confirm = wa_code` falls back to reception confirmation (`code_fallback`). No message is sent, so no message-money abuse is possible today. | Open until the code flow is built (then needs the per-phone / per-IP / per-site / per-day limits). |

## SEC-001 … SEC-030

| SEC | Where enforced | Proof |
|---|---|---|
| 001 tenant isolation, RLS | every 024 table has `org_id` (except the platform lists `site_languages`, `site_templates`, `site_reserved_names`, `site_secrets`), RLS on, select-only policies `has_permission(org_id, 'sites.view')`; no table grant to `anon`, no insert / update / delete for `authenticated`; all writes through SECURITY DEFINER functions with `search_path = ''` that check `has_permission` | `024_sites_security` test 20; `024_sites.test.sql` (two clinics); catalog query in this review: 22 tables, all RLS, policies listed |
| 002 no client ids | Worker drops unknown keys (`guards.ts` `checkForm` / `checkBook`, `FORM_KEYS` / `BOOK_LIMITS`), `sites-public` forwards listed keys only, SQL resolves the site from the host (`_site_live`, `_site_host_label`) | `guards.test.ts` (org_id dropped), `024_sites_security` test 23 (org_id / site_id in the payload ignored) |
| 003 slot answers | `site_booking_slots` / `site_booking_options` check the doctor belongs to the host's clinic and is `shown_online`, branch via `_site_doctor_branches`; answer holds dates / times only | `024_site_book` 1-3; live `GET /_api/booking/options` shows names, titles, branches only |
| 004 stats / leads | read through RLS (`sites.view`) and member functions; Worker writes stats only via `sites-public` with the secret | catalog query; `024_site_reports.test.sql` |
| 005 narrow surface | public writes: `site_form_submit`, `site_book`, `site_stats_add`, `site_qr_hit`, `site_wa_code` (service role only); the only anon-callable 024 functions are `site_editor_open/call/more`, each refusing without the Worker secret header (`_site_worker_ok`) | `024_sites_security` 21-22; live: `POST /rest/v1/rpc/site_editor_open` with the publishable key → `not_found`; `rpc/site_book` → `42501` |
| 006 no SQL from input | no `execute` / `format` in any 024 function body (catalog scan `prosrc ~ execute`); Worker and Edge use PostgREST RPC with JSON args; jsonb read with `->>` only | catalog query in this review |
| 007 schema + body size | Worker `readLimited` before parsing (form / book 4 KB, admin 2 KB, editor 220 KB, upload 5 MB), field limits, patterns; `sites-public` 8 KB / 64 KB; SQL re-checks | `guards.test.ts`; live: 5 KB form → 413, no content type → 415 |
| 008 secrets | Worker secrets `SITES_SECRET`, `TURNSTILE_SECRET`, `IP_SALT` (names confirmed with `wrangler secret list`); Gemini key in Vault (`ai_key`); `site_secrets` stores only SHA-256; `wrangler.toml` holds public values only | grep of the repo and of the built Worker bundle for key patterns: none; Worker logs contain codes, paths and SQL messages only, never bodies or headers |
| 009 Turnstile, honeypot, time | `apiForm` / `apiBooking`: honeypot + `elapsed_ms` → silent ok; Turnstile verified server-side with hostname check (`turnstileOk`) | `guards.test.ts` |
| 010 rate limits | edge: `FORM_LIMIT` (5/min per salted IP hash, `cf-connecting-ip` only, X-Forwarded-For never read), `READ_LIMIT` (new); SQL: `site_ip_hits` 5/min, 30/day per IP, 3/day per phone, 120/h per site | `024_sites.test.sql`; code read |
| 011 submission cap | `site_book` / `site_form_submit` close the form at the cap and audit `form_closed_cap`; default 1,000 / month; 80 % / 100 % alerts (`_site_cap_alerts`) | `024_sites_security` 30, 34; F2 fixed |
| 012 view cap | `site_resolve` (`form` closed, `vl`, `vo`), Worker `viewCapOver` (`guards.ts`) on `/_api/state`, form, booking and bot media; default 200,000 / month | `024_sites_security` 31-35; `guards.test.ts`; F2 fixed |
| 013 edge cache | pages / assets / media from the Cache API keyed by version (`serveSite`, `fromStore`); options 60 s, slots 15 s | live: `x-sites-cache: hit` (F3) |
| 014 known paths only | `fileFor` (safe characters, no `..`, no dot files), `_` paths 404, R2 never listed, drafts and old versions not addressable (pointer → version) | `guards.test.ts`; live: `/.env`, `/sites/`, `/..%2f` → 404 / 400 |
| 015 WhatsApp code limits | not applicable yet | **F14** |
| 016 escaping | `src/escape.ts` (`escHtml`, `escAttr`, `jsonAttr`, `safeUrl` https / tel / mailto / wa.me only, `safeImage`); no JSON-LD and no inline script; CSS values from fixed palettes / `#hex` checked; page scripts write with `textContent`, links only from server config or a `^SP-[A-Z0-9]{6}$` code | `render.test.ts` (XSS payloads in every field); code read of `client/form.ts`, `client/booking.ts` |
| 017 CSP | `render.ts` `CSP` (header and meta): `default-src 'none'`, scripts self + Turnstile (+ Meta only when a pixel is on), `frame-ancestors 'none'`; editor `EDITOR_CSP`; media `default-src 'none'; sandbox`; QR svg `sandbox` | `render.test.ts`; live headers |
| 018 pixels | id by pattern (`META_PIXEL_ID`), loader is our own `px.js`, never on health-word pages | `render.test.ts` pixel cases |
| 019 uploads | signed upload URL bound to session, site, name, type, size, 5 min (`session.ts` `signUpload` / `checkUpload`); type from bytes (`media.ts` `sniff`), SVG / GIF / animation refused, metadata dropped; served with the stored allow-listed type, `nosniff`, `sandbox` | `editor.test.ts`; **F12** |
| 020 CSRF / origin | public writes: `Origin` = the site, `Content-Type: application/json`; reads refuse `Sec-Fetch-Site: cross-site`; admin: CORS allow-list (`ADMIN_ORIGINS`, empty = app only) and member JWT; editor: `__Host-` cookie `Secure; HttpOnly; SameSite=Strict` + `x-csrf` HMAC (constant-time `same`) + same-origin | live: cross-origin form / admin / editor-session → 403; cookie without csrf → 403 `csrf` |
| 021 editor link | one-time 64-hex link, SHA-256 stored, 2 min, used once (`site_editor_open` sets `used_at` under `for update`), bound to host; 303 removes it from the URL; `Referrer-Policy: no-referrer` | live: replayed / unknown link → 403; `editor.test.ts` |
| 022 no patient data in R2 | renderer reads `_site_data` (clinic, doctors, services, branches, hours); testimonials / before-after need a consent (`site_consent_check` on publish) | `024_sites_more.test.sql` consent cases |
| 023 consent | consent text + privacy link in the form and booking widget; `consent_version` stored per submission | `render.test.ts`; `site_submissions.consent_version` |
| 024 retention | IP kept only as a salted hash (Worker), `sites_life_rule` (pg_cron `sites-life-rule` daily 02:40) clears `ip_hash` after 30 days and `site_ip_hits` after a day; user agent not stored | cron query in this review |
| 025 phone verification | not built (`code_fallback`) | **F14** |
| 026 reserved names | Worker `RESERVED` + label pattern (`siteLabel`: `[a-z0-9-]`, no `--`, so no `xn--` punycode / homographs); SQL `_site_check_subdomain` (table `site_reserved_names`, `synapse|bondx` anywhere, 12-month hold) | `guards.test.ts`; live: `admin.`, `xn--mgb.` → 404 |
| 027 takeover | one wildcard route to the Worker; unknown labels → 404 without KV / R2 (DB refresh capped 30/min per isolate); deleted names held 12 months | live: unknown label → not-available page |
| 028 audit | `site_audit` (publish, rollback, unpublish, template, theme, pages, settings / pixel, consent, editor opened, image, cap closed, platform takedown / reopen / cap changes in `sites_platform`); online-booking settings through `set_booking_policy` → `audit_log` `booking_policy.set` (also used by `apply_online_preset`) | code read; `024_sites.test.sql` |
| 029 report link + takedown | footer "Report this page" (`footer.ts`); takedown: `site_resolve` → pointer `taken_down` within about a minute; pages, `/_api/*`, `/q/*`, `/media/*` and now `/_preview/*` refuse | code read; F6 |
| 030 pinned deps | `sites/package.json` exact versions + lockfile; the editor is served by the Worker from its own bundle (`/_editor/assets/*`, CSP `script-src 'self'`) | **F11** |

## Other checks

- **Cache keys**: built from the host label (validated), version number and canonical parameters only; query strings never
  enter page cache keys; A/B answers are `private` with `Vary: Cookie`; `/_api/*` answers `no-store`; booking writes are
  never cached; only `ok` / `closed` read answers are cached.
- **Open redirects**: `/q/<code>` targets only `/` or `/<slug>/` with a fixed `utm` string (`qrTarget`); the editor 303
  goes to `/_editor/` or `/_editor/?page=<[a-z0-9-]{1,40}>`; language links are rendered paths.
- **SSRF**: the Worker fetches only `SUPABASE_URL` and Turnstile; `sites-ai` fetches only the Gemini host with a model
  name checked by pattern; no user URL is ever fetched (map links and pixel ids are rendered, not fetched).
- **AI path**: key only in the Edge Function; the owner's text is fenced data; the answer must pass `cleanAiDraft` /
  `cleanAiSection` (library sections, no links / markup / images) or nothing is returned; quota per clinic per day and
  month in SQL (`site_ai_begin`), checked as the member or the editor session.
- **Idempotency and races**: `site_book` takes `pg_advisory_xact_lock` on `(site, idem)` and on `(clinic, doctor,
  branch, day)`, re-reads capacity, the urgent cap and the monthly cap after the lock (`sites … for update`);
  `024_sites_security` 1-4 and 17-19, `024_site_book` 5-7, 11-12. Two sessions could not be opened from the MCP tool
  (dblink needs a password to connect back), so the lock is proven by ordering (pg_locks shows it held until the
  transaction ends) and by the sequential outcomes.
- **Secret path**: `x-sites-secret` is compared as SHA-256 in SQL (timing of the raw secret not observable); the Worker
  sends it only to `SUPABASE_URL` in a header; calling PostgREST directly with the publishable key reaches only the
  three editor doors, which answer `not_found` without it.

## Live checks run (2026-12-01, all read-only)

`POST /_api/form` with `Origin: https://evil.example` → 403 `origin`; without JSON content type → 415; 5 KB body → 413;
`GET /_api/booking/options` with `Sec-Fetch-Site: cross-site` → 403; `POST /_admin/publish` from another origin → 403,
without a JWT → 401; `POST /_admin/editor-session` from another origin → 403; `/_editor/?s=zz` and a never-issued link →
403; `/_admin/pages` with a cookie and no `x-csrf` → 403; `/.env`, `/sites/`, `/..%2f..%2fsites/` → 404 / 400;
`/q/zzzzzz` → 404; `/_preview/<zeros>/` → 404; `/media/<zeros>.webp|.svg` → 404; `xn--mgb.`, `admin.` → 404; unknown
label → not-available page; PostgREST `rpc/site_editor_open` → `not_found`, `rpc/site_book` → 42501, `sites` /
`site_submissions` → 42501; `functions/v1/sites-public` without / with a wrong secret → 404; `sites-ai` without a caller
→ 401. After the deploy: three page loads → `x-sites-cache: hit`, no beacon in the HTML; `slots` with `from=2020-01-01` → 400.

## 025 Custom code element (2026-12-02)

- **Isolation**: code never enters the clinic page. It is a static file on `https://<sub>--code.<root>/` framed with
  `sandbox="allow-scripts allow-forms allow-popups allow-popups-to-escape-sandbox"` (no `allow-same-origin`, no top
  navigation) and served with a CSP `sandbox` header, so it runs in an opaque origin even if opened directly.
  `sites/test/browser/code_sandbox.mjs` (Chromium): `parent.document`, `document.cookie`, `localStorage` and
  `top.location` are all blocked; `self.origin` is `null`; the height message is clamped to 4000 px.
- **Who**: permission `sites.custom_code` (owner only by default), checked on every save of a page that holds a code
  element; platform kill switch `custom_code` (off → saves refused, renderer drops the element); audit row per change
  (sizes, not code); AI cannot emit it; limits 60 KB / element, 5 / page.
- **Remaining risk**: phishing or misleading content inside the frame (a fake login form, a fake payment box) and
  requests from the frame to any host. Mitigations: takedown / unpublish, report link, noindex on the code origin,
  audit trail, kill switch. Review the audit list (`site_custom_code`) before enabling for team templates.
