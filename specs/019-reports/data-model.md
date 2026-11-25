# Data Model: 019

Every new table has the standard columns of `docs/SUPABASE.md` §4 (`id`, `org_id`, stamps, `server_received_at`,
`deleted_at` where rows can be removed), RLS on in its migration and no write policy: writes go through server
functions, and device-written columns through `merge_row` routes (listed per table). Statuses and kinds are `text`
with a `check`. Money is integer minor units in the clinic's currency (constitution III). "Synced" names the stream
(research R13). Two tables store values that could be computed — `growth_months` and `growth_weekly_reports` — and the
plan's Constitution Check justifies them; every other figure is a query ([research.md](research.md) R1, R6).

## Changed tables

| Table | Change |
|---|---|
| `roles` | Permission `reports.growth` (group `reports`): the `owner` template (every key) and, by backfill, every `owner` and `synapse_team` role. Any role may hold it, but only together with `inbox.view` and `automation.view` (`_check_role_input` → `growth_needs_inbox_automation`, R13) |
| `contacts` | `talked_at timestamptz`, `ready_at timestamptz` (milestones, R5; set once by the server, never from a device; earliest kept on merge). Synced in `clinic` with the row |
| `opportunities` | `lost_reason_code text` check in (`price`, `other_clinic`, `far_or_timing`, `fear`, `later`, `no_answer`, `wrong_number`, `not_interested`, `other`), null unless `stage = 'lost'`; `lost_reason` (≤ 200) stays as the optional note. Written by `merge_row` (`patients.edit`, 016's route widened). A lost journey with only text counts as `other_written` (R12) |
| `flows` | `report_group text not null default 'care'` check in (`new_leads`, `bring_back`, `next_treatment`, `care`); suggested at insert from its first rule (R14), backfilled in M1, copied from presets; written by `merge_row` (`automation.manage`, 017's route widened). `report_group_by`, `report_group_at` |
| `flow_runs` | `report_group` (copied at insert, never changed), `reached_at`, `stopped_at` (R5), `in_reports boolean not null default false` (real run entered in the last 200 days; set at insert, cleared nightly, R6). Synced in `automation` (`WHERE is_recent`, and a second query `WHERE in_reports`) |
| `flow_step_stats` | `stopped integer not null default 0` (R5, R15). Synced in `automation` |
| `flow_tasks` | `suggestion_key text` check in the ten rule keys of FR-036 or null; partial unique index `(org_id, contact_id, suggestion_key) where status = 'open' and suggestion_key is not null`. A new `merge_row` route lets a device **insert** a task with a `suggestion_key` (R20); 017's guard still refuses every other device-made task |
| `channel_connections` | none (016's `quality`, `messaging_limit`, `checked_at` now written daily) |
| `presets` | `content.report_group` in each of the six seed files (no column) |
| `platform_audit` | new actions `growth_start_set`, `growth_thresholds_set`, `growth_week_set`, `growth_error`, `wa_health_failed` (extended from the live check, as 018) |
| `audit_log` | new actions `growth_alert_hidden`, `growth_suggestion_marked`, `growth_tasks_made`, `flow_report_group_set`, `journey_lost_reason` (extended from the live check) |
| `platform_settings` | key `growth_thresholds`: the defaults of FR-031 / FR-036 (below) |
| `app_config.switches` | new switch name `growth`: off stops the nightly and weekly work for every clinic or one (016's remote switch) |

## New tables

### `growth_settings` (one row per clinic, id `_uuid_v5(org || 'growth_settings')`; synced in `clinic`)

| Column | Default | Notes |
|---|---|---|
| `start_date` | M1: the earliest of the clinic's first WhatsApp connection (`channel_connections.created_at` of a row with a `phone_number_id`) and its first `flows.activated_at`, as a clinic date; null until one exists | FR-008; "since the start" counts from it; a null date shows "Synapse starts counting from the day WhatsApp is connected" |
| `start_set_by`, `start_set_at` | | a platform admin (console, FR-046) |
| `week_start` | 6 | ISO weekday 1–7 of the week's first day; 6 = Saturday (decision 9) |
| `thresholds` | `{}` | per-clinic overrides of `platform_settings.growth_thresholds`; keys below; written only by the console |
| `last_daily_at`, `last_daily_day` | | the last `growth_daily` run (R22) |
| `months_prepared_at` | | when `growth_months` was last prepared ("since the start, prepared on …") |

**Threshold keys and defaults** (`platform_settings.growth_thresholds`, decision 11): `ad_no_result_days` 3,
`ad_cost_multiple` 3, `ad_cost_window_days` 14, `late_min_conversations` 5, `late_share_pct` 20, `late_single_hours`
4, `noshow_window_days` 14, `noshow_min` 5, `noshow_points` 10, `noshow_base_weeks` 8, `noshow_min_weeks` 4,
`tracking_share_pct` 50, `spend_stale_hours` 48, `msg_min_sent` 40, `msg_stop_pct` 5, `msg_read_pct` 60,
`msg_reply_pct` 5, `sugg_race_min_leads` 5, `sugg_race_days` 14, `sugg_reminder_noshow_pct` 10, `sugg_reminder_days`
30, `sugg_ready_hours` 48, `sugg_recall_min` 5, `sugg_recall_days` 14, `sugg_plan_days` 30, `sugg_service_min` 10,
`sugg_service_days` 30, `sugg_weak_ad_multiple` 2, `sugg_weak_ad_days` 14, `sugg_debt_days` 30, `hide_alert_days` 7,
`hide_suggestion_days` 14, `went_quiet_days` 30, `flow_window_days` 120, `ad_window_days` 90.

### `growth_months` (server-prepared; synced: `kind = 'earned'` in `ads`, `kind = 'counts'` in `growth`)

| Column | Notes |
|---|---|
| `month` | first day of a clinic month, from the start date's month to the last closed month |
| `kind` | `earned`, `counts` |
| `part` | for `earned`: `ads`, `flows_new`, `brought_back`, `spend_ads`, `spend_messages`; for `counts`: `brought_back_people`, `leads`, `bookings`, `arrivals`, `funnel` |
| `amount_minor` | bigint; net money of the part (may be negative); null for `counts` |
| `people` | int; R8 for `earned`; the count for `counts` |
| `details` | jsonb; for `funnel` the step counts; for `spend_messages` the USD micro and the rate used; small |
| `still_counting` | the window of R8 still open |
| `prepared_at` | |

Unique `(org_id, month, kind, part)`, id `_uuid_v5(org || month || kind || part)`. A nightly preparation updates a row
only when a value changed (keeps sync quiet). Life: kept for the life of the clinic (a few rows a month, FR-048).

### `growth_alerts` (synced: `audience = 'growth'` in `growth`, `audience = 'money_ads'` in `ads`, `WHERE is_recent`)

| Column | Notes |
|---|---|
| `kind` | `ad_no_result`, `late_messages`, `noshow_rising`, `tracking`, `wa_quality`, `weekly_ready` |
| `audience` | `money_ads` (ad kinds, tracking about ads or spend, `weekly_ready`) or `growth` |
| `subject_key` | the ad id, connection id, week start or `clinic`, ≤ 80 |
| `subject_label` | ≤ 200 (the ad's name, the number) |
| `reason` | for `tracking`: `ad_ids_missing`, `spend_stale`, `ads_broken`, `whatsapp_broken`; for `wa_quality`: `medium`, `low`, `dropped`, `limit_down` |
| `numbers` | jsonb, the figures behind it (shown in the sentence) |
| `opened_at`, `opened_day`, `last_seen_day`, `closed_at` | state; closed when the condition no longer holds (or 7 days for `weekly_ready`) |
| `hidden_until`, `hidden_by` | written by a device through `merge_row` (the alert's audience permission); `now + 7 days` |
| `is_recent` | open, or closed in the last 90 days (devices) |

Unique `(org_id, kind, subject_key) where closed_at is null`. Index `(org_id, opened_at desc)`. Life 12 months.

### `growth_suggestion_marks` (insert-only; synced in `growth`)

`rule_key` (the ten keys: `answer_faster`, `turn_on_race`, `turn_on_reminders`, `call_ready`, `recall_not_booked`,
`plan_not_done`, `service_no_next_step`, `weak_ad`, `change_message`, `old_balances`), `subject_key` (≤ 80, the
message step or ad when the rule has one, else `''`), `mark` (`done`, `not_now`), `until` (`created_at + 14 days`),
`created_by` (the member). Written by a device through `merge_row` (`reports.growth`; `weak_ad` needs
`reports.money_ads`). Index `(org_id, rule_key, created_at desc)`. Life 12 months.

### `growth_weekly_reports` (synced in `ads`, `WHERE is_recent`)

| Column | Notes |
|---|---|
| `week_start`, `week_end` | clinic dates (`week_end = week_start + 6`) |
| `state` | `ready`, `no_activity`, `clinic_off` |
| `figures` | jsonb (R21): each figure with `this` and `before`; earned for the week and since the start with parts and people |
| `alerts` | jsonb array: kind, subject label, opened, closed |
| `suggestions` | jsonb array (≤ 3): rule key, subject, count, money at stake, estimate flag |
| `prepared_at` | |
| `late_entries` | int, recounted nightly (the only column that changes, FR-042) |
| `is_recent` | the last 52 weeks (devices), cleared nightly |

Unique `(org_id, week_start)`, id `_uuid_v5(org || 'weekly' || week_start)`. Life 25 months.

### `wa_quality_readings` (server only)

`connection_id`, `read_at`, `quality` (`high`, `medium`, `low`, `unknown`), `quality_raw` (≤ 20), `limit_tier` (≤ 30),
`throughput` (≤ 30), `status` (≤ 30), `name_status` (≤ 30), `source` (`poll`, `team`, `sample`). Index
`(connection_id, read_at desc)`. Life 90 days (FR-048). `wa-send refresh_health` writes one too (`team`).

## Computed, never stored

| Thing | Where |
|---|---|
| Attributed payment (one money row → part, source, also) | `growth_attributed_payments` (server); `attribution.dart` + `earned_sql.dart` (PC) |
| Dashboard tiles, funnel, flows page, message rates | `growth_report` sections (server); `dashboard_sql.dart`, `funnel_sql.dart`, `flows_report_sql.dart` (PC) |
| Suggestions and their order | `growth_suggestions` (server, for the weekly report and console); `suggestion_rules.dart` (PC) |
| The PC's provisional alerts (late messages, no-shows) | `alert_rules.dart`; never written |

## State rules

- **Alert:** none → open (`opened_at`, `opened_day`) when the check finds the condition; open → open (`last_seen_day`
  moved) each day it still holds; open → closed (`closed_at`) the first check it does not; a closed alert never
  reopens: a new row is opened the next time. `hidden_until` only hides; it never closes. `weekly_ready` closes after
  7 days; opening the report hides it (`hidden_until`).
- **Suggestion:** shown while its rule holds and no mark with `until > now`; a mark is a new row (never edited).
- **Weekly report:** absent → prepared (one transaction, unique key); afterwards only `late_entries` and `is_recent`
  change.
- **Run milestones:** null → set once; a merge keeps the earliest.

## Retention (FR-048)

| Table | On devices | On the server |
|---|---|---|
| `growth_months` | all; `earned` for `reports.money_ads`, `counts` for `reports.growth` | life of the clinic |
| `growth_weekly_reports` | last 52 weeks, `reports.money_ads` | 25 months |
| `growth_alerts` | open or closed within 90 days, by audience | 12 months |
| `growth_suggestion_marks` | all (12 months), `reports.growth` | 12 months |
| `wa_quality_readings` | never | 90 days |
| `growth_settings` | every member | kept |
| `flow_runs` (`in_reports`) | entered within 200 days, `automation.view` | 017's rules |

## Sync streams changed

| Stream | Rows | Who |
|---|---|---|
| `clinic` | `growth_settings`; `contacts.talked_at`, `ready_at`; `opportunities.lost_reason_code`; `flows.report_group*`; `flow_tasks.suggestion_key` | every member |
| `automation` | `flow_runs` + `report_group`, `reached_at`, `stopped_at`, `in_reports`, and a second query `WHERE in_reports`; `flow_step_stats.stopped` | `automation.view` |
| `growth` (new) | `growth_alerts WHERE audience = 'growth' AND is_recent`, `growth_suggestion_marks`, `growth_months WHERE kind = 'counts'` | `reports.growth` (`->> 'reports.growth' = 1`) |
| `ads` (018) | `growth_months WHERE kind = 'earned'`, `growth_alerts WHERE audience = 'money_ads' AND is_recent`, `growth_weekly_reports WHERE is_recent` | `reports.money_ads` |

## Local (device) schema

The tables and columns above as synced, plus local indexes `flow_runs (contact_id, entered_at)`, `queue_tickets
(contact_id, arrived_at)`, `contacts (talked_at)`, `contacts (ready_at)`, `opportunities (stage)`, `flow_step_stats
(flow_id, day)`, `growth_alerts (kind, closed_at)`, `growth_months (kind, month)`. Device-written: `growth_alerts.
hidden_until/by`, `growth_suggestion_marks` (insert), `flow_tasks` (insert with `suggestion_key`),
`opportunities.lost_reason_code`, `flows.report_group`.
