---

description: "Task list for spec 024: clinic websites, landing pages, forms and online booking"
---

# Tasks: Clinic websites, landing pages, forms and online booking

**Input**: Design documents from `/specs/024-sites-pages-booking/`

**Prerequisites**: plan.md, spec.md (with Clarifications 2026-12-01), research.md, data-model.md, contracts/

**Tests**: few, on the risky parts only (constitution X): tenant isolation and public functions (pgTAP), the
permission matrix, renderer escaping, booking concurrency.

**Organization**: by user story inside each delivery phase of the spec (1–4). Nothing here is built yet.

## Format: `[ID] [P?] [Story] [tier] Description`

- **[P]**: can run in parallel (different files, no dependency)
- **[Story]**: the user story of spec.md (US1 … US12)
- **[tier]**: suggested model: **[opus]** architecture-sensitive code (migrations / RLS, Worker, renderer,
  security); **[sonnet]** mechanical work (strings in 5 locales, UI wiring from an existing pattern, docs,
  sync config); **[haiku]** lookups and checks
- **WP**: phase 1 work package (table below)

## Phase 1 work packages

| WP | Scope | Tasks | Files (owned by this package) | Acceptance check |
|---|---|---|---|---|
| WP1 Database | tables, RLS, permissions SQL, member / public / platform functions, form → lead, pgTAP | T004–T006, T010, T015, T023, T027–T029 | `supabase/migrations/202703051*_sites_*.sql`, `supabase/tests/024_sites.test.sql`, `supabase/tests/fixtures/permissions.json`, `supabase/functions/sites-public/` | `024_sites.test.sql` and `permission_matrix.test.sql` pass; `site_form_submit` called with the service role makes one lead, touch, submission and `web_request` task |
| WP2 Renderer | schema, languages, sections, templates, form script, Deno tests | T009, T011–T014, T018, T022 | `sites/src/**`, `sites/test/**` | `deno test sites/test` passes; rendering the Elmagd snapshot gives `/` RTL and `/en/` LTR under 150 KB with no empty blocks |
| WP3 Edge | Cloudflare resources, Worker serve / admin / api, guards, pointer, visit counts | T001–T003, T016, T017, T024, T026, T030, T031 | `sites/worker/**`, `sites/package.json` | quickstart steps 1, 2 and 4 by curl against `elmagd.bondxtech.com` |
| WP4 App: synced changes | `shown_online` switches, `web_request` on the desk, permissions in Dart, sync config | T007, T008, T020a, T025, T025a, T033 | `lib/core/auth/**`, `lib/core/db/**`, `lib/features/catalog/**`, `lib/features/doctors/**`, `lib/features/tasks/**`, `lib/features/inbox/**`, `powersync/sync-config.yaml`, translation files | `permission_matrix_test.dart`, `flutter analyze`, `check_ui_rules`, `make_male_arabic --check` pass; a `web_request` row inserted by SQL shows on the desk with its three actions |
| WP5 App: Sites screen | Settings › «المواقع» | T019, T020, T032 | `lib/features/sites/**`, `lib/core/router/sites_routes.dart`, `lib/core/strings/sites_strings.dart` | quickstart steps 1 and 5 in the running app |
| WP6 Console and close | admin Sites tab, publish Elmagd, docs | T021, T034, T069–T071 | `admin/**`, `docs/SUPABASE.md` | full quickstart; the console reopens a capped form |

Order: WP1 and WP2 start together (the contracts are fixed); WP3 needs WP2's `render` and WP1's functions; WP4 can
run beside WP1 after T005 and T006; WP5 needs WP3's `/_admin` routes; WP6 is last. Only WP4 and WP5 touch
translation files: WP4 adds its strings first, WP5 after it.

WP6 status (2026-12-01): T034 done (console Sites tab, `platform-admin` v9) with the review gaps (unpublish in SQL,
Worker and app; cap meter and form opens; template descriptions, whose list change `20270305100810` waits for the main
session). T021 waits for the owner to publish Elmagd from the app; T069 and T071 need that live site; T070 is done (`security-review.md`, open findings listed there).

