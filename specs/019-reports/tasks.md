---
description: "Tasks for 019 Growth Reports (Synapse earned you, dashboard, funnel, flows, alerts, suggestions, weekly reports)"
---

# Tasks: Growth Reports ("How Much Synapse Earned You", Dashboard, Funnel, Flows, Alerts, Suggestions and Weekly Reports)

**Input**: `specs/019-reports/` (plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md). The owner's
decisions 1–20 are at the end of spec.md (1–15 from the spec, 16–20 added by the plan; all built on the proposed
answer).

**Tests**: few, by the owner's instruction (constitution X as amended in 1.4.0). Only:
- the pgTAP file T010 (earned you against the sheet and the 1,000-payment property check; dashboard, funnel and flows;
  alerts and suggestions; weekly report; visibility and isolation);
- the Dart test T017 (the PC's figures equal the same hand-worked sheet, offline, and trial T3's timing);
- goldens of the three new shared components T009.

**Organization**: by user story, as in plan.md's phases. Tasks are deliberately large: one task is a whole piece a
person can try. **Everything builds and is tested on the 018 sample clinic extended by T001**; tasks marked **Owner
step** or **Needs from the owner** need the owner, Sherif or a live number and never block the sample path.

**Conventions for every task** (as in 016–018):
- **Strings.** Growth strings in `lib/core/strings/growth_strings.dart` (`GrowthStrings`, keys `growth.*`), with the
  explanation of every figure; permission words in `permission_strings.dart`. Add them with
  `python3 tool/add_strings.py <file> <Class> rows.json`, then `python3 tool/make_male_arabic.py --adopt` and
  `--check`. Gulf wording uses مراجع for patient and الطبيب for doctor. Never "caused by" (FR-015).
