# Implementation Plan: Rules, Flows, Existing-Patient Upselling and AI Conversation Scoring

**Branch**: `017-rules-flows-ai` (work on `claude/magical-bohr-1puzrr`) | **Date**: 2026-11-24 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/017-rules-flows-ai/spec.md`, the approved `docs/growth-engine-plan.md`
(stations 3, 4 and 5 of §17), the as-built record of spec 016 (`docs/SUPABASE.md` "Slice 016"), and the owner's
standing notes: few, large specs; few tests; the default is to send, "do not message" and "stop" always win; an
advanced, premium UI.

## Summary

Part 2 of the growth engine. Sherif writes messages (templates submitted to Meta per clinic, and conversation
messages for open windows), builds flows of steps, and writes rules that put people into flows when something
happens: a lead writes, a booking, a no-show, a service or diagnosis recorded at a visit, a score changes, every
night. A server executor runs every flow for every clinic, sends through each clinic's WhatsApp with fallbacks to
manual sending and call tasks, and keeps the guards (do not message, stop, quiet hours, weekly and marketing limits,
24-hour lateness, spending cap, test mode). The coach checks each flow and estimates its cost; presets carry flows
between clinics. Existing patients get their next step from what the doctor recorded, and a report shows services
with no next step. At the end of each clinic's day, conversations are scored by Gemini in batches inside a quota,
and the temperature joins intent with engagement.

**Owner's decisions (2026-11-24)** are in spec.md "Decided": quiet hours 22:00–09:00 and 4 automatic messages a week
per number (2 marketing); a USD 5 daily spending cap per clinic set by the Synapse team, with spend tracked per
message (estimate, then Meta's price), alerts at 80% and 100% to the Synapse team only, a nightly reconciliation, and
the owner seeing spend only in Settings › Messages; flows are care or sales with priority 1–10 (care beats sales,
higher priority replaces, a tie keeps the first run); only free text or "talk to someone" hands over; test mode shows
side effects as "would do"; temperature 50/50 with the new names Ready / Interested / Quiet / Not interested / Can't
reach / New; owner and Synapse team edit automation, branch manager views; money "after the flow" within 120 days;
backfill asks with a 30/60/90-day count, default No.

**How it is built.**
- **The engine is SQL** inside Postgres (rules, runs, guards), driven by 016's every-minute `growth_tick`. It calls an
  Edge Function only when something must leave: `flow-send` for WhatsApp, `ai-rate` for Gemini.
- **Instant answers** (the 72-hour race) run inside `wa-webhook` after it has answered Meta, with the same code.
- **Screens** edit flows, rules and templates in the local database (offline); activation is checked by the server
  when it arrives. Submitting a template, testing on a number and Rate now need the internet.
- **Station 4 needs no change on the PCs**: a trigger on `visit_items` raises service and diagnosis events.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50 (Windows first, tablet layout kept); Postgres 15 and TypeScript on
Deno (Supabase Edge Functions)

**Primary Dependencies**: existing only (flutter_bloc, get_it, dartz, easy_localization, go_router, PowerSync,
supabase_flutter, url_launcher). No new package. Gemini is called over HTTPS from Deno with `fetch` (no SDK).

**Storage**: Postgres (Supabase) with Vault (clinic tokens from 016; `engine_secret`, `gemini_api_key`); SQLite through
PowerSync. New tables and columns in [data-model.md](data-model.md).

**Testing**: few, by the owner's instruction: one pgTAP file (five groups, [contracts/server-contract.md](contracts/server-contract.md));
Dart unit tests for the coach's checks and the cost estimate; one Deno test for the AI cleaner and result checker;
goldens of the six new shared components; one offline test (edit a flow offline, activation checked on arrival).
`dart format`, `flutter analyze`, the UI rule check.

**Target Platform**: Windows 10/11 desktop; Android tablet layout kept working

**Project Type**: offline-first desktop app with a Supabase backend

**Performance Goals**: first automatic answer to an ad lead within 10 s; scheduled sends within 2 min of their time;
a service recorded starts its flow within 2 min of reaching the server; the tick under 5 s for 10 clinics; the coach's
checks under 100 ms locally; the "next steps" report under 1 s for 50,000 visits

**Constraints**: free plans (500,000 function calls a month — the engine targets under 50,000; 500 MB database;
PowerSync 2 GB); the Gemini free quota; secrets on the server only; every growing table with a life rule; nothing
dental-only; Arabic (three forms) and English

**Scale/Scope**: 20 new tables (with `spend_days`), 7 changed; 7 migrations; 3 new Edge Functions and changes to 3; 1 new feature folder
(`automation`) and additions to `inbox`, `patients`, `desk`, `settings`, `tags`; 6 new shared components; about 450
strings (with the step, event and condition explanations); 6 shipped presets; target 10 clinics

## Constitution Check

| Principle | Check | Status |
|---|---|---|
| I. Runnable vertical slices | Eight stories, each ends in something Sherif uses on the test clinic; tasks grouped by story | Pass |
| II. Offline-first | Flows, rules, templates, tasks, the report and the rating card read and write locally. Online-only: submitting a template, test on my number, Rate now, "how many would this affect" (all call Meta, Google or a heavy count) — the sending exception and the heavy-report exception | Pass |
| III. Money is append-only | No money written. "Money after the flow" (120 days) reads payments | n/a |
| IV. The database is the authority | Guards, rules and activation checks in SQL; the Dart coach is a copy for instant feedback sharing the test cases; RLS on every table; permissions rechecked in every function | Pass |
| V. Nothing is lost | Every rule fire, send, skip with its reason, run end and rating kept with a life rule; emergency stops logged in `audit_log` | Pass |
| VI. Reception UX contract | Reception gains only "Do now" lines and the rating card; Sherif's screens explain every term | Pass |
| VII. Arabic and English | All strings and every explanation through `add_strings` and `make_male_arabic` | Pass |
| VIII. Feature-first clean architecture | `lib/features/automation`; coach checks and cost estimate are pure domain files | Pass |
| IX. Generic core | Events and rules speak of services, diagnoses and departments; the AI service list is the clinic's catalogue; dental flows are presets | Pass |
| X. Tests are part of the slice | The amended rule for the growth engine: the flow engine and its sending guards are tested; little else | Pass (1.4.0) |
| XI. Scope discipline | Reports beyond the flow screen, ads, forms, SMS and e-mail sending, treatment plans: later specs; listed in `docs/backlog.md` | Pass |
| XII. Phase 2 guard rails | Default send; do-not-message and stop checked at queue and at send; statuses forward only; engine on the server; late messages skipped (24 h) | Pass |
| XIII. Premium design | [contracts/ui-contract.md](contracts/ui-contract.md); components in the gallery first; mock-up approved before code | Pass |

Re-checked after design: still passing.

## Project Structure

### Documentation (this feature)

```text
specs/017-rules-flows-ai/
├── spec.md, plan.md, research.md (A–G, R1–R32), data-model.md, quickstart.md (T1–T5, Q1–Q21)
├── contracts/server-contract.md, contracts/ui-contract.md
├── checklists/requirements.md
└── mockup/automation.html          # made in Phase 1
docs/presets.md                     # the shipped presets in words (Sherif's reference)
```

### Source Code

```text
supabase/migrations/2026122010xxxx_engine_tables.sql      # M1
supabase/migrations/2026122010xxxx_engine_rules.sql       # M2
supabase/migrations/2026122010xxxx_engine_jobs.sql        # M3
supabase/migrations/2026122010xxxx_engine_ingest.sql      # M4
supabase/migrations/2026122010xxxx_engine_station4.sql    # M5
supabase/migrations/2026122010xxxx_engine_ai.sql          # M6
supabase/migrations/2026122010xxxx_engine_platform.sql    # M7
supabase/functions/_shared/engine_send.ts                 # used by flow-send and wa-webhook
supabase/functions/_shared/ai_batch.ts (+ ai_batch_test.ts)
supabase/functions/flow-send/index.ts
supabase/functions/wa-templates/index.ts
supabase/functions/ai-rate/index.ts
supabase/functions/wa-webhook/index.ts                    # background instant run
supabase/functions/wa-send/index.ts                       # interactive buttons
supabase/functions/platform-admin/index.ts                # presets, prices, AI, engine status
supabase/tests/017_engine.test.sql
supabase/seed/presets/*.json                              # the six shipped presets
powersync/sync-config.yaml                                # automation stream; clinic and platform additions
admin/index.html                                          # engine, prices, AI, presets

lib/core/db/cols/engine_cols.dart, tables.dart, schema.dart
lib/core/sync/data/synapse_connector.dart                 # routes for the new tables
lib/core/auth/domain/entities/permission.dart, permission_catalogue.dart   # automation.view, automation.manage
lib/core/widgets/                                         # AppStepCard, AppConditionBuilder, AppCoachPanel,
                                                          # AppStepFunnel, AppRatingCard, AppTemplateStatusChip

lib/features/automation/
├── domain/ (entities: flow, flow_version, step, rule, template, run, step_stats, preset, messaging_settings;
│            catalogue/: events.dart, conditions.dart, actions.dart, variables.dart (keys + explanations);
│            rules/: flow_checks.dart (the coach), cost_estimate.dart, condition_eval.dart (preview only);
│            automation_repo.dart, usecases)
├── data/ (local_automation_datasource.dart, automation_remote.dart (wa-templates, rule_preview, platform-admin
│          presets), next_steps_sql.dart, automation_repo_impl.dart)
└── presentation/ (automation_screen.dart; flows/ (list, editor, step_sheets/, settings_sheet, test_run_sheet,
                   numbers_screen); rules/; messages/; presets/; next_steps/; manager/ (cubits))

lib/features/inbox/...        # template send, conversation-message buttons, rating card, flow chip
lib/features/patients/...     # profile "Flows" section, timeline lines for sends and skips
lib/features/desk/...         # flow call, check rating, spending cap kinds
lib/features/settings/...     # Messaging rules screen
lib/features/tags/...         # temperature weights; new computed tags
lib/features/shell/...        # Automation rail tab, FeatureGate "engine"
lib/core/router/app_routes.dart, app_router.dart

test/features/automation/ (flow_checks_test.dart, cost_estimate_test.dart, automation_offline_test.dart)
test/goldens/ (engine_components_test.dart)
```

**Structure decision.** One new feature folder, `automation`, owns flows, rules, templates, presets and the next-steps
report. The engine itself lives in SQL so that it has one implementation on the server; the Dart side holds only the
coach (checks, cost, explanations) for instant feedback, sharing its cases with the pgTAP file (constitution IV).
Rating screens extend `inbox`; temperature weights extend `tags`.

## Phases (for /speckit-tasks)

1. **Trials, mock-up, presets in words.** T1–T5 of the quickstart; the HTML mock-up of the flow editor, coach, flow
   screen and rating card for the owner's approval; `docs/presets.md` for Sherif to correct the wording of the six
   presets.
2. **Foundation.** M1, M2 (core), M3 applied; permissions; local schema and routes; the six components in the gallery;
   strings and the catalogue of events, conditions, steps and variables with explanations.
3. **US2 (P1): Messages and templates.** M4; the messages tab, `wa-templates`, template notices in `wa_ingest`, template
   send in the Inbox, the setup guide addition.
4. **US1 (P1): Flows.** Flow list and editor, versions, `flow-send`, executor, test mode, emergency stops, flow screen
   basics, the profile section.
5. **US4 (P1): Methods, fallbacks and guards.** Fallback chains, call tasks and manual sends in Do now, the guards,
   Messaging rules settings, the instant path in `wa-webhook`, reply handling.
6. **US3 (P1): Rules.** Rules tab, the queue and evaluation, preview counts, nightly and birthday events.
7. **US5 (P1): Existing patients.** M5, the next-steps report, backfill on activation, journeys from rules.
8. **US6 (P2): The coach.** Checks, cost, who would enter, suggestions; activation on the server.
9. **US7 (P2): Presets.** M7, the six presets, save and apply.
10. **US8 (P2): AI scoring.** M6, `ai-rate`, Rate now, the rating card, check-rating line, temperature weights; the
    accuracy trial gates the weight.
11. **Polish.** pgTAP and advisors; docs (SUPABASE.md "Slice 017", whatsapp-setup template fields, glossary, growth
    plan "as built", backlog); help rule; Sherif's walk Q1–Q21; feedback round before spec 018.

## Complexity Tracking

| Exception | Why needed | Simpler alternative rejected because |
|---|---|---|
| JSON columns for conditions, actions and template buttons | Trees of conditions and lists of buttons vary per row and are only read by one function | Rows per condition would need recursive joins for nothing that is ever filtered; plan §16 forbids JSON only for what we filter by |
| Work after the HTTP answer in `wa-webhook` | The 72-hour race must answer in seconds | A 10-second cron costs up to 260,000 calls a month; a separate call per message doubles calls |
| Activation checked on the server after an offline save | Constitution II forbids an online-only edit, IV makes the server the authority | Blocking activation offline would stop Sherif working at a clinic with poor internet |
| Four online-only actions (submit template, test, Rate now, preview counts) | They call Meta or Google, or count across all people | Queuing them offline would hide their results and costs |
| Fewer tests than principle X's Phase 1 rule | The owner's instruction | n/a (amendment 1.4.0) |
