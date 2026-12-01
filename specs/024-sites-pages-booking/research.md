# Research 024

Decisions taken while reading the code, the live database (read-only) and the Cloudflare account (read-only
probes, 2026-12-01). Nothing was created.

## R1. Where the renderer runs

- **Decision**: the renderer is a plain TS module (`sites/src`) with no dependencies; in phase 1 it runs inside the
  Worker for both preview and publish. The app calls the Worker's `/_admin/*` with the member's Supabase JWT; the
  Worker forwards that JWT to PostgREST, so SQL checks the permission exactly as for any app call.
- **Rationale**: the Worker writes R2 through its binding, so no R2 S3 key exists anywhere. Supabase Edge Functions
  answer HTML as `text/plain`, so they cannot show a preview. One place renders, so preview = publish (SC-003).
- **Alternatives**: `sites-publish` Edge Function with an R2 S3 key in Vault (one more secret, one more deploy
  unit, still no preview host); rendering in the app (a second renderer in Dart: rejected, breaks FR-007).

## R2. Preview

- **Decision**: preview renders the drafts to `previews/<32-hex token>/…` in R2 and returns
  `https://<slug>.bondxtech.com/_preview/<token>/`. Served with `noindex`, no edge cache, only for 1 hour after
  upload; the form on a preview page is disabled. The app opens it in the default browser (phase 1).
- **Alternatives**: HTML in the app's WebView (arrives with the editor in phase 2).

## R3. Public writes

- **Decision**: Worker → Edge Function `sites-public` (header secret; the function holds the service role) → SQL
  `site_form_submit(host, payload, ip_hash, ua)`. The SQL function resolves the site and org from the host,
  validates again, applies per-phone / per-site limits and the monthly cap, and does all writes in one transaction.
  Execute is revoked from `anon` and `authenticated` (SEC-005).
- **Secret**: generated on the deploy machine, stored as a Worker secret; Supabase keeps only its SHA-256
  (`platform_settings` is not enough: a private table `site_secrets`), compared by `sites-public`. The raw value
  is never in the repo or a log.
- **Alternatives**: granting the function to `anon` with the secret as an argument (breaks SEC-005); service role
  key in the Worker (a table-reading key outside Supabase: rejected).

## R4. The lead (reuse of spec 016)

- **Decision**: find the contact by phone with 016's rule (`phone_e164` or `phone2`, not merged; a patient wins
  over a lead); else `_grow_new_lead(org, name, phone, 'form')` (the 4-argument function gets a `form` case: label
  "Website", code prefix `WB-`, `contacts.source = 'form'`). Then one `ad_touches` row (`channel = 'form'`,
  `click_id` = `fbclid` or `gclid`, `ad_id` when the address carries a numeric `ad_id`, `headline` = page title,
  `source_type = 'page'`), first touch only when the person had none; one `events` row `form_filled`
  (added to `_engine_event_keys()`); one `flow_tasks` row of the new kind `web_request` (clarification 3) with the request in `data` (doctor, service, day, page), shown on the desk to `appointments.manage` holders with confirm / decline / call.
- **Rationale**: `ad_touches.channel` already allows `form`; `flow_tasks` is the existing contact task; a new lead
  already raises `lead_created`, so the welcome flow works with no engine change.
- **Open point**: the app must show `source = form` and the `form_filled` event without an "unknown" label
  (checked in T023).

## R5. WhatsApp button code (phase 1)

- **Decision**: one fixed code per page (`SP-` + 6 characters, no look-alikes), made at first publish, kept in
  `site_page_codes`, put at the end of the prefilled `wa.me` text. A small `after insert` trigger on `messages`
  (inbound, text holds a known code of that org) adds a touch for the page. Per-visit codes that also carry the
  campaign values (FR-026, 7 days) come in phase 2 with the pixel work.
- **Alternatives**: changing `_wa_message` (230 lines, live): rejected for risk.

## R6. Cloudflare account (probed read-only)

| Item | State with the given token |
|---|---|
| Zone `bondxtech.com` | active, Free plan; apex and `www` are CNAMEs to the Pages project (not touched) |
| R2 | enabled, no buckets |
| Workers scripts | allowed, none yet; `workers.dev` subdomain `bondxtech` exists |
| DNS edit | allowed |
| Workers Routes (`/zones/…/workers/routes`) | **no access** |
| Turnstile widgets | **no access** |
| Workers KV | **no access** |

- **Decision (after clarification 8)**: the token will hold full edit rights when the build starts. Phase 1 uses
  the wildcard route `*.bondxtech.com/*` with a proxied wildcard DNS record, a Turnstile widget (required on every
  form post), and a KV namespace for the hostname → live pointer. No custom-domain or `workers.dev` interim. The
  apex and `www` (Pages project) stay untouched: the Worker answers 404 for them and for reserved names.
- **Rate limit per IP**: the Workers rate-limit binding when the account accepts it; the SQL limits are the
  authority either way.

## R7. Edge counting of visits

- **Decision**: the Worker counts HTML page views (not bots, not prefetch) in memory and flushes daily totals to
  `site_stats_add` in batches (every 60 s or 50 views). A lost isolate loses under a minute of counts; our numbers
  for leads and bookings do not depend on it.
- **Alternatives**: Durable Object counter (paid tier), Analytics Engine (needs another token to read).

## R8. Clinic data on the page

- **Decision**: SQL `_site_data(org)` builds the snapshot: clinic name, brand, branches (name, address, phone),
  active doctors (title, name, specialty), active services (name, `name_i18n`, specialty; price only when
  `sites.settings.show_prices`), and hours per branch and weekday derived from current `doctor_periods` (earliest
  start, latest end). "Shown online" is a real synced column on `catalog_items` and `doctors` from phase 1
  (clarification 2); the snapshot leaves out rows with the flag off. Names come per language with fallback to the
  default language (`name_i18n`; doctors get `name_i18n` too).
- **Elmagd today**: 1 branch (no address, no phone), 6 doctors, 20 services, no logo. The template must look right
  with missing address, phone and logo.

## R8a. Languages (clarification 5)

- **Decision**: `sites.default_lang` (`ar`) and `sites.extra_langs` (ordered, from the `site_languages` list:
  `ar` RTL, `en` LTR; open for more rows). Section texts are maps by language code. The renderer emits one tree per
  language, a switcher, `hreflang` + `x-default`, and falls back to the default language text by text. Empty
  address, phone, logo and map blocks are left out; nothing about missing data blocks a publish.

## R8b. Storage (clarification 6)

- **Decision**: R2 only. Published files now; images, uploads, form attachments and AI assets under
  `media/<site>/…` in phase 2 through Worker-signed uploads. No Supabase Storage in 024. Moving bill photos
  (`clinic-files`) to R2 is a separate later task (T073).

## R9. Audit

- **Decision**: `site_audit` (insert-only, org-scoped). See plan, Complexity Tracking.

## R10. Request holds (phase 3)

- **Decision**: keys `online_request_hold` (true), `online_hold_counts` (`capacity` / `online_share` / `outside`,
  default `capacity`), `online_hold_max` (per period where the doctor works in periods, else per day) and
  `online_hold_expire_min` (1440) join the booking-policy whitelist and inherit clinic → branch → specialty → doctor. A held request is an `appointments` row with status `requested` that counts in capacity; a scheduled
  function expires it. Whether `requested` exists today as an appointment status is checked at the start of
  phase 3; if not, adding it changes a synced table and the desk queries (planned there).
