# Data Model: 017

Every new table has the standard columns of `docs/SUPABASE.md` §4 (`id`, `org_id`, stamps, `server_received_at`,
`deleted_at` where rows can be removed, `field_times` for device-edited tables), RLS on in its migration, a `_select`
policy on `my_org_ids()` for synced tables, and no write policy: writes go through `merge_row` routes or functions.
Statuses are `text` with a `check`. "Synced" names who receives the table on devices.

## Changed tables

| Table | Change |
|---|---|
| `conversations` | AI rating columns: `ai_item_id` (catalogue item or null), `ai_service_key` (`item`, `general_checkup`, `unclear`), `ai_concerns` smallint bitmask (1 price and instalments, 2 cleanliness, 4 pain and fear, 8 place and times, 16 doctor's experience, 32 length of treatment), `ai_score` smallint 0–100, `ai_confidence` (`high`, `medium`, `low`), `ai_reason` text ≤ 200, `rating_checked` bool (low confidence checked by reception), `rated_upto_at` (last message included), `new_since_rating` int, `needs_rating` bool, `rating_priority` smallint, `rating_claim_at` (server only, not synced). Existing `rating` (`hot`/`warm`/`cold`) is the grade; `rating_source` (`automatic`, `ai`, `manual`). Partial index `(rating_priority desc, last_message_at desc) where needs_rating` |
| `messages` | `template_id`, `run_id`, `send_id` (the plan behind it), `reply_payload` text ≤ 256 (button id / payload), `context_provider_id` (the message answered), `pricing_category` (`marketing`, `utility`, `authentication`, `service`), `billable` bool, `cost_usd_micro` int (estimate from `price_table` by category × the recipient's country, replaced by Meta's pricing from the status notice), `cost_confirmed` bool. `kind` gains `template`, `interactive` |
| `channel_identities` | `permission_source` already has `meta_opt_out`: from now it blocks marketing only. New: `marketing_held_until` (Meta's per-person limit, 24 h) |
| `engagement_settings` | `intent_weight` smallint 0–100 (decided 50; held at **0** on a clinic until trial T5 passes), `hot_min` 70, `warm_min` 40 (decision 6). The codes `hot`/`warm`/`cold`/`not_interested`/`unreachable`/`not_yet` stay; only display names change (Ready, Interested, Quiet, Not interested, Can't reach, New) |
| `contacts` | `live_flows` smallint default 0 (server-written count of live runs, so members without `automation.view` see "in a flow" without syncing runs). Temperature keeps its column; its function changes |
| `channel_connections` | `waba_status_fields` bool (the template notices are subscribed; set by the first template notice or by `wa-templates refresh`) |
| `roles` | Permissions `automation.view`, `automation.manage`. Owner both; branch manager view only; Synapse team all (decision 8) |

## New tables: configuration (edited on devices, synced to the clinic)

### `messaging_settings` (one row per clinic, id `_uuid_v5(org || 'messaging_settings')`; synced to all)

| Column | Default | Notes |
|---|---|---|
| `quiet_from`, `quiet_to` | 22:00, 09:00 | minutes of the day, clinic time (decision 1) |
| `weekly_cap` | 4 | automatic messages per number per 7 days (all flows) (decision 1) |
| `weekly_marketing_cap` | 2 | of which marketing (decision 1) |
| `daily_spend_cap_usd_micro` | 5,000,000 | USD 5 a day; changed only by the Synapse team in the admin console (decision 2) |
| `spend_today_usd_micro`, `spend_month_usd_micro`, `spend_day` | 0 | server-written copy of `spend_days` for the owner's one line in Settings › Messages; shown nowhere else |
| `test_numbers` | `''` | up to five E.164 numbers, comma-separated (SQLite has no arrays; parsed by the function) |
| `engine_paused` | false | the clinic's emergency stop |
| `rate_now_used`, `rate_now_day` | 0 | server-written counter for Rate now |

### `message_templates` (synced to all)

| Column | Notes |
|---|---|
| `key` | stable per clinic (`crown_reminder`); unique with `version` |
| `version` | 1, 2…; Meta name `<key>_v<version>` |
| `kind` | `template` (Meta review), `session` (conversation message, open window only) |
| `category` | `marketing`, `utility`, `authentication` (null for `session`) |
| `language` | Meta code: `ar`, `en`, `ar_EG`… |
| `name_en`, `name_ar`, `description_en`, `description_ar` | for Sherif |
| `header_text` ≤ 60, `body` ≤ 1,024, `footer` ≤ 60 | named variables `{{patient_name}}` |
| `buttons` jsonb | up to 10 (`quick_reply` with our choice key, `url`, `phone`); `session` up to 3 quick replies. Never filtered |
| `variable_fallbacks` jsonb | per variable, the text used when the value is missing |
| `department_id`, `sub_specialty` | for grouping |
| `status` | `draft`, `submitted`, `approved`, `rejected`, `paused`, `disabled`, `archived` (`session` is always `approved`) |
| `status_reason` ≤ 300, `status_at`, `quality` (`green`, `yellow`, `red`, `unknown`) | from Meta |
| `meta_template_id` | Meta's id |
| `submitted_by`, `submitted_at` | |
| `replaces_id` | the earlier version it will replace once approved |
| `preset_id` | where it came from |

Unique `(org_id, key, version) where deleted_at is null`. Index `(org_id, status)`.

### `flows` (synced to all)

`key`, `name_en`, `name_ar`, `description_en`, `description_ar`, `department_id`, `sub_specialty`, `kind` (`care`,
`sales`) (decision 3), `priority` smallint 1–10 (default 5, set at activation, higher wins), `state` (`draft`, `active`, `paused`, `archived`),
`current_version_id`, `draft_version_id`, `reentry` (`never`, `after_days`, `always`), `reentry_days`,
`daily_entry_cap` (default 200), `reply_stops` bool (true), `goal_event`, `goal_conditions` jsonb,
`activation_problem` text (set by the server when an activation is refused), `preset_id`, `activated_at`,
`activated_by`.

### `flow_versions` (synced to all; immutable once a run uses it)

`flow_id`, `version_no`, `first_step_id`, `published_at`, `note`.

### `flow_steps` (synced to all)

| Column | Notes |
|---|---|
| `version_id`, `step_key` (stable across versions, for mapping), `sort` | |
| `kind` | `message`, `wait`, `branch`, `tag`, `stage`, `task`, `notify`, `split`, `goto_flow`, `end` |
| `next_step_id`, `else_step_id` | `else` for branch, the second side for split, "outcome not booked" for task |
| `method`, `fallback1`, `fallback2` | `wa_auto`, `wa_manual`, `call_task`, `sms`, `email` |
| `template_id`, `session_template_id` | the template; the conversation message used instead while the window is open |
| `not_after_minutes`, `not_after_anchor` | `due` or `subject` (e.g. not after the appointment) |
| `wait_kind` | `duration`, `until_time`, `until_event`, `relative_to_subject` |
| `wait_minutes`, `wait_event`, `wait_max_minutes`, `wait_at_minute` (time of day) | |
| `condition` jsonb | branch condition tree (validated; never filtered) |
| `tag_id`, `tag_action` (`add`, `remove`), `tag_days` | |
| `stage`, `subject_item_id` | journey stage / subject |
| `task_title_en`, `task_title_ar`, `task_role_id` | call task |
| `notify_role_id`, `notify_member_id`, `notify_text_en`, `notify_text_ar` | |
| `split_percent` | A share (B is the rest) |
| `target_flow_id` | goto |

### `rules` (synced to all)

`key`, `name_en`, `name_ar`, `description_en`, `description_ar`, `department_id`, `sub_specialty`, `owner` (`clinic`,
`synapse`, `system`), `priority`, `state` (`draft`, `active`, `paused`), `event_key`, `event_item_id` (a service or
diagnosis the event must carry, for the station-4 report and a fast filter), `conditions` jsonb (tree: `all` / `any`
of leaf conditions from FR-004), `actions` jsonb (1–5, validated), `backfill_days` (asked at activation),
`fired_30d` int (server-written), `last_fired_at`, `preset_id`. `backfill_days` is null (the default answer No) or
30, 60 or 90 (decision 10). Index `(org_id, event_key) where state = 'active'`.

## New tables: runtime

### `engine_queue` (server only)

`id` bigint identity, `org_id`, `contact_id`, `event_key`, `event_ref` (the `events` row or the source row id),
`data` jsonb, `occurred_at`, `arrived_at`, `depth` smallint (0–3), `caused_by_rule`, `processed_at`, `result`
(`done`, `no_rule`, `depth_limit`, `error`). Partial index `(arrived_at) where processed_at is null`. Rows deleted 7
days after processing.

### `engine_seen` (server only)

`(org_id, source_id, item_id, event_key)` primary key, `at`. Stops a corrected visit from triggering again (R18).
Kept 12 months.

### `engine_listeners` (server only, a cache)

`(org_id, event_key)` with the count of active rules and active flows waiting for that event; rebuilt when a rule or
flow changes state. Lets writers skip the queue when nobody listens.

### `flow_runs` (synced to members with `automation.view` and on the person's profile to all; only `is_recent`)

| Column | Notes |
|---|---|
| `flow_id`, `version_id`, `contact_id`, `identity_id` | |
| `status` | `active`, `waiting`, `goal`, `ended`, `stopped`, `handed_over`, `replaced`, `expired`, `failed`, `merged` |
| `kind`, `priority` | copied from the flow at entry (decision 3): one live run per person per kind; higher priority replaces, a tie keeps the earlier run |
| `current_step_id`, `next_at` | partial index `(next_at) where status in ('active','waiting')` |
| `waiting_for` | an event key, a send id or a task id |
| `subject_kind`, `subject_id`, `subject_at` | the appointment, visit or item and its time (reminders, "not after") |
| `split_side` | `a`, `b` |
| `is_test` | test mode |
| `entered_at`, `ended_at`, `end_reason`, `entered_by` (`rule`, `member`, `preset_backfill`), `entered_by_ref` |
| `is_recent` | true while active or ended in the last 90 days |

Unique `(flow_id, contact_id) where status in ('active','waiting')` (one live run per flow and person) and unique
`(org_id, contact_id, kind) where status in ('active','waiting') and not is_test` (one live run per kind).

### `flow_sends` (server only)

| Column | Notes |
|---|---|
| `run_id`, `step_id`, `contact_id`, `identity_id`, `is_test` | |
| `method`, `attempt` (1–3: which of method/fallbacks) | |
| `template_id`, `variables` jsonb (the values used; kept 30 days, then cleared) | |
| `category`, `estimated_usd_micro` | |
| `due_at`, `first_due_at`, `not_after` | the 24 h limit counts from `first_due_at` |
| `state` | `queued`, `claimed`, `sent`, `manual_pending`, `task_open`, `done`, `skipped`, `expired`, `failed`, `fell_back` |
| `reason` | the fixed list of R13 and R7, plus the entry skips `care_first` and `lower_priority` (decision 3) |
| `claimed_at` | a lock that frees itself after 3 minutes |
| `message_id`, `task_id` | the `messages` row or the `flow_tasks` row it became |

Partial index `(due_at) where state = 'queued'`. 12 months, then removed.

### `flow_tasks` (synced to all)

`run_id`, `send_id`, `contact_id`, `kind` (`call`), `title_en`, `title_ar`, `note`, `role_id`, `due_at`, `status`
(`open`, `done`, `cancelled`), `outcome` (`booked`, `reached`, `no_answer`, `not_interested`, `wrong_number`),
`outcome_note`, `done_by`, `done_at`. A device writes only the outcome (`merge_row`, permission `inbox.reply` or the
task's role); the server turns it into the event `task_outcome`.

### `flow_step_stats` (synced to `automation.view`)

One row per (flow, version, step, day, split side): `entered`, `sent`, `delivered`, `read`, `replied`, `failed`,
`skipped` jsonb by reason, `expired`, `booked`, `paid_minor` (money "after the flow": payments by the person within
120 days of entering, counted on the day of entry; decision 9), `cost_usd_micro`, `free_count`. Written by the server as things happen. Kept 24 months.

### `spend_days` (server only; decision 2)

`(org_id, day)` primary key, `day` in the clinic's time zone: `estimated_usd_micro` (sum of estimates of paid sends),
`confirmed_usd_micro` (sum after Meta's pricing in status notices), `paid_sends`, `free_sends`, `held_sends` (waited
for the cap), `alert80_at`, `alert100_at` (each also a `platform_audit` row), `meta_usd_micro` (from the nightly
reconciliation with Meta's pricing analytics), `diff_usd_micro`, `reconciled_at`. Written by `engine_send_result`,
`_wa_status` and `spend_reconcile`; shown in the admin console; copied to `messaging_settings.spend_*` for the owner.
Kept 24 months.

### `rule_fires` (server only)

`rule_id`, `contact_id`, `queue_id`, `at`, `actions_done`, `skipped_reason`. 90 days, then counted into
`rules.fired_30d`.

## New tables: AI

### `conversation_ratings` (server only, insert-only)

`conversation_id`, `contact_id`, `source` (`ai`, `automatic`, `manual`), `grade`, `score`, `item_id`, `service_key`,
`concerns`, `confidence`, `reason`, `model`, `upto_at`, `by_member`, `at`. Twelve months, then monthly counts only.
Used to measure AI accuracy (hand vs AI).

### `ai_usage` (server only)

`(org_id, day)`: `requests`, `conversations`, `tokens_in`, `tokens_out`, `errors`, `rate_now`. Shown in the admin
console.

## New tables: platform (global; `org_id` null)

### `ai_settings` (one row; server only, shown in the admin console)

`model`, `key_secret_id` (Vault), `daily_requests`, `daily_conversations`, `per_clinic_share`, `batch_size`,
`batch_tokens`, `rpm`, `rate_now_daily`, `enabled`, `paused_until` (set on 429), `log_calls` (default true; owner's
decision 2026-11-25: keep every Gemini call in `ai_calls`).

### `ai_calls` (server only; owner's decision 2026-11-25, research R33)

One row per Gemini call, for any use: `id`, `created_at`, `purpose` (`conversation_rating`, later others),
`subject_kind` (`conversation`), `subject_ids` uuid[] (GIN), `org_ids` uuid[] (GIN), `model`, `item_count`,
`source` jsonb (the original data in full: the conversations' real messages with id, direction, kind, text and time;
the names removed; the services), `request` jsonb (the exact body sent; never the key), `response` jsonb (Gemini's
whole answer or the error body), `http_status`, `outcome` (`ok`, `refused`, `bad_json`, `throttled`, `overloaded`,
`error`), `latency_ms`, `tokens_in`, `tokens_out`, `tokens_thinking`, `meta` jsonb (rating: `items` label →
conversation, `sent` cleaned lines, `results` parsed, `rate_now`, `instruction_sha256`), `retention_until`
(created_at + 1 year), `deleted_at`, `archived_at`, `archive_ref` (for the future data center). RLS on, no policy,
revoked from anon and authenticated; read through `ai_calls_list` / `ai_call_get` (platform admins).

### `ai_call_reviews` (server only)

`call_id` → `ai_calls`, `subject_id` (the conversation), `label`, `grade` (`hot`, `warm`, `cold`), `service` (a key of
the call's list, `general_checkup`, `unclear` or null), `note` (≤ 500), `reviewer_id` (the platform admin),
`reviewed_at`; unique per call and conversation. Feeds `ai_agreement`.

### `engagement_settings` additions (synced)

`ai_rating` (default true): the clinic's own AI rating switch (`merge_row`, `tags.manage`). `ai_platform_on`
(read-only, kept by the server): `ai_settings` is on with a key.

### `price_table` (synced through the `platform` stream)

`country` (ISO 2), `category` (`marketing`, `utility`, `authentication`, `service`), `usd_micro`, `valid_from`,
`note`. The row with the latest `valid_from` ≤ today wins.

### `presets` (synced through the `platform` stream, catalogue columns only; `content` fetched online)

`key`, `kind` (`bundle`, `flow`, `rule`, `template`, `tag`), `name_en`, `name_ar`, `description_en`, `description_ar`,
`department_hint` (specialty words, e.g. "dental", matched to a clinic's departments when applied), `country_hint`,
`version`, `content` jsonb (the blueprint: tags, templates, rules, flows with their steps, using keys not ids),
`updated_by`, `archived_at`.

### `engine_switch` (in `app_config.switches`)

`engine` and `ai` switches of 016's `app_config`: off stops sending or rating for every clinic or one.

## State rules

- **Template:** `draft → submitted → approved | rejected`; `approved → paused → approved | disabled`; any → `archived`
  when replaced by an approved newer version or unused 12 months. Only `approved` (or `session`) can be sent
  automatically.
- **Flow:** `draft → active` only when the server's blocking checks pass (else stays `draft`/`paused` with
  `activation_problem`); `active ⇄ paused`; `archived` only with no live runs.
- **Run:** `active` (executing) / `waiting` (for time, event, send or task) → one of `goal`, `ended`, `stopped`,
  `handed_over`, `replaced`, `expired`, `failed`, `merged`. A finished run never restarts.
- **Send:** `queued → claimed → sent | skipped | expired | failed`; `failed`/`not ready` → `fell_back` and a new send
  with `attempt + 1`; `wa_manual` → `manual_pending → done`; `call_task` → `task_open → done`.
- **Rating selection** (FR-046/047), on every message written:
  - no inbound message, or `message_count ≤ 1` → `rating = 'cold'`, `rating_source = 'automatic'`, `needs_rating =
    false`;
  - excluded (booked lead, stop, wrong number, do not message) → `needs_rating = false`;
  - never rated by AI and has an inbound message and an outbound message → `needs_rating = true`;
  - rated before and `new_since_rating > 5` → `needs_rating = true`;
  - a hand rating holds until the next of these.
- **Temperature:** R30 of [research.md](research.md): 50% intent + 50% engagement, `hot` (Ready) ≥ 70, `warm`
  (Interested) ≥ 40, else `cold` (Quiet); low confidence ignored until checked; a booking or arrival in the last 7
  days makes a lead `hot` (decision 6).
- **Spend:** a paid send adds its estimate to `spend_days`; Meta's status notice replaces it; at 80% and 100% of
  `daily_spend_cap_usd_micro` one `platform_audit` row each; at 100% paid sends wait for the next clinic day inside
  their 24 hours, free sends go (decision 2).

## Computed tags added (no rows)

| Key | Condition |
|---|---|
| `ai_hot`, `ai_warm`, `ai_cold` | conversation grade from AI or hand |
| `ai_unrated` | has a conversation that needs rating |
| `ai_concern_price`, `ai_concern_clean`, `ai_concern_fear`, `ai_concern_place`, `ai_concern_doctor`, `ai_concern_length` | bitmask |
| `ai_low_confidence` | low confidence, not checked |
| `in_any_flow`, `in_care_flow`, `in_sales_flow` | live run of any kind / of that kind |
| `service_no_next_step` | had a service in 90 days with no later booking and no live run |

## Retention (FR-057)

| Table | On devices | On the server |
|---|---|---|
| `flow_runs` | live and ended in the last 90 days | 12 months |
| `flow_sends` | never | 12 months (variables cleared after 30 days) |
| `engine_queue` | never | 7 days after processing |
| `engine_seen` | never | 12 months |
| `rule_fires` | never | 90 days |
| `spend_days` | never (the owner's line is copied to `messaging_settings`) | 24 months |
| `flow_step_stats` | all | 24 months |
| `conversation_ratings` | never | 12 months, then monthly counts |
| `ai_usage` | never | 24 months |
| `ai_calls`, `ai_call_reviews` | never | at least 12 months (`retention_until`); never deleted automatically — a later data center acts by hand |
| `message_templates`, `flows`, `flow_versions`, `flow_steps`, `rules`, `flow_tasks` | all (`flow_tasks` 90 days after done) | kept |

## Sync streams changed

| Stream | Rows | Who |
|---|---|---|
| `clinic` (existing) | `messaging_settings`, `message_templates`, `flows`, `flow_versions`, `flow_steps`, `rules`, `flow_tasks` (open or done in 90 days) | every member |
| `automation` (new) | `flow_runs` (`is_recent`), `flow_step_stats` | members whose role has `automation.view` (`->> 'automation.view' = 1`, the 016 lesson) |
| `clinic` (existing) | `flow_runs` of the people a member may see is **not** added: the profile's "Flows" section reads them only for `automation.view` holders; others see "in a flow" from a computed tag on `contacts` (`contacts.live_flows` smallint, server-written) | every member |
| `inbox` (existing) | the new `conversations` and `messages` columns | `inbox.view` |
| `platform` (existing) | `price_table`, `presets` (catalogue columns) | everyone |
