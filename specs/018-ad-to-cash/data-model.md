# Data Model: 018

Every new table has the standard columns of `docs/SUPABASE.md` §4 (`id`, `org_id`, stamps, `server_received_at`,
`deleted_at` where rows can be removed), RLS on in its migration and no write policy: writes go through server
functions, and the one device-written column (`ad_settings.send_outcomes`) through a `merge_row` route. Statuses are
`text` with a `check`. Money is integer minor units (constitution III); spend is in the **ad account's currency**,
payments in the clinic's. "Synced" names who receives the table on devices. Nothing here stores a value that can be
computed (plan §16): the report is a query ([research.md](research.md) R22).

## Changed tables

| Table | Change |
|---|---|
| `roles` | Permission `reports.money_ads` (group `reports`): the `owner` template and, by backfill, every `owner` and `synapse_team` role. Refused in any other role by `_check_role_input` (R25) |
| `contacts` | none (016's `first_touch_id` decides credit). New local index on devices `contacts (first_touch_id)` |
| `ad_touches` | none on the server. Also synced in the new `ads` stream (R26). Local index `ad_touches (ad_id)` |
| `platform_audit` | new actions: `ads_connected`, `ads_disconnected`, `ads_mode_changed`, `ads_rate_set`, `ads_test_mode`, `ads_pull_now`, `ads_token_broken`, `ads_token_expiring`, `ads_pull_failed`, `ads_no_result`, `ads_tracking_broken`, `ads_outcomes_refused`, `ads_spend_stale` (US5), `ads_event_map_set` (read the live check first, as 017). The nightly alerts carry `detail.day`; unique `(org_id, action, detail ->> 'day')` for the alert kinds (M8) |
| `audit_log` | new action `ads_send_outcomes_set` (entity `ad_settings`): the owner's switch, with who and when |
| `platform_settings` | key `ads_event_map` (R12), default `{"qualified":"QualifiedLead","booked":"OrderCreated","arrived":"OrderDelivered","paid":"Purchase"}` (owner 2026-11-25, M10; paid only `Purchase`) |
| `app_config.switches` | new switch name `ads` (016's remote switch): off stops pulls and sends for every clinic or one |

## New tables: configuration

### `ad_settings` (one row per clinic, id `_uuid_v5(org || 'ad_settings')`; synced to all members in `clinic`)

| Column | Default | Notes |
|---|---|---|
| `mode` | `off` | `off`, `sample`, `live` (a clinic is never both, R20) |
| `state` | `not_connected` | `not_connected`, `connected`, `broken` |
| `broken_reason` | null | `token_expired`, `token_revoked`, `no_ads_read`, `no_events_permission`, `account_not_assigned`, `dataset_not_found`, ≤ 60 |
| `dataset_id` | null | Meta dataset linked to the WABA (R11) |
| `dataset_name` | null | ≤ 120 |
| `page_id` | null | for events with no click id (R10) |
| `send_outcomes` | `true` for every clinic, Gulf included (owner 2026-11-25, M10; before, `false` for SA, AE, KW, QA, BH, OM) | the owner's and the team's switch (FR-037, decision 2); written from a device only by `reports.money_ads` through `merge_row` |
| `send_outcomes_at`, `send_outcomes_by` | | who last changed it |
| `test_mode` | false | Synapse team only (console); sends with the Vault test code (FR-036) |
| `blocked_events` | `''` | comma-separated Meta event names refused for this dataset (R12, R16) |
| `sample_variant` | `base` | `base`, `day8_corrected`, `broken_token`, `throttled` (sample mode only) |
| `token_expires_at` | null | from `debug_token` |
| `spend_updated_at` | null | the last successful pull of any account (the report's "spend updated on") |
| `last_pull_at`, `last_pull_state` | null | `done`, `partial`, `failed`, `throttled` |

### `ad_accounts` (synced to all members in `clinic`; no money, no token)

`meta_account_id` (digits, without `act_`), `name` ≤ 120, `currency` (ISO 4217, `^[A-Z]{3}$`), `timezone_name`
≤ 60, `meta_status` int (Meta's `account_status`), `state` (`connected`, `disconnected`), `connected_at`,
`disconnected_at`, `first_pull_from` (date: earliest ad touch, at most 12 months back), `pulled_through` (last day
stored complete), `is_sample` bool. Unique `(meta_account_id) where state = 'connected'` (FR-004: one clinic only);
unique `(org_id, meta_account_id)`.

### `ad_secrets` (server only; RLS on, no policy)

`org_id` primary key, `token_secret_id` (Vault `ads_token:<org>`), `test_code_secret_id` (Vault
`ads_test_code:<org>`), `updated_at`. Read only by `ads_token_for(org)` (service role).

### `ad_fx_rates` (synced in `ads`)

`month` (first day), `from_currency`, `to_currency` (the clinic's), `rate_ppm` bigint `> 0` (minor units of
`to_currency` per minor unit of `from_currency` × 1,000,000, R21), `note` ≤ 200, `entered_by` (platform admin).
Unique `(org_id, month, from_currency)`. Kept for life (small).

## New tables: Meta's objects and spend

### `ad_objects` (synced in `ads`)

| Column | Notes |
|---|---|
| `account_id` | `ad_accounts.id` |
| `level` | `campaign`, `adset`, `ad` |
| `meta_id` | Meta's id (text, digits) |
| `parent_meta_id` | the ad set of an ad, the campaign of an ad set; null for a campaign |
| `name` | ≤ 400, as at Meta on the last pull (renames replace it, FR-011) |
| `first_day`, `last_day` | first and last day with a spend row |
| `removed_at_meta` | timestamp: no longer returned / status deleted or archived (R1); spend kept |

Unique `(org_id, level, meta_id)`. Index `(org_id, parent_meta_id)`.

### `ad_spend_days` (synced in `ads`, `WHERE is_recent`)

| Column | Notes |
|---|---|
| `account_id`, `ad_meta_id`, `adset_meta_id`, `campaign_meta_id` | ids only; names come from `ad_objects` |
| `day` | the ad account's day (FR-012) |
| `spend_minor` | bigint ≥ 0, account currency (R2) |
| `impressions`, `clicks` | bigint ≥ 0 |
| `meta_conversations` | int, null when Meta returns no such action (R7) |
| `run_id` | the pull that wrote it |
| `is_recent` | true for the last 13 months (devices), cleared nightly |

Unique `(org_id, ad_meta_id, day)`, id `_uuid_v5(org || ad_meta_id || day)` so a replaced day keeps its id.
Index `(org_id, day)`. A pull **replaces** the account's rows of its range in one transaction (R4). Server life: 25
months.

### `ad_pull_runs` (server only)

`account_id`, `kind` (`nightly`, `retry`, `now`, `first`, `gap`), `from_day`, `to_day`, `state` (`running`, `done`,
`throttled`, `failed`), `error_code` ≤ 60 (`meta_<code>`, `network`, `unknown_currency`, `timeout`), `rows`,
`pages`, `started_at`, `ended_at`, `by_admin` (for "Pull now"). Index `(account_id, started_at desc)`. Life 12
months. "Pull now" counts these rows (4 an hour).

## New tables: outcomes sent to Meta

### `ad_outcomes` (server only; the send log of FR-038)

| Column | Notes |
|---|---|
| `contact_id`, `touch_id` | the person and their first touch (the ad journey) |
| `kind` | `qualified`, `booked`, `arrived`, `paid` |
| `source_key` | `contact:touch` for the first three, the payment id for `paid` (R13) |
| `source_id` | the appointment, queue ticket, payment or null (qualified) |
| `event_id` | `_uuid_v5('ad_outcome|' || kind || '|' || source_key)` |
| `event_name` | the Meta name at queue time from `ads_event_map` (null → `no_meta_event`) |
| `event_time` | the real moment, capped at arrival (R14) |
| `value_minor`, `currency` | `paid` only; the clinic's currency |
| `state` | `waiting`, `claimed`, `sent`, `accepted`, `refused`, `skipped`, `too_late` |
| `reason` | for `skipped`: `do_not_message`, `stopped`, `not_from_ad`, `sending_off`, `gulf_off` (rows written before 2026-11-25 only; no longer produced, M10), `no_meta_event`, `blocked_event`, `switched_off`, `licence`; (a sample clinic's outcomes go through the
  sample transport and end `accepted` or `refused` from the recorded answers, never reaching Meta); for `refused`: `meta_<code>[_<subcode>]` |
| `meta_message` | ≤ 300, Meta's short message on refusal |
| `meta_answer` | jsonb, the raw answer; cleared after 7 days |
| `is_test` | sent with the test code |
| `attempts`, `claimed_at` (lock, frees after 5 min), `sent_at`, `answered_at` | |
| `branch_id` | of the booking / arrival / payment, for the team's filter by branch |

Unique `(org_id, kind, source_key)`. Partial index `(created_at) where state = 'waiting'`. Life 12 months.
`ph` and `ctwa_clid` are **not stored**: the payload is built at claim time (R15) and never logged.

## State rules

- **Connection** (`ad_settings.state`): `not_connected → connected` on a passed check (`ads_connect`); `connected →
  broken` on 190/102 or a refused scope at pull or send, or `token_expires_at` passed; `broken → connected` on a
  good pull, send or reconnect; `disconnect` → `not_connected` (accounts `disconnected`, history kept, FR-006).
  `mode`: `off → sample | live`; `sample → live` deletes the clinic's sample rows; `live → sample` refused while live
  spend exists.
- **Pull run:** `running → done | throttled | failed`. Only `done` writes rows (one transaction).
- **Outcome:** made `waiting` (or directly `skipped` with its reason) by the triggers; `waiting → claimed` (sender) →
  `sent → accepted | refused` from Meta's answer, or `too_late` (age, R14), or back to `waiting` on a network,
  throttling or 5xx error, or `skipped` when a guard fails at send time (do not message, stop, switches). Never back
  from `accepted`/`refused`/`skipped`/`too_late`.

### When an outcome is made (triggers, server)

| Outcome | Trigger | Condition |
|---|---|---|
| `qualified` | `contacts` after update of `temperature` | becomes `hot` (Ready), first time for this first touch (decision 7; a hand rating Ready reaches the same column through 017's `set_rating_by_hand`) |
| `booked` | `appointments` after insert | first appointment created at or after the first touch's `touched_at` |
| `arrived` | `queue_tickets` after insert | first ticket at or after the touch |
| `paid` | `payments` after insert | kind `payment` or `deposit`, `amount_minor > 0`, `paid_at ≥ touched_at`; refunds, credit use and opening balance never (FR-034) |

Each requires the person's first touch to carry an ad id with `source_type` `ad` or null (FR-033, decision 3), the
clinic in `live` or `sample` mode with a dataset, and is made `skipped` at once when a guard already fails. An error in
these triggers never stops the booking, arrival or payment (caught; one `platform_audit` `ads_error` an hour).
`merge_contacts` (anchor patch) moves the merged person's outcomes to the survivor; a duplicate key keeps the earlier
row.

## Retention (FR-042)

| Table | On devices | On the server |
|---|---|---|
| `ad_spend_days` | last 13 months (`is_recent`), `reports.money_ads` only | 25 months |
| `ad_objects`, `ad_fx_rates` | all, `reports.money_ads` only | kept (small) |
| `ad_settings`, `ad_accounts` | all members | kept |
| `ad_pull_runs` | never | 12 months |
| `ad_outcomes` | never | 12 months; `meta_answer` cleared after 7 days |
| `ad_secrets` | never | until disconnect (Vault secrets deleted then) |

## Sync streams changed

| Stream | Rows | Who |
|---|---|---|
| `clinic` (existing) | `ad_settings` (all columns above), `ad_accounts` | every member (state and names only; Settings › Ads) |
| `ads` (new) | `ad_objects`, `ad_spend_days WHERE is_recent`, `ad_fx_rates`, `ad_touches` | members whose role has `reports.money_ads` (`->> 'reports.money_ads' = 1`, the 016 lesson) |
| `inbox` (existing) | unchanged | |

## Local (device) schema

Tables above as synced, plus local indexes: `ad_spend_days (ad_meta_id, day)`, `ad_objects (level, meta_id)`,
`ad_touches (ad_id)`, `contacts (first_touch_id)`, `payments (contact_id, paid_at)` and `appointments (contact_id,
created_at)` / `queue_tickets (contact_id, created_at)` if missing. Only `ad_settings.send_outcomes` is written by a
device.