---

## Phase 1: Setup (shared infrastructure)

- [X] T001 [opus] Create the `sites/` TS module skeleton (`sites/package.json` with pinned esbuild, `sites/tsconfig.json`, `sites/worker/wrangler.toml` without secrets); add `sites/node_modules` and `sites/dist` to `.gitignore` (WP3)
- [X] T002 [P] [opus] Cloudflare: R2 bucket `synapse-sites`, KV namespace `SITES_KV`, Turnstile widget for `bondxtech.com`, Worker `synapse-sites` with its bindings, secrets `SITES_SECRET`, `IP_SALT`, `TURNSTILE_SECRET` (made on the machine, never written to a file) (WP3)
- [X] T003 [opus] Cloudflare: proxied wildcard DNS record and route `*.bondxtech.com/*` to the Worker; check the apex and `www` (Pages) are untouched (WP3)

---

## Phase 2: Foundational (blocks every story)

- [X] T004 [sonnet] Add `sites.view`, `sites.edit`, `sites.publish` to `supabase/tests/fixtures/permissions.json` (group `sites`, sensitive, requires chain, owner true, every other preset false, `server_checked` true) and `sites` in `server_groups` (WP1)
- [X] T005 [opus] Migration `supabase/migrations/20270305100000_sites_tables.sql`: tables of data-model.md (incl. `site_languages`) with indexes on every foreign key, RLS (read by `has_permission(org_id, 'sites.view')`, no write policies), seeds of `site_languages`, `site_reserved_names`, `platform_settings.sites`; synced changes: `catalog_items.shown_online`, `doctors.shown_online`, `doctors.name_i18n`, `flow_tasks` kind `web_request` + `data` + outcome `declined` + read rule for `appointments.manage` (WP1)
- [X] T006 [sonnet] Migration `supabase/migrations/20270305100100_sites_permissions.sql` from `python3 tool/gen_permission_sql.py`; live owner and synapse_team roles receive the three keys (WP1)
- [X] T007 [P] [sonnet] Dart: `Permission` values and `Permission.writes`, `PermissionCatalogue` group "Website" in `lib/core/auth/domain/entities/permission.dart` and `permission_catalogue.dart`; picker titles and hints through `tool/add_strings.py` (5 files) and `tool/make_male_arabic.py --adopt` (WP4)
- [X] T008 [haiku] Run `supabase/tests/permission_matrix.test.sql` and `test/core/auth/permission_matrix_test.dart`; report failures (WP4)
- [X] T009 [P] [opus] Section schema, language maps and limits in `sites/src/schema.ts` (`validateSite`, contracts/section-schema.md) (WP2)
- [X] T010 [opus] Edge Function `supabase/functions/sites-public/index.ts` (secret hash check against `site_secrets`; actions `resolve`, `form`, `stats`), deployed with `verify_jwt` off (WP1)

**Checkpoint**: tables, keys, synced columns and the server entry points exist.

---

## Phase 3: User Story 1 - A clinic gets a real site from a template (P1, spec phase 1) 🎯 MVP

**Goal**: pick a template and an address, choose languages, preview, publish, roll back; `elmagd.bondxtech.com` is live.

**Independent Test**: quickstart steps 1, 1a and 2.

