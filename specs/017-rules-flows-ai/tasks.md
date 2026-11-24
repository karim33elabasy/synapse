---
description: "Tasks for 017 Rules, Flows, Existing-Patient Upselling and AI Conversation Scoring"
---

# Tasks: Rules, Flows, Existing-Patient Upselling and AI Conversation Scoring

**Input**: `specs/017-rules-flows-ai/` (plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md). The owner's ten decisions of 2026-11-24 are in spec.md "Decided" and are folded into the tasks below.

**Tests**: few, by the owner's instruction (constitution X as amended in 1.4.0). Only:
- the pgTAP file T013 (rules, runs, guards, AI selection and checks, isolation);
- Dart tests T014 (coach checks and cost estimate);
- the Deno test T052 (AI cleaner and result checker);
- goldens of the new shared components T011;
- the offline test T030.

**Organization**: by user story, as in plan.md's phases. Tasks are deliberately large: one task is a whole piece a
person can try. US2 comes before US1 because a flow cannot send without a template.

**Conventions for every task** (as in 016):
- **Strings.** Automation strings in `lib/core/strings/automation_strings.dart` (`AutomationStrings`, keys
  `automation.*`); the explanations of events, conditions, steps, actions and variables in
  `lib/core/strings/automation_help_strings.dart` (`AutomationHelpStrings`, keys `automation.help.*`); rating strings
  join `InboxStrings`. Add them with `python3 tool/add_strings.py <file> <Class> rows.json`, then
  `python3 tool/make_male_arabic.py --adopt` and `--check`. Gulf wording uses مراجع for patient and الطبيب for doctor.
- **Migration numbers** below are the planned order; files are named by the CLI in the order they are applied, and a
  migration that reached dev is never edited.
- **Server functions.** Security definer, empty `search_path`, revoked from public and anon (server-only ones also from
  authenticated). Patch live functions (`merge_row`, `wa_ingest`, `_wa_message`, `_wa_status`, `wa_outbound_result`,
  `temperature_of`, `growth_tick`, `growth_nightly`, `merge_contacts`, `permission_catalogue`, `role_templates`) at
  exact anchors: raise when the anchor is not found exactly once, skip when already applied. Read the live definition
  first (`pg_get_functiondef`), because 016 patched several of them more than once.
- **New tables.** The standard columns of `docs/SUPABASE.md` §4, `_stamp` trigger, RLS on with a `_select` policy on
  `my_org_ids()` for synced tables, no write policy, added to the `powersync` publication, in the same migration.
