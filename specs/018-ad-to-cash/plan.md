# Implementation Plan: From the Ad to the Cash Drawer (Ad Spend, Real ROAS and Outcomes Sent to Meta)

**Branch**: `018-ad-to-cash` (work on `claude/magical-bohr-1puzrr`) | **Date**: 2026-11-25 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/018-ad-to-cash/spec.md`, the approved `docs/growth-engine-plan.md`
(station 6 of §17, §8.3–§8.5, §15, §16), the as-built records of specs 016 and 017 (`docs/SUPABASE.md` "Slice 016"
and "Slice 017"), and the owner's standing notes: few, large specs; few tests; build on and collect decisions at the
end; spend seen only by the owner and the Synapse team.

## Summary

Part 3 of the growth engine (station 6). The Synapse team connects each clinic's Meta ad account and events dataset
from the admin console with the clinic's system-user token (kept in Vault), or connects a **recorded sample account**
so everything is built and tested before a live account exists. Every night the server pulls spend per ad per day
(re-reading the last 28 days, because Meta restates up to 28 days) and joins it, by Meta's ids, to 016's first ad
touch of every person and to the clinic's bookings, arrivals and payments. The owner opens **Reports › From ad to
cash** and sees, per campaign, ad set and ad, spend, leads, bookings, arrivals, paying patients, money in the first 90
days and in total, costs and real ROAS, with the tracking rate — offline, from data that only the owner's and the
Synapse team's devices receive. The server also sends Meta the clinic's real outcomes through the Conversions API for
business messaging, once each, hashed, never for "do not message" or "stop", and only for people who came from a Meta
ad.

**Owner's decisions** are spec.md "Owner decisions" 1–14 (items 2 and 3 provisional: Gulf clinics send only after the
owner turns sending on; only people from a Meta ad are sent). Research changed two points
([research.md](research.md) §A): the refresh window is **28 days** (spec edited), and Meta's business-messaging event
list has no "booked" or "arrived" event, so the Meta name of each outcome is a **platform setting** with "arrived" not
sent by default (spec FR-028 edited; new owner decision).

**How it is built.**
- **SQL owns the rules** (constitution IV): which days to pull and how a pull replaces them; when an outcome is made,
  its guards, its stable id and its payload (hashed in SQL); the attribution report `ads_report` (console and pgTAP).
- **One new Edge Function, `meta-ads`**, does the talking to Meta: pull Insights pages, send event batches, and the
  console's connect / sample / rates / test actions. It is woken by 016/017's `growth_tick` and `growth_nightly`
  through `_engine_call` with the engine secret, and checks the platform admin itself for the console.
- **A transport seam** (`liveTransport` / `sampleTransport`) makes the sample account follow the same code path with
  recorded Meta answers (spec FR-007).
- **The owner's report is computed on the PC** from synced rows (offline, constitution II); a new PowerSync stream
  `ads` delivers spend only to roles holding the new permission `reports.money_ads` (owner, Synapse team), which no
  custom role can be given.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50 (Windows first, tablet layout kept); Postgres 15 and TypeScript on
Deno (Supabase Edge Functions)

**Primary Dependencies**: existing only (flutter_bloc, get_it, dartz, easy_localization, go_router, PowerSync,
supabase_flutter). No new package. Meta is called over HTTPS from Deno with `fetch` (no SDK); SHA-256 in Postgres
(`pgcrypto` `digest`).

**Storage**: Postgres (Supabase) with Vault (`ads_token:<org>`, `ads_test_code:<org>`; 017's `engine_secret`);
SQLite through PowerSync. New tables in [data-model.md](data-model.md).

**Testing**: few, by the owner's instruction: one pgTAP file (four groups, [contracts/server-contract.md](contracts/server-contract.md));
one Deno test of `_shared/meta_ads.ts` on the sample files; one Dart test that the PC's report equals the hand-worked
sheet and works offline; goldens of the two new shared components. `dart format`, `flutter analyze`, the UI rule check.

**Target Platform**: Windows 10/11 desktop; Android tablet layout kept working

**Project Type**: offline-first desktop app with a Supabase backend

**Performance Goals**: the report under 2 s offline for 12 months, 200 ads, 20,000 people (SC-010, trial T5); a
night's pull under 110 s per call for 10 clinics; outcomes sent within 1 hour (sender every 10 minutes while work
waits); one Meta call per account per night in the usual case

**Constraints**: free plans (function calls: about 10 pulls + ≤ 144 sends a day ≈ 5,000 a month); Meta's
`ads_insights` hourly limit on the development tier (600 + 400 per active ad); Meta's 7-day event age; tokens only in
Vault; spend never on a non-owner device; every growing table with a life rule; nothing dental-only; Arabic (three
forms) and English

**Scale/Scope**: 8 new tables, 4 changed (permission, checks, settings); 9 migrations; 1 new Edge Function; 1 new
feature folder (`ad_cash`) and additions to `reports`, `settings`, `roles`; 2 new shared components; about 120
strings; the admin console's Ads card and clinic page; target 10 clinics

## Constitution Check

| Principle | Check | Status |
|---|---|---|
| I. Runnable vertical slices | Five stories, each ends in something Karim or Sherif uses on the test clinic; the sample account makes each runnable without a live account | Pass |
| II. Offline-first | The report and Settings › Ads read locally; the owner's sending switch is written offline (`merge_row`). Online-only: the admin console (an allowed exception) and Meta calls on the server | Pass |
| III. Money is append-only | No money row is written or changed. Spend is Meta's figure kept in integer minor units; payments are only read; refunds net in the report, never sent | Pass |
| IV. The database is the authority | Pull ranges, saves, outcome guards, ids, payloads and `ads_report` in SQL; the PC's report query is a copy checked against the same expected sheet; RLS requires the permission | Pass |
| V. Nothing is lost | Every pull run, outcome (with its skip reason or Meta's answer) and console action kept with a life rule; failures alert the team | Pass |
| VI. Reception UX contract | Reception sees nothing new (no spend anywhere, SC-007) | Pass |
| VII. Arabic and English | All strings through `add_strings` and `make_male_arabic` | Pass |
| VIII. Feature-first clean architecture | `lib/features/ad_cash` (domain: report rows and figure rules as pure Dart; data: local SQL; presentation) | Pass |
| IX. Generic core | Ads, people, payments; nothing about a specialty | Pass |
| X. Tests are part of the slice | Growth-engine rule: attribution joins, visibility/isolation and the outcome builder are the risky set and are tested; little else | Pass (1.4.0) |
| XI. Scope discipline | Other ad platforms, campaign editing, station 7 reports, branch split, async Insights, report export → `docs/backlog.md` | Pass |
| XII. Phase 2 guard rails | "Do not message" and "stop" stop outcomes at queue and at send; the server does all sending; late events skipped (`too_late`), never sent late | Pass |
| XIII. Premium design | [contracts/ui-contract.md](contracts/ui-contract.md); components in the gallery first; mock-up approved before code | Pass |

Re-checked after design: still passing. No NEEDS CLARIFICATION remains; four points wait on live trials (T1–T4) and
each has a fallback that keeps the P1 stories working.

## Project Structure

### Documentation (this feature)

```text
specs/018-ad-to-cash/
├── spec.md, plan.md, research.md (A–G, R1–R26), data-model.md, quickstart.md (T1–T6, Q1–Q22)
├── contracts/server-contract.md, contracts/ui-contract.md
├── fixtures/expected_report.json    # the hand-worked sheet (SC-002), made in Phase 1
├── checklists/requirements.md
└── mockup/ad-to-cash.html           # made in Phase 1
docs/whatsapp-setup.md               # new part: the ad account and the dataset
```

### Source Code

```text
supabase/migrations/20261230100000_ads_tables.sql       # M1
supabase/migrations/20261230100100_ads_connect.sql      # M2
supabase/migrations/20261230100200_ads_pull.sql         # M3
supabase/migrations/20261230100300_ads_pull_jobs.sql    # M4
supabase/migrations/20261230100400_ads_report.sql       # M5
supabase/migrations/20261230100500_ads_outcomes.sql     # M6
supabase/migrations/20261230100600_ads_send_wake.sql    # M7
supabase/migrations/20261230100700_ads_checks.sql       # M8
supabase/migrations/20261230100800_ads_console.sql      # M9
supabase/functions/_shared/meta_ads.ts (+ meta_ads_test.ts)
supabase/functions/_shared/fixtures/meta_ads_sample/*.json   # the recorded sample account
supabase/functions/meta-ads/index.ts
supabase/seed/ad_sample/sample_people.sql                    # 40 people on the sample ads
supabase/tests/018_ads.test.sql
powersync/sync-config.yaml                                   # `ads` stream; clinic additions
admin/index.html                                             # Ads card and clinic page

lib/core/db/cols/ad_cols.dart, tables.dart, schema.dart
lib/core/sync/data/synapse_connector.dart                    # route for ad_settings.send_outcomes
lib/core/auth/domain/entities/permission.dart, permission_catalogue.dart   # reports.money_ads
lib/core/strings/ad_cash_strings.dart
lib/core/widgets/app_tree_table.dart, app_value_mark.dart, app_kpi_tile.dart

lib/features/ad_cash/
├── domain/ (entities: ad_report_row, ad_person_row, ad_report_filter, ad_connection;
│            rules/figures.dart (costs, ROAS, dashes, marks, currency conversion); ad_cash_repo.dart; usecases)
├── data/ (ad_report_sql.dart, local_ad_cash_datasource.dart, ad_cash_repo_impl.dart)
└── presentation/ (ad_to_cash_screen.dart, widgets/ (kpi row, tree, people sheet, banners), manager/ (cubit))
lib/features/reports/...      # the list entry for reports.money_ads
lib/features/settings/...     # Settings › Ads
lib/features/roles/...        # the locked permission
lib/core/router/app_routes.dart, app_router.dart

test/features/ad_cash/ad_report_test.dart        # expected sheet + offline + T5 timing
test/goldens/ad_cash_components_test.dart
```

**Structure decision.** A new feature folder `ad_cash` owns the report, because it is a tree with a drill-down and
its own marks, unlike the flat, exportable `ReportSpec` reports (research R24); the Reports tab only lists it.
Server work is one function with a transport seam, so the sample account and the live account share every line but
the transport.

## Phases (for /speckit-tasks)

1. **Sample, mock-up and trials.** The recorded sample files and the hand-worked expected sheet; the HTML mock-up of
   the report and Settings › Ads for the owner's approval; trials T1–T4 when the owner's account is ready (not
   blocking anything below).
2. **Foundation.** M1 (tables, permission, role guard, seeds); sync stream; local schema; permission in Dart;
   strings; the two components in the gallery; the pgTAP file's skeleton.
3. **US1 (P1): Connect an ad account or the sample.** M2, `meta-ads` console entry with both
   transports, admin console clinic page, Settings › Ads, the guide.
4. **US2 (P1): Daily spend.** M3, the `pull` action, M4 (wake-ups and life rules), Pull now, rates.
5. **US3 (P1): The owner's report.** M5 `ads_report`, the sample people seed, the PC's report query and screen, the
   expected-sheet test, visibility walk.
6. **US4 (P2): Outcomes to Meta.** M6, M7, the `send` action, the owner's switch, test mode, event map.
7. **US5 (P2): Watching.** M8 (nightly checks) and M9 (console reads); the Ads card.
8. **Polish.** Advisors, docs (SUPABASE.md "Slice 018", glossary, growth plan "as built", backlog), help rule, the
   walk Q1–Q22, feedback round.

## Complexity Tracking

| Exception | Why needed | Simpler alternative rejected because |
|---|---|---|
| The report computed twice (server `ads_report`, device SQL) | The owner reads it offline (II); the database is the authority and the pgTAP file needs it (IV) | Server-only would need the internet; device-only could not be tested in SQL or shown in the console |
| A permission that no custom role may hold | Spend is owner and Synapse team only, and the owner cannot grant it (decision 10) | A role-name check in every query would break the permission model used everywhere else |
| The Meta event name as a setting, "arrived" not sent | Meta's business-messaging list has no booking or arrival event and varies by restriction | Fixed names in code would need an app update after each trial |
| `ad_touches` in two streams | The report needs touches on the owner's PC even if a future owner role lost `inbox.view` | Making the report depend on the Inbox permission mixes two rules |
| Fewer tests than principle X's Phase 1 rule | The owner's instruction | n/a (amendment 1.4.0) |