- [X] T011 [P] [US1] [opus] Escaping helpers, page shell per language (`lang`, `dir`, switcher, `hreflang`, fallback to the default language) in `sites/src/render.ts` (WP2)
- [X] T012 [P] [US1] [opus] Theme and responsive CSS with logical properties for RTL / LTR (fluid, three breakpoints, fixed scales) in `sites/src/theme.ts` and `sites/src/css.ts` (WP2)
- [X] T013 [US1] [opus] Sections `hero`, `text`, `services`, `doctors`, `hours`, `offer`, `faq`, `contact`, `footer` in `sites/src/sections/*.ts`; blocks with empty clinic data are left out (WP2)
- [X] T014 [P] [US1] [sonnet] Three templates (`general`, `dental`, `landing_offer`, each with a default privacy page, texts in `ar` and `en`) in `sites/src/templates/*.json` (WP2)
- [X] T015 [US1] [opus] Migration `supabase/migrations/20270305100200_sites_functions.sql`: `_site_data` (only `shown_online` rows, names per language), `site_get`, `site_templates_list`, `site_create` (subdomain rules), `site_set_languages`, `site_apply_template`, `site_publish_begin`, `site_publish_commit`, `site_rollback`, `site_resolve`, `_site_audit`; seed of `site_templates` from T014 (WP1)
- [X] T016 [US1] [opus] Worker serving in `sites/worker/index.ts`: hostname → KV pointer → R2 file, edge cache keyed by version, headers and CSP, reserved names, 404 and "not available" pages, `/_preview/<token>/` (WP3)
- [X] T017 [US1] [opus] Worker `/_admin/preview`, `/_admin/publish`, `/_admin/rollback` in `sites/worker/index.ts` (member JWT forwarded to PostgREST; begin → files → commit → pointer) (WP3)
- [X] T018 [P] [US1] [opus] Deno test `sites/test/render.test.ts`: script in every text field comes out as text; refused link schemes; language fallback; same input gives the same bytes (WP2)
- [X] T019 [US1] [sonnet] App data and domain: `lib/features/sites/data/sites_remote.dart`, `lib/features/sites/domain/` (entity, repo, usecases: load, create, set languages, preview, publish, rollback), registered in `lib/core/utils/services_locator.dart` (pattern: `lib/features/settings/data/messages_remote.dart`) (WP5)
- [X] T020 [US1] [sonnet] Screen `lib/features/sites/presentation/sites_screen.dart` and cubit: template picker, address field with the server's refusals, languages, Preview (opens the browser), Publish, versions with Roll back, "behind your clinic data", "Needs the internet"; route `lib/core/router/sites_routes.dart`; entry in `lib/features/settings/presentation/settings_screen.dart`; strings in `lib/core/strings/sites_strings.dart` (5 locales) (WP5)
- [X] T020a [US1] [sonnet] "Shown online" switch in the service form (`lib/features/catalog/`) and the doctor form (`lib/features/doctors/`), local schema in `lib/core/db/`, `powersync/sync-config.yaml` columns, strings in 5 locales (WP4)
- [ ] T021 [US1] [sonnet] Publish Elmagd to `elmagd.bondxtech.com` (Arabic + English) and verify with curl (quickstart step 1) (WP6)

**Checkpoint**: a live site in two languages made from clinic data with no typing.

---

## Phase 4: User Story 2 - A visitor fills the request form and becomes a lead (P1, spec phase 1)

**Goal**: a submission becomes a lead with its page and campaign, a `web_request` task on the desk, and an engine event.

**Independent Test**: quickstart step 3.

- [X] T022 [P] [US2] [opus] Sections `form` and `whatsapp` in `sites/src/sections/` and the form script `sites/src/client/form.ts` (fields, consent line, utm / click ids / `ad_id` from the address, honeypot, time stamp, Turnstile, closed state from `/_api/state`) (WP2)
- [X] T023 [US2] [opus] Migration `supabase/migrations/20270305100300_sites_form.sql`: `site_form_submit` (contracts/sql-functions.md), `_grow_new_lead` `form` case, `form_filled` in `_engine_event_keys()`, one fixed code per page in `site_page_codes` minted at publish, `messages` trigger for page codes, `web_request_done` (WP1)
- [X] T024 [US2] [opus] Worker `POST /_api/form` and `GET /_api/state` in `sites/worker/index.ts` forwarding to `sites-public` (WP3)
- [X] T025 [US2] [sonnet] Desk: `web_request` tasks for `appointments.manage` holders with confirm (opens booking for the person), decline (reason) and call, offline through the normal task write (`lib/features/tasks/`, `lib/core/db/`, `powersync/sync-config.yaml`), strings in 5 locales (WP4)
- [X] T025a [US2] [sonnet] Lead card shows "From: {page}" and the campaign for a form touch, and `source = form` / `form_filled` have labels (`lib/features/inbox/`, `lib/features/patients/`), strings in 5 locales (WP4)

