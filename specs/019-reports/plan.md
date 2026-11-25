# Implementation Plan: Growth Reports ("How Much Synapse Earned You", Dashboard, Funnel, Flows, Alerts, Suggestions and Weekly Reports)

**Branch**: `019-reports` (work on `claude/magical-bohr-1puzrr`) | **Date**: 2026-11-25 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/019-reports/spec.md`, the approved `docs/growth-engine-plan.md` (station 7
of §17, §12 in full, §8.3, §8.5, §8.6, §15, §16), the as-built records of specs 016–018 (`docs/SUPABASE.md` "Slice
016", "Slice 017", "Slice 018"), and the owner's standing notes: few, large specs; few tests; build on and collect
decisions at the end; spend and "earned you" seen only by the owner and the Synapse team. Everything through spec 018
is applied on dev (M1–M12 of 018, `meta-ads` deployed); migrations continue after `20261230101140`.

## Summary

Part 4 of the growth engine (station 7). Reports gains a **Growth** section listed first: the **"Synapse earned you"**
card (this month and since the start, in three parts: new patients from ads, leads won by follow-up flows, patients
brought back), the **Growth dashboard** (leads, bookings, arrivals, revenue, spend and ROAS, pending money, recall not
booked, unanswered messages, the WhatsApp number), the **Funnel** with reasons for loss, **Flows and messages** with
"Synapse brought you back X", **five alerts**, **ten suggestions** with action buttons, and **Weekly reports** prepared
by the server every Saturday morning. Spend, ROAS, message cost, "earned you" and weekly reports reach only holders of
018's `reports.money_ads`; a new permission `reports.growth` opens the rest to a member the owner chooses.

**Owner's decisions** are spec.md "Owner decisions" 1–15, all built on the recommended answer; the plan adds
16–20 (boosted posts, `reports.growth` needs the Inbox and Automation permissions, older periods online, Meta's
portfolio limit, 017's message cost on devices), also built on the proposed answer. Research changed four
points ([research.md](research.md) §A): Meta moved the messaging limit to the **business portfolio** on 2025-10-07 and a
quality drop **no longer lowers it** (FR-031.5 / FR-032 wording edited; the poll reads the new field); a **boosted post
is not an ad** for "earned you", as for 018's outcomes (FR-010 and FR-018 edited: the leads tile shows boosted posts
apart, as 018 does); a flow's report group is **taken at entry** (the edge case edited); and the
`phone_number_quality_update` webhook cannot replace polling (it carries limits and throughput, not quality), so the
number is read once a day.

**How it is built.**
- **SQL owns the rules** (constitution IV): attribution of every payment and refund to one part
  (`growth_attributed_payments`), the figures of every Growth screen for any period (`growth_report`), the nightly
  months (`growth_months`), the five alerts, the server copy of the ten suggestion rules, the weekly report and its
  late-entries count. pgTAP checks them against a hand-worked sheet.
- **The PC computes the recent periods offline** from synced rows with a Dart copy of the same rules
  (`lib/features/growth/`), checked against the **same expected sheet**; older periods come from the server's nightly
  months, and custom ranges older than the PC's windows are an online "heavy report" (constitution II exception,
  research R6).
- **Small, stamped milestones instead of new aggregates:** `contacts.talked_at` / `ready_at`, `flow_runs.reached_at`
  / `stopped_at` / `report_group`, `flow_step_stats.stopped` are written once by server triggers, so the funnel, the
  attribution and the stop warnings work on the PC without the 30-day message window (research R5).
- **No new Edge Function.** The daily number reading is a new engine action `wa_health` of `platform-admin`
  (verify_jwt off, engine secret, 017), sharing a reader `_shared/wa_health.ts` with `wa-send refresh_health`. The
  jobs are anchor patches of `growth_nightly` / `growth_tick` (marker `(growth)`).
- **Streams:** money rows ride 018's `ads` stream (`reports.money_ads`), the rest a new `growth` stream
  (`reports.growth`); `reports.growth` requires `inbox.view` and `automation.view`, so no existing row is delivered
  wider than today (research R13).
- **Reuse:** From ad to cash (018) stays the one place per ad; spend, ROAS and conversion come from the `ad_cash`
  domain (`figures.dart`, `AdCashRepo`); revenue and debts from the Reports domain (`income_parts.dart`, the Debts
  spec); call tasks are 017's `flow_tasks`; bell notices are 016's `AlertsRepo` bridges.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50 (Windows first, tablet layout kept); Postgres 15 (dev 17) and
TypeScript on Deno (Supabase Edge Functions)

**Primary Dependencies**: existing only (flutter_bloc, get_it, dartz, easy_localization, go_router, PowerSync,
supabase_flutter). No new package. Meta is called over HTTPS from Deno with `fetch` (no SDK).

**Storage**: Postgres (Supabase), Vault unchanged (016's WhatsApp token through `wa_token_for`); SQLite through
PowerSync. New tables and columns in [data-model.md](data-model.md).

**Testing**: few, by the owner's instruction (constitution X): one pgTAP file `supabase/tests/019_growth.test.sql`
(attribution against the sheet and the 1,000-payment property check, alerts and suggestions, weekly report,
visibility and isolation); one Dart test `test/features/growth/growth_report_test.dart` (the PC's figures equal the
same hand-worked sheet, offline, and the speed trial); goldens of the three new shared components. `dart format`,
`flutter analyze`, the UI rule check.

**Target Platform**: Windows 10/11 desktop; Android tablet layout kept working

**Project Type**: offline-first desktop app with a Supabase backend

**Performance Goals**: the Growth dashboard under 2 s offline for 12 months, 20,000 people, 200 ads, 30 flows
(SC-009, trial T3); "earned you" visible within 5 s of opening Reports (SC-001); the nightly preparation under 30 s per
clinic; weekly reports ready by Saturday 08:00 clinic time (SC-007)

**Constraints**: free plans (one more engine call a night: `wa_health`); spend, ROAS, message cost, "earned you" and
weekly reports never on a non-owner device; every new table with a life rule; nothing dental-only; Arabic (Egyptian,
Egyptian male, Gulf, MSA) and English; no print or export of Growth screens (FR-050)

**Scale/Scope**: 6 new tables, 6 changed (columns or checks), 1 permission; 10 migrations; no new Edge Function (one
action added to `platform-admin`, a shared reader); 1 new feature folder (`growth`) and small changes to `reports`,
`patients` (lost reason), `automation` (report group), `desk` (suggestion tasks), `roles`; 3 new shared components;
about 220 strings; the admin console's Growth card and clinic tab; target 10 clinics

## Constitution Check

| Principle | Check | Status |
|---|---|---|
| I. Runnable vertical slices | Eight stories, each ends in a screen Karim or Sherif opens on the sample clinic; the extended 018 sample makes each runnable without a live clinic | Pass |
| II. Offline-first | Card, dashboard, funnel, flows page, alerts, suggestions and weekly reports read local rows; hide, mark, lost reason, report group and "make call tasks" are written offline through `merge_row`. Online-only: custom ranges older than the PC's windows (heavy report, R6), the admin console | Pass (allowed exception) |
| III. Money is append-only | No money row is written or changed. Refunds lower the period they are recorded in (FR-013); payments are only read | Pass |
| IV. The database is the authority | Attribution, every figure, alerts, suggestions and the weekly report in SQL; the Dart copy is checked against the same sheet (SC-004); RLS and streams require the permissions; actors from the session | Pass |
| V. Nothing is lost | Alerts keep their history; marks and hides keep who and when; the weekly report is frozen and counts late entries; console changes to `platform_audit` | Pass |
| VI. Reception UX contract | Reception sees only new "Do now" call lines with the suggestion's reason and the short lost-reason list | Pass |
| VII. Arabic and English | All strings through `add_strings` and `make_male_arabic`; "earned" wording never says "caused by" (FR-015) | Pass |
| VIII. Feature-first clean architecture | `lib/features/growth` (domain: periods, attribution and figure rules, alert and suggestion rules as pure Dart; data: local SQL and the online call; presentation); uses the `ad_cash` and `reports` domains only | Pass |
| IX. Generic core | People, payments, flows, report groups; the six presets carry their group as seed data | Pass |
| X. Tests are part of the slice | 1.4.0 growth-engine rule: "earned you" attribution, alert and suggestion rules, visibility and isolation are the risky set and are tested; little else | Pass |
| XI. Scope discipline | Plan §12 "later" list, causal measures, export, phone push, tightening 017's cost columns → `docs/backlog.md` | Pass |
| XII. Phase 2 guard rails | No suggestion sends a message or applies a preset (FR-038); call tasks skip nobody for "do not message" (calls are allowed) but message actions never reach "do not message" or "stop" people | Pass |
| XIII. Premium design | [contracts/ui-contract.md](contracts/ui-contract.md); components in the gallery first; mock-up approved before screens | Pass |

**Stored values that could be computed** (plan §16): `growth_months` (closed months, because PCs do not hold the
history: spec assumption) and the frozen `growth_weekly_reports` (FR-042) are the two justified exceptions; the
milestones are event moments, not aggregates. Re-checked after design: still passing. No NEEDS CLARIFICATION remains;
trial T1 (the Graph fields on the test number) has a fallback that keeps every story working.

## Project Structure

### Documentation (this feature)

```text
specs/019-reports/
├── spec.md, plan.md, research.md (A–G, R1–R24), data-model.md, quickstart.md (T1–T4, Q1–Q26)
├── contracts/server-contract.md, contracts/ui-contract.md
├── fixtures/expected_growth.json    # the hand-worked sheet (SC-002), made in Phase 1
├── checklists/requirements.md
└── mockup/growth.html               # made in Phase 1
```

### Source Code

```text
supabase/migrations/20270105100000_growth_tables.sql       # M1
supabase/migrations/20270105100100_growth_marks.sql        # M2
supabase/migrations/20270105100200_growth_earned.sql       # M3
supabase/migrations/20270105100300_growth_report.sql       # M4
supabase/migrations/20270105100400_growth_quality.sql      # M5
supabase/migrations/20270105100500_growth_checks.sql       # M6
supabase/migrations/20270105100600_growth_jobs.sql         # M7
supabase/migrations/20270105100700_growth_suggestions.sql  # M8
supabase/migrations/20270105100800_growth_weekly.sql       # M9
supabase/migrations/20270105100900_growth_console.sql      # M10
supabase/functions/_shared/wa_health.ts                    # quality / limit reader (wa-send + platform-admin)
supabase/functions/platform-admin/index.ts                 # engine action wa_health; console growth_status / growth_set
supabase/functions/wa-send/index.ts                        # refresh_health through the shared reader
supabase/seed/growth_sample/sample_flows.sql               # flows, runs, stats, quality, no-shows on the 018 sample clinic
supabase/seed/presets/*.json                               # report_group per preset
supabase/tests/019_growth.test.sql
powersync/sync-config.yaml                                 # growth stream; ads, automation and clinic additions
admin/index.html                                           # Growth card and clinic › Growth

lib/core/db/cols/growth_report_cols.dart, tables.dart, schema.dart (growth_report_schema.dart)
lib/core/sync/data/synapse_connector.dart                  # merge_row routes of the new writable columns
lib/core/auth/domain/entities/permission.dart, permission_catalogue.dart   # reports.growth
lib/core/strings/growth_strings.dart
lib/core/widgets/app_delta_chip.dart, app_funnel.dart, app_suggestion_card.dart

lib/features/growth/
├── domain/ (entities: growth_period, earned_summary, earned_row, dashboard_tiles, funnel_result, flow_report_row,
│            growth_alert, suggestion, weekly_report; rules/: periods.dart, attribution.dart, horizons.dart,
│            alert_rules.dart, suggestion_rules.dart; growth_repo.dart; usecases)
├── data/ (earned_sql.dart, dashboard_sql.dart, funnel_sql.dart, flows_report_sql.dart, rules_sql.dart,
│          local_growth_datasource.dart, growth_remote.dart, growth_repo_impl.dart)
└── presentation/ (growth_screen.dart (card + dashboard), earned_screen.dart, funnel_screen.dart,
                   flows_report_screen.dart, weekly_reports_screen.dart, weekly_report_screen.dart,
                   growth_alerts_bridge.dart, widgets/, manager/)
lib/features/reports/presentation/reports_screen.dart      # Growth section listed first
lib/features/patients/...                                  # lost reason list in the journey dialog
lib/features/automation/...                                # report group in flow settings
lib/features/roles/...                                     # reports.growth needs inbox.view + automation.view
lib/core/router/growth_routes.dart, app_routes.dart, app_router.dart

test/features/growth/growth_report_test.dart               # expected sheet + offline + T3 timing
test/goldens/growth_components_test.dart
```

**Structure decision.** A new feature folder `growth` owns the Growth screens because they share one attribution and
one period model and are cards, tiles and drill-downs, unlike the flat exportable `ReportSpec` reports (as 018's
R24). The Reports tab only lists them. From ad to cash is linked, never rebuilt. The server side is SQL plus one
action on an existing function, so no new deploy surface.

## Phases (for /speckit-tasks)

1. **Sample, mock-up and trials.** The 018 sample extended with flows, runs, stats, quality readings and no-shows;
   the hand-worked sheet `fixtures/expected_growth.json`; the HTML mock-up of the Growth section for the owner's
   approval; trial T1 on the test number (not blocking).
2. **Foundation.** M1 (tables, columns, permission, role guard, settings, presets' groups); M2 (milestones, report
   group, merge routes); streams; local schema; permission in Dart; strings; three components in the gallery; the
   pgTAP skeleton.
3. **US1 (P1): "Synapse earned you".** M3, the PC's attribution, the card and its detail, the expected-sheet test.
4. **US2 (P1): Growth dashboard.** M4 dashboard part, the tiles and their lists, the WhatsApp tile.
5. **US3 (P2): Funnel and loss.** M4 funnel part, lost-reason list, the funnel screen.
6. **US4 (P2): Flows and messages.** M4 flows part, report group in Automation, the page.
7. **US5 (P2): Alerts.** M5 (number readings), M6 checks, M7 jobs, the alerts on the dashboard and in the bell.
8. **US6 (P2): Suggestions.** M8 rules (server copy), the PC's rules, cards, call tasks, marks.
9. **US7 (P2): Weekly reports.** M9 (the weekly step of `growth_daily`), the list and the report, the notice.
10. **US8 (P3): Synapse team.** M10, console Growth card and clinic tab.
11. **Polish.** Advisors, docs (SUPABASE.md "Slice 019", glossary, growth plan "as built", backlog), help rule,
    the walk Q1–Q26, feedback round (SC-010).

## Complexity Tracking

| Exception | Why needed | Simpler alternative rejected because |
|---|---|---|
| Figures computed twice (server `growth_report`, device SQL) | The owner reads offline (II); the database is the authority and the pgTAP file and weekly job need it (IV) | Server-only needs the internet; device-only cannot be tested in SQL, prepare weekly reports with PCs off, or cover history the PC does not hold |
| `growth_months` stores computable sums | PCs hold 13 months of spend and 200 days of runs; "since the start" needs all history (spec assumption, FR-047) | Syncing all history to the PC breaks plan §16 ("devices download only what they need") |
| Milestone columns (`talked_at`, `ready_at`, `reached_at`, `stopped_at`, `report_group` on runs) | The funnel and attribution need facts older than the PC's 30-day message window | Syncing all messages, or a per-day aggregate table, is far larger |
| `reports.growth` requires `inbox.view` and `automation.view` | Its screens read the inbox and automation rows; requiring them means no row reaches a device that did not get it already | A second copy of those rows in a new stream would leak 017's message cost columns to new roles |
| Custom ranges older than the PC's windows are online | A heavy report (II allowed exception) | Larger device windows for every member |
| Fewer tests than principle X's Phase 1 rule | The owner's instruction | n/a (amendment 1.4.0) |
