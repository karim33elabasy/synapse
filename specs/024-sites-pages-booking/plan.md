# Implementation Plan: Clinic websites, landing pages, forms and online booking

**Branch**: `024-sites-pages-booking` (work on `claude/magical-bohr-1puzrr`) | **Date**: 2026-12-01 |
**Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/024-sites-pages-booking/spec.md`

## Summary

One builder with three uses (clinic site, landing pages, later the company site). A page is JSON: an ordered list
of sections from a fixed, versioned library. One TypeScript renderer turns it into small static HTML and CSS for both
preview and publish. Files live in Cloudflare R2; one Worker serves `*.bondxtech.com`, takes the public form and
calls narrow SQL functions through one Edge Function. Forms create leads through the 016 lead model. Online booking
(phase 3) is new keys of the existing booking policy settings and writes into the same `appointments`.

Design detail: [research.md](research.md), [data-model.md](data-model.md), [contracts/](contracts/),
[quickstart.md](quickstart.md). Phase 1 is designed in full; phases 2–4 are designed to the level their tasks need
and are refined before each phase starts.

## Technical Context

**Language/Version**: Dart 3 / Flutter (desktop app); TypeScript (renderer, Worker; Deno for the Edge Function);
PL/pgSQL (Postgres 15 on Supabase).

**Primary Dependencies**: existing app stack (flutter_bloc, get_it, go_router, easy_localization, supabase_flutter,
PowerSync); Cloudflare Workers + R2 + Turnstile; esbuild to bundle the Worker (dev only, pinned). Phase 2 adds Puck
(editor) and `flutter_inappwebview`. No runtime dependency in the renderer or the published page.

**Storage**: Postgres (new `site_*` tables, org-scoped, RLS, **not synced**; three synced changes, see Sync);
Cloudflare R2 bucket `synapse-sites` is the **only** file store of this spec (`sites/<slug>/<version>/…`,
`sites/<slug>/_live.json`, `previews/<token>/…`, later `media/<site>/…`). No Supabase Storage in 024; the
existing bill photos (bucket `clinic-files`) move to R2 as a separate later change (tasks.md, T073).

**Testing**: pgTAP for isolation and the public functions; `permission_matrix` (SQL + Dart); Deno tests for
renderer escaping and schema; the abuse script of quickstart against the Worker. Few tests, on the risky parts
(constitution X).

**Target Platform**: Windows desktop app (hub screens, online-only); any browser for published pages.

**Project Type**: desktop app + serverless (SQL functions, one Edge Function, one Worker) + a shared TS module.

**Performance Goals**: page < 150 KB before images, main content < 2.5 s on a mid-range phone (SC-002); publish,
rollback and takedown visible within 1 minute (SC-012); a page view never reaches the database (FR-019).

**Constraints**: Cloudflare free / low tiers, no custom server (XI); no org id from the client (SEC-002); secrets
only in Worker secrets / Vault (SEC-008); no free-form HTML/CSS/JS from users.

**Scale/Scope**: tens of clinics, one site each, ≤ 20 pages, ≤ 30 sections per page; hundreds of submissions per
clinic per month (caps are platform settings, numbers decided with pricing).

## Constitution Check

*GATE: passed before research; re-checked after design (no change).*

- [x] I Vertical slices: every phase ends on a usable screen (phase 1: Settings › «المواقع» publishes a live site
      and the lead appears in the Inbox). Tasks are grouped by user story.
- [x] II Offline-first: uses the allowed exception. Publishing and public pages need the internet; the desk does
      not depend on any of it. The Website screen shows the last loaded list offline and "Needs the internet".
- [x] III Money: untouched before deposits (phase 4, through the existing payments model).
- [x] IV Database is the authority: every write, public or member, is a SQL function; the Worker and the page never
      decide caps, capacity or price; public functions resolve the org from the hostname.
- [x] IV-P Permissions: `sites.view`, `sites.edit`, `sites.publish` (phase 1) and `booking.online_settings`
      (phase 3) go into `supabase/tests/fixtures/permissions.json` with a decision for every preset role (owner yes,
      all others no; `synapse_team` follows the owner as today); the server checks each key in the member functions
      and policies; no `RoleKey.owner` shortcut; picker title and hint in en, ar, ar-EG, ar-EG-male, ar-SA; the
      migration grants the keys to live owner and synapse_team roles.
- [x] V Nothing is lost: versions are immutable rows; publish, rollback, cap, takedown and setting changes are
      audited (`site_audit`).
- [x] VII Arabic and English: sections render RTL and LTR; app strings in five locales.
- [x] IX Generic core, presets as data: templates and (phase 3) booking presets are rows, not code.
- [x] X Few tests on the risky parts (see Testing).
- [x] XI Near-zero cost: Workers + R2 free tiers; one small Edge Function; no server.
- [x] XII Default is to send; "do not message" and "stop" hold for form leads.

## Project Structure

### Documentation (this feature)

```text
specs/024-sites-pages-booking/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── section-schema.md      # page JSON and the section library v1
│   ├── sql-functions.md       # member, public and platform functions
│   └── worker-http.md         # Worker routes: pages, /_api/*, /_admin/*
└── tasks.md
```

### Source Code (repository root)

```text
sites/                                   # shared TS module (no runtime deps)
├── src/schema.ts                        # section types, limits, validateSite()
├── src/render.ts                        # render(site, data, lang) → files; escaping
├── src/sections/*.ts                    # one file per section type
├── src/theme.ts, src/css.ts             # fixed theme choices → CSS
├── src/client/form.ts                   # the small form script served from our origin
├── src/templates/*.json                 # source of the seeded templates
├── worker/index.ts                      # Cloudflare Worker (serve, /_api, /_admin)
├── worker/wrangler.toml                 # bindings; no secrets
└── test/*.test.ts                       # Deno: escaping, schema, same output

supabase/migrations/2027030510xxxx_sites_*.sql
supabase/functions/sites-public/index.ts # Worker → SQL public functions (service role, shared secret)
supabase/tests/024_sites.test.sql
supabase/tests/fixtures/permissions.json

lib/features/sites/{data,domain,presentation}/   # Settings › «المواقع»
lib/core/router/sites_routes.dart
lib/core/strings/sites_strings.dart
admin/                                    # console Sites tab (phase 1 tail)
```

**Structure Decision**: a new top-level `sites/` TS module holds the section library, the renderer and the Worker,
so preview, publish and (phase 2) the editor import the same code. The app gets one new feature folder following
`docs/ARCHITECTURE.md`. SQL stays in `supabase/migrations`.

## Architecture

```
SYNAPSE desktop (hub)                                         Visitor's browser
  Settings › Sites: template, preview,                          static HTML/CSS from the edge
  publish, rollback, numbers                                    form script (same origin) + Turnstile
        │ member JWT                                                  │
        ▼                                                             ▼
  Cloudflare Worker `synapse-sites`  ── serves `*.bondxtech.com` from R2 (edge cache, CSP)
     /_admin/preview|publish|rollback   (forwards the member JWT to PostgREST; renders; writes R2 by binding)
     /_api/form|state                   (Turnstile, honeypot, time, size, origin, IP limit)
        │ member JWT → rpc site_publish_begin / site_publish_commit / site_rollback
        │ shared secret → Edge `sites-public` (service role) → site_form_submit / site_resolve / site_stats_add
        ▼
  Supabase Postgres: site_* tables (org_id + RLS), SQL functions own every rule
```

- **Renderer in the Worker** (changed from the earlier draft, see research R1): no R2 keys leave Cloudflare, and
  Supabase Edge Functions cannot serve HTML previews. Phase 2's editor imports the same module in the browser.
- **Live pointer**: KV key `site:<slug>` (`version`, `state`, `form`, `langs`). The Worker reads it, and
  refreshes it from `site_resolve` in the background at most once a minute per site, so cap,
  reopen and takedown reach the edge without a page view touching the database.
- **Publish is two-step**: begin (permission check, drafts + data snapshot) → files stored → commit (new immutable
  version, pointer moved). A failed publish leaves the old version live.
- **Sync**: no sites table is synced. Phase 1 changes three synced tables, so `powersync/sync-config.yaml` and the
  local schema change (the owner redeploys the sync config): `catalog_items.shown_online`, `doctors.shown_online`,
  and `flow_tasks` (`kind = web_request`, `data`, outcome `declined`). Leads and touches ride the existing streams.
- **Languages**: `sites.default_lang` + `sites.extra_langs[]`; every section text is a map by language; one output
  tree per language (`/`, `/en/`), switcher, `hreflang`, fallback to the default language, direction per language.
- **Cloudflare from phase 1**: wildcard route `*.bondxtech.com/*` + proxied wildcard DNS, Turnstile widget, KV
  namespace `SITES_KV` for the hostname → live pointer (R2 keeps the files only). No interim addresses.

## Phases

| Phase | Server | Edge / Cloudflare | App / console |
|---|---|---|---|
| 1 | synced: `shown_online` on services and doctors, `flow_tasks` kind `web_request`; `sites`, `site_pages`, `site_versions`, `site_templates`, `site_submissions`, `site_daily_stats`, `site_page_codes`, `site_reserved_names`, `site_audit`; member, public and platform functions; `sites.*` keys; pgTAP | `sites/` module (library v1, renderer, 3 templates), Worker + R2, `sites-public`, Turnstile, limits, caps, CSP; `elmagd.bondxtech.com` | Settings › «المواقع» (list, template, languages, preview, publish, rollback, numbers); "shown online" switch in the doctor and service forms; `web_request` tasks on the desk (confirm / decline / call); lead source shown; console Sites tab |
| 2 | Variants, QR codes, per-visit WhatsApp codes, images + consent, save-as-template, AI allowance, page report | Editor (Puck) + one-time link + signed uploads + AI; pixel + CAPI (`Contact`); A/B at the edge | WebView host and bridge; landing pages; page report; QR |
| 3 | Online keys in the policy whitelist / resolver / setter (incl. request holds); `booking.online_settings`; `site_slots`, `site_code_start`, `site_book`; `appointments.source = website`, `requested` state, hold expiry; urgent | Booking widget; short cache for availability; code limits | Online booking settings + five presets; requests to confirm / decline on the desk; "Website" mark |
| 4 | Deposits (after registration), custom hostnames, articles | Cloudflare for SaaS; payment webhooks | Company site |

## Risks to check early

1. The Cloudflare token must hold Workers Routes, Turnstile, KV and DNS edit when the build starts (the first
   probe found the first three missing; the owner has agreed to grant them).
2. Renderer giving byte-equal output in the Worker, Deno and (phase 2) the browser.
3. WebView on Windows / Linux with the bridge: a one-day spike at the start of phase 2.
4. Meta accepting `Contact` on a health-categorised dataset (first live account).
5. `requested` appointments in every desk query that counts capacity (phase 3).

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| New top-level TS module + a Worker (a second runtime beside Flutter and SQL) | static pages at the edge with caching and abuse limits, at near-zero cost | Supabase Edge Functions cannot serve HTML or cache at the edge; GitHub Pages has no forms or per-clinic limits |
| `site_audit` table beside `audit_log` | `audit_log` is synced to every PC and its entity / action lists are check constraints | extending them needs a drop-and-add constraint migration and a sync change for rows the desk never shows |
