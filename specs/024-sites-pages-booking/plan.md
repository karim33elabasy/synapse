# Plan 024: Clinic websites, landing pages, forms and online booking

**Branch**: `024-sites-pages-booking` (work on `claude/magical-bohr-1puzrr`) | **Date**: 2026-12-01 |
**Spec**: [spec.md](spec.md)

Short plan: architecture and phases. Data model, contracts and tasks are written per phase before that phase is built.

## Architecture

```
SYNAPSE desktop (hub)                Editor (web, Puck)                 Visitor's browser
  Website list, versions,   one-time    drag and drop, 3 views,            static HTML/CSS from the edge
  publish, rollback, stats ──link────►  same renderer for preview          form / booking widget (small JS)
        │  member session                    │ editor session (one site)         │ same-origin POST + Turnstile
        ▼                                    ▼                                   ▼
  Supabase: SQL functions (rules) ◄── Edge Functions ◄──────── Cloudflare Worker `*.bondxtech.com`
  tables with org_id + RLS            `sites-admin`             hostname → site → live version
                                      `sites-publish`           serves R2 `sites/<site>/<version>/…`
                                      `sites-public`            cache, caps, rate limits, A/B cookie
                                      `sites-ai`                forwards public writes with a secret
                                           │
                                           ▼
                                      Cloudflare R2 (pages, images)
```

- **Section library and renderer**: one TypeScript package in the repo (`sites/`): JSON schemas per section type and
  version, and `render(siteJson, dataSnapshot) → files`. It runs in the editor (preview) and in `sites-publish`
  (publish), so both give the same output. No framework is shipped to the visitor; the form and booking widgets are
  one small script from our origin.
- **SQL owns the rules** (constitution IV). Member functions: save draft, publish (after server-side schema check),
  rollback, set pixel, QR, caps (platform). Public functions, each narrow, `security definer`, not executable by
  `anon` / `authenticated`: `site_resolve(host)`, `site_form_submit(host, payload)`, `site_slots(host, …)`,
  `site_code_start(host, phone)`, `site_book(host, payload, code)`. Each takes the hostname and resolves the org
  itself. Booking reuses the existing appointment rules and resolver; online keys are added to the existing
  whitelist, value check and resolver defaults.
- **Edge Functions**: `sites-admin` (one-time link, editor session, signed image uploads, AI call with the Vault
  key), `sites-publish` (render, write R2, purge cache), `sites-public` (called only by the Worker with a shared
  secret; calls the public SQL functions; sends Conversions API events through 018's sender).
- **Worker**: resolves the hostname from a small edge map (KV or cached `site_resolve`), serves files from R2 with
  cache headers and CSP, handles `/_api/*` (Turnstile check, honeypot, timing, rate limits, body size, origin) and
  forwards to `sites-public`; counts visits at the edge and flushes daily totals in batches; enforces caps and the
  takedown switch from the same edge map.
- **App** (Flutter, feature `sites`): Website hub screens, WebView host (`flutter_inappwebview`; Linux window;
  browser fallback) with the three-message bridge, online-booking settings and presets inside the existing booking
  settings feature, "Website" marks on leads and appointments, the page report (money part behind
  `reports.money_ads`). Strings in the five locales.
- **Admin console**: Sites tab (state, caps, reopen form, takedown, subdomain, reserved names, audit).
- **Sync**: sites tables are not synced (online-only screens with a cached last list). New booking-policy keys and
  the `website` source ride the existing streams.

## Phases

| Phase | Server | Edge / Cloudflare | App / console |
|---|---|---|---|
| 1 | Sites, pages, versions, images, submissions, daily stats, caps; `site_resolve`, `site_form_submit`; permissions `sites.*`; audit; pgTAP isolation | Renderer + library v1 + 3 templates; `sites-publish`; `sites-public`; Worker + R2 + Turnstile + rate limits + caps + CSP; `elmagd.bondxtech.com` | Website hub (template, text edits in a simple form, preview, publish, rollback); lead source shown; console Sites tab |
| 2 | Variants, QR codes, page codes for WhatsApp, templates, AI allowance, report function | Editor app (Puck) + `sites-admin` (one-time link, uploads, AI); pixel + CAPI with shared event id; A/B at the edge | WebView host and bridge; landing pages; page report; QR; "save as template" |
| 3 | Online keys in the policy whitelist / resolver / setter; `booking.online_settings`; `site_slots`, `site_code_start`, `site_book`; `appointments.source = website`; no-show fallback; urgent | Booking widget; short cache for availability; code rate limits | Online booking settings + five presets at every level; "Website" mark on the desk; concurrency tests |
| 4 | Deposits (after registration), custom hostnames, articles | Cloudflare for SaaS; payment webhooks | Company site; then stories L6–L10 one by one |

## Constitution check

II: the desk does not depend on any of this; publishing and public pages are online by nature. III: no money is
touched before deposits (phase 4, through the existing payments model). IV: every write, public or not, goes through
SQL functions; the page never decides capacity or price. V: versions are immutable, publishes and settings are
audited. VII: sections render RTL and LTR; app strings in five locales. IX: templates and presets are data. X: tests
only on isolation, public functions, renderer escaping, Worker caps and booking concurrency. XI: Cloudflare free /
low tiers, no custom server; one new web app (the editor) is the accepted cost of real drag and drop. XII: form
leads follow "default is to send"; "do not message" and "stop" hold.

## Risks to check early

1. WebView on Windows (WebView2 present?) and on Linux (separate window) with the bridge: a one-day spike in phase 2.
2. Renderer in Deno and in the browser giving byte-equal output.
3. Meta accepting the generic event on a health-categorised dataset (first live account).
4. Free-tier limits of Workers / R2 against the caps chosen in open question 3.
