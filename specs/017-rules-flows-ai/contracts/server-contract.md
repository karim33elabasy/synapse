# Server Contract: 017

Migrations are numbered `2026122010xxxx`. Existing functions are patched at exact anchors (raise when the anchor is
not found exactly once; skip when already applied), as the rules of `docs/SUPABASE.md` require. All functions are
`security definer`, `search_path = ''`, revoked from `public` and `anon`; server-only ones also from `authenticated`.

## Migrations

| # | File | What |
|---|---|---|
| M1 | `…_engine_tables.sql` | The tables and columns of [data-model.md](../data-model.md) (with `spend_days`), indexes, RLS, the `powersync` publication, seeds (`messaging_settings` per clinic with the decided defaults: quiet 22:00–09:00, 4/2 a week, USD 5 a day; `price_table`; `ai_settings`), permissions `automation.view` / `automation.manage` in `permission_catalogue()` and `role_templates()` with a backfill |
| M2 | `…_engine_rules.sql` | Saving and checking (`save_flow_version`, `check_flow`, `activate_flow`, rules and templates through `merge_row`), the queue writers and triggers, rule evaluation, the run executor, the sending checks and results |
| M3 | `…_engine_jobs.sql` | `growth_tick()` and `growth_nightly()` extended; the `flow-send` and `ai-rate` calls through `pg_net` with the engine secret |
| M4 | `…_engine_ingest.sql` | The `wa_ingest` patch: template notices, button payloads, context ids, actual pricing, reply handling, `engine_due` |
| M5 | `…_engine_station4.sql` | The `visit_items` trigger and `engine_seen`, `engine_backfill` |
| M6 | `…_engine_ai.sql` | Rating selection, claim and save functions; `temperature_of` with intent; `ai_usage` |
| M7 | `…_engine_platform.sql` | Presets (`preset_save`, `preset_apply`), price table and AI settings for the admin console |

File numbers follow the order in which the migrations are applied (named by the CLI when written), so a later story
that is built earlier gets the earlier number; a migration that reached dev is never edited (fix forward).

## Edge Functions

### `flow-send` (new; called by `growth_tick` through `pg_net`, and by `wa-webhook` in the background)

- Auth: header `x-engine-secret` equal to the Vault secret `engine_secret` (read by `engine_secret_ok()`); no user
  session. `--no-verify-jwt`.
- Body: `{}` (all clinics) or `{ "org_id": … }` (the instant path).
- Loop until no work or 120 s:
  1. `engine_claim_sends(p_org, p_limit 200)` → due `wa_auto` sends, oldest first, marked `claimed`;
  2. per send: `engine_send_check(send_id, 'send')`; a wait moves `due_at`, a skip ends it;
  3. build the Meta payload (template with named parameters, or interactive buttons for a conversation message inside
     the window) from `engine_render(send_id)`; token from `wa_token_for`;
  4. `POST /<phone_number_id>/messages`; at most 20 a second per number;
  5. `engine_send_result(send_id, provider_id, error_code, pricing)`: inserts the `messages` row (direction `out`,
     `sent_via 'api'`, `template_id`, `run_id`, `send_id`) and updates the conversation like 016's
     `wa_outbound_result` **in one transaction**, so a status notice that arrives next finds the row; stores the
     estimated cost of a paid send and adds it to `spend_days` (R13a); on an error code applies R7 (fallback, hold,
     mark template, mark connection).
- Answers `{ sent, skipped, waiting, failed }`. Errors are codes only.

### `wa-templates` (new; called by the app with the member's session)

| Action | Body | Does |
|---|---|---|
| `submit` | `template_id` | `automation.manage` (or Synapse team); the template is a `template` in `draft`/`rejected`; builds Meta's body (R1), `POST /<WABA>/message_templates`; stores `meta_template_id`, `status = submitted` |
| `refresh` | `template_id` or `org_id` | GET status, category and quality from Meta for one or all of a clinic's templates; marks `waba_status_fields` |
| `delete` | `template_id` | Draft only locally; a submitted one is deleted at Meta by name |
| `send_template` | `conversation_id`, `client_id`, `template_id`, `values` | `inbox.reply`: the Inbox's template send when the window is closed (FR-023). Same checks as 016's `reply` plus `engine_send_check` |
| `test_flow` | `flow_id`, `version_id`, `contact_id` | `automation.manage`: starts a test run (R16); needs at least one test number; tags, stages, tasks and scores come back as "would do" lines, never applied |

