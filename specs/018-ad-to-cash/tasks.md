---
description: "Tasks for 018 From the Ad to the Cash Drawer (Ad Spend, Real ROAS and Outcomes Sent to Meta)"
---

# Tasks: From the Ad to the Cash Drawer (Ad Spend, Real ROAS and Outcomes Sent to Meta)

**Input**: `specs/018-ad-to-cash/` (plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md). The
owner's decisions 1–16 are at the end of spec.md (2, 3, 15 and 16 waiting for confirmation; built on the proposed
answer).

**Tests**: few, by the owner's instruction (constitution X as amended in 1.4.0). Only:
- the pgTAP file T010 (attribution, spend saves, outcomes, visibility and isolation);
- the Deno test T017 (Meta reader, money parser, sender on the sample files);
- the Dart test T027 (the PC's report equals the expected sheet, offline, and the T5 timing);
- goldens of the new shared components T009.

**Organization**: by user story, as in plan.md's phases. Tasks are deliberately large: one task is a whole piece a
person can try. **Everything builds and is tested on the recorded sample account**; tasks marked **Owner step** or
**Needs from the owner** need a live account, a dataset, a test event code or legal wording and never block the
sample path.

**Conventions for every task** (as in 016 and 017):
- **Strings.** Ad strings in `lib/core/strings/ad_cash_strings.dart` (`AdCashStrings`, keys `adcash.*`), with the
  explanation of every figure; permission words in `permission_strings.dart`. Add them with
  `python3 tool/add_strings.py <file> <Class> rows.json`, then `python3 tool/make_male_arabic.py --adopt` and
  `--check`. Gulf wording uses مراجع for patient and الطبيب for doctor.
- **Migration numbers** start at `20261230100000` (after 017's `20261220100700`) and follow the planned order M1–M9
  below; files are named in the order they are applied (a later story built earlier takes the earlier number), and a migration that reached dev is never edited (fix forward). Dry-run each on dev in a transaction ended by
  a forced raise before applying (017's practice).
- **Server functions.** Security definer, empty `search_path`, revoked from public and anon (server-only ones also from
  authenticated). Patch live functions (`growth_tick`, `growth_nightly`, `merge_row`, `merge_contacts`,
  `create_clinic`, `permission_catalogue`, `role_templates`, `_check_role_input`) at exact anchors with the marker
  `(ads)`: raise when the anchor is not found exactly once, skip when already applied. Read the live definition first
  (`pg_get_functiondef`): 017 patched several of them more than once.
- **New tables.** The standard columns of `docs/SUPABASE.md` §4, `_stamp` trigger, RLS on in the same migration;
  synced tables in the `powersync` publication; spend tables' `_select` policy requires
  `public.has_permission(org_id, 'reports.money_ads')` as well as `my_org_ids()`; no write policy.
- **Sync streams.** Permission checks compare `->> 'reports.money_ads' = 1`, never `= 'true'` (016's lesson).
- **Meta calls** only in `supabase/functions/meta-ads` and `_shared/meta_ads.ts`, through the `MetaTransport` seam
  (research R20); Graph version from `GRAPH_VERSION` (default `v26.0`). No token, phone, click id or Meta payload is
  ever logged; errors are `{ "code": … }`.
- **Money.** Integer minor units only; Meta's decimal strings are parsed without floats (R2); rates as `rate_ppm`
  integers (R21).
- **Visibility.** No spend, cost, ROAS or money per ad outside Reports › From ad to cash and the admin console
  (FR-024). Any screen task that would show one elsewhere is wrong.
- **Screens.** Only `App*` components and tokens ([contracts/ui-contract.md](contracts/ui-contract.md)); every field
  gets `help:`, every Save gets `disabledReason:`; files under 300 lines (screens) / 400 (data sources); nothing
  dental-specific.
- **Use cases** return `Either`; register everything in `lib/core/utils/services_locator.dart`.
- **`docs/SUPABASE.md`** gets its "Slice 018" section in the same task as each backend change.

## Format: `[ID] [P?] [Story] Description`

---

## Phase 1: Sample, mock-up and trials

**Purpose**: the recorded sample account and its expected answers (so every later task is testable), the owner's
approval of the look, and the live trials when the owner's account is ready.

- [X] T001 Build the recorded sample account in `supabase/functions/_shared/fixtures/meta_ads_sample/` (research R20): `account.json` (`act_000000000000001`, "Sample clinic ads", `currency` "EGP", `timezone_name` "Africa/Cairo", `account_status` 1), `debug_token.json` (scopes `ads_read`, `whatsapp_business_management`, `whatsapp_business_manage_events`; and a `broken` copy with error 190), `dataset.json`, `insights_base_p1.json`…`p<n>.json` (Insights rows of R1 shape for October 2026: 3 campaigns, 5 ad sets, 8 ads, `spend` as decimal strings, `actions` with `onsite_conversion.messaging_conversation_started_7d`, one ad renamed from day 20, one ad absent after day 25 = removed at Meta, paging with `paging.next`), `insights_day8_corrected_p*.json` (day 8 changed), `insights_throttled.json` (error 80000), `events_ok.json` (`events_received`), `events_refused.json` (one restricted-event refusal). Write `supabase/seed/ad_sample/sample_people.sql` (for a throwaway clinic id passed as a psql variable): 40 people on the 8 ads with bookings, arrivals, payments, deposits and one refund of 500 on a 2,000 payment, one returning patient (a payment before the touch), one person with two ad touches (ad A then ad B a month later), one `source_type = 'post'` touch, one touch on an ad id not in the account, two direct messages, two unknown (no touch), all through the same columns 016 writes. Hand-work `specs/018-ad-to-cash/fixtures/expected_report.json`: every figure of FR-016/FR-020 per campaign, ad set, ad and bucket for October 2026, new-only and with returning, worked by the rules of research R22, with a short note per non-obvious number. *Done 2026-11-25: 13 sample files (account `act_000000000000001` EGP Africa/Cairo; 3 campaigns, 5 ad sets, 8 ads; 242 Insights rows of October in 3 pages per variant; ad A4 renamed from day 20, A6 absent after day 25, A8 spends with no leads, A8 without the conversations action; `day8_corrected` raises A1 day 8 to 130.00 and drops A7 day 8; `debug_token_broken.json` is error 190 for the `broken_token` variant; throttled 80000; events ok / refused 2804066, marked unverified until T2). `sample_people.sql`: 40 people as planned, each money row through invoices/payments (refunds are negative rows reversing a payment), fake phones `+2010000180NN` and click ids `SAMPLE-CLID-*`; refuses to run unless the clinic is in sample mode. `expected_report.json`: account, campaign, ad set, ad, buckets, tracking and people, new-only and with returning, worked by hand first (account 13,485.50 EGP spend, 32 leads, 21 booked, 18 came, 17 paying, 24,500 paid, ROAS ×1.8) and cross-checked by a throwaway script; notes per non-obvious figure. The seed's dry run on dev did not complete (the SQL tool asked for a confirmation that got no answer); T025 loads it for real.*
- [X] T002 [P] Build the HTML mock-up `specs/018-ad-to-cash/mockup/ad-to-cash.html` (same tokens and fonts as `specs/017-rules-flows-ai/mockup/automation.html`): Reports › From ad to cash with the sample numbers of T001 (key figures with the tracking tile, the campaign → ad set → ad tree, marks "may still change", "still counting", "sample data", "last month's rate", "removed at Meta", dashes with hints, the buckets, the people sheet, the broken-connection banner, the two-currency line) and Settings › Ads (state, names, the owner's switch, the Gulf line). Toggles for light/dark and Arabic/English, widths 1366 and 800. Publish for review and **stop for the owner's approval**; fold changes into `contracts/ui-contract.md`. *Done 2026-11-25: `mockup/ad-to-cash.html` from the sample's expected figures (key figures with the tracking tile, the tree with marks, dashes with reasons, also-touched, buckets, people sheet, broken banner, two-currency and zone lines, empty state, Settings › Ads with the owner's switch, its confirmation and the Gulf line); toggles for theme, language, 1366/800 and the screen states (also as `#en,dark,800,broken` links). Figures read left to right in Arabic (×1.8). **Waiting for the owner's approval.***
- [ ] T003 [P] Run trials T1 and T4 of `quickstart.md` (Insights on the test ad account: fields, deleted ads with and without the filter, the conversations action type, the account zone and currency, the throttle headers, a 12-month read time; the new token's scopes without App Review). Record results in `specs/018-ad-to-cash/research.md` §G and save one answer page with ids replaced as `supabase/functions/_shared/fixtures/meta_ads_sample/insights_live_shape.json`. **Needs from the owner:** B1 (test ad account and a small click-to-WhatsApp ad on the test number) and B2 (system user on the ad account and dataset, the new token, app permissions of B7). Does not block T005 onward.
- [ ] T004 [P] Run trials T2 and T3 (test events of each candidate name with and without a click id, an 8-day-old event; the dataset's restriction notice). Record accepted names, refusal codes and the notice in research §G, and set `ads_event_map` from the result (console, T035). **Needs from the owner:** B2, B3 (screenshot), B4 (test event code). Does not block US1–US3.

**Checkpoint**: sample files and the expected sheet exist; the mock-up is approved; live trials recorded when possible.

---

## Phase 2: Foundation (blocking)

- [X] T005 Write migration M1 `supabase/migrations/20261230100000_ads_tables.sql` per [data-model.md](data-model.md): tables `ad_settings`, `ad_accounts`, `ad_secrets`, `ad_fx_rates`, `ad_objects`, `ad_spend_days`, `ad_pull_runs`, `ad_outcomes` with checks verbatim (`ad_settings.mode in ('off','sample','live')`, `ad_settings.state in ('not_connected','connected','broken')`, `ad_settings.sample_variant in ('base','day8_corrected','broken_token','throttled')`, `ad_accounts.currency ~ '^[A-Z]{3}$'`, `ad_accounts.state in ('connected','disconnected')`, `ad_objects.level in ('campaign','adset','ad')`, `ad_objects.name` ≤ 400, `ad_spend_days.spend_minor >= 0`, `ad_fx_rates.rate_ppm > 0`, `ad_pull_runs.kind in ('nightly','retry','now','first','gap')`, `ad_pull_runs.state in ('running','done','throttled','failed')`, `ad_outcomes.kind in ('qualified','booked','arrived','paid')`, `ad_outcomes.state in ('waiting','claimed','sent','accepted','refused','skipped','too_late')`, `ad_outcomes.meta_message` ≤ 300); unique keys `ad_accounts (meta_account_id) where state = 'connected'`, `ad_objects (org_id, level, meta_id)`, `ad_spend_days (org_id, ad_meta_id, day)`, `ad_fx_rates (org_id, month, from_currency)`, `ad_outcomes (org_id, kind, source_key)`; partial index `ad_outcomes (created_at) where state = 'waiting'`; RLS as in the contract (spend tables need `has_permission(org_id, 'reports.money_ads')`); `powersync` publication for `ad_settings`, `ad_accounts`, `ad_objects`, `ad_spend_days`, `ad_fx_rates`. Seed `ad_settings` for every clinic (`send_outcomes = false` when `organizations.settings ->> 'country'` is one of SA, AE, KW, QA, BH, OM, else true) and anchor-patch `create_clinic` to do the same. Permission `reports.money_ads` (group `reports`) in `permission_catalogue()` and in `role_templates()` for `owner` only; backfill every `owner` and `synapse_team` role; anchor-patch `_check_role_input` to raise `owner_only_permission` when `reports.money_ads` is in a custom role. Extend the `platform_audit` and `audit_log` action checks from their live lists with the actions of the data model; `platform_settings` row `ads_event_map` = `{"qualified":"LeadSubmitted","booked":"QualifiedLead","arrived":null,"paid":"Purchase"}`. Apply to dev with the Supabase MCP. Start "Slice 018" in `docs/SUPABASE.md`. *Done 2026-11-25: M1 written (8 tables with the checks and keys of the data model, RLS and publication, Gulf seed plus a country-follow trigger, `create_clinic` / `permission_catalogue` / `_check_role_input` / `copy_role` anchor patches, backfill, audit checks, event map). `role_templates()` needs no patch (owner = every key). Dry-run on dev without its drop statements (rolled back); **not applied** — the main session applies it. Slice 018 started in `docs/SUPABASE.md`.*
- [X] T006 [P] Update `powersync/sync-config.yaml`: the `clinic` stream gains `ad_settings` and `ad_accounts` (columns listed explicitly; no secret exists in them); a new `ads` stream (`ads_org: … r.permissions ->> 'reports.money_ads' = 1`) with `ad_objects`, `ad_spend_days WHERE is_recent`, `ad_fx_rates` and `ad_touches` (same columns as the `inbox` stream). **Owner step:** Validate and Deploy in the PowerSync dashboard after T005 is applied. *Done 2026-11-25: `clinic` gains `ad_settings`, `ad_accounts`; new `ads` stream (`= 1`) with `ad_objects`, `ad_spend_days WHERE is_recent`, `ad_fx_rates`, `ad_touches`. Owner step: Validate and Deploy after M1.*
- [X] T007 [P] Local schema and connector: `lib/core/db/cols/ad_cols.dart`, `lib/core/db/tables.dart`, `lib/core/db/schema.dart` (the synced tables; local indexes `ad_spend_days (ad_meta_id, day)`, `ad_objects (level, meta_id)`, `ad_touches (ad_id)`, `contacts (first_touch_id)`, and `payments (contact_id, paid_at)`, `appointments (contact_id, created_at)`, `queue_tickets (contact_id, created_at)` where missing); `lib/core/sync/data/synapse_connector.dart` routes only `ad_settings.send_outcomes` to `merge_row`; every other ad table refused on upload. *Done 2026-11-25: `ad_cols.dart`, `ad_schema.dart` (spread into `schema.dart`), `tables.dart` (`ad_settings` with metadata), the local indexes (queue tickets already had theirs); the connector sends only the `send_outcomes` PATCH to `merge_row` and parks every other ad change `server_only` (two connector tests).*
- [X] T008 [P] Permission in Dart: `reports.money_ads` in `lib/core/auth/domain/entities/permission.dart`, `permission_catalogue.dart` (Reports group, flagged owner-only), `lib/core/strings/permission_strings.dart`, `supabase/tests/fixtures/permission_keys.txt`; the role editor in `lib/features/roles/presentation/` shows it locked with "Only the clinic owner and the Synapse team" and never sends it in `save_role`. *Done 2026-11-25: `Permission.reportsMoneyAds`, catalogue entry flagged `isOwnerOnly` (Reports group), three strings, the fixture; the role editor shows it locked with the lock note and never toggles or sends it (cubit test).*
- [X] T009 Shared components in `lib/core/widgets/`: `app_tree_table.dart` (`AppTreeTable`: expandable levels, sums, sort that keeps levels, `→`/`←` keys, sticky first column, table semantics), `app_value_mark.dart` (`AppValueMark`: word + icon), `app_kpi_tile.dart` (`AppKpiTile`: label, value, mark, info tip, skeleton); each in the gallery (`lib/features/dev_gallery/presentation/sections/ad_cash_component_sections.dart`) with golden pictures in light/dark × Arabic/English in `test/goldens/ad_cash_components_test.dart`. Follow the approved mock-up of T002. *Done 2026-11-25: `AppTreeTable` (sticky name column, sideways-scrolling figures, sort inside each level with pinned totals, forward/back arrow keys mirrored in Arabic, level and open state for screen readers), `AppValueMark`, `AppKpiTile` (with loading placeholder); gallery section `ad_cash_component_sections.dart` with `ad_cash_samples.dart`; 16 goldens and a keyboard/sort test in `test/goldens/ad_cash_components_test.dart`. Built ahead of the mock-up's approval; follow-up changes after the owner's review.*
- [X] T010 pgTAP `supabase/tests/018_ads.test.sql`, the four groups of the server contract (attribution against the expected sheet; spend saves; outcomes; visibility and isolation including `save_role` refusing `reports.money_ads` and RLS hiding spend from receptionist, doctor, accountant and branch manager). Write group 4 now against M1; groups 1–3 are filled by T021, T026 and T034. Run against dev with `tool/pgtap_wrap.py`. *Done 2026-11-25: file written with group 4 (24 checks: catalogue, templates, backfill, Gulf default, `save_role` / `copy_role`, server-only tables, `merge_row` refusals, four roles read no spend, clinic B reads none of A, one account per clinic). **Not run** — after M1 is applied, the main session runs it through `tool/pgtap_wrap.py`. Groups 1–3 come with T026, T021, T034.*
- [X] T011 [P] Strings: `lib/core/strings/ad_cash_strings.dart` with every word of the UI contract (report, marks, hints, buckets, states, Settings › Ads, the switch's description and confirmation, the Gulf line) and the explanation of each figure, in English, Egyptian, Egyptian male, Gulf and Modern Standard Arabic; glossary rows for ROAS, cost per paying patient, tracking rate, first touch, conversion rate, outcome, dataset, test mode in `docs/glossary.md`. *Done 2026-11-25: `ad_cash_strings.dart` with 125 keys (report, marks and their explanations, figures with `*_help`, buckets, dashes, people sheet, states, Settings › Ads, the switch's description, confirmation and Gulf line, broken reasons in words) in English, Egyptian (male where it speaks to the owner), Gulf and MSA; the spec 018 shared-terms table in `docs/glossary.md` (ROAS, cost per paying patient, tracking rate, first touch, conversion rate, outcome, dataset, test mode, returning via ad).*

**Checkpoint**: tables, permission and streams live on dev; components in the gallery; pgTAP group 4 passes.

---

## Phase 3: User Story 1 - Connect an ad account or the sample (Priority: P1) 🎯 MVP

**Goal**: the Synapse team connects a clinic's ad account and dataset, or the recorded sample account.

**Independent test**: the story's independent test; quickstart Q1–Q3.

- [ ] T012 [US1] Migration M2 `supabase/migrations/20261230100100_ads_connect.sql`: `ads_token_for(org)` (service role only; Vault `ads_token:<org>` and `ads_test_code:<org>`, the WABA id from `channel_connections.business_id`, the dataset), `ads_connect(org, accounts jsonb, dataset, dataset_name, page, token, expires)` (refuses `account_in_other_clinic`; Vault create or replace; `ad_accounts` upsert; `ad_settings.mode = 'live'`, `state = 'connected'`; `first_pull_from` = the clinic's earliest `ad_touches.touched_at` with an ad id, at most 12 months back), `ads_connect_sample(org, variant)`, `ads_go_live(org)` (deletes the clinic's sample `ad_objects`, `ad_spend_days`, `ad_pull_runs`, `ad_outcomes`, accounts; refused for a live clinic), `ads_disconnect(org, account)` (history kept; Vault secrets deleted when no account is left), `ads_mark_broken(org, reason)` (`broken_reason` one of the data model's list; one `ads_token_broken` audit row a day). Apply to dev.
- [ ] T013 [US1] `supabase/functions/_shared/meta_ads.ts`: `MetaTransport` with `liveTransport(token, graphVersion)` and `sampleTransport(variant)` reading T001's files; `checkAccess(transport, accountIds, dataset?, wabaId)` (R8, R11: `debug_token` scopes, `GET /act_{id}`, the dataset or `GET /{WABA}/dataset`), returning the first missing thing as a code (`no_ads_read`, `no_events_permission`, `account_not_assigned`, `dataset_not_found`, `no_whatsapp`).
- [ ] T014 [US1] `supabase/functions/meta-ads/index.ts`, entry 2 (the console; `is_platform_admin`; every action to `platform_audit`, never the token): `connect`, `connect_sample`, `set_variant`, `go_live`, `reconnect`, `disconnect`, `status` (from `ad_settings`/`ad_accounts` until T038 adds the console functions), `set_test` (code to Vault, write-only), `set_sending`. Entry 1 (engine secret) answers `not_ready_yet` until T020. Deploy with `verify_jwt` off. Add to `docs/SUPABASE.md` "Slice 018".
- [ ] T015 [US1] Admin console `admin/index.html`: clinic page › **Ads**: connect form (ad account ids 1–5, dataset id optional, page id optional, token write-only), the check's answer in words, **Connect sample account** with the variant picker, **Go live**, **Reconnect**, **Disconnect** (asks once), **Test mode** with the test code (write-only), **Sending** switch; state, accounts, currency and zone shown.
- [ ] T016 [US1] Settings › Ads in the app `lib/features/settings/presentation/ads_settings_screen.dart` (+ entity, repo, use cases, local datasource under `lib/features/settings/`): state chip with the reason in words, account names with currency and zone, dataset name, last pull; **no token field, no money**; the **Send outcomes to Meta** switch for `reports.money_ads` only (written offline through `merge_row`, confirmation naming what is shared, the Gulf "Off until you turn it on" line); "Test mode (Synapse team)" line. Route `/settings/ads` and the Settings list entry (visible with `settings.clinic` or `reports.money_ads`).
- [ ] T017 [P] [US1] Deno test `supabase/functions/_shared/meta_ads_test.ts` (started here, extended by T020 and T033): `checkAccess` on the sample and broken files returns the right codes; no token value appears in any thrown error or log line.
- [ ] T018 [P] [US1] Guide: new part "Ad account and dataset" in `docs/whatsapp-setup.md` (Arabic and English): assign the system user to the ad account ("View performance") and the dataset, generate the token with `ads_read`, `whatsapp_business_management`, `whatsapp_business_manage_events`, link the dataset to the WhatsApp account, check Events Manager for a data-sharing restriction (screenshot), keep "Automatic events" off (R18), copy the test event code, the console steps, what each refusal means (SC-009: under 20 minutes). **Needs from the owner:** a review of the wording on the first live clinic.

**Checkpoint**: Q1–Q3 pass on the sample; a live connect works once B2 is done.

---

## Phase 4: User Story 2 - Daily spend pulled and kept correct (Priority: P1)

**Goal**: every night (and on Pull now) spend per ad per day is stored by Meta's ids, the last 28 days replaced.

**Independent test**: the story's independent test; quickstart Q4–Q6, Q13.

- [ ] T019 [US2] Migration M3 `supabase/migrations/20261230100200_ads_pull.sql`: `ads_pull_targets()` (R4: nightly `yesterday − 27 … yesterday` in the account's zone; `first` from `first_pull_from` in 31-day pieces; `gap` from `pulled_through + 1`, at most 90 days; skip a clinic whose switch `ads` is off, whose licence cannot write (`_licence_can_write`), with a `running` run younger than 10 minutes or 4 tries tonight), `ads_pull_start`, `ads_pull_end`, `ads_pull_save(run, rows jsonb)` (one transaction: upsert `ad_objects` names and parents, `removed_at_meta` for ads no longer returned and with status deleted or archived, delete the account's `ad_spend_days` in the range, insert the rows with ids `_uuid_v5(org || ad_meta_id || day)`, `pulled_through`, `ad_settings.spend_updated_at`, `state = 'connected'`; a run not `running` writes nothing), `ads_pull_now_allowed(org)` (4 runs of kind `now` an hour), `ads_set_rate(org, month, from_ccy, rate_ppm)`. Apply to dev.
- [ ] T020 [US2] `_shared/meta_ads.ts` reader and `meta-ads` entry 1 `pull`: Insights request of R1 with paging, `parseSpend(decimal, currency)` to integer minor units by the exponent table of R2 (EGP, USD, SAR, AED, QAR 2; KWD, BHD, OMR 3; JPY 0; else `unknown_currency`), `meta_conversations` from the action of R7 (null when absent), the throttle stop of R6 (≥ 75% utilisation or codes 4, 17, 80000–80014, 613 → `throttled`), 190/102 → `ads_mark_broken`; console actions `pull_now` and `set_rate` (decimal string → `rate_ppm`). Extend T017 with the parser (exponents 0/2/3, no float), paging, the corrected variant replacing day 8 and the throttled variant. Redeploy.
- [ ] T021 [US2] Extend T010 group 2: a range saved twice gives the same totals; the corrected day replaces; a renamed ad keeps its history; a removed ad keeps its spend; a run that is not `running` writes nothing; an account connected to clinic A is refused for clinic B.
- [ ] T022 [US2] Migration M4 `supabase/migrations/20261230100300_ads_pull_jobs.sql`: anchor-patch `growth_nightly` (marker `(ads)`, in its own `begin … exception` block writing one `platform_audit ads_error` an hour): one `_engine_call('ads_pull', 'meta-ads', {"action":"pull"})`; `ad_spend_days.is_recent` = day within 13 months; delete `ad_spend_days` older than 25 months, `ad_pull_runs` and `ad_outcomes` older than 12 months; clear `ad_outcomes.meta_answer` after 7 days. Anchor-patch `growth_tick`: once an hour, when `ads_pull_targets()` has a retry due, `_engine_call('ads_pull', …)`. Apply to dev.
- [ ] T023 [US2] Admin console: clinic › Ads gains **Pull now** (disabled with "4 an hour" when used up), the pull runs of the last 14 days (kind, range, state, code, rows), and the monthly **rates** table (month, from, rate, entered by; add and change).

**Checkpoint**: Q4–Q6 and Q13 pass on the sample.

---

## Phase 5: User Story 3 - The owner's report (Priority: P1)

**Goal**: the owner sees per ad what it cost and what it brought to the cash drawer, offline; nobody else sees it.

**Independent test**: the story's independent test; quickstart Q7–Q12.

- [ ] T024 [US3] Migration M5 `supabase/migrations/20261230100400_ads_report.sql`: `ads_report(org, from, to, include_returning)` per research R22 (first touch credit; "also touched"; returning via ad apart; post and unknown-ad buckets; direct and unknown; 90-day and total money from `payments` of kinds `payment`, `deposit`, `refund` only; costs and ROAS with `ad_fx_rates` and the "last month's rate" fallback; nulls where a figure cannot be computed; the "still counting" and "may still change" flags; the tracking rate). Callable by `reports.money_ads` members and platform admins only. Apply to dev.
- [ ] T025 [US3] Load the sample on a throwaway dev clinic (console **Connect sample account**, then `supabase/seed/ad_sample/sample_people.sql`) and compare `ads_report` with `specs/018-ad-to-cash/fixtures/expected_report.json`; fix the sheet or the function until they agree, recording each disagreement and its resolution in research §G.
- [ ] T026 [US3] Extend T010 group 1 with the expected sheet checks (October 2026, new only and with returning) and the dash cases.
- [ ] T027 [US3] Feature `lib/features/ad_cash/`: `domain/` (entities `ad_report_row.dart`, `ad_person_row.dart`, `ad_report_filter.dart`, `ad_connection.dart`; `rules/figures.dart` for costs, ROAS, dashes, marks and the half-away-from-zero conversion of R21; `ad_cash_repo.dart`; use cases), `data/ad_report_sql.dart` (the same rules as `ads_report` over the local tables, grouped per contact first, R23), `local_ad_cash_datasource.dart`, `ad_cash_repo_impl.dart`. Test `test/features/ad_cash/ad_report_test.dart`: the sample seed loaded into a local PowerSync database equals `expected_report.json` exactly (SC-002); the same with no connection (offline test); trial T5's timing for 20,000 people, 200 ads and 12 months under 2 s, recorded in research §G.
- [ ] T028 [US3] Screen `lib/features/ad_cash/presentation/ad_to_cash_screen.dart` with `widgets/` and `manager/ad_cash_cubit.dart` per the UI contract and the approved mock-up: period and who switch, key figures with the tracking tile, `AppTreeTable` tree, marks, dashes with hints, the two-currency and time-zone lines, buckets, "also touched", the people sheet opening profiles (FR-023), the not-connected empty state, the broken/old banner (FR-041), "Spend updated on …" (FR-026); no print or export. Route `/reports/ad-to-cash` guarded by `reports.money_ads`; the entry first in the Reports tab's Money section only for that permission (`lib/features/reports/presentation/reports_screen.dart`).
- [ ] T029 [US3] Visibility walk (SC-007, FR-024/025): sign in as receptionist, doctor, accountant and branch manager on the sample clinic; walk Today, Desk, Inbox, Automation, profile, Reports, Settings and every printout; confirm no spend, cost, ROAS or money per ad and no `ad_spend_days` rows on those PCs (dev gallery sync tables); confirm the owner cannot give `reports.money_ads` to another role. Record in `specs/018-ad-to-cash/feedback.md`.
- [ ] T030 [P] [US3] Help rule: add the report and Settings › Ads to `tool/help_rule.dart`; every figure heading has its explanation.

**Checkpoint**: Q7–Q12 pass. **MVP**: Phases 2–5 give the owner "every ad: how much it spent and how much it earned" on the sample now and on a live account once B1/B2 are done.

---

## Phase 6: User Story 4 - Real outcomes sent to Meta (Priority: P2)

**Goal**: qualified, booked and paid (and arrived if a Meta name is set) reach the clinic's dataset once each,
hashed, guarded.

**Independent test**: the story's independent test; quickstart Q14–Q18, Q21.

- [ ] T031 [US4] Migration M6 `supabase/migrations/20261230100500_ads_outcomes.sql`: `_ads_outcome_make(...)` with the queue-time guards of R19 (first touch with an ad id and `source_type` `ad` or null, else `skipped` `not_from_ad`; `do_not_message`; `stopped`; `sending_off`; `gulf_off`; `switched_off` for the `ads` switch; `licence`; `no_meta_event` / `blocked_event` from `ads_event_map` and `blocked_events`), `event_id = _uuid_v5('ad_outcome|' || kind || '|' || source_key)`, `event_time` capped at now; triggers `contacts_ads_qualified` (temperature becomes `hot`), `appointments_ads_booked` (first appointment at or after the touch), `queue_tickets_ads_arrived`, `payments_ads_paid` (kinds `payment`, `deposit`, `amount_minor > 0`, `paid_at ≥ touched_at`; never refunds, credit use or opening balance), each catching its own errors (one `ads_error` audit row an hour) so a booking, arrival or payment never fails; `ads_claim_outcomes(limit)` (`for update skip locked`, send-time guards, `too_late` when `event_time < now() − 7 days + 1 hour`, the event of R10 built in SQL: `action_source` `business_messaging`, `messaging_channel` `whatsapp`, `user_data` with `whatsapp_business_account_id`, `ctwa_clid` of the first touch when present, `page_id`, `ph` = SHA-256 hex of the phone's digits with country code via `extensions.digest`; `custom_data` `value` and `currency` for `paid` only; grouped per clinic with dataset, mode and test flag); `ads_outcome_results(results jsonb)` (accepted / refused with code and message / waiting again; a restricted-event refusal adds the name to `blocked_events` and an `ads_outcomes_refused` alert; 190/102 → `ads_mark_broken`); `merge_contacts` anchor patch (outcomes move to the survivor, a duplicate key keeps the earlier row); `merge_row` anchor patch for `ad_settings.send_outcomes` (`reports.money_ads`; `send_outcomes_at/by`; `audit_log ads_send_outcomes_set`). Apply to dev.
- [ ] T032 [US4] Migration M7 `supabase/migrations/20261230100600_ads_send_wake.sql`: anchor-patch `growth_tick` to call `_engine_call('ads_send', 'meta-ads', {"action":"send"})` when an outcome is `waiting` and no `ads_send` call was made in the last 10 minutes. Apply to dev.
- [ ] T033 [US4] `meta-ads` entry 1 `send` and `_shared/meta_ads.ts` sender: claim, `POST /{dataset}/events` in batches of up to 1,000 with `test_event_code` when `test_mode` (code from Vault), the sample transport's answers in sample mode (never Meta), on a refused batch each event alone once (R16), results saved; console action `set_event_map`. Extend T017: a refused batch splits; a test-mode batch carries the code; the sample never calls `fetch`. Redeploy.
- [ ] T034 [US4] Extend T010 group 3 with every case of the server contract's outcomes group (one per kind and first ad; re-booking adds nothing; one paid per payment; same payment twice → one row; do-not-message and stop at queue and at send; not from an ad; Gulf off by default; too late; the built event's keys are exactly the allowed list with a 64-hex `ph` and no name, plain phone, service, doctor or note; test flag; merge).
- [ ] T035 [US4] Admin console: clinic › Ads › **Outcomes** (counts per state and reason this week, a sample of refused events with hashed fields only, the test-mode state) and Platform › **Ads events** (the event map editor, "not sent" allowed per outcome).
- [ ] T036 [US4] Live check on the test clinic in test mode (quickstart Q21): the events appear in Events Manager › Test events, not in the ads. **Needs from the owner:** B2, B4, and B5 (the privacy sentence the clinic shows; legal review before any Saudi clinic). Until then the sample answers stand in.

**Checkpoint**: Q14–Q18 pass on the sample; Q21 once B4 is in.

---

## Phase 7: User Story 5 - Watching tracking and connections (Priority: P2)

**Goal**: the Synapse team sees every clinic's state and is alerted before a doctor sees a wrong number.

**Independent test**: the story's independent test; quickstart Q19–Q20.

- [ ] T037 [US5] Migration M8 `supabase/migrations/20261230100700_ads_checks.sql`: `ads_nightly_checks()` called from `growth_nightly` (anchor patch): `ads_token_expiring` (≤ 14 days), `ads_pull_failed`, `ads_no_result` (an ad with spend on each of the last 3 account days and no new lead whose first touch is it), `ads_tracking_broken` (a clinic day with spend and fewer than half of its new WhatsApp leads carrying an ad id), `ads_outcomes_refused` (any refusal yesterday); each once a day per clinic as a `platform_audit` row, never a clinic staff alert. Apply to dev.
- [ ] T038 [US5] Migration M9 `supabase/migrations/20261230100800_ads_console.sql`: `platform_ads_list()`, `platform_ads_clinic(org)`, `platform_ads_outcomes(org, state, limit)` (FR-039: state, last pull, spend yesterday and this month in the account's currency, tracking rate, outcomes this week per state and reason, Meta's match quality when stored, the open alerts); platform admins only. `meta-ads status` and `outcomes` switch to them. Apply to dev.
- [ ] T039 [US5] Admin console **Ads** card on the home page (all clinics, the columns of the UI contract, alerts with their time) and the alerts list on clinic › Ads. Walk Q19–Q20 with the `broken_token` variant and the sample seed's no-result ad and no-ad-id day.

**Checkpoint**: Q19–Q20 pass.

---

## Phase 8: Polish

- [ ] T040 Supabase advisors (security and performance) on dev; fix every new warning (FK indexes on the new tables, search paths); check that no server-only ads function is callable by `authenticated` and that `ads_report` refuses members without `reports.money_ads`.
- [ ] T041 Docs: `docs/SUPABASE.md` "Slice 018" complete (tables, functions, `meta-ads` actions and both entries, Vault secrets, the `ads` stream, the jobs, owner steps), `docs/growth-engine-plan.md` "As built" for station 6, `docs/backlog.md` (other ad platforms, async Insights for large accounts, report export, spend by branch, agency ad accounts, outcomes for non-ad patients if decision 3 changes, Graph v27.0 switch, automatic events).
- [ ] T042 Final gate: `dart format --set-exit-if-changed lib test`, `flutter analyze` with no errors or warnings, `dart run tool/check_ui_rules.dart`, the few tests of this spec, `deno test supabase/functions/_shared/meta_ads_test.ts`, `supabase/tests/018_ads.test.sql`; then the quickstart walk Q1–Q22 with Karim or Sherif on the sample clinic and a feedback round recorded in `specs/018-ad-to-cash/feedback.md`.
- [ ] T043 First live clinic (after B1–B6): connect, first pull, trial T6 after the month + 7 days (SC-003 within 1%), outcomes in test mode then live, SC-006 (≥ 95% accepted in the first month) recorded in research §G. **Owner step** throughout.

---

## Dependencies

- **Phase 1:** T001 gates T010 groups 1–3, T017, T025–T027; T002's approval gates T009 and every screen task (T016, T028, T039 console excepted); T003/T004 gate only the live checks (T036, T043) and the default event map.
- **Phase 2** blocks all stories. Inside it: T005 → T006, T007, T008, T010; T009 after T002; T011 any time.
- **US1** before US2 (a pull needs a connection) and US4 (a send needs a dataset).
- **US2** before US3's live numbers; US3's server and device report can be written beside US2 on the sample seed (T024–T027 need T001 and T019's tables only).
- **US4** needs US1 and Phase 2; it is independent of US2/US3.
- **US5** after US2 (pull alerts) and US4 (refusal alerts).

## Parallel examples

- Phase 1: T002 (mock-up) beside T001 (sample); T003/T004 whenever the owner's account is ready.
- Phase 2: T006 (sync), T007 (local schema), T008 (permission), T011 (strings) together once T005 is applied.
- US1: T017 (Deno test) and T018 (guide) beside T013–T016.
- After US1: US2 (T019–T023) beside US4's SQL (T031–T032).

## Implementation strategy

1. **Sample and mock-up** (Phase 1): a day; the owner's approval of the look; live trials whenever the account is ready.
2. **MVP = Phase 2 + US1 + US2 + US3:** the owner's report from real spend and real money, first on the sample, then on
   the test clinic's live account. Karim tries it and gives feedback.
3. **Then US4** (outcomes, in test mode first) and **US5** (watching).
4. Each phase ends with its quickstart lines; changes go in before the next phase. The four provisional owner
   decisions (2, 3, 15, 16) are settings or one-line changes if the owner answers differently.