- **Sync streams.** Permission checks compare `->> 'automation.view' = 1`, never `= 'true'` (016's lesson).
- **Screens.** Only `App*` components and tokens ([contracts/ui-contract.md](contracts/ui-contract.md)); every field
  gets `help:`, every Save gets `disabledReason:`; files under 300 lines (screens) / 400 (data sources); nothing
  dental-specific in code.
- **Use cases** return `Either`; register everything in `lib/core/utils/services_locator.dart`.
- **Secrets** never leave the server. Nothing of a conversation's text or of Gemini's answer is stored.
- **`docs/SUPABASE.md`** gets its "Slice 017" section in the same task as each backend change.

## Format: `[ID] [P?] [Story] Description`

---

## Phase 1: Trials, mock-up and presets in words

**Purpose**: settle the unknowns and get the owner's approval of the look and of the preset wording before code.

- [ ] T001 Run trials T1, T3 and T4 of `quickstart.md` on the test clinic (template creation and its status notice; `pg_net` call from a cron job to a function holding `engine_secret`; 131049 / 131050 shapes). Record the exact notice and error shapes in `specs/017-rules-flows-ai/research.md` §G. **Needs from the owner:** the test clinic's app subscribed to `message_template_status_update`, `template_category_update` and `message_template_quality_update`.
- [ ] T002 [P] Run trial T2: a throwaway branch of `supabase/functions/wa-webhook/index.ts` that answers 200 and sends a text in `EdgeRuntime.waitUntil`; 20 messages from a phone; record the time to the answer in research §G and the decision (background or a call to `flow-send`). Restore the function.
- [X] T003 [P] Build the HTML mock-up `specs/017-rules-flows-ai/mockup/automation.html` (same tokens and fonts as `specs/016-inbox-leads-tags/mockup/inbox.html`): flows list; the flow editor with the "Crown after root canal" flow, branches and the coach panel (problems, cost, who would enter); the step sheet of a message; the flow screen with the funnel; the messages tab with status chips; the Inbox person pane with the rating card and the template send. Toggles for light/dark and Arabic/English. Publish for review and **stop for the owner's approval**; fold changes into `contracts/ui-contract.md`. *Done 2026-11-24: `mockup/automation.html` (flows list by kind and priority, editor with coach, rules, messages with Meta status chips, next steps, and a board with the message sheet, flow numbers, rating card, backfill dialog, Settings › Messages and the admin spend card); waiting for the owner's approval.*
- [X] T004 [P] Write `docs/presets.md` (Arabic and English): the six shipped presets of FR-045 in words: each message's text in Egyptian and Gulf Arabic and English with its category, each step and wait, the rule that starts it, its goal, the tags it uses, and the cost per person in Egypt and Saudi Arabia. **Stop for Sherif's corrections**; they become the seed JSON in T045. *Done 2026-11-24: Arabic then English, each preset with kind, priority, rule, goal, steps, tags, cost, and messages marked as drafts for Sherif to correct; waiting for his corrections.*

**Checkpoint**: trials recorded, mock-up and preset wording approved.

---

## Phase 2: Foundation (blocking)

- [X] T005 Write migration M1 `supabase/migrations/20261220100000_engine_tables.sql` per [data-model.md](data-model.md): new tables `messaging_settings`, `message_templates`, `flows`, `flow_versions`, `flow_steps`, `rules`, `engine_queue`, `engine_seen`, `engine_listeners`, `flow_runs`, `flow_sends`, `flow_tasks`, `flow_step_stats`, `rule_fires`, `spend_days`, `conversation_ratings`, `ai_usage`, `ai_settings`, `price_table`, `presets`, with checks verbatim (e.g. `flow_steps.kind in ('message','wait','branch','tag','stage','task','notify','split','goto_flow','end')`, `flow_sends.state in ('queued','claimed','sent','manual_pending','task_open','done','skipped','expired','failed','fell_back')`, `message_templates.status in ('draft','submitted','approved','rejected','paused','disabled','archived')`); the partial indexes (`flow_runs (next_at) where status in ('active','waiting')`, `flow_sends (due_at) where state = 'queued'`, `engine_queue (arrived_at) where processed_at is null`, `conversations (rating_priority desc, last_message_at desc) where needs_rating`); the unique live run `(flow_id, contact_id) where status in ('active','waiting')`. Changed tables: the new `conversations`, `messages`, `channel_identities`, `engagement_settings`, `contacts`, `channel_connections` columns (widen `messages.kind`). Seed `messaging_settings` for every clinic (and in `create_clinic`) with the owner's decided defaults (quiet 22:00–09:00, weekly 4 of which 2 marketing, spending cap USD 5 = 5,000,000 µUSD), `price_table` (research R15, marked unverified) and `ai_settings`. Permissions `automation.view`, `automation.manage` in `permission_catalogue()` and `role_templates()` (owner both, branch manager view, `synapse_team` all) with a backfill of `roles`. Apply to dev with the Supabase MCP. *Done 2026-11-24: M1 written (20 tables + `engine_calls`, `conversation_ratings_monthly`; changed tables; seeds; create_clinic, permission_catalogue and role_templates anchor patches with backfill; audit checks extended). Applied to dev 2026-11-24.*
- [X] T006 Write migration M2 `supabase/migrations/20261220100100_engine_rules.sql`, the core of the server contract: `engine_enqueue`, `engine_listeners` rebuild, the triggers on `events`, `appointments`, `contact_tags`; `engine_condition`; `engine_process_queue`; `engine_enter` (decision 3: care blocks a sales entry `care_first`; same kind → higher priority replaces, a tie keeps the earlier run and skips `lower_priority`); `engine_advance`; `engine_send_check`; `engine_render`; `engine_send_result` (message row + conversation + stats in one transaction); `engine_on_status`, `engine_on_reply`, `engine_task_outcome`, `engine_run_clinic`, `engine_claim_sends`; `save_flow_version`, `check_flow` (the blocking checks), `activate_flow`, `activate_rule`, `migrate_runs`, `engine_stop_run`, `rule_preview`, `flow_preview`, `backfill_count`; `spend_add` (estimate per paid send, Meta's price from the status notice, `platform_audit` at 80% and 100%, paid sends wait at 100%, `messaging_settings.spend_*` for the owner); the `merge_row` routes of the contract; the `merge_contacts` patch (runs, sends, ratings move; duplicate live runs end `merged`); `engine_secret_ok()`. Apply to dev. *Done 2026-11-24: M2 written (queue and triggers, conditions, entry with care/sales and priority, executor, R13 guards, render, results with spend, replies, task outcomes, coach checks, activation, versions, previews, merge_row and merge_contacts patches). `engine_on_status` and `engine_task_outcome` fire from triggers; `engine_backfill` stays in M5 (T037); `set_score`/`notify` actions in T036. Applied to dev 2026-11-24.*
- [X] T007 Write migration M3 `supabase/migrations/20261220100200_engine_jobs.sql`: patch `growth_tick()` (queue, advance, one `net.http_post` to `flow-send` when a `wa_auto` send is due, one to `ai-rate` when a clinic is past its end of day with work and budget; the decision of T001 for the call shape) and `growth_nightly()` ("every night" and birthday events, spill-over entries, `is_recent` on runs, retention of every new table per the data model, `rules.fired_30d`, `contacts.live_flows` repair, `flow_sends.variables` cleared after 30 days, the nightly spend reconciliation call to `platform-admin spend_reconcile`). Create the Vault secret `engine_secret`. Apply to dev. *Done 2026-11-24: M3 written (pg_net, Vault `engine_secret`, `growth_tick` / `growth_nightly` replaced whole with the engine; calls go to `platform_settings.engine_functions_url`, an owner step). Applied to dev 2026-11-24.*
- [X] T008 [P] Update `powersync/sync-config.yaml`: the `clinic` stream gains `messaging_settings`, `message_templates`, `flows`, `flow_versions`, `flow_steps`, `rules`, `flow_tasks` (open or done within 90 days) and `contacts.live_flows`; a new `automation` stream for `automation.view` (`= 1`) with `flow_runs WHERE is_recent` and `flow_step_stats`; the `inbox` stream gains the new `conversations` and `messages` columns (not `rating_claim_at`); the `platform` stream gains `price_table` and the presets catalogue (no `content`). List columns explicitly. **Owner step:** Validate and Deploy in the PowerSync dashboard. *Done 2026-11-24: clinic, new automation (`= 1`), inbox and platform streams updated with explicit columns. Owner step: Validate and Deploy.*
- [X] T009 [P] Local schema and connector: `lib/core/db/cols/engine_cols.dart`, `lib/core/db/tables.dart` (names, `withMetadata` for device-written tables), `lib/core/db/schema.dart` (the synced tables and local indexes: `flow_steps (version_id, sort)`, `flow_runs (contact_id)`, `flow_tasks (status, due_at)`), routes in `lib/core/sync/data/synapse_connector.dart` `_send` for the tables and columns of the `merge_row` patch; everything else of this spec refused. *Done 2026-11-24: `engine_cols.dart`, `engine_schema.dart` (spread into `schema.dart`), `tables.dart` with `withMetadata`, new columns on the changed tables, connector routes through merge_row; runs, stats, prices and presets refused as server-only.*
- [X] T010 [P] Permissions in Dart: `automation.view`, `automation.manage` in `lib/core/auth/domain/entities/permission.dart`, `permission_catalogue.dart` (group "Automation"), `lib/core/strings/permission_strings.dart`, `supabase/tests/fixtures/permission_keys.txt`. *Done 2026-11-24: enum, catalogue group `automation`, five strings, the fixture, the role editor's group key.*
- [X] T011 Shared components in `lib/core/widgets/`, each in the gallery (`lib/features/dev_gallery/presentation/sections/engine_component_sections.dart`) with golden pictures in light/dark × Arabic/English in `test/goldens/engine_components_test.dart`: `AppStepCard`, `AppConditionBuilder`, `AppCoachPanel`, `AppStepFunnel` (with its accessible table), `AppRatingCard`, `AppTemplateStatusChip` (word + icon + tone). Follow the approved mock-up of T003 exactly; add missing tokens to the design system first. *Done 2026-11-24: the six components, care/sales colour tokens (DESIGN_SYSTEM §2.2), step and state icons, `AppSizes.coachPanel`; gallery section `engine_component_sections.dart` with shared samples; 24 goldens.*
- [X] T012 [P] The catalogue and strings: `lib/features/automation/domain/catalogue/events.dart`, `conditions.dart`, `actions.dart`, `steps.dart`, `variables.dart` (each key with its group, allowed parameters and string keys for name, description, example and "when to use it"); `lib/core/strings/automation_strings.dart` and `automation_help_strings.dart` with every word of the UI contract and every explanation (about 450 rows) in English, Egyptian, Egyptian male, Gulf and Modern Standard Arabic; glossary rows for flow, rule, step, template, conversation message, fallback, quiet hours, goal, run, coach, preset, rating. *Done 2026-11-24: catalogue of 33 events, 19 condition fields (with `event_tag`), 10 step kinds, 8 actions, 11 variables; 313 help rows and 138 UI rows (with the 12 glossary terms) in English, Egyptian (male where it addresses the user), Gulf and Standard Arabic.*
- [X] T013 pgTAP `supabase/tests/017_engine.test.sql`, the five groups of the server contract (rules; runs; guards; AI; isolation), written now against M1–M3 and extended by T041 and T053. Run against dev with `tool/pgtap_wrap.py`. *Written 2026-11-24 against M1–M3: 58 checks in the five groups (group 4 only M1's AI settings until T053; "a corrected visit" waits for M5). Passes on a local copy of the schema, also through `tool/pgtap_wrap.py`; on dev 2026-11-24: 58/58.*
- [X] T014 [P] Pure Dart coach with tests: `lib/features/automation/domain/rules/flow_checks.dart` (the codes of research R13 and the coach list of the spec: method not ready without fallback, loop, malformed → block; marketing template in a care flow, no goal, no reply stop, message after the free window, variable without fallback, manual step replies elsewhere, medical flow not started by a service or diagnosis, more messages than the weekly limit → warn), `cost_estimate.dart` (price table, category, free window, monthly free service messages); tests `test/features/automation/flow_checks_test.dart` and `cost_estimate_test.dart` sharing their cases with T013's group 3 (constitution IV). *Done 2026-11-24: `flow_checks.dart` (the codes of `check_flow`), `cost_estimate.dart`, and their tests (cases shared with group 3).*

**Checkpoint**: tables, functions, jobs, sync, catalogue and components are live on dev; the pgTAP file passes.

---

## Phase 3: User Story 2 - Message templates (Priority: P1)

**Goal**: Sherif writes messages, submits templates per clinic, and sees Meta's decisions.

**Independent test**: quickstart Q2–Q3.

- [X] T015 [US2] `supabase/functions/wa-templates/index.ts`: actions `submit`, `refresh`, `delete`, `send_template` (the Inbox's closed-window send, with `engine_send_check`), `test_flow` (started in T024) per the contract; named parameters and buttons per research R1/R4; Meta names `<key>_v<version>`. Deploy. Add the actions to `docs/SUPABASE.md` "Slice 017". *Done 2026-11-24: `wa-templates` written and deployed (JWT on): submit (new template, or edit of a rejected one Meta knows; a name that already exists is adopted), refresh (one or the clinic's, paged), delete (refused `in_use`; at Meta by name and `hsm_id`), send_template (through M4's `wa_template_outbound` / `wa_template_result`: 016's checks plus approved template, marketing opt-out and hold, a value or fallback per variable; quick replies carry `msg:<id>:<choice>`), `test_flow` checks only (`no_test_number`, then 501 until T024). `send_template` needs M4 applied. Actions in `docs/SUPABASE.md` Slice 017.*
- [X] T016 [US2] Migration M4 `supabase/migrations/20261220100300_engine_ingest.sql`: patch `wa_ingest` for `message_template_status_update` (status, reason; an approved `v<n+1>` archives the `v<n>` it replaces), `template_category_update`, `message_template_quality_update`; store `reply_payload` and `context_provider_id` in `_wa_message`; store `pricing.category`, `billable` and the actual cost in `_wa_status`; return `engine_due` and call `engine_on_reply` (used by T029). Apply to dev. *Done 2026-11-24: M4 applied to dev 2026-11-24 (no drop or delete): template notices (and `waba_status_fields`), `reply_payload` / `context_provider_id`, `engine_on_reply` in its own block, Meta's pricing and actual cost through `spend_add`, 131050 marketing only, 131049 hold, `org_id` and `engine_due` in `wa_ingest`'s answer, `_engine_sendable_template` falls back to the latest approved version, the Inbox's `wa_template_outbound` / `wa_template_result`. Anchors checked against the live definitions and the whole file run in a rolled-back transaction on dev with a functional check.*
- [X] T017 [US2] Messages tab `lib/features/automation/presentation/messages/` (list and editor of the UI contract: category explanations with the clinic's country price, variables menu, buttons, fallbacks per variable, phone-sized preview in both languages, **Submit to Meta** online, rejected reason with **Edit and submit again**, versioned editing of an approved template), with its domain and data in `lib/features/automation/` (entities, repo, use cases, local datasource, `automation_remote.dart`). *Done 2026-11-24: domain (entity, rules, params, repo, use cases, failures), data (`templates_sql.dart`, `local_templates_datasource.dart`, `automation_remote.dart`, repo), Messages screen, cubit, editor sheet (form, buttons, preview in the message's language direction with example values, Save / Save as a new version / Submit to Meta / Edit and submit again, delete), route `/automation/messages` behind `engine` and `automation.view` until T021's shell; a submit waits for the PC's uploads. Help rule now covers `lib/features/automation/presentation/`.*
- [X] T018 [US2] Inbox additions in `lib/features/inbox/presentation/widgets/composer.dart` and a new `template_send_sheet.dart`: **Send a template** when the window is closed (approved templates, variables prefilled and editable) through `wa-templates send_template`; the "+" for an approved conversation message with buttons through `wa-send reply` (extend `supabase/functions/wa-send/index.ts` to send `interactive` buttons). Bubbles show template and button messages. *Done 2026-11-24: composer's **Send a template** (window closed) and "+" (conversation message with buttons), `template_send_sheet.dart` (values prefilled from the person and the clinic, editable; bubble preview), `ThreadCubit.sendTemplate` / `sendSession`, `wa-send reply` sends `interactive` buttons (deployed), bubbles show the template's name and its buttons (`AppMessageBubble.label` / `buttons`).*
- [X] T019 [P] [US2] `docs/whatsapp-setup.md` (Arabic and English): subscribe the three template fields; the template limits (250 unverified, 6,000 verified); what a rejection means and how to appeal; payment method needed for marketing. *Done 2026-11-24: step 10 in both languages (three fields, token permissions, limits 250 / 6,000 and 100 an hour, names and versions, rejection reasons and appeal, paused and disabled, payment method and the daily cap, test number).*

**Checkpoint**: Q2–Q3 pass.

---

## Phase 4: User Story 1 - Flows (Priority: P1)

**Goal**: Sherif builds a flow, tests it on his number, activates it, and watches its numbers.

**Independent test**: the story's independent test; quickstart Q6, Q16, Q17.

- [X] T020 [US1] `supabase/functions/_shared/engine_send.ts` and `supabase/functions/flow-send/index.ts` per the contract (engine secret, claim, send check, render, Meta call, result, pacing, 120 s stop). Deploy with `--no-verify-jwt`. Check on dev with a rolled-back set of due sends and the test number. *Done 2026-11-24: `_shared/engine_send.ts` (claim → `engine_render` → Meta → `engine_send_result`; guards that say wait/skip/expire/fall back routed by `_engine_dispatch`; named parameters, quick-reply payloads `run:<id>:<choice>`, interactive buttons, 20 a second per number, 110 s budget, a send handled once per call, network errors retried in 2 min) and `flow-send` (`x-engine-secret` checked with `engine_secret_ok` through the service role; `{}` or `{org_id}`; answers `{sent, skipped, waiting, failed}`). Deployed with verify_jwt off. Not yet exercised on dev with real sends: no flow or template exists there and `engine_functions_url` is not set (owner step).*
- [X] T021 [US1] Automation shell: `lib/features/automation/presentation/automation_screen.dart` with the tabs in the URL, the rail tab after Inbox for `automation.view` with the problem badge (`lib/features/shell/presentation/widgets/app_rail.dart`), routes in `lib/core/router/`, `FeatureGate` under the switch `engine`; the flows list of the UI contract. *Done 2026-11-24: `automation_screen.dart` (tabs Flows · Messages in the URL; `/automation` → `/automation/flows`), `automation_routes.dart` rewritten (gate on `automation.view`, `FeatureGate` `engine`), rail item after Inbox with the badge of flows that need attention (`FlowProblemCount`), Ctrl+Shift+A; flows list (`flows_list.dart`, `FlowsCubit`): kind, priority with the decided tip, name with the problem line, state, inside now, entered/booked/cost in 30 days, Pause/Resume, Duplicate, Archive (refused with people inside), **+ New flow**. Rules, Presets and Next steps tabs join with US3, US7, US5.*
- [X] T022 [US1] Flow editor `lib/features/automation/presentation/flows/flow_editor_screen.dart` with `widgets/` (step list with branch lanes, reorder by keyboard and drag) and `step_sheets/` (one sheet per step kind: message, wait, branch with `AppConditionBuilder`, tag, stage, task, notify, split, goto, end), the settings sheet (names, kind Care/Sales, priority 1–10 default 5, goal, reply stops, re-entry, daily cap); the flows list sorted by kind then priority, versions in the header and the **Move people to vN** mapping dialog (`migrate_runs`). Saves through `save_flow_version` routes; works offline. *Done 2026-11-24: `flow_editor_screen.dart` (+ `widgets/editor_header.dart`, `step_lanes.dart`, `editor_dialogs.dart`, `flow_settings_sheet.dart`, `step_sheets/`), the pure graph `domain/rules/flow_graph.dart` (lanes, add, move, remove; `test/features/automation/flow_graph_test.dart`), data `local_flows_datasource.dart` (a draft never published nor used by a run is edited in place, else a new version is written and `draft_version_id` set; all offline through merge_row). Coach problems from `flow_checks.dart` beside the steps (cost, who would enter and explanations stay for T040). **Move people to vN** maps the older version's steps by key (`migrate_runs`, online).*
- [X] T023 [US1] Activation, pause and stops: **Activate** runs `flow_checks.dart` locally then writes the state; a server refusal (`activation_problem`) shows as a banner and in "Needs attention"; **Pause**; **Emergency stop** with confirmation naming the flow and the people inside (writes `audit_log` with a reason); the clinic-wide stop lives in T031. *Done 2026-11-24: **Activate** saves, runs `flow_checks.dart`, lists blocking problems, asks the priority once while it is the default, then writes `state`; the server's `activation_problem` shows as a banner in the editor, a problem line in the list and the rail badge (it is a row column, not a sync issue, so it is not in the sync "Needs attention" page); **Pause** / **Resume**; **Emergency stop** asks for a reason naming the flow and the people inside, pauses it and writes `audit_log` `flow_emergency_stop` in the same local transaction.*
- [X] T024 [US1] Test mode: **Test on my number** (online) calling `wa-templates test_flow`; the test run sheet (`test_run_sheet.dart`) following the run's steps live from `flow_runs` and the messages, with "would do" lines and **Stop test**. Server side: `is_test` runs in `engine_advance` and `engine_send_check` (test numbers only, one-minute waits, no side effects, no stats). *Done 2026-11-24: `test_run_sheet.dart` (whose details: a local search; then the run followed live from `flow_runs.test_log` and the run's messages; **Stop test** → `engine_stop_test`). Server: migration `20261220100350_engine_flows.sql` (written, applied to dev 2026-11-24): `engine_test_flow` (ends an earlier live test of the flow, enters a test run of the chosen version), `engine_stop_test`, the live-run unique index split real/test so a test never blocks a real entry, a test send's conversation never linked to the real person and its Meta errors never marking the person, a test run's own button and reply counted in its branches. `wa-templates test_flow` calls it and runs the clinic's sends at once (written; **deploy after applying the migration**). One-minute waits and "would do" lines were already in `engine_advance`.*
- [X] T025 [US1] Flow screen `lib/features/automation/presentation/flows/flow_numbers_screen.dart`: key figures (money "after the flow" = payments within 120 days of entering), `AppStepFunnel` from `flow_step_stats`, skipped and expired by reason, people inside (50 per page, **Stop for this person**), A/B block. *Done 2026-11-24: `flow_numbers_screen.dart` (+ `widgets/flow_numbers_parts.dart`, `FlowNumbersCubit`): 7/30/90 days; entered, goal, booked, money after the flow, cost, saved by the free window; `AppStepFunnel` per message step (all versions joined by step key); skipped and expired by reason; A/B sides; people inside 50 a page with **Stop for this person** (reason, `engine_stop_run`, online). Money "after the flow" is written by the migration's `payments_engine` trigger: payments, deposits and refunds within 120 days of entering, on the day of entry.*
- [X] T026 [US1] Profile section "Flows" in `lib/features/patients/presentation/` (live runs with step and next time, **Stop**, ended runs of 90 days, **Enter into a flow…**; "In N flows" without `automation.view`) and timeline lines for engine messages, skips and expiries with their reason. *Done 2026-11-24: `patient_flows_section.dart` + `PatientFlowsCubit` (live runs with step and next time and **Stop**, ended runs of 90 days with their reason, **Enter into a flow…** online through `engine_enter`; without `automation.view` the chip "In N flows" from `contacts.live_flows`); timeline lines for engine messages, skipped/expired/failed sends (from the new `flow_runs.send_log`, muted) and entries into and exits from flows.*

**Checkpoint**: a flow built, tested on the number, activated, entered by hand, and its screen shows the numbers.

---

## Phase 5: User Story 4 - Methods, fallbacks and safety (Priority: P1)

**Goal**: every send is guarded; failures fall back to people; replies hand over to reception.

**Independent test**: the story's independent test; quickstart Q7–Q12.

- [X] T027 [US4] Fallback chains on the server: `engine_send_result` and `engine_send_check` move a send to `fell_back` and create the next attempt (`wa_manual` through 016's `record_manual_message` with the flow's name; `call_task` as a `flow_tasks` row); SMS and e-mail are "not ready" and fall through; R7's codes (131026, 131047, 131049 with `marketing_held_until`, 131050 marketing-only, 132xxx template marks, 190). Extend T013 group 3. *Done 2026-11-24: most of the chain was live (M2's `_engine_fallback` / `_engine_dispatch`: `fell_back` and the next attempt, `wa_manual` as 016's manual-pending row (`record_manual_message` needs a member session, so the server writes the same row), `call_task` as a `flow_tasks` row, SMS and e-mail `not_ready`). New migration `20261220100370_engine_safety.sql` (written, applied to dev 2026-11-24 (pgTAP 71/71); no drop or delete; anchors dry-run on dev in a rolled-back transaction, all five patches applied): 131047 sends the step's template instead of the expired conversation message (and a waited session send falls to the template at send time); 131049 / 131050 with no fallback left end `skipped` (`marketing_limit` / `meta_opt_out`) in `engine_send_result`, `engine_on_status` and `_engine_dispatch`; 132000–132016 mark the template and write one `platform_audit` `template_error` a day per template (`_engine_template_error`, also from status notices); a later Meta failure with no fallback ends `failed` with its log line; `messages.flow_id` / `flow_tasks.flow_id` filled from the run by a trigger, so reception's lines name the flow. Group 3 extended (3.25–3.37, plan 71); not run on dev.*
- [X] T028 [US4] Do now: new kinds in `lib/features/desk/domain/do_now.dart` and `duties.dart` (flow call, check rating; the manual send line of 016 names the flow; no spending line, by decision 2), data in `lib/features/desk/data/` from `flow_tasks`, labels in `do_now_list.dart`, the outcomes dialog writing `flow_tasks.outcome` (→ `engine_task_outcome`). Extend `test/features/desk/do_now_messages_test.dart` with one case per new kind. *Done 2026-11-24: kinds `flowCall` ("Call Ali about the crown (Crown after root canal)" + note; **Call done…** writes `flow_tasks.status/outcome/outcome_note/done_by/done_at` offline → `merge_row` → `engine_task_outcome`; **Open profile**; due, and only the task's role when it has one; needs `inbox.reply`) and `checkRating` (low-confidence AI rating not checked; **Open**; **Looks right** waits for M6's route, T049); the 016 "Send by hand" line names its flow (`messages.flow_id`); no spending kind. Data from `flow_tasks` and `conversations` in `message_duties_sql.dart`; four cases added to `do_now_messages_test.dart`; Next steps cards `att_flow_call` / `att_check_rating` in `assets/guide/flows.json` (SC-004: every Do-now kind has its card).*
- [X] T029 [US4] The instant path: in `supabase/functions/wa-webhook/index.ts`, when `wa_ingest` returns `engine_due` (M4, T016), run `engine_run_clinic(org)` and the shared sender for that clinic after the 200 (or the fallback decided in T002). Check end to end that M4 enqueues `message_received` / `replied` / `stop` only for listened keys and that `engine_on_reply` resumes a run's branch on a button payload (never a hand-over) and hands over `reply_stops` runs on free text or the `talk_to_someone` choice; any fix goes in a new migration. Redeploy. *Done 2026-11-24: `wa-webhook` (verify_jwt off, version 2, deployed with `_shared/engine_send.ts`) runs `runClinic(org)` in `EdgeRuntime.waitUntil` after the 200 when `wa_ingest` says `engine_due`; provisional pending T002 (research §G). Checked against the live definitions: `message_received` (events trigger) and `replied` (`engine_on_reply`) go through `engine_enqueue`, which writes only listened keys; `stop` was never enqueued — fixed in `20261220100370_engine_safety.sql`; button payloads `run:` resume only their run and never hand over, and now the Inbox's `msg:` buttons and any other button never hand over either; free text or `talk_to_someone` hands over `reply_stops` runs. Shared sender counts a `skipped` result.*
- [X] T030 [US4] Offline test `test/features/automation/automation_offline_test.dart`: with no connection, a flow is edited and set active locally; on reconnect the server's refusal (a step with no ready method) comes back as `activation_problem` and a "Needs attention" row; the coach showed the same problem before saving. *Done 2026-11-24: `test/features/automation/automation_offline_test.dart` (real local database, never connected): settings and an SMS-only step saved offline, the coach blocks with `method_not_ready` before activation, **Activate** is kept and queued (`ps_crud` carries `state: active`), the server's refused row (`draft`, `activation_problem`) shows as the flow's problem and in the rail's needs-attention count.*
- [X] T031 [US4] Settings › Messaging rules `lib/features/settings/presentation/messaging_rules_screen.dart`: quiet hours (22:00–09:00), weekly (4) and marketing (2) limits, spending cap read-only (changed only in the admin console), the owner-only "spent today / this month" line, test numbers, **Stop all automatic messages** (with reason, `audit_log`), Rate now limit read-only; writes `messaging_settings` through `merge_row`. Route and settings list entry. *Done 2026-11-24: `messaging_rules_screen.dart` + `widgets/messaging_rules_form.dart`, `MessagingRulesCubit`, entity/repo/use cases/datasource in `lib/features/settings/`; route `/settings/messaging-rules` (gated like Automation: `engine` switch, `automation.view`; edits with `automation.manage`), entry in Settings. Quiet hours, weekly and marketing limits, test numbers (≤ 5, E.164) written through `merge_row`; cap read-only; the "spent today / this month" line only for the owner role (`RoleKey.owner`); **Stop all automatic messages** asks a reason and writes `engine_paused` + reason (the server's trigger writes `audit_log`); Rate now limit read-only (30 a day: `ai_settings` is server-only).*
- [X] T032 [US4] Spending and limits feedback: the 80% and 100% spending alerts to the Synapse team only (`platform_audit` rows written by `spend_add`, shown in the admin console; nothing on clinic staff screens), the Inbox thread's flow chip ("In: 72-hour race · step 3" with **Stop**), and the conversation header's free-window countdown used by the race (016's `AppWindowChip`). *Done 2026-11-24: 80% / 100% alerts stay `platform_audit` rows from `spend_add` (admin console card is T044); nothing about spend on staff screens (Desk has no spend kind, the Inbox shows no cost; the only clinic line is the owner's in Settings › Messaging rules). Inbox thread header: `PersonFlowChips` ("In: 72-hour race · step 3" with **Stop**, a reason, online; "In N flows" without `automation.view`) through `InboxFactory.flows`; the free-window countdown is 016's `AppWindowChip` already in the header.*

**Checkpoint**: Q7–Q12 pass. **MVP**: Phases 2–5 already let Sherif run the 72-hour race and reminders on a real clinic.

---

## Phase 6: User Story 3 - Rules (Priority: P1)

**Goal**: events put the right people into the right flows.

**Independent test**: the story's independent test.

- [ ] T033 [US3] Rules tab `lib/features/automation/presentation/rules/` (list and editor of the UI contract: event picker grouped with explanations, item picker for treatment events, condition builder, up to five actions, priority, state) with domain and data; saves through `merge_row`; activation through `activate_rule`.
- [ ] T034 [US3] Preview counts: **How many would this affect?** and the coach's "who would enter" through `rule_preview` / `flow_preview` (online; offline "needs the internet"); the server functions count now, the last 30 days, WhatsApp states and permission.
- [ ] T035 [US3] Time events and manual entry: "every night" and "birthday" events in `growth_nightly` for clinics with listeners, spill-over by the daily entry cap; **Enter into a flow…** from the profile and from a patients-list selection (`engine_enter` by a member, reason required for more than 20 people).
- [ ] T036 [US3] Rule actions in SQL completed and checked: tag with a life span (016's `tag_contact` with `added_by_kind = 'function'`), enter/leave flow, set score (a hand-style rating with source `manual` and the rule's name), journey open/move (016's `opportunities`), task, notify (bell row for a role or member). Extend T013 group 1.

**Checkpoint**: a lead from an ad enters the race by a rule; a rule's preview matches what happens.

---

## Phase 7: User Story 5 - Existing patients and upselling (Priority: P1)

**Goal**: what the doctor records leads to the next step; Sherif sees what has none.

**Independent test**: quickstart Q13–Q15.

- [ ] T037 [US5] Migration M5 `supabase/migrations/20261220100400_engine_station4.sql`: the `visit_items` trigger raising `service_recorded` / `diagnosis_recorded` with item, department, site, doctor and visit, deduplicated through `engine_seen`; the run's subject (visit, item, site) for message variables ({service_name}, {doctor_name}); `engine_backfill(rule_id, days)`. Apply to dev; extend T013 group 1 with "a corrected visit does not fire twice".
- [ ] T038 [US5] Next steps report `lib/features/automation/presentation/next_steps/` and `lib/features/automation/data/next_steps_sql.dart`: the local query of research R19 (period 30/90/180 days), table with **Link to a flow** opening the rule editor prefilled; measure 50,000 visits under 1 s with the gallery's sample-data tool and record it in research §G.
- [ ] T039 [US5] Activation dialog for service and diagnosis rules: "N patients had this in the last [30/60/90] days — add them?" (period selectable, count from `backfill_count` shown first, default **No**) with `engine_backfill`; the journey action on service rules ("Crown" journey at stage `plan` with the item as subject); the coach's check that care flows start from a service or diagnosis event.

**Checkpoint**: Q13–Q15 pass.

---

## Phase 8: User Story 6 - The coach (Priority: P2)

**Goal**: every flow explains itself, is checked, and has a cost.

**Independent test**: the story's independent test.

- [ ] T040 [US6] `AppCoachPanel` wired in the flow editor: problems from `flow_checks.dart` with **Show** and one-click fixes, cost from `cost_estimate.dart` with the price table date, who would enter (T034), explanations of the selected step from the catalogue (T012); the coach sheet below 1280.
- [ ] T041 [US6] Server parity: `check_flow` returns the same codes as `flow_checks.dart` for the shared cases; extend T013 group 3; suggestions from the numbers (A/B winner after 50 per side, drop-off ≥ 40%, read ≥ 80% with almost no replies) computed from `flow_step_stats` on the device and shown in the coach and the flow screen.

**Checkpoint**: three warnings and a cost on the bad reminder flow; they change when the template changes.

---

## Phase 9: User Story 7 - Presets (Priority: P2)

**Goal**: flows travel between clinics in one action.

**Independent test**: quickstart Q4 and the story's independent test.

- [ ] T042 [US7] Migration M7 `supabase/migrations/20261220100600_engine_platform.sql`: `preset_save`, `preset_apply` (new ids, tags reused by key, templates `draft`, flows `paused`, rules `draft`, departments matched by `department_hint`), price table and AI settings functions for the console. `platform-admin` actions of the contract. Apply and deploy.
- [ ] T043 [US7] Presets tab `lib/features/automation/presentation/presets/` (Synapse team only: cards, "what will be created", **Apply to this clinic**) and **Save as preset** on a flow's menu.
- [ ] T044 [US7] Admin console `admin/index.html`: Presets list and archive; Prices table; Engine card (due sends, queue, last tick, failures, global `engine` and `ai` switches); Spend card (per clinic today vs cap, month total, 80%/100% alerts, last reconciliation difference; the cap edited here only through `spend_set_cap`). `platform-admin` actions `spend_list`, `spend_set_cap`, `spend_reconcile`.
- [ ] T045 [US7] The six presets as `supabase/seed/presets/*.json` from Sherif's corrected `docs/presets.md` (T004): 72-hour race (instant answer with service buttons, routing by button, content for others, last chance near the window's end, utility reminders after booking), appointment reminders, 6-month recall, crown after root canal, post-procedure instructions, no-show follow-up; loaded by a seed script through `preset_save` from a JSON blueprint.

**Checkpoint**: Q4 passes; a preset applied to a second clinic is ready after template submission.

---

## Phase 10: User Story 8 - AI scoring and the final temperature (Priority: P2)

**Goal**: every conversation that needs it gets an intent score inside the quota, and the temperature joins it.

**Independent test**: quickstart Q18–Q19; trial T5 first.

- [ ] T046 [US8] Run trial T5 (needs Karim's conversations and Sherif's hand grades): one by one and batches of 10 on `gemini-3.1-flash-lite`; record agreement, batch consistency, tokens per conversation and our project's free limits from AI Studio in research §G. Set `ai_settings` from the result.
- [ ] T047 [US8] Migration M6 `supabase/migrations/20261220100500_engine_ai.sql`: `ai_mark` called from `_wa_message`, `wa_outbound_result` and `engine_send_result` (the rating selection of the data model, including "messages from one side only" → automatic lowest); `ai_claim_batch` (cleaned text of R24 and the clinic's service list), `ai_save_rating`, `set_rating_by_hand`, `engine_rate_now`, `ai_usage_add`, `ai_key()`; `temperature_of` with intent (R30) and `score_changed` events. Apply to dev.
- [ ] T048 [US8] `supabase/functions/_shared/ai_batch.ts` (prompt, JSON schema with enums, cleaner, result checker, split on bad JSON) and `supabase/functions/ai-rate/index.ts` (cron and `rate_now` entries, pacing, budget per day and per clinic, 429 → pause and alert). Gemini key into Vault from the console (`ai_set_key`). Deploy.
- [ ] T049 [US8] Rating card and Rate now in the Inbox person pane (`lib/features/inbox/presentation/widgets/rating_card.dart`), the change dialog (`set_rating_by_hand` route), the header's two-part reason line, the "Not rated yet" state; the "Check this rating" Do-now kind (T028) for low confidence.
- [ ] T050 [US8] Settings › Temperature (`lib/features/tags/presentation/temperature_settings_screen.dart`): weight of the AI rating (default 50) and the Ready (70) / Interested (40) minimums with live counts (the new display names are already in the translations since 2026-11-24); computed tags of the data model (`ai_*`, `in_any_flow`, `in_sales_flow`, `service_no_next_step`) in `lib/features/tags/domain/computed_tags.dart`, usable in filters and rule conditions.
- [ ] T051 [US8] Admin console AI card: model, budgets, batch, pace, key (write-only), usage per clinic per day, the free-tier data note.
- [ ] T052 [P] [US8] Deno test `supabase/functions/_shared/ai_batch_test.ts`: names, phones (Arabic and Western digits), links and media replaced; messages cut; a result with an unknown id, a value outside a list or a score of 101 refused; a missing result returned to the queue.
- [ ] T053 [US8] Extend T013 group 4 (selection, exclusions, claim lock, result checks in SQL, hand rating holds, temperature weights, low confidence ignored). Turn `intent_weight` to 50 on the test clinic only after T046 passes.

**Checkpoint**: Q18–Q19 pass.

---

## Phase 11: Polish

- [ ] T054 Supabase advisors (security and performance) on dev; fix every new warning (FK indexes on the new tables, search paths); check that no server-only engine or AI function is callable by `authenticated`.
- [ ] T055 Help rule: add the new screens and sheets to `tool/help_rule.dart`; every field has `help:`; every event, condition, step and action shows its explanation.
- [ ] T056 Docs: `docs/SUPABASE.md` "Slice 017" complete (tables, functions, jobs, the three functions, Vault secrets, streams, owner steps), `docs/glossary.md`, `docs/growth-engine-plan.md` "As built" for stations 3–5, `docs/backlog.md` (SMS and e-mail senders, template media headers from R2, reports of spec 018, Marketing Messages API, paid Gemini).
- [ ] T057 Final gate: `dart format --set-exit-if-changed lib test`, `flutter analyze` with no errors or warnings, `dart run tool/check_ui_rules.dart`, the few tests of this spec, `deno test supabase/functions/_shared/`, the pgTAP file; then the quickstart walk Q1–Q21 with Sherif on the test clinic and a feedback round recorded in `specs/017-rules-flows-ai/feedback.md` before spec 018 starts.

---

## Dependencies

- **Phase 1** first: T003's approval gates every screen task (T011, T017 onward); T004 gates T045; T001 gates T015–T016; T002 gates T029.
- **Phase 2** blocks all stories. Inside it: T005 → T006 → T007; T008–T012 and T014 in parallel after T005; T013 after T006–T007.
- **US2 (Phase 3)** before US1: a flow cannot send without an approved template.
- **US1** before US4 (guards act on runs and sends) and US3 (rules enter flows).
- **US3** before US5 (station 4 is rules on treatment events).
- **US6** after US1 and US3 (it checks flows and uses previews).
- **US7** after US1–US5 (presets carry all of them).
- **US8** needs only Phase 2, US1's `engine_send_result` hook and T046; it can run beside US5–US7.

## Parallel examples

- Phase 2: T008 (sync), T009 (local schema), T010 (permissions), T012 (catalogue and strings), T014 (coach) together once T005 is applied.
- Phase 3: T019 (guide) beside T015–T018.
- After US4: US5 (T037–T039) beside US8 (T046–T053).

## Implementation strategy

1. **Trials, mock-up, preset wording** (Phase 1): two or three days, mostly waiting for Meta, the owner and Sherif.
2. **MVP = Phase 2 + US2 + US1 + US4:** templates approved, the 72-hour race and reminders running on the test clinic
   with every guard. Sherif tries it and gives feedback (station 3's deliverable).
3. **Then US3 → US5** (rules, existing patients: station 4's deliverable), **US6 and US7** (coach, presets).
4. **US8** once T5 passes (station 5's deliverable).
5. Each phase ends with Sherif trying its quickstart lines; changes go in before the next phase.