Errors: `not_allowed`, `not_connected`, `no_test_number`, `meta_<code>`, `invalid_input`.

### `ai-rate` (new)

- From `growth_tick` (engine secret): rates waiting conversations of every clinic past its end of day.
- From the app (session): `{ "action": "rate_now", "conversation_id" | "org_id" }` — any member with `inbox.view`;
  `engine_rate_now(org, conversation)` checks the clinic's daily limit, raises priority to 3, then the function runs
  that clinic's queue at once and answers when done (or 202 with "still running").
- Loop until no work, budget or 120 s:
  1. `ai_claim_batch(p_org)` → up to `batch_size` conversations of one clinic (priority, then latest) with the
     cleaned text (R24) and the clinic's service list, claimed for 5 minutes;
  2. one `generateContent` call (R23) paced at `rpm`;
  3. validate (R26); `ai_save_rating(conversation_id, upto_at, result jsonb, model)` per good result; failures go back;
  4. `ai_usage_add(org, requests, conversations, tokens_in, tokens_out, errors)`.
- Key from Vault (`ai_key()`, service role only). 429 → `ai_settings.paused_until` = next midnight Pacific; alert.

### `wa-webhook` (existing; changed)

- After answering 200 for a stored message, when `wa_ingest` returns `engine_due = true`, run in the background:
  `engine_run_clinic(org)` then `flow-send` logic for that clinic (shared code `supabase/functions/_shared/engine_send.ts`).
- Notices with `field` `message_template_status_update`, `template_category_update`,
  `message_template_quality_update` go to `wa_ingest` like the others.

### `wa-send` (existing; unchanged contract)

`reply` now also sends interactive buttons when the composer adds them (an approved `session` message); uses
`engine_send_check(… 'send')` for "do not message" (as before).

### `platform-admin` (existing; new actions)

| Action | Does |
|---|---|
| `preset_list`, `preset_get`, `preset_save` (from a clinic flow, with what it uses), `preset_apply` (`org_id`, `preset_id`), `preset_archive` | Presets library (Synapse team) |
| `price_list`, `price_set` | Price table rows |
| `ai_get`, `ai_set` (model, budgets, batch, pace), `ai_set_key` (to Vault), `ai_usage` (per clinic per day) | AI settings |
| `engine_status` | Due sends, queue length, last tick, failures today |
| `spend_list` | Per clinic: spent today against the cap, the month's total, the 80% / 100% alerts, the last reconciliation difference (`spend_days`) |
| `spend_set_cap` | `org_id`, `usd`: the only way to change `messaging_settings.daily_spend_cap_usd_micro` (Synapse team; `platform_audit`) |
| `spend_reconcile` | Called by `growth_nightly` with the engine secret: for each connected clinic, Meta's pricing analytics of its WhatsApp account for the previous day → `spend_days.meta_usd_micro`, `diff_usd_micro`, `reconciled_at` |