**Checkpoint**: a phone submission is a lead in the Inbox and a task on the desk within a minute.

---

## Phase 5: User Story 3 - A bot or an angry competitor cannot hurt the clinic (P1, spec phase 1)

**Goal**: limits, cap, isolation and takedown hold without anyone watching.

**Independent Test**: quickstart step 4.

- [X] T026 [US3] [opus] Worker guards in `sites/worker/index.ts`: body size before parsing, origin, honeypot, minimum time, Turnstile check (always), per-IP limit (WP3)
- [X] T027 [US3] [opus] SQL limits and cap inside `site_form_submit` (5 / minute and 30 / day per IP, 3 / day per phone, per site, monthly cap → `closed_cap` + audit) and `platform_sites`, `platform_site_set` (form state, cap, takedown, subdomain), `platform_site_reserved` in `supabase/migrations/20270305100400_sites_platform.sql` (WP1)
- [X] T028 [P] [US3] [opus] Life rule `supabase/migrations/20270305100500_sites_life_rule.sql` (clears `ip_hash` after 30 days, removes old `site_ip_hits`; holds a DELETE: applied by the owner) (WP1)
- [X] T029 [US3] [opus] pgTAP `supabase/tests/024_sites.test.sql`: two clinics for every table and function, org id in the body ignored, limits, cap closes the form, public functions not executable by `anon` / `authenticated`, `web_request` not visible without `appointments.manage` (WP1)
- [X] T030 [US3] [opus] Pointer refresh and takedown in the Worker (KV pointer from `site_resolve` at most once a minute; taken-down page; forms stop) (WP3)

**Checkpoint**: the abuse script creates zero leads and no page view reads the database.

---

## Phase 6: User Story 4 - SYNAPSE is the hub (P1 basics, spec phase 1)

**Goal**: list, state, address and basic numbers; view-only members see no actions.

**Independent Test**: quickstart step 5.

- [X] T031 [US4] [opus] Visit counting in the Worker with batched flush to `site_stats_add` (`sites/worker/index.ts`) (WP3)
- [X] T032 [US4] [sonnet] Numbers (visits, requests, leads of 30 days), state chips (draft, live, behind, form closed), copy address, `sites.view`-only mode, last loaded list offline with "as of {time}" in `lib/features/sites/presentation/` (WP5)
- [X] T033 [US4] [sonnet] `docs/SUPABASE.md` change log, including the three synced changes and "redeploy the sync config" (WP4)

---

## Phase 7: User Story 11 - The Synapse team sees every site (spec phase 1 part)

- [X] T034 [US11] [sonnet] Admin console Sites tab in `admin/` (per clinic: subdomain, live version, visits and submissions against caps, form state; actions: set cap, reopen form, takedown, change subdomain, reserved names, audit) over the platform functions of T027 (WP6)

**Checkpoint — spec phase 1 done**: run quickstart.md end to end.

---

## Phase 8: User Story 5 - Real drag and drop (P2, spec phase 2)

