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
  (added to `_engine_event_keys()`); one `flow_tasks` row (`kind = 'call'`, "Website request: call back").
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

- **Decision**: no KV (the pointer lives in R2). Wildcard `*.bondxtech.com/*` route + a proxied wildcard DNS record
  need the token to gain **Zone › Workers Routes: Edit**; until then one Worker **custom domain** per site
  (`elmagd.bondxtech.com`) or the `workers.dev` address (`/s/<slug>/…`, dev only). Turnstile needs **Account ›
  Turnstile: Edit** (or the owner makes the widget and gives the two keys); until then the Worker runs with
  honeypot, time check and limits, and refuses to call itself production-ready (a flag in `/_api/state`).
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
  start, latest end). "Not shown online" lives in `sites.settings` (`hidden_items`, `hidden_doctors`) in phase 1;
  the catalog flag of FR-030 arrives with phase 3 (it changes a synced table).
- **Elmagd today**: 1 branch (no address, no phone), 6 doctors, 20 services, no logo. The template must look right
  with missing address, phone and logo.

## R9. Audit

- **Decision**: `site_audit` (insert-only, org-scoped). See plan, Complexity Tracking.

## R10. Request holds (phase 3)

- **Decision**: keys `online_request_hold`, `online_hold_max`, `online_hold_expire_min` join the booking-policy
  whitelist. A held request is an `appointments` row with status `requested` that counts in capacity; a scheduled
  function expires it. Whether `requested` exists today as an appointment status is checked at the start of
  phase 3; if not, adding it changes a synced table and the desk queries (planned there).
