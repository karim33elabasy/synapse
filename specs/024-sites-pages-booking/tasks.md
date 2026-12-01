---

description: "Task list for spec 024: clinic websites, landing pages, forms and online booking"
---

# Tasks: Clinic websites, landing pages, forms and online booking

**Input**: Design documents from `/specs/024-sites-pages-booking/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Tests**: few, on the risky parts only (constitution X): tenant isolation and public functions (pgTAP), the
permission matrix, renderer escaping, booking concurrency.

**Organization**: by user story inside each delivery phase of the spec (1–4). Nothing here is built yet.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency)
- **[Story]**: the user story of spec.md (US1 … US12)

---

## Phase 1: Setup (shared infrastructure)

- [ ] T001 Create the `sites/` TS module skeleton (`sites/package.json` with pinned esbuild, `sites/tsconfig.json`, `sites/worker/wrangler.toml` without secrets) and add `sites/node_modules`, `sites/dist` to `.gitignore`
- [ ] T002 [P] Cloudflare: create R2 bucket `synapse-sites`, deploy an empty Worker `synapse-sites` with the `SITES` binding, set secrets `SITES_SECRET` and `IP_SALT` (generated on the machine, never written to a file); record the steps in `docs/SUPABASE.md`
- [ ] T003 [P] Owner actions listed in `specs/024-sites-pages-booking/research.md` R6: token gains Zone › Workers Routes: Edit and Account › Turnstile: Edit (or the owner creates the widget); until then a Worker custom domain for `elmagd.bondxtech.com`

---

## Phase 2: Foundational (blocks every story)

- [ ] T004 Add `sites.view`, `sites.edit`, `sites.publish` to `supabase/tests/fixtures/permissions.json` (group `sites`, all sensitive, requires chain, owner true, every other preset false, `server_checked` true) and the `sites` entry in `server_groups`
- [ ] T005 Migration `supabase/migrations/20270305100000_sites_tables.sql`: tables of data-model.md with indexes on every foreign key, RLS on (read policies by `has_permission(org_id, 'sites.view')`, no write policies), seed of `site_reserved_names` and of `platform_settings.sites`
- [ ] T006 Migration `supabase/migrations/20270305100100_sites_permissions.sql`: `permission_catalogue()` and `role_templates()` from `python3 tool/gen_permission_sql.py`; live owner and synapse_team roles receive the three keys
- [ ] T007 [P] Dart: `Permission` enum values and `Permission.writes`, `PermissionCatalogue` group "Website" in `lib/core/auth/domain/entities/permission.dart` and `permission_catalogue.dart`; picker titles and hints through `tool/add_strings.py` (5 files) and `tool/make_male_arabic.py --adopt`
- [ ] T008 Run `supabase/tests/permission_matrix.test.sql` and `test/core/auth/permission_matrix_test.dart`
- [ ] T009 [P] Section schema and limits in `sites/src/schema.ts` (`validateSite`, contracts/section-schema.md)
- [ ] T010 Edge Function `supabase/functions/sites-public/index.ts` (secret hash check against `site_secrets`, actions `resolve`, `form`, `stats`), deployed with `verify_jwt` off

**Checkpoint**: tables, keys and the two server entry points exist.

---

## Phase 3: User Story 1 - A clinic gets a real site from a template (P1, spec phase 1) 🎯 MVP

**Goal**: pick a template, preview, publish, roll back; `elmagd.bondxtech.com` is live.

**Independent Test**: quickstart steps 1 and 2.

- [ ] T011 [P] [US1] Escaping helpers and page shell (RTL / LTR, meta, CSP-safe markup) in `sites/src/render.ts`
- [ ] T012 [P] [US1] Theme and responsive CSS (fluid, three breakpoints, fixed scales) in `sites/src/theme.ts` and `sites/src/css.ts`
- [ ] T013 [US1] Sections `hero`, `text`, `services`, `doctors`, `hours`, `offer`, `faq`, `contact`, `footer` in `sites/src/sections/*.ts`
- [ ] T014 [P] [US1] Three templates (`general`, `dental`, `landing_offer`, each with a default privacy page) in `sites/src/templates/*.json`
- [ ] T015 [US1] Migration `supabase/migrations/20270305100200_sites_functions.sql`: `_site_data`, `site_get`, `site_templates_list`, `site_create`, `site_apply_template`, `site_publish_begin`, `site_publish_commit`, `site_rollback`, `site_resolve`, `_site_audit`; seed of `site_templates` from T014
- [ ] T016 [US1] Worker serving in `sites/worker/index.ts`: hostname → pointer → R2 file, edge cache, headers and CSP, reserved names, 404 and "not available" pages, `/_preview/<token>/`
- [ ] T017 [US1] Worker `/_admin/preview`, `/_admin/publish`, `/_admin/rollback` in `sites/worker/index.ts` (member JWT forwarded to PostgREST; publish is begin → files → commit → pointer)
- [ ] T018 [P] [US1] Deno test `sites/test/render.test.ts`: script in every text field comes out as text; refused link schemes; same input gives the same bytes
- [ ] T019 [US1] App data and domain: `lib/features/sites/data/sites_remote.dart`, `lib/features/sites/domain/` (entity, repo, usecases: load, create from template, preview, publish, rollback), registered in `lib/core/utils/services_locator.dart`
- [ ] T020 [US1] App screen `lib/features/sites/presentation/sites_screen.dart` and cubit: template picker, address field with the server's refusals, Preview (opens the browser), Publish, versions with Roll back, "behind your clinic data" notice, "Needs the internet"; route in `lib/core/router/sites_routes.dart` and the entry in `lib/features/settings/presentation/settings_screen.dart`; strings in `lib/core/strings/sites_strings.dart` (5 locales)
- [ ] T021 [US1] Publish Elmagd to `elmagd.bondxtech.com` and verify with curl (quickstart step 1)

**Checkpoint**: a live site made from clinic data with no typing.

---

## Phase 4: User Story 2 - A visitor fills the request form and becomes a lead (P1, spec phase 1)

**Goal**: a submission becomes a lead with its page and campaign, a task, and an engine event.

**Independent Test**: quickstart step 3.

- [ ] T022 [P] [US2] Sections `form` and `whatsapp` in `sites/src/sections/` and the form script `sites/src/client/form.ts` (fields, consent line, utm / click ids from the address, honeypot, time stamp, closed state from `/_api/state`, works without the pixel)
- [ ] T023 [US2] Migration `supabase/migrations/20270305100300_sites_form.sql`: `site_form_submit` (contracts/sql-functions.md), `_grow_new_lead` `form` case, `form_filled` in `_engine_event_keys()`, `site_page_codes` minted at publish, `messages` trigger for page codes; check the app shows `source = form` and the event without an "unknown" label (`lib/features/patients/`, `lib/features/inbox/`)
- [ ] T024 [US2] Worker `POST /_api/form` and `GET /_api/state` in `sites/worker/index.ts` forwarding to `sites-public`
- [ ] T025 [US2] Lead card shows "From: {page}" and the campaign for a form touch in `lib/features/inbox/` (strings in 5 locales)

**Checkpoint**: a phone submission is a lead in the Inbox within a minute.

---

## Phase 5: User Story 3 - A bot or an angry competitor cannot hurt the clinic (P1, spec phase 1)

**Goal**: limits, cap, isolation and takedown hold without anyone watching.

**Independent Test**: quickstart step 4.

- [ ] T026 [US3] Worker guards in `sites/worker/index.ts`: body size before parsing, origin, honeypot, minimum time, Turnstile check (when configured), per-IP limit
- [ ] T027 [US3] SQL limits and cap inside `site_form_submit` (per IP, per phone, per site, monthly cap → `closed_cap` + audit) and `platform_site_set` / `platform_sites` / `platform_site_reserved` in `supabase/migrations/20270305100400_sites_platform.sql`
- [ ] T028 [P] [US3] Life rule in its own migration `supabase/migrations/20270305100500_sites_life_rule.sql` (clears `ip_hash` after 30 days, removes old `site_ip_hits`; holds a DELETE: applied by the owner)
- [ ] T029 [US3] pgTAP `supabase/tests/024_sites.test.sql`: two clinics for every table and function, org id in the body ignored, limits, cap closes the form, public functions not executable by `anon` / `authenticated`
- [ ] T030 [US3] Pointer refresh and takedown in the Worker (`_live.json` from `site_resolve` at most once a minute; taken-down page; forms stop)

**Checkpoint**: the abuse script creates zero leads and no page view reads the database.

---

## Phase 6: User Story 4 - SYNAPSE is the hub (P1 basics, spec phase 1)

**Goal**: list, state, address and basic numbers; view-only members see no actions.

**Independent Test**: quickstart step 5.

- [ ] T031 [US4] Visit counting in the Worker with batched flush to `site_stats_add` (`sites/worker/index.ts`, `supabase/migrations/20270305100200_sites_functions.sql`)
- [ ] T032 [US4] Numbers (visits, requests, leads of 30 days), state chips (draft, live, behind, form closed), copy address, and `sites.view`-only mode in `lib/features/sites/presentation/`; last loaded list kept for offline with "as of {time}"
- [ ] T033 [US4] `docs/SUPABASE.md` change log; `powersync/sync-config.yaml` unchanged (stated in the log)

---

## Phase 7: User Story 11 - The Synapse team sees every site (spec phase 1 part)

- [ ] T034 [US11] Admin console Sites tab in `admin/` (per clinic: subdomain, live version, visits and submissions against caps, form state; actions: set cap, reopen form, takedown, change subdomain, reserved names, audit) over the platform functions of T027

**Checkpoint — spec phase 1 done**: run quickstart.md end to end.

---

## Phase 8: User Story 5 - Real drag and drop (P2, spec phase 2)

- [ ] T035 [US5] Spike: `flutter_inappwebview` on Windows and Linux with a three-message bridge; record the result in `specs/024-sites-pages-booking/research.md`
- [ ] T036 [US5] Migration: `site_editor_links` (one-time, 2 minutes), `site_images`, `site_consents`, `site_save_page` with server-side size and shape checks
- [ ] T037 [US5] Editor web app (Puck) in `sites/editor/` importing `sites/src` for preview; desktop / tablet / mobile views; undo / redo; save draft
- [ ] T038 [US5] Worker `/_admin/editor-link`, editor session, signed image upload with re-encode and fixed widths in `sites/worker/index.ts`
- [ ] T039 [US5] WebView host and bridge (saved, upload image, close; origin check; navigation lock) in `lib/features/sites/presentation/editor_host.dart`
- [ ] T040 [P] [US5] Sections `testimonials`, `before_after`, `gallery` with consent checks in `sites/src/sections/`

## Phase 9: User Story 6 - Landing pages measured to the cash drawer (P2, spec phase 2)

- [ ] T041 [US6] Landing page kind (no menu, one goal), variants (≤ 3) and the split cookie at the edge in `sites/worker/index.ts`; `site_variants` migration
- [ ] T042 [US6] QR / short codes: `site_qr_codes`, `/q/<code>` redirect and counting, QR image in the app (`lib/features/sites/presentation/`)
- [ ] T043 [US6] Per-visit WhatsApp codes with campaign values kept 7 days (`site_page_codes`, `messages` trigger)
- [ ] T044 [US6] Pixel id per site (digits, allow-list), `PageView` + the generic `Contact` event with a shared event id, server event through 018's sender honouring the sharing switches; CSP extended for the vendor
- [ ] T045 [US6] Page report function and screen: visit → lead → booking → arrival → cash per page, variant, campaign and QR; money only with `reports.money_ads` (`lib/features/sites/presentation/page_report_screen.dart`)
- [ ] T046 [P] [US6] Check: no outgoing Meta payload holds a word of the health-terms list (Deno test in `supabase/functions/_shared/`)

## Phase 10: User Story 7 - AI writes the first draft (P2, spec phase 2)

- [ ] T047 [US7] `/_admin/ai` → Edge function with the Gemini key from Vault, public clinic data only, output passed through `validateSite`, monthly allowance in `site_ai_usage`
- [ ] T048 [US7] "Write a draft" in the app and the editor with the allowance shown and the polite refusal when it is used up

## Phase 11: User Story 11 - Templates from the team (spec phase 2 part)

- [ ] T049 [US11] "Save as template": strips clinic data, images of people and phone numbers; platform-admin approval in the console (`admin/`, `site_templates`)

**Checkpoint — spec phase 2 done.**

---

## Phase 12: User Story 8 - The owner decides how patients book online (P1 of spec phase 3)

- [ ] T050 [US8] `booking.online_settings` in `supabase/tests/fixtures/permissions.json`, migration from `tool/gen_permission_sql.py`, Dart enum and catalogue, 5-locale picker strings; run both matrix tests
- [ ] T051 [US8] Migration: `online_*` keys (FR-029, incl. `online_request_hold`, `online_hold_max`, `online_hold_expire_min`) in the booking-policy whitelist, value check, resolver defaults and setter; audit of every change
- [ ] T052 [US8] "Shown online" flag on `catalog_items` and `doctors` (synced: `powersync/sync-config.yaml`, local schema)
- [ ] T053 [US8] Settings › Booking › Online booking: five presets, fit check against the doctor's policy, detailed keys with "From: clinic / Own value" at every level, read-only without the key (`lib/features/settings/presentation/booking_policies/`)
- [ ] T054 [P] [US8] pgTAP: resolver inheritance for the online keys; a member without the key cannot set them

## Phase 13: User Story 9 - A patient books online (P1 of spec phase 3)

- [ ] T055 [US9] Migration: `appointments.source = website`, status `requested` (if missing) counted in capacity; desk queries reviewed for the new status
- [ ] T056 [US9] `site_slots` (free / full only, online share and cap, notice and ahead limits, absence, dated periods)
- [ ] T057 [US9] `site_book`: re-check at write time, same rules as a desk booking, `online_who`, no-show fallback to request, request with or without a hold, `online_hold_max`
- [ ] T058 [US9] `site_request_confirm`, `site_request_decline`, `site_holds_expire` (scheduled); task "request expired: call back"; audit
- [ ] T059 [US9] `site_code_start` and code check (`site_phone_codes`: single use, 10 minutes, 3 tries, per phone / IP / site / day), off until the clinic turns it on
- [ ] T060 [US9] Section `booking` and its widget script in `sites/src/`; Worker `/_api/slots`, `/_api/code`, `/_api/book` with short availability cache
- [ ] T061 [US9] Desk: "Website" mark, requests to confirm or decline, the same move / cancel actions (`lib/features/booking/`, `lib/features/desk/`), strings in 5 locales
- [ ] T062 [P] [US9] pgTAP concurrency: two visitors and a desk booking on the last place; online never passes capacity × share; hold expiry frees the place

## Phase 14: User Story 10 - Urgent visit (P2, spec phase 3)

- [ ] T063 [US10] `online_urgent` with its daily limit and catalog service; `site_book` urgent path on the existing urgent type and queue rule; fee shown before confirming

**Checkpoint — spec phase 3 done.**

---

## Phase 15: User Story 12 - Later stories (P3, spec phase 4)

- [ ] T064 [US12] L1 Deposits through the existing append-only payments model (after company registration): own plan before build
- [ ] T065 [US12] L2 Custom domains with Cloudflare for SaaS (`site_domains`, ownership proof, removal on delete)
- [ ] T066 [US12] L3 Company site built with the same builder as a platform-owned site
- [ ] T067 [US12] L4 Tech Provider connection flow
- [ ] T068 [US12] L5 Article pages with AI drafts reviewed by the doctor

---

## Phase 16: Polish

- [ ] T069 [P] Page weight and speed check against SC-002 on `elmagd.bondxtech.com`
- [ ] T070 Security review of the Worker and the public functions against SEC-001 … SEC-030, each with a test or a recorded manual check
- [ ] T071 Run `specs/024-sites-pages-booking/quickstart.md`

---

## Dependencies & Execution Order

- Setup (T001–T003) → Foundational (T004–T010) → US1 (T011–T021) → US2 → US3 → US4 → console (T034).
- US2 needs the publish path of US1; US3 hardens US2's endpoint; US4 needs US1's screen.
- Spec phase 2 (T035–T049) needs phase 1 complete; T035 (spike) first.
- Spec phase 3 (T050–T063): T050–T052 before the rest; T055 before T056–T058.
- T028 holds a DELETE and is applied by the owner, not by the agent.
- Owner actions that block a full phase 1: T003 (wildcard route, Turnstile).

## Parallel Opportunities

T002 ∥ T003; T007 ∥ T009; T011 ∥ T012 ∥ T014 ∥ T018; T022 with T023; T040, T046, T054, T062 beside their phase.

## Implementation Strategy

MVP = Setup + Foundational + US1 (a live site). Then US2 (leads), US3 (safety) and US4 (numbers) each end on a
demonstrable state. Stop after phase 1 and validate with the owner before the editor work of phase 2.