- [ ] T035 [US5] [opus] Spike: `flutter_inappwebview` on Windows and Linux with a three-message bridge; record the result in `specs/024-sites-pages-booking/research.md`
- [X] T036 [US5] [opus] Migration: `site_editor_links` (one-time, 2 minutes), `site_images`, `site_consents`, `site_save_page` with server-side size and shape checks
- [X] T037 [US5] [opus] Editor web app (Puck) in `sites/editor/` importing `sites/src` for preview; desktop / tablet / mobile views; per-language text editing; undo / redo; save draft
- [X] T038 [US5] [opus] Worker `/_admin/editor-link`, editor session, signed image upload to R2 `media/<site>/…` with re-encode and fixed widths in `sites/worker/index.ts` (R2 only, no Supabase Storage) — done as `/_admin/editor-session` + `sites/worker/editor_routes.ts`; the server sniffs the type and strips metadata, the browser re-encodes to WebP ≤ 2000 px
- [X] T039 [US5] [sonnet] WebView host and bridge (saved, upload image, close; origin check; navigation lock) in `lib/features/sites/presentation/editor_host.dart`
- [X] T040 [P] [US5] [opus] Sections `testimonials`, `before_after`, `gallery` with consent checks in `sites/src/sections/` — testimonials (text + first name / initials, `consented` per item) and before / after (pairs with a `site_consents` id); `consentGaps` + SQL `_site_consent_gaps` / `site_consent_check`; publish refused with `consent_missing` naming each item (`20270324010000_sites_more_consents.sql`); editor chrome in Arabic / English with RTL panels (Puck composition)

## Phase 9: User Story 6 - Landing pages measured to the cash drawer (P2, spec phase 2)