- **Migration numbers** start at `20270105100000` (after 018's `20261230101140`) and follow M1–M10 of
  [contracts/server-contract.md](contracts/server-contract.md); files are named in the order they are applied (a later
  story built earlier takes the earlier number), and a migration that reached dev is never edited (fix forward).
  Dry-run each on dev in a transaction ended by a forced raise before applying (017/018 practice).
- **Server functions.** Security definer, empty `search_path`, revoked from public and anon (server-only ones also from
  authenticated). Patch live functions (`growth_tick`, `growth_nightly`, `merge_row`, `merge_contacts`,
  `create_clinic`, `permission_catalogue`, `_check_role_input`, `copy_role`, `engine_on_status`,
  `engine_task_outcome`, `platform_apply_preset`) at exact anchors with the marker `(growth)`: raise when the anchor is
  not found exactly once, skip when already applied. Read the live definition first (`pg_get_functiondef`): 017 and 018
  patched several of them more than once. Each job step sits in its own `begin … exception` block writing one
  `platform_audit growth_error` an hour; engine calls go through `_engine_call` (no `Authorization` header: the called
  function has `verify_jwt` off, 017's lesson).
- **New tables.** The standard columns of `docs/SUPABASE.md` §4, `_stamp` trigger, RLS on in the same migration;
  synced tables in the `powersync` publication; `_select` policies require `my_org_ids()` **and** the permission of
  the row (`reports.growth` or `reports.money_ads`, data model); no write policy (devices write through `merge_row`).
- **Sync streams.** Permission checks compare `->> 'reports.growth' = 1` / `->> 'reports.money_ads' = 1`, never
  `= 'true'` (016's lesson). No existing row is delivered to a role that does not already receive it (research R13).
- **Money.** Integer minor units only; conversions through 018's `figures.dart` (half away from zero) and `rate_ppm`.
- **Visibility.** No ad spend, ROAS, campaign filter, ad alert, weak-ad suggestion, message cost, earned amount or
  weekly report outside `reports.money_ads` (FR-003, FR-004); no Growth figure on Today, Desk, Inbox, Automation or a
  profile. Any screen task that would show one elsewhere is wrong.
- **One definition, two copies.** Every figure has its SQL in `growth_*` functions and its Dart copy in
  `lib/features/growth/data/*_sql.dart` + `domain/rules/`; both are checked against
  `specs/019-reports/fixtures/expected_growth.json`. Reuse 018's `ad_cash` domain (spend, ROAS, rates) and the Reports
  domain (Income, Debts) through their repos / use cases, never their data layers (constitution VIII).
- **Screens.** Only `App*` components and tokens ([contracts/ui-contract.md](contracts/ui-contract.md)); every field
  gets `help:`, every Save gets `disabledReason:`; files under 300 lines (screens) / 400 (data sources); nothing
  dental-specific; no print or export (FR-050).
- **Use cases** return `Either`; register everything in `lib/core/utils/services_locator.dart`.
- **`docs/SUPABASE.md`** gets its "Slice 019" section in the same task as each backend change.

## Format: `[ID] [P?] [Story] Description`

---

## Phase 1: Sample, mock-up and trials

**Purpose**: the extended sample and its expected figures (so every later task is testable), the owner's approval of
the look, and the one live trial.

- [ ] T001 Write `supabase/seed/growth_sample/sample_flows.sql` (for a throwaway sample clinic id passed as a psql variable, after 018's `supabase/seed/ad_sample/sample_people.sql`; fixed ids `_uuid_v5(org || 'growth_sample|…')`, safe to run again; refuses a clinic not in sample mode) exactly as research R23: `growth_settings.start_date = 2026-09-01`; `ad_fx_rates` USD→EGP October `rate_ppm` 50,000,000 (none for November); `messaging_settings.test_numbers` with T01's phone; flows F1 `sample_race_72h` (`new_leads`, sales, active), F2 `sample_recall_6m` (`bring_back`), F3 `sample_crown_after_rc` (`next_treatment`), F4 `sample_reminders` (`care`, paused 2026-11-15), each with one version, one message step and its rule; the people E01–E10, L01–L03, T01 (phones `+20100001900NN`, earlier visits and payments as listed), runs for P02, D01, D02 and the new people with `entered_at`, `reached_at`, `report_group`, `stopped_at` (L03), `is_test` (T01), statuses (E02's F2 `replaced` on 10-10, E03–E07 `waiting`, E10 `expired`); bookings, arrivals, invoices and payments (E09's refund of 500 on 2026-11-05 reversing its 2,000); the `flow_step_stats` rows of R23 (with `stopped`, `cost_usd_micro`); `talked_at` / `ready_at` for 20 / 12 of October's 37 message leads and L01; three lost journeys with codes (`price` ×2, `later`) and one with only old text. Write `supabase/seed/growth_sample/sample_alerts.sql` for a **second** throwaway sample clinic (US5's independent test: a WhatsApp connection row with readings green then yellow, 20 conversations yesterday with 6 past the reply limit, 8 weeks of appointments at 8% no-show and 14 days at 25% with 6 no-shows, a spend day with 10 new WhatsApp leads of which 2 carry an ad id) with an undo block per condition. Hand-work `specs/019-reports/fixtures/expected_growth.json`: earned for October, November (as of 2026-11-25 12:00 Africa/Cairo), since the start and the weeks 2026-10-31 and 2026-11-07 (parts, people, still counting, spend, message cost, after spend; the figures of research R23 first), the dashboard tiles for October with September's comparison, the funnel for October (all, from ads, direct) with the loss table, the flows page for October (per flow, per group, brought back 3 / 4,000, the two message warnings), the weekly report of 2026-11-07, worked by the rules of research R1–R15 with a short note per non-obvious number; cross-check with a throwaway script. **Needs from the owner (B4):** Sherif or Karim checks the sheet once by hand.
- [ ] T002 [P] Build the HTML mock-up `specs/019-reports/mockup/growth.html` (same tokens and fonts as `specs/018-ad-to-cash/mockup/ad-to-cash.html`) with the sample's expected figures: the Growth section in the Reports tab, the dashboard with the card, alerts and suggestions, the "How is this counted?" sheet, the earned detail with a person's payments and "also", the funnel and loss table, flows and messages with the warnings, the weekly reports list and one report, the journey's lost-reason list, the flow's report group; a branch-manager view without money. Toggles for light/dark, Arabic/English, widths 1366 and 800, and the states (offline, needs internet, new clinic, nothing to suggest). Publish for review and **stop for the owner's approval**; fold changes into `contracts/ui-contract.md`.
- [ ] T003 [P] Run trial T1 of `quickstart.md` on the test number (the fields of research R16 on v26.0: which limit field answers, quality value, throughput) and record the answer in `specs/019-reports/research.md` §G; if a field errors, drop it from `_shared/wa_health.ts` (T030). **Owner step (Synapse team):** the test number connected with a valid token. Does not block anything below.

**Checkpoint**: both seeds and the expected sheet exist; the mock-up is approved; T1 recorded when possible.

---

## Phase 2: Foundation (blocking)

- [ ] T004 Write migration M1 `supabase/migrations/20270105100000_growth_tables.sql` per [data-model.md](data-model.md): tables `growth_settings`, `growth_months`, `growth_alerts`, `growth_suggestion_marks`, `growth_weekly_reports`, `wa_quality_readings` with checks verbatim (`growth_months.kind in ('earned','counts')`, `part in ('ads','flows_new','brought_back','spend_ads','spend_messages','brought_back_people','leads','bookings','arrivals','funnel')`; `growth_alerts.kind in ('ad_no_result','late_messages','noshow_rising','tracking','wa_quality','weekly_ready')`, `audience in ('money_ads','growth')`, `subject_key` ≤ 80, `subject_label` ≤ 200; `growth_suggestion_marks.rule_key in` the ten keys, `mark in ('done','not_now')`; `growth_weekly_reports.state in ('ready','no_activity','clinic_off')`; `wa_quality_readings.quality in ('high','medium','low','unknown')`, `source in ('poll','team','sample')`; `growth_settings.week_start between 1 and 7`), unique keys `growth_months (org_id, month, kind, part)`, `growth_alerts (org_id, kind, subject_key) where closed_at is null`, `growth_weekly_reports (org_id, week_start)`; new columns `contacts.talked_at`, `contacts.ready_at`, `opportunities.lost_reason_code` (check in `price`, `other_clinic`, `far_or_timing`, `fear`, `later`, `no_answer`, `wrong_number`, `not_interested`, `other`), `flows.report_group` (`not null default 'care'`, check in `new_leads`, `bring_back`, `next_treatment`, `care`) with `report_group_by/at`, `flow_runs.report_group`, `reached_at`, `stopped_at`, `in_reports boolean not null default false`, `flow_step_stats.stopped integer not null default 0`, `flow_tasks.suggestion_key` (check in the ten keys) with the partial unique index `(org_id, contact_id, suggestion_key) where status = 'open' and suggestion_key is not null`; RLS as the server contract (row-level audience / kind conditions); the publication. Seed `growth_settings` for every clinic (start date as the data model) and anchor-patch `create_clinic`; permission `reports.growth` (group `reports`) in `permission_catalogue()` with backfill of `owner` and `synapse_team` roles; anchor-patch `_check_role_input` (`growth_needs_inbox_automation`) and `copy_role`; extend the `platform_audit` and `audit_log` checks from their live lists; `platform_settings.growth_thresholds` with the defaults of the data model; backfill `flows.report_group` (preset content, else the first rule's event key, research R14); add `report_group` to the six `supabase/seed/presets/*.json` (`race_72h` new_leads, `appointment_reminders` care, `recall_6_months` bring_back, `crown_after_root_canal` next_treatment, `post_procedure` care, `no_show_follow_up` bring_back) and to `presets.content` in the database; anchor-patch `platform_apply_preset` to copy it. Apply to dev with the Supabase MCP. Start "Slice 019" in `docs/SUPABASE.md`.
- [ ] T005 Write migration M2 `supabase/migrations/20270105100100_growth_marks.sql` (research R5): triggers `messages_growth_talked` (direction `in` after the conversation's first outbound → `contacts.talked_at` once), `contacts_growth_ready` (`temperature` becomes `hot` → `ready_at` once), `flows_growth_group` (suggested group at insert from the first rule, R14), `flow_runs_growth_group` (copy `report_group`, `in_reports = not is_test`); anchor patches of `engine_on_status` (first delivered message of a run → `reached_at`) and `engine_task_outcome` (first done call task → `reached_at`) and of the stop / not-interested paths (within 72 h of a run's send: `stopped_at` once and `flow_step_stats.stopped + 1` on that step and day); each trigger catches its own errors (one `growth_error` an hour) so a message, payment or task never fails; backfill of the five from history in batches; `merge_contacts` patch (earliest milestones; open suggestion tasks of the merged person closed as duplicates); `merge_row` routes: `opportunities.lost_reason_code` (`patients.edit`, only with `stage = 'lost'`; `audit_log journey_lost_reason`), `flows.report_group` (`automation.manage`; `report_group_by/at`; `audit_log flow_report_group_set`), `growth_alerts.hidden_until` (the audience's permission; at most `now + hide_alert_days`; `audit_log growth_alert_hidden`), `growth_suggestion_marks` insert (`reports.growth`; `weak_ad` also `reports.money_ads`; `until = now + 14 days`), `flow_tasks` insert with a `suggestion_key` (`reports.growth`; no `run_id`/`send_id`; dropped silently when an open task with the same person and key exists; `audit_log growth_tasks_made` once per press); every other new column refused (`server_only`). Apply to dev.
- [ ] T006 [P] Update `powersync/sync-config.yaml` per data-model "Sync streams changed": `clinic` gains `growth_settings` and the new columns of `contacts`, `opportunities`, `flows`, `flow_tasks`; `automation` gains the new `flow_runs` / `flow_step_stats` columns and a second `flow_runs` query `WHERE org_id IN auto_org AND in_reports` (same columns); new `growth` stream (`growth_org: … r.permissions ->> 'reports.growth' = 1`) with `growth_alerts WHERE audience = 'growth' AND is_recent`, `growth_suggestion_marks`, `growth_months WHERE kind = 'counts'`; `ads` gains `growth_months WHERE kind = 'earned'`, `growth_alerts WHERE audience = 'money_ads' AND is_recent`, `growth_weekly_reports WHERE is_recent`. **Owner step (B1):** Validate and Deploy in the PowerSync dashboard after T004–T005 are applied (018's streams too if still pending).
- [ ] T007 [P] Local schema and connector: `lib/core/db/cols/growth_report_cols.dart`, `lib/core/db/growth_report_schema.dart` (spread into `schema.dart`), `lib/core/db/tables.dart`, the new columns in the existing col files; local indexes of the data model (`flow_runs (contact_id, entered_at)`, `queue_tickets (contact_id, arrived_at)`, `contacts (talked_at)`, `contacts (ready_at)`, `opportunities (stage)`, `flow_step_stats (flow_id, day)`, `growth_alerts (kind, closed_at)`, `growth_months (kind, month)`); `lib/core/sync/data/synapse_connector.dart` routes exactly the device-written columns of the data model to `merge_row` and parks every other change to the new tables `server_only` (connector tests beside 018's).
- [ ] T008 [P] Permission in Dart: `reports.growth` in `lib/core/auth/domain/entities/permission.dart`, `permission_catalogue.dart` (Reports group), `lib/core/strings/permission_strings.dart`, `supabase/tests/fixtures/permission_keys.txt`; the role editor in `lib/features/roles/presentation/` turns on `inbox.view` and `automation.view` with it (a line says why) and turns it off when either is turned off; cubit test.
- [ ] T009 Shared components in `lib/core/widgets/`: `app_delta_chip.dart` (`AppDeltaChip`: arrow icon + signed number + percent + word, neutral unless told which way is good, "—" when the previous is zero), `app_funnel.dart` (`AppFunnel`: steps with bars, counts, step and overall shares, skipped counts, keyboard focus per step, table semantics), `app_suggestion_card.dart` (`AppSuggestionCard`: icon, sentence, figure, money mark with "estimate", primary action or "ask" line, overflow menu, skeleton); each in the gallery (`lib/features/dev_gallery/presentation/sections/growth_component_sections.dart`) with golden pictures in light/dark × Arabic/English in `test/goldens/growth_components_test.dart`. Follow the approved mock-up of T002.
- [ ] T010 pgTAP `supabase/tests/019_growth.test.sql`, the five groups of the server contract, loading both seeds through `tool/pgtap_wrap.py` `--@include` lines on a throwaway sample clinic. Write group 5 (visibility and isolation: the four roles, `reports.growth` without the two permissions refused by `save_role`, clinic B reads none of A, `merge_row` refusals and routes, `wa_quality_readings` unreadable) now against M1–M2; groups 1–4 are filled by T014, T024/T028, T033/T037, T040. Run against dev.
- [ ] T011 [P] Strings: `lib/core/strings/growth_strings.dart` with every word of the UI contract (section, card, "How is this counted?", tiles and their explanations, dashes and hints, funnel and the nine loss reasons, flows and message warnings, five alerts with sentence and action, ten suggestions with sentence and button and the "ask" line, weekly reports, the notice, report groups, role-editor line) in English, Egyptian, Egyptian male, Gulf and MSA; glossary rows (Synapse earned you, brought back, report group, still counting, funnel, went quiet, pending money, recall not booked, money at stake, weekly report) in `docs/glossary.md`. **Needs from the owner (B2):** Sherif reviews the Egyptian texts of the alerts, suggestions and loss reasons and the default numbers.
- [ ] T012 [P] Feature skeleton `lib/features/growth/`: `domain/entities/` (`growth_period.dart`, `earned_summary.dart`, `earned_row.dart`, `dashboard_tiles.dart`, `funnel_result.dart`, `flow_report_row.dart`, `growth_alert.dart`, `suggestion.dart`, `weekly_report.dart`, `growth_settings.dart`), `domain/rules/periods.dart` (presets, previous period of the same length, clinic days with the day-change hour, Saturday weeks from `week_start`, R7) and `domain/rules/horizons.dart` (the three sources of R6 per figure), `domain/repo/growth_repo.dart`, `data/growth_remote.dart` (the online `growth_earned` / `growth_report` calls), the cubit base and the routes file `lib/core/router/growth_routes.dart` (`/reports/growth`, `/reports/growth/earned`, `/reports/growth/funnel`, `/reports/growth/flows`, `/reports/growth/weekly`, `/reports/growth/weekly/:week`, guarded by `reports.growth`, the earned and weekly ones by `reports.money_ads`; listed before `/reports/:id`); registrations in `services_locator.dart`; unit tests of `periods.dart` (month ends, 31-day months, Saturday weeks, day-change hour).

**Checkpoint**: tables, permission, routes and streams live on dev; components in the gallery; pgTAP group 5 passes.

---

## Phase 3: User Story 1 - "Synapse earned you", this month and since the start (Priority: P1) 🎯 MVP

**Goal**: the owner sees the money Synapse brought or brought back, in three parts, this month and since the start,
offline, with the people behind it.

**Independent test**: the story's independent test; quickstart Q1–Q8.

- [ ] T013 [US1] Migration M3 `supabase/migrations/20270105100200_growth_earned.sql`: `growth_attributed_payments(org, from, to)` exactly per research R1–R4, R10 (kinds `payment`, `deposit`, `refund`; ads first within 90 days of a first touch "from an ad" (R2), never "returning via ad"; then the eligible run with the latest `entered_at` whose anchor booking (R3) was created at or after entry and `paid_at < entered_at + 120 days`, `report_group` at entry in `new_leads`/`bring_back`/`next_treatment`, `reached_at` set, not `is_test`, the person not a test number; part `brought_back` when a visit or arrived ticket precedes the entry; `also` listing the unused reasons; refunds take the reversed payment's attribution in their own period); `growth_earned(org, from, to, branch)` (parts, people of R8, still counting, ad spend from `ad_spend_days` converted as 018, message cost from `flow_step_stats.cost_usd_micro` with the USD `ad_fx_rates` row and the "last month's rate" fallback (R9), after spend; the people list on request; `not_allowed` without `reports.money_ads`); `growth_prepare_months(org)` (closed months since the start, `earned` and `counts` rows, written only when changed, `months_prepared_at`). Apply to dev.
- [ ] T014 [US1] Extend T010 group 1: October, November (as of 2026-11-25), since the start and both sample weeks equal `fixtures/expected_growth.json`; each case of spec US1 1–7 (ad then flow "also"; flow new; brought back; reminders never; refund in a later month lowers that month in the same part; test run and test number never), booking before entry never, the 120-day window (E10), returning via ad never under ads (R01), boosted post never under ads (B01); the SC-003 property check (1,000 generated payments and refunds over random mixes of ad people, flow people, both, reminders, test runs, merges: each payment at most once, the parts never exceed the total); `growth_prepare_months` gives the same months as `growth_earned`.
- [ ] T015 [US1] Trial T4 on dev as a dry run in one rolled-back transaction (M1–M3, a throwaway clinic, `ads_connect_sample`, the sample's spend through `ads_pull_save`, both seeds): `growth_earned` equals the sheet; fix the sheet or the function until they agree, recording each disagreement and its resolution in research §G.
- [ ] T016 [US1] The PC's attribution: `lib/features/growth/domain/rules/attribution.dart` (the order, windows, anchor and refund rules as pure Dart over per-person facts) and `data/earned_sql.dart` (the facts per payment over the local tables: payments, invoices, visits, appointments, queue tickets, contacts, touches, `flow_runs` with `in_reports`, test numbers; grouped per person first, R24), `data/local_growth_datasource.dart` (watch queries), `data/growth_repo_impl.dart`; since the start = the synced `growth_months` `earned` rows before this month + the PC's month (R6); spend and message cost through the `ad_cash` domain (`AdCashRepo`, `figures.dart` conversion); use cases `WatchEarnedUsecase`, `GetEarnedPeopleUsecase`, `GetEarnedMonthsUsecase`.
- [ ] T017 [US1] Dart test `test/features/growth/growth_report_test.dart`: load 018's Insights pages and both seed files (parsed like 018's `ad_report_test.dart`) into a local PowerSync database with no connection; the PC's earned figures for October, November, the weeks and since the start (with `growth_months` rows made from the sheet) equal `fixtures/expected_growth.json` exactly (SC-002, SC-004 together with T014); the offline path (the database never connects). Extended by T023, T026, T029, T040.
- [ ] T018 [US1] Screens per the UI contract and the approved mock-up: the card on `lib/features/growth/presentation/growth_screen.dart` (period and branch bar, this month and since the start with people, three parts, still counting, spend and after-spend line for `reports.money_ads`, the plain sentence, **How is this counted?** side sheet, "since the start prepared on …", the new-clinic state) with `manager/earned_cubit.dart`; `earned_screen.dart` (months table, part and person drill-down side sheet with payments, refunds and "also", rows opening the profile, 50 a page); the **Growth** section listed first in `lib/features/reports/presentation/reports_screen.dart` (dashboard, funnel, flows, weekly for `reports.money_ads`, From ad to cash moved here with a link kept in Money); widget tests for the card's visibility (owner sees it, a `reports.growth` member does not).

**Checkpoint**: Q1–Q8 pass. **MVP**: Phases 2–3 give the owner "how much Synapse earned you" on the sample now and on a live clinic as soon as its flows and ads run.

---

## Phase 4: User Story 2 - The growth dashboard at a glance (Priority: P1)

**Goal**: the tiles of FR-018 for any period with the previous one, each opening the people behind it.

**Independent test**: the story's independent test; quickstart Q9–Q11.

- [ ] T019 [US2] Migration M4 `supabase/migrations/20270105100300_growth_report.sql`: `growth_report(org, from, to, branch, sections)` with the `dashboard` section per research R11 (leads split from an ad / boosted post / direct / unknown; bookings new / existing and cancellations apart; arrivals; revenue equal to the Income report's rule; spend and ROAS from 018's rules for `reports.money_ads`; pending money as two parts; recall not booked; unanswered now and late, period share and median; the number) each with the previous period of the same length; the `funnel` section (R12) and the `flows` / `messages` sections (R14, R15) in the same file, tested by US3 and US4; money keys only for `reports.money_ads`, else `not_allowed` without `reports.growth`. Apply to dev.
- [ ] T020 [US2] Extend T010 group 2 with the dashboard: October's tiles and September's comparison equal the sheet; spend and ROAS equal `ads_report` for October; revenue equals the Income report's SQL; a branch filters every tile but spend, ROAS and the number; a `reports.growth` member gets no money keys.
- [ ] T021 [US2] The PC's tiles: `data/dashboard_sql.dart` (the R11 definitions over local rows; revenue and debts through the Reports domain (`income_parts.dart`, the Debts spec's use case), spend and ROAS through `AdCashRepo`), the horizon choice of R6 (PC, `growth_months` `counts`, online, or a dash "this period needs the internet"), use cases, `manager/dashboard_cubit.dart`.
- [ ] T022 [US2] Dashboard on `growth_screen.dart` (with `widgets/`): the ten tiles with `AppKpiTile` + `AppDeltaChip` in the order of FR-018, "ads not connected" and other dashes with hints (FR-021), "whole clinic" with a branch, the WhatsApp tile with its time; each tile opens its list with the same period and filter (FR-019): people side sheets for leads, pending money and recall not booked (the latter with **Make call tasks**, wired in T036), the 015 reports for bookings, arrivals, revenue, From ad to cash for spend and ROAS (same period), the Inbox's waiting list, Settings › Messages. Places for the alerts (T034) and suggestions (T036). Widget test: list counts equal tiles on the sample.
- [ ] T023 [US2] Extend T017: October's tiles on the PC equal the sheet; offline every PC tile shows and the number shows its last reading; trial T3 (20,000 contacts, 200 ads, 12 months, 30 flows, 40,000 runs, 60,000 payments): dashboard, card and funnel under 2 s each (SC-009), recorded in research §G.

**Checkpoint**: Q9–Q11 pass.

---

## Phase 5: User Story 3 - The funnel and the reasons for loss (Priority: P2)

**Goal**: where leads leak and why, for a cohort.

**Independent test**: the story's independent test; quickstart Q12–Q13.

- [ ] T024 [US3] Extend T010 group 2 with the funnel: October's steps, skipped counts, median and loss table equal the sheet (all, from ads, direct); a person who booked without talking counts at booked and later and "skipped" before; a lost person who booked leaves the loss table; old text reasons count `other_written`; the campaign filter refused without `reports.money_ads`; the lost-reason route (code required with stage `lost`).
- [ ] T025 [US3] Lost reason in the journey dialog (`lib/features/patients/presentation/widgets/journeys_section.dart`, `domain/params/journey_params.dart`, `domain/entities/journey.dart`, `data/datasources/local_journeys_datasource.dart`): required `AppSelect` of the nine reasons + optional note (`lost_reason` ≤ 200), written offline; older journeys show their text as "Other (written)"; test of the use case.
- [ ] T026 [US3] Funnel on the PC: `data/funnel_sql.dart` (cohort by first touch; steps from `talked_at`, `ready_at`, bookings, arrivals, net payments; skipped; median; loss table with AI concerns from conversations within 30 days, else R6), `funnel_screen.dart` with `AppFunnel` and the loss `AppTable` (rows open their people), filters (source, campaign for `reports.money_ads` only), `manager/funnel_cubit.dart`; extend T017 with October's funnel against the sheet.

**Checkpoint**: Q12–Q13 pass.

---

## Phase 6: User Story 4 - Flows and messages, and "Synapse brought you back" (Priority: P2)

**Goal**: which playbooks work, grouped by report group, with message warnings.

**Independent test**: the story's independent test; quickstart Q14–Q15.

- [ ] T027 [US4] Report group in Automation: flow settings sheet (`lib/features/automation/presentation/flows/widgets/flow_settings_sheet.dart`, the flows datasource and entity) gets the "Report group" `AppSelect` (suggested value preselected; help "Reminders and care never count in 'Synapse earned you'"; `automation.manage` only; written offline through `merge_row`); the flows list shows the group; `tool/seed_presets.py` checks that every preset has a `report_group`. **Needs from the owner (B3):** Sherif checks the group of every flow of the test clinic and of the six presets.
- [ ] T028 [US4] Extend T010 group 2 with flows and messages: per-flow and per-group sums for October equal the sheet and the sum of their step statistics; brought back 3 (once for E02 in two flows) and 4,000 for `reports.money_ads` only; F2's "many stop" and F1's "read but not answered" warnings and none under 40 sent; a flow whose group changed keeps its runs' group (Q15).
- [ ] T029 [US4] Flows and messages on the PC: `data/flows_report_sql.dart` (per flow and group from `flow_step_stats` (with `stopped`) and runs with `in_reports` for booked / arrived after entering and brought back; message cost for `reports.money_ads` converted as R9; per step and per template rates and warnings with the clinic's thresholds), `flows_report_screen.dart` (the brought-back line, groups with totals, flow rows opening 017's flow screen, the messages table sortable with warning chips linking to the step), `manager/flows_report_cubit.dart`; extend T017 with October's flows page against the sheet.

**Checkpoint**: Q14–Q15 pass.

---

## Phase 7: User Story 5 - Five alerts (Priority: P2)

**Goal**: the owner (and `reports.growth` for non-ad kinds) is told when something goes wrong, every night.

**Independent test**: the story's independent test; quickstart Q16–Q19.

- [ ] T030 [US5] Migration M5 `supabase/migrations/20270105100400_growth_quality.sql` (`wa_health_targets()`, `wa_health_save(connection, reading)` mapping research R16, readings 90 days, copying `quality`, `messaging_limit`, `checked_at`; service role only) and the Deno side: `supabase/functions/_shared/wa_health.ts` (`readHealth` with the fields of R16, `whatsapp_business_manager_messaging_limit` first and `messaging_limit_tier` as fallback; errors as codes; no token logged), `platform-admin` engine action `wa_health` (loop to 110 s, 5 calls a second, 190/102 → broken as 016, other errors → `wa_health_failed` once a day) and `wa-send refresh_health` through the shared reader and `wa_health_save` (answer unchanged). Apply M5; redeploy `platform-admin` (verify_jwt off) and `wa-send` (JWT on). Add to "Slice 019".
- [ ] T031 [US5] Migration M6 `supabase/migrations/20270105100500_growth_checks.sql`: `growth_checks(org, as_of)` per research R19 and FR-031 with the clinic's thresholds: `ad_no_result` (018's `ads_no_result` rows of the day, plus spend over `ad_cost_multiple` × the 14-day average cost per booking with no booking; `money_ads`), `late_messages` (yesterday ≥ 5 needing a reply and ≥ 20% late, or one over 4 hours inside opening hours), `noshow_rising` (14 days ≥ 5 no-shows and ≥ 10 points over the 8 weeks before; silent under 4 weeks of history), `tracking` (018's `ads_tracking_broken`, `ads_spend_stale` over 48 h, `ads_token_broken` / `ads_pull_failed` → `money_ads`; WhatsApp broken → `growth`), `wa_quality` (medium, low, a drop against the previous reading, a lower tier; `unknown` never); open once per kind and subject, `last_seen_day`, close when gone. Apply to dev.
- [ ] T032 [US5] Migration M7 `supabase/migrations/20270105100600_growth_jobs.sql`: `growth_daily(org)` (research R22: local time ≥ 04:00 and no ad connection, or the day's pull ended, or ≥ 06:00; `growth_prepare_months`, `growth_checks(org, yesterday)`, the weekly step only when `to_regprocedure('public.growth_weekly_prepare(uuid,date)')` exists; each step in its own exception block; the `growth` switch and the licence respected; `last_daily_*`); anchor patches marker `(growth) daily` in `growth_tick` (up to 20 due clinics a minute) and `(growth) nightly` in `growth_nightly` (`in_reports` cleared after 200 days, `is_recent` of alerts (90 days) and weekly reports (52 weeks), the life rules of the data model, a `growth_late_entries()` stub, one `_engine_call('wa_health', 'platform-admin', {"action":"wa_health"})`). Apply to dev.
- [ ] T033 [US5] Extend T010 group 3 with the alerts on the second sample clinic (`sample_alerts.sql`): each of the five kinds opens once with its numbers and audience; a second `growth_checks` the same day adds nothing (SC-005); the undo block closes each the next day and keeps it in history; no-show silent under 4 weeks; hide for 7 days through `merge_row`; ad alerts unreadable by a `reports.growth`-only member; the team's 018 alert rows unchanged (FR-033).
- [ ] T034 [US5] Alerts in the app: `domain/rules/alert_rules.dart` (the PC's late-messages and no-show conditions, shown "checked on this PC" until the server row arrives; never written), the alerts strip on the dashboard (`AppBanner` per alert with sentence, action button to the right place and **Hide for 7 days** with undo), `presentation/growth_alerts_bridge.dart` (new open rows of the member's audience → one bell line each and the Windows notice, as 017's `EngineNotesAlertsBridge`), registered in `lib/app_providers.dart`; widget test.

**Checkpoint**: Q16–Q19 pass.

---

## Phase 8: User Story 6 - Ten suggestions with action buttons (Priority: P2)

**Goal**: the system says what to do next, with the number and the money at stake.

**Independent test**: the story's independent test; quickstart Q20–Q22.

- [ ] T035 [US6] Migration M8 `supabase/migrations/20270105100700_growth_suggestions.sql`: `growth_suggestions(org, as_of, include_marked default false)` per FR-036 and research R20 (the ten rules with the clinic's thresholds; count, subject, button kind, money at stake (amount for debts, plans, spend; else people × the clinic's 90-day average net payment per arriving patient, flagged estimate); marks with `until > now` hide unless asked; ordered by money at stake then rule order; `weak_ad` only for `reports.money_ads`). Apply to dev.
- [ ] T036 [US6] Suggestions in the app: `domain/rules/suggestion_rules.dart` + `data/rules_sql.dart` (the same rules on local rows), the suggestions list on the dashboard with `AppSuggestionCard` (count, money at stake with "estimate", button, **Done** / **Not now** written offline as `growth_suggestion_marks`; "Nothing to suggest now" with the reason), the buttons of FR-036 (open a list or screen; **Make call tasks**: asks once with the count, re-checks each person at the press, writes `flow_tasks` with `suggestion_key` and ids `_uuid_v5(org || contact || rule || clinic day)` offline, snackbar with the count; **Turn on** opens a paused flow for `automation.manage`, else "Ask the Synapse team to turn it on"; nothing sends, pays, edits an ad or applies a preset, FR-038); the Desk "Do now" line names the suggestion (`lib/features/desk/domain/do_now.dart` flow-call line, `desk_strings`); cubit tests.
- [ ] T037 [US6] Extend T010 group 3 with suggestions: each of the ten appears when its condition is seeded alone and not otherwise, with its count and money at stake; the order; a mark hides for 14 days and the rule returns after; the task route makes one open task per person and rule (second press, second PC the same day: nothing more; a done task allows a new one later); "do not message" people still get call tasks, never a message action. Extend T017 with the sample's suggestions on the PC equal to `growth_suggestions` for the same day.

**Checkpoint**: Q20–Q22 pass.

---

## Phase 9: User Story 7 - Weekly reports inside Reports (Priority: P2)

**Goal**: every Saturday morning a frozen weekly report and an in-app notice for the owner.

**Independent test**: the story's independent test; quickstart Q23–Q24 and trial T2.

- [ ] T038 [US7] Migration M9 `supabase/migrations/20270105100800_growth_weekly.sql`: `growth_weekly_prepare(org, week_start)` per research R21 (figures for the week and the week before from `growth_earned` / `growth_report`, open alerts, top 3 `growth_suggestions`, state `ready` / `no_activity` / `clinic_off`, one row per clinic and week, a `weekly_ready` alert for `money_ads` closed after 7 days) and `growth_late_entries()` replacing M7's stub (payments, appointments and arrivals of the week's dates received after `prepared_at`; only `late_entries` changes). Apply to dev. Run trial T2 (two zones, ready before 08:00 local, no second report) and record it in research §G.
- [ ] T039 [US7] Weekly reports in the app: `weekly_reports_screen.dart` (52 weeks, state chips, late-entries mark) and `weekly_report_screen.dart` (frozen figures with `AppDeltaChip` against the week before, earned with parts, alerts of the week, top 3 suggestions whose buttons re-check the rule and say "No longer needed", "N late entries arrived after this report was prepared", "Prepared …"), `manager/weekly_cubit.dart`; the bell line and Windows notice "Your weekly report is ready" through T034's bridge, closed when opened; `reports.money_ads` only.
- [ ] T040 [US7] Extend T010 group 4 (one row per clinic and week; the week of 2026-11-07 equals the sheet (2,500 against −500); a payment received afterwards leaves the figures and gives `late_entries = 1`; an empty week `no_activity`; a switched-off clinic `clinic_off`; the notice) and T017 (the synced report opens offline; the dashboard for that week shows the updated figures).

**Checkpoint**: Q23–Q24 and T2 pass.

---

## Phase 10: User Story 8 - The Synapse team sees the same, and across clinics (Priority: P3)

**Goal**: the team knows which clinic needs attention before the owner calls.

**Independent test**: the story's independent test; quickstart Q26.

- [ ] T041 [US8] Migration M10 `supabase/migrations/20270105100900_growth_console.sql`: `platform_growth_list()`, `platform_growth_clinic(org)`, `platform_growth_set(org, changes)` per the server contract (platform admins and the service role; `start_date`, `week_start`, known threshold keys in range; `platform_audit` with old and new); `platform-admin` console actions `growth_status`, `growth_set`, `growth_prepare` (audited). Apply to dev; redeploy `platform-admin`.
- [ ] T042 [US8] Admin console `admin/index.html`: Overview › **Growth** card (per clinic earned this month, open alerts by kind, last weekly report, last daily run; a row opens the clinic) and clinic › **Growth** tab (start date with a reason, week start, thresholds table with default / clinic value / reset, months table, alerts of 30 days, weekly reports, **Prepare now**); `node --check` clean. Walk Q26 with two sample clinics.

**Checkpoint**: Q26 passes.

---

## Phase 11: Polish

- [ ] T043 Visibility walk (SC-008, FR-003–FR-005): code and rules walk recorded in `specs/019-reports/feedback.md` (no Growth money outside `reports.money_ads` screens; routes and entries guarded; no printout reads a growth table; streams as research R13). **Owner step:** the signed-in walk Q25 as receptionist, doctor, accountant and branch manager (given `reports.growth`) on the sample clinic once M1–M10 are applied and the streams deployed.
- [ ] T044 [P] Help rule: add the Growth screens, the lost-reason list and the report group to `tool/help_rule.dart`; every tile, column and figure has its explanation; `check_ui_rules` OK.
- [ ] T045 Supabase advisors (security and performance) on dev after M1–M10; fix forward every new warning (FK indexes on the new tables, search paths); check that no server-only `growth_*` / `wa_health_*` function is callable by `authenticated` and that `growth_earned` / `growth_report` refuse members without their permission.
- [ ] T046 Docs: `docs/SUPABASE.md` "Slice 019" complete (tables, columns, functions, routes, the `wa_health` action, streams, jobs, sample seeds, owner steps), `docs/growth-engine-plan.md` "As built" for station 7, `docs/backlog.md` (plan §12 "later" list, the `phone_number_quality_update` webhook readings, tightening 017's cost columns (owner decision 20), export of Growth screens if decision 12 changes, causal measures, phone push).
- [ ] T047 Final gate: `dart format --set-exit-if-changed lib test`, `flutter analyze` with no errors or warnings, `dart run tool/check_ui_rules.dart`, the few tests of this spec, `supabase/tests/019_growth.test.sql` and `016_growth`, `017_engine`, `018_ads` again; then the quickstart walk Q1–Q26 with Karim or Sherif on the sample clinic. **Owner steps:** the walk; the feedback round with a doctor (B5, SC-010) recorded in `specs/019-reports/feedback.md`.

---

## Dependencies

- **Phase 1:** T001 gates T010 groups 1–4, T014–T017 and every sheet comparison; T002's approval gates T009 and every
  screen task (T018, T022, T025–T027, T029, T034, T036, T039; the console T042 excepted); T003 gates nothing.
- **Phase 2** blocks all stories. Inside it: T004 → T005 → T006, T007, T010; T008, T011, T012 any time; T009 after
  T002.
- **US1** first (the MVP). **US2** after US1's M3 (pending money and tiles reuse the facts); its M4 also carries the
  funnel and flows sections used by US3 and US4.
- **US3, US4** after US2's M4; independent of each other.
- **US5** after Phase 2 (M5–M7); uses 018's ad alerts. **US6** after US5's M7 (the daily job) and US2 (recall not
  booked, tiles). **US7** after US1, US2, US5, US6 (the report holds their figures). **US8** after US1 and US5.

## Parallel examples

- Phase 1: T002 (mock-up) beside T001 (seeds and sheet); T003 whenever the test number is connected.
- Phase 2: T006 (streams), T007 (local schema), T008 (permission), T011 (strings), T012 (skeleton) together once T004–T005 are applied.
- After US2's M4: US3 (T024–T026) beside US4 (T027–T029) beside US5's server side (T030–T032).
- US5's app side (T034) beside US6's server side (T035).

## Implementation strategy

1. **Seeds, sheet and mock-up** (Phase 1): the owner's approval of the look; the sheet checked once by Sherif or Karim.
2. **MVP = Phase 2 + US1:** "Synapse earned you" this month and since the start on the sample clinic; Karim tries it.
3. **Then US2** (the dashboard Sherif shows a doctor), **US3–US4** (funnel, flows), **US5–US6** (alerts,
   suggestions), **US7** (weekly reports), **US8** (console).
4. Each phase ends with its quickstart lines; changes go in before the next phase. The provisional owner decisions
   (8, 11, 12, 16–20) are settings, thresholds or one-line changes if the owner answers differently.
