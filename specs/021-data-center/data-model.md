# Data Model: 021

All new tables are **server-only**: RLS on in their migration, **no policy**, revoked from `anon` and
`authenticated`, not in the `powersync` publication, read and written only through `security definer` functions
(`search_path = ''`) that check the platform admin or owner ([research.md](research.md) R16). None of them is a data
rule (R17: kept forever). Times are `timestamptz`; months are the first day of a UTC month (`date`). No money.

## Changed objects

| Object | Change |
|---|---|
| `growth_nightly()` | The 21 removals of research §B replaced by comments (marker `(data center)`); the two folds and two unlinks move to the batch step; one `perform public.data_due_scan()` in its own block (R2) |
| `growth_tick()` | Marker `(data center) tick`: up to 4 `data_batch_step` calls and 20 s for `hard` / `soft` / `column` / `restore_attic` batches; one `_engine_call('data_center', 'data-center', {"action":"work"})` while an archive or archive-restore batch is open; both skipped when the `data_center` switch is off |
| `ai_calls` | No column change. Soft delete uses `deleted_at`; archive sets `archived_at`, `archive_ref` (`<object key>#<line>`) and empties `source`, `request`, `response` and the heavy keys of `meta` (`items`, `sent`, `results`); `ai_call_get` shows the stub with "archived" (R14) |
| `ai_call_reviews` | No change; removed with their calls on hard delete only |
| `platform_audit` | New actions of R17 (constraint rebuilt from the live list, own migration) |
| `platform_settings` | Keys `data_center_summary` (the scan's totals, R3) and `data_center_r2` (display copy of the R2 settings, R12) |
| `app_config.switches` | Switch name `data_center` (R18) |
| Vault | Secret `r2_credentials` (JSON: `account_id`, `access_key_id`, `secret_access_key`, `bucket`, `jurisdiction` `default` \| `eu`) |

## New tables

### `data_rules` (one row per rule; seeded with the 22 rules of research §B)

| Column | Type / default | Notes |
|---|---|---|
| `rule_key` | text primary key | `^[a-z][a-z0-9_]{2,39}$`; the keys of research §B (`wa_raw_events`, `tag_history`, …, `flow_sends_variables`, `ad_outcomes_answer`, `cron_history`, `ai_calls`) |
| `table_schema` | text not null default `'public'` | `public` or `cron` |
| `table_name` | text not null | checked to exist at insert (`to_regclass`) |
| `kind` | text not null | `rows` \| `column` |
| `column_name` | text | for `kind = 'column'` only (`variables`, `meta_answer`) |
| `time_column` | text not null | `received_at`, `at`, `processed_at`, `created_at`, `ended_at`, `day`, `end_time`, `started_at`, `answered_at` (coalesced with `updated_at`, as today), `read_at`, `closed_at`, `week_start` |
| `extra` | text not null default `'none'` | `none`, `processed` (engine_queue: `processed_at is not null`), `ended_no_sends` (flow_runs), `closed` (growth_alerts), `answered` (ad_outcomes answer not null), `value_not_null` (column rules), `ai_retention` (`retention_until < now()`) |
| `org_column` | text | `org_id`, or null for platform rules (`cron_history`, `ai_calls`) |
| `key_columns` | text[] not null | `{id}`; `{org_id,source_id,item_id,event_key}` (engine_seen); `{org_id,day}` (spend_days, ai_usage); `{runid}` (cron) |
| `age` | interval not null | today's age (research §B); `ai_calls` 1 year |
| `floor` | interval not null | the shortest age accepted: 7 days for raw / queue / cron / answers; 30 days for `flow_sends_variables`; 90 days for rule fires, readings; 12 months for the rest; **1 year for `ai_calls`** |
| `prep` | text not null default `'none'` | `none`, `fold_tag_history`, `fold_ratings`, `unlink_send`, `unlink_run`, `ai_reviews` |
| `on_devices` | text not null default `'none'` | `none`, `windowed`, `unwindowed` (`flow_step_stats`, `growth_suggestion_marks`) |
| `soft_mode` | text not null | `attic`, `deleted_at` (`ai_calls`), `none` (column rules, `cron_history`) |
| `allowed_actions` | text[] not null | subset of `{hard, soft, archive}`; `soft` absent when `soft_mode = 'none'` |
| `default_action` | text not null | one of `allowed_actions`; seeded `archive` for every rule except `cron_history` and `engine_queue` (`hard`) — the owner sets them in his first review (owner action B3) |
| `enabled` | boolean not null default true | off: no due groups |
| `auto_approve` | boolean not null default **false** | R15; true only with typed `AUTO <rule_key>` by the platform owner |
| `note` | text (≤ 300) | plain words shown in the Rules tab ("WhatsApp's raw webhook bodies; the messages themselves are kept") |
| `updated_by`, `updated_at` | | platform admin |

Checks: `age >= floor`; `kind = 'column'` ⇔ `column_name is not null`; `default_action = any(allowed_actions)`;
`rule_key = 'ai_calls'` ⇒ `floor >= interval '1 year'`.

### `data_due_groups` (one per rule, clinic and month; written by `data_due_scan()`)

| Column | Notes |
|---|---|
| `id` | uuid primary key |
| `rule_key` | references `data_rules` |
| `org_id` | uuid null (platform rules) — no FK, so a deleted clinic's history stays readable |
| `org_key` | text not null: `org_id::text` or `'platform'`; unique `(rule_key, org_key, month)` |
| `month` | date (first day, UTC) |
| `rows_due` | bigint, ≥ 0 |
| `bytes_est` | bigint ("about", R3) |
| `oldest_at`, `newest_at` | of the due rows |
| `first_due_at` | when the group first had rows; kept |
| `last_checked_at` | the scan |
| `state` | `due` (rows > 0, not in a batch, not postponed), `in_batch`, `postponed`, `cleared` (0 rows), `clinic_deleted` |
| `postponed_until` | date; with `postponed_by`, `postponed_at` |

### `data_holds` (rows not proposed again until a date)

| Column | Notes |
|---|---|
| `id`, `rule_key`, `org_key`, `month` | the range held |
| `until` | date (postpone: 30 / 90 / 365 days; restore: 90 days, FR-020) |
| `reason` | `postponed` \| `restored` |
| `batch_id` | the restore batch, when restored |
| `by`, `at` | platform admin |

### `data_batches` (one confirmed action; kept forever)

| Column | Notes |
|---|---|
| `id` | uuid primary key (also the archive folder name) |
| `action` | `hard`, `soft`, `archive`, `restore_attic`, `restore_archive` |
| `rule_key` | one rule per batch (several groups of the same rule may be selected together; the console makes one batch per rule) |
| `state` | `waiting`, `running`, `verifying`, `done`, `failed`, `paused`, `reconfirm`, `cancelled` |
| `confirmed_by` | platform owner's user id; null when `auto` |
| `auto` | boolean (R15) |
| `confirmed_at` | |
| `reason` | 3–300 characters, required for `hard` |
| `typed` | the typed text for `hard` (must equal `rows_confirmed`) |
| `rows_confirmed` | sum of its groups' frozen counts |
| `rows_done` | moved / removed / cleared / restored so far |
| `rows_already_there`, `rows_refused` | restores |
| `bytes_raw`, `bytes_stored` | archives (sum of files) |
| `source_batch_id` | for restores, the batch restored |
| `started_at`, `ended_at`, `last_step_at`, `steps` | progress |
| `lease_until`, `lease_by` | archive worker lease (R10) |
| `error` | jsonb `{code, message, file}` (≤ 2 KB) |
| `attempts` | int |

### `data_batch_groups` (the groups of a batch, with their frozen range)

| Column | Notes |
|---|---|
| `id`, `batch_id`, `group_id` | partial unique `(group_id) where open` (open = batch not in a final state) |
| `rule_key`, `org_id`, `org_key`, `month` | copied |
| `upper_bound` | timestamptz: `least(month + 1 month, confirmed_at − age)` (R4) |
| `rows_confirmed` | the group's count at confirmation |
| `rows_done` | |
| `next_file` | int (archive), starts at 1 |
| `last_key` | jsonb: the last key handled (keyset) |
| `state` | `waiting`, `running`, `done`, `failed` |
| `prefix` | `v1/<env>/<org_key>/<table>/<yyyy-mm>/<batch_id>/` (archive) |
| `manifest_sha256` | after the manifest is written |

### `data_archive_files` (one verified file in R2)

| Column | Notes |
|---|---|
| `id`, `batch_group_id`, `seq` | unique `(batch_group_id, seq)` |
| `object_key` | ≤ 1,024 bytes |
| `rows` | int > 0 |
| `bytes_raw`, `bytes_gz` | |
| `sha256` | 64 hex |
| `etag` | informational |
| `first_key`, `last_key` | jsonb |
| `uploaded_at`, `verified_at` | |
| `removed_at` | when its rows left Supabase (same transaction as the record) |
| `state` | `removed` (normal), `orphan` (uploaded but rows changed; nothing removed) |

### `data_attic` (soft-deleted rows; R5)

| Column | Notes |
|---|---|
| `id` | bigint identity |
| `batch_id` | the soft-delete batch |
| `rule_key`, `table_name`, `org_id` | |
| `row_key` | jsonb (the key columns) |
| `row` | jsonb (`to_jsonb(t.*)`, the whole row) |
| `moved_at` | |

Index `(batch_id, id)`. Rows leave the attic only when brought back (restore) or when the owner later confirms a
hard delete or archive **of the attic batch itself** (a "hidden" history line offers "Delete for good" and "Archive
to R2", same dialogs).

## State transitions

```text
data_due_groups: due ──confirm──▶ in_batch ──batch done──▶ cleared (or due again for newly due rows)
                 due ──postpone──▶ postponed ──date passes──▶ due
data_batches:    waiting ─▶ running ─(archive)▶ verifying ─▶ running … ─▶ done
                 running ─count grew─▶ reconfirm ─owner confirms again─▶ running
                 any open ─switch off─▶ paused ─switch on─▶ previous state
                 running ─error after 3 tries─▶ failed ─owner retries─▶ running
                 waiting ─owner cancels─▶ cancelled (only before any row moved)
```

## Validation rules (from the spec)

- Only the platform owner confirms, cancels, restores, postpones, edits rules, saves R2 (FR-010, FR-021, FR-026).
- `hard`: reason 3–300 characters and `typed = rows_confirmed::text` (FR-011).
- A batch never handles more than `rows_confirmed` rows and never a row outside its groups' frozen ranges (FR-012).
- `ai_calls` rows with `retention_until >= now()` are never due and never in a batch (FR-024).
- `archive` requires `data_center_r2.last_test.ok = true` and the Vault secret present (US3 scenario 3).
- `restore_archive` refused when the clinic no longer exists (FR-019).

## Life rules

None for the new tables (they are the audit, FR-032). `data_attic` is emptied only by a confirmed action.