- [X] T041 [US6] [opus] Landing page kind (no menu, one goal), variants (≤ 3) and the split cookie at the edge in `sites/worker/index.ts`; `site_variants` migration — built as one variant B per landing page (`site_pages.variant_of`, `site_variant_create` / `site_variant_pick`, loser archived), 50/50 sticky cookie `sv_<slug>` in the Worker (`20270323010000_site_reports_core.sql`)
- [X] T042 [US6] [sonnet] QR / short codes: `site_qr_codes`, `/q/<code>` redirect and counting, QR image in the app (`lib/features/sites/presentation/`) — server side done (`site_qr_*`, `site_qr_daily`, Worker `/q/<code>` and `/q/<code>.svg`); the app: Settings › Websites › QR codes (`site_qr_tab.dart`: list, new code, show/print in the app's web page, copy, rename, retire/restore)
- [X] T043 [US6] [opus] One WhatsApp code per campaign (`site_page_codes` gains the campaign; `messages` trigger attributes page and campaign) — rows in `site_campaign_codes` (`site_page_codes` is unique per page), `site_wa_code`, Worker `/_api/wa-code`, the form script swaps the code (`20270323010400`)
- [X] T044 [US6] [opus] Pixel id per site (digits, allow-list), `PageView` + the generic `Contact` event with a shared event id, server event through 018's sender honouring the sharing switches; CSP extended for the vendor — the server event's migration `20270323010300_site_reports_capi.sql` holds DROP CONSTRAINT (owner applies it, then redeploys `meta-ads`)
- [X] T045 [US6] [sonnet] Page report function and screen: visit → lead → booking → arrival → cash per page, variant, campaign and QR; money only with `reports.money_ads` (`lib/features/sites/presentation/page_report_screen.dart`) — function done (`site_report`, `ads_report_pages`, `20270323010100`; test `024_site_reports.test.sql`); the screen: Settings › Websites › Results (`site_report_tab.dart`), the A/B card (`site_ab_card.dart`) and the Meta pixel field (`site_tracking_tab.dart`)
- [X] T046 [P] [US6] [sonnet] Check: no outgoing Meta payload holds a word of the health-terms list (Deno test in `supabase/functions/_shared/`) — `health_terms.ts`, `health_terms_test.ts`; `cleanEvent` drops such an event

## Phase 10: User Story 7 - AI writes the first draft (P2, spec phase 2)

- [X] T047 [US7] [opus] `/_admin/ai` → Edge function with the Gemini key from Vault, public clinic data only, output passed through `validateSite`, monthly allowance in `site_ai_usage`; any AI asset is stored in R2 — Edge Function `sites-ai` (draft_page, rewrite_section, quota; member JWT or the editor session through the Worker), answer checked by `sites/src/ai.ts` + `validateSite` bundled as `site_ai.js`; day / month allowance in `site_ai_usage` (`20270324010200_sites_more_ai.sql`); no AI images (none generated)
- [ ] T048 [US7] [sonnet] "Write a draft" in the app and the editor with the allowance shown and the polite refusal when it is used up — editor done ("New page with AI", "Improve with AI": preview, accept / discard, allowance); the app's button is open

## Phase 11: User Story 11 - Templates from the team (spec phase 2 part)

- [X] T049 [US11] [sonnet] "Save as template": strips clinic data, images of people and phone numbers; platform-admin approval in the console (`admin/`, `site_templates`) — console Sites › Templates (add, edit, retire, specialty; "Page → template"), `platform-admin` `templates_list` / `template_save` (validateSite) / `template_active` / `template_from_site` (`20270323010200`)

**Checkpoint — spec phase 2 done.**

---

## Phase 12: User Story 8 - The owner decides how patients book online (P1 of spec phase 3)

- [X] T050 [US8] [sonnet] `booking.online_settings` in `supabase/tests/fixtures/permissions.json`, migration from `tool/gen_permission_sql.py`, Dart enum and catalogue, 5-locale picker strings; run both matrix tests
- [X] T051 [US8] [opus] Migration: `online_*` keys (FR-029, incl. `online_request_hold`, `online_hold_counts`, `online_hold_max`, `online_hold_expire_min`) in the booking-policy whitelist, value check, resolver defaults and setter with clinic → branch → specialty → doctor inheritance; audit of every change
- [X] T052 [US8] [haiku] Check every desk and report query that reads `shown_online` or counts capacity, and list the ones the `requested` status must join (input to T055)
- [X] T053 [US8] [sonnet] Settings › Booking › Online booking: five presets, fit check against the doctor's policy, detailed keys incl. the four hold settings with "From: clinic / Own value" at every level, read-only without the key (`lib/features/settings/presentation/booking_policies/`)
- [X] T054 [P] [US8] [opus] pgTAP: resolver inheritance for the online keys; a member without the key cannot set them

## Phase 13: User Story 9 - A patient books online (P1 of spec phase 3)

- [X] T055 [US9] [opus] Migration: `appointments.source = website`, status `requested` (synced; sync config and local schema), counted as `online_hold_counts` says; desk queries from T052 updated
- [X] T056 [US9] [opus] `site_slots` (free / full only, online share and cap, notice and ahead limits, absence, dated periods, holds) — built as `site_booking_options` + `site_booking_slots` (`20270322010000_site_booking_core.sql`)
- [X] T057 [US9] [opus] `site_book`: re-check at write time, same rules as a desk booking, `online_who`, no-show fallback to request, request with or without a hold, `online_hold_max` per period or per day — plus a per (doctor, branch, day) lock and an idempotency key; `wa_code` falls back to reception until T059 (`20270322010000_site_booking_core.sql`, test `supabase/tests/024_site_book.test.sql`)
- [X] T058 [US9] [opus] `site_request_confirm`, `site_request_decline`, `site_holds_expire` (scheduled, default 24 hours); `web_request` task "request expired: call back"; audit (`20270320100300_online_booking_holds.sql`)
- [ ] T059 [US9] [opus] `site_code_start` and code check (`site_phone_codes`: single use, 10 minutes, 3 tries, per phone / IP / site / day), off until the clinic turns it on
- [X] T060 [US9] [opus] Section `booking` and its widget script in `sites/src/`; Worker `/_api/slots`, `/_api/code`, `/_api/book` with short availability cache — routes are `/_api/booking/{options,slots,book}`; `/_api/code` belongs to T059 (not built); templates and the editor's component list carry the section
- [X] T061 [US9] [sonnet] Desk: "Website" mark, held requests to confirm or decline, the same move / cancel actions (`lib/features/booking/`, `lib/features/desk/`), strings in 5 locales
- [X] T062 [P] [US9] [opus] pgTAP concurrency: two visitors and a desk booking on the last place; the three `online_hold_counts` modes; hold expiry frees the place — `supabase/tests/024_sites_security.test.sql` 1-19 (23/23; also `online_hold_max` and the urgent cap; one session only, so the lock is proven by ordering: pg_locks)

## Phase 14: User Story 10 - Urgent visit (P2, spec phase 3)

- [X] T063 [US10] [opus] `online_urgent` with its daily limit and catalog service; `site_book` urgent path on the existing urgent type and queue rule; fee shown before confirming — keys `online_urgent`, `online_urgent_item`, `online_urgent_cap`, `online_urgent_hours` (defaults / values / rule `_site_urgent_eval` applied; the key CHECK in `20270324010300_sites_more_urgent_keys.sql` is not applied: owner); options / slots carry `urgent {fee, left, until}`; `site_book` `urgent: "1"` books kind `urgent` today with the urgent service; the booking widget offers it first with the fee. Open: the settings rows in the app and the desk's "مستعجل" mark / urgent ticket at arrival (Flutter)

**Checkpoint — spec phase 3 done.**

---

## Phase 15: User Story 12 - Later stories (P3, spec phase 4)

- [ ] T064 [US12] [opus] L1 Deposits through the existing append-only payments model (after company registration): own plan before build
- [ ] T065 [US12] [opus] L2 Custom domains with Cloudflare for SaaS (`site_domains`, ownership proof, removal on delete)
- [ ] T066 [US12] [sonnet] L3 Company site built with the same builder as a platform-owned site
- [ ] T067 [US12] [opus] L4 Tech Provider connection flow
- [ ] T068 [US12] [sonnet] L5 Article pages with AI drafts reviewed by the doctor

---

## Phase 16: Polish and later changes

- [ ] T069 [P] [haiku] Page weight and speed check against SC-002 on `elmagd.bondxtech.com` (WP6)
- [X] T070 [opus] Security review of the Worker and the public functions against SEC-001 … SEC-030, each with a test or a recorded manual check (WP6) — `security-review.md`; fixed: edge cache / KV memo / media cache, beacon (`no-transform`), read limiter, slot dates, preview takedown; open: F1 patient enumeration, F2 caps unset / view cap, F7, F14
- [ ] T071 [haiku] Run `specs/024-sites-pages-booking/quickstart.md` and report each step (WP6)
- [ ] T072 [P] [sonnet] Language list: add a third language row to `site_languages` as a dry run of "open for more" (no template text needed), and note the result in `research.md`
- [ ] T073 [opus] Separate change, later phase: move the existing bill photos from the Supabase bucket `clinic-files` to R2 (upload path, read path, copy of old files, removal of the bucket); own short spec before build

---

## Dependencies & Execution Order

- Setup (T001–T003) → Foundational (T004–T010) → US1 → US2 → US3 → US4 → console (T034).
- US2 needs the publish path of US1; US3 hardens US2's endpoint; US4 needs US1's screen.
- T005 changes three synced tables: T020a and T025 carry the sync-config and local-schema side; the owner
  redeploys the sync config before testing on a PC.
- Spec phase 2 (T035–T049) needs phase 1 complete; T035 (spike) first.
- Spec phase 3 (T050–T063): T050–T052 before the rest; T055 before T056–T058.
- T028 holds a DELETE and is applied by the owner, not by the agent.

## Parallel Opportunities

WP1 ∥ WP2 from the start; WP4 beside WP1 after T006; inside WP2: T011 ∥ T012 ∥ T014 ∥ T018; T040, T046, T054, T062
beside their phase.

## Implementation Strategy

MVP = Setup + Foundational + US1 (a live site in two languages). Then US2 (leads and desk tasks), US3 (safety) and
US4 (numbers) each end on a demonstrable state. Stop after phase 1 and validate with the owner before the editor
work of phase 2.