`team-enter` unchanged. The app's "Presets" screen calls `preset_list` / `preset_apply` through `platform-admin` for
Synapse team members only (the hidden member's session plus the admin check).

## Database functions

| Function | Called by | Does |
|---|---|---|
| `engine_enqueue(org, contact, key, ref, data, occurred_at, depth, rule)` | triggers, writers | Inserts into `engine_queue` only when `engine_listeners` has the key for the clinic |
| triggers `events_engine`, `visit_items_engine`, `contact_tags_engine`, `appointments_engine` | inserts / state changes | Map rows to engine events (`appointment_booked`, `appointment_cancelled`, `no_show`, `patient_arrived`, `payment_received`, `service_recorded`, `diagnosis_recorded`, `tag_added`, `tag_removed`…); `visit_items_engine` dedupes through `engine_seen` |
| `engine_process_queue(p_limit 500)` | tick | For each queued event: goals first (end runs whose goal matches), then waits on events (`until_event` steps), then rules by priority; conditions by `engine_condition(contact, tree, event)`; actions; depth and self-trigger guards; writes `rule_fires` |
| `engine_enter(flow, contact, by, ref, subject, is_test)` | rule action, member (`automation.manage` or `inbox.reply` for "enter by hand"), backfill | Re-entry, daily cap (overflow waits for the next night), kind and priority (decision 3: a live care run blocks a sales entry → skipped `care_first`; same kind → higher priority replaces the other run (`replaced`), a tie keeps the earlier run and the entry is skipped `lower_priority`), live-run uniqueness; creates the run at the first step |
| `engine_advance(p_limit 1000)` | tick, `engine_run_clinic` | Runs due control steps; makes `flow_sends` for message steps with `engine_send_check(…,'queue')`; makes `flow_tasks`; manual sends through 016's `record_manual_message` |
| `engine_send_check(send_id, phase)` | advance, `flow-send` | R13 of [research.md](../research.md) |
| `engine_render(send_id)` | `flow-send` | Template name, language, parameter values with fallbacks; or the conversation message and buttons |
| `engine_send_result(send_id, provider_id, error, pricing)` | `flow-send` | Message row + conversation + stats in one transaction; R7 |
| `engine_on_status(message_id)` | `wa_ingest` (patched) | Delivered, read, failed of an engine message → the run's waits and the stats |
| `engine_on_reply(conversation_id, message_id)` | `wa_ingest` (patched) | Button payload `run:<id>:<choice>` resumes that run's branch and never stops it; free text, or the choice `talk_to_someone`, stops `reply_stops` runs not waiting for that reply (`handed_over`) (decision 4) |
| `engine_task_outcome(task_id, outcome, note)` | `merge_row` route for `flow_tasks` | Ends the task, writes `events` `task_outcome`, resumes the run |
| `engine_run_clinic(org)` | `wa-webhook` background | `engine_process_queue` and `engine_advance` for one clinic |
| `engine_claim_sends(org, limit)` | `flow-send` | `for update skip locked` on due `wa_auto` sends |
| `check_flow(version_id)` | device (local copy), `activate_flow` | Returns the coach's problems: code, step, severity (`block`, `warn`) |
| `activate_flow(flow_id)` | `merge_row` route (state → active) | Runs blocking checks; on failure keeps the flow inactive, sets `activation_problem`, raises a "Needs attention" row |
| `save_flow_version(flow_id, steps jsonb)` | `merge_row` route | Validates and writes a draft version and its steps; refuses changes to a version a run uses |
| `migrate_runs(flow_id, from_version, to_version, map jsonb)` | device (`automation.manage`) | Moves waiting runs by step key |
| `engine_stop_run(run_id, reason)` | device | `automation.manage` or `patients.edit` |
| `engine_backfill(rule_id, days)` | member (`automation.manage`); the device's answer `rules.backfill_days`, replayed by the trigger `rules_engine_state_backfill` once `activate_rule` accepts the rule | Re-enqueues the rule's service or diagnosis events from the last 30, 60 or 90 days (one per person, `data.backfill` and `data.only_rule`: only that rule acts, no goal, no resumed wait; people the rule already acted on are left out); only when the member answered Yes in the activation dialog (default No) |
| `backfill_count(rule_id, days)` | device online, the activation dialog | How many patients had the rule's service or diagnosis in the last 30/60/90 days (shown before the answer) |
| `rule_preview(rule_id)` / `flow_preview(flow_id)` | device online, coach | Counts now and in the last 30 days; WhatsApp states and permission of those who would enter |
| `ai_mark(conversation_id)` | `wa_ingest`, `engine_send_result`, `wa_outbound_result` (patched) | The rating selection of the data model |
| `ai_claim_batch(org)` / `ai_save_rating(...)` | `ai-rate` | Claim with `skip locked`; save: conversation columns, history row, reset counter to the included message only, `set_temperature`, enqueue `score_changed` |
| `set_rating_by_hand(conversation_id, grade, item, concerns, note)` | `merge_row` route (`inbox.view`) | Manual rating + history |
| `engine_rate_now(org, conversation)` | `ai-rate` | Daily limit per clinic; priority 3 |
| `temperature_of(contact)` (patched) | every writer | R30 (decision 6: 50/50, `hot` ≥ 70, `warm` ≥ 40, low confidence ignored until checked, booking or arrival in 7 days → `hot`) |
| `spend_add(org, send_id, usd_micro, confirmed)` | `engine_send_result`, `_wa_status` (patched) | Adds or corrects the day's total in `spend_days`; writes the `spend_80` / `spend_100` `platform_audit` rows once a day per clinic; refreshes `messaging_settings.spend_*` |
| `preset_save(org, flow_id)` / `preset_apply(org, preset_id)` | `platform-admin` | Blueprints by key; new ids; templates `draft`; flows `paused`; tags reused by key |
| `growth_tick()` (patched) | `pg_cron` every minute | 016's token checks; `engine_process_queue`; `engine_advance`; if any `wa_auto` send is due → one `net.http_post` to `flow-send`; if a clinic is past its end of day with conversations waiting and budget left → one `net.http_post` to `ai-rate`; never both twice in the same minute |
| `growth_nightly()` (patched) | `pg_cron` | "Every night" and birthday events for clinics with listeners; spill-over entries of the daily caps; `is_recent` on runs; retention of the new tables; `rules.fired_30d`; `contacts.live_flows` repair; one `net.http_post` to `platform-admin spend_reconcile` (R13a); `messaging_settings.spend_*` rolled to the new day and month |

## `merge_row` patches

- `message_templates`, `flows`, `flow_versions`/`flow_steps` (through `save_flow_version`), `rules`,
  `messaging_settings`: `automation.manage` (owner and Synapse team by default; a branch manager only views);
  `messaging_settings.daily_spend_cap_usd_micro` is refused from every device and changed only through
  `platform-admin spend_set_cap`; `messaging_settings.spend_*` are server-written.
- `flows.state`, `rules.state` → `activate_flow` / `activate_rule`.
- `flow_tasks`: outcome only (`inbox.reply` or the task's role) → `engine_task_outcome`.
- `conversations`: `rating`, `ai_item_id`, `ai_concerns`, `rating_checked` with `inbox.view` → `set_rating_by_hand`.
- Everything else of this spec is refused from a device.

## What a member may read

| Rows | Who |
|---|---|
| `messaging_settings`, `message_templates`, `flows`, `flow_versions`, `flow_steps`, `rules`, `flow_tasks` | any member of the clinic |
| `flow_runs`, `flow_step_stats` | `automation.view` |
| new `conversations` / `messages` columns | `inbox.view` (016's stream) |
| `price_table`, preset catalogue | everyone |
| `messaging_settings.spend_*` | synced with the row, shown only to the clinic owner in Settings › Messages |
| `engine_queue`, `engine_seen`, `engine_listeners`, `flow_sends`, `rule_fires`, `spend_days`, `conversation_ratings`, `ai_usage`, `ai_settings`, Vault | no member; server functions and platform admins |

## Tests (few, by the owner's instruction)

One pgTAP file, `supabase/tests/017_engine.test.sql`:
1. **Rules:** an event enters a flow once; conditions true/false; two rules in priority order; a rule does not fire
   itself; depth stops at 3; a corrected visit does not fire twice; an offline event whose moment passed is skipped.
2. **Runs:** wait then message; branch on reply and on button payload (a button never hands over; free text and
   `talk_to_someone` do); goal ends from any step; a new version leaves live runs on the old one; care blocks a sales
   entry; same kind: higher priority replaces, a tie keeps the earlier run; daily entry cap.
3. **Guards:** do-not-message at queue and at send (set between the two); stop; quiet hours wait; 24 h expiry and
   `not_after`; weekly caps (4 / 2 marketing); spending cap (paid waits at 100%, free goes, one alert at 80% and one at
   100% in `platform_audit`); marketing opt-out blocks marketing and not utility; test mode sends only to
   test numbers and changes no tag; template not approved → fallback to manual → call task; nothing sent twice.
4. **AI:** single-message and one-sided conversations stay automatic and are never claimed; >5 new messages marks
   again; excluded people never claimed; a result for an id outside the batch or a value outside the lists is
   refused; a hand rating holds; temperature joins intent with the weights; low confidence ignored.
5. **Isolation:** a member of clinic A reads none of clinic B's new rows; a send of A never uses B's token.

`every_synced_table_has_rls.test.sql` covers RLS on the new synced tables. A Deno test
`supabase/functions/_shared/ai_batch_test.ts` covers the cleaner (names, phones, media, length) and the result checker.
