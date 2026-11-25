# Server Contract: 021

Migrations are numbered from `20270115100000` (after the AI log's `20270110100100`). Live functions are patched at
exact anchors read from their live definitions (`pg_get_functiondef`) with the marker `(data center)`: raise when an
anchor is not found exactly once, skip when already applied. All functions are `security definer`,
`search_path = ''`, revoked from `public` and `anon`; server-only ones also from `authenticated`. A migration that
reached dev is never edited (fix forward). Each is dry-run on dev in a transaction ended by a forced raise before it
is applied (017–019 practice). **M2 is the one that stops the automatic deletes**; it is applied together with M1.

## Migrations

| # | File | What | Story |
|---|---|---|---|
| M1 | `20270115100000_data_center_tables.sql` | Tables of [data-model.md](../data-model.md) (`data_rules`, `data_due_groups`, `data_holds`, `data_batches`, `data_batch_groups`, `data_archive_files`, `data_attic`) with checks, RLS on, no policy, revoked; the 22 rules seeded (research §B; `on conflict do nothing`); `_data_due_where(rule_key)`; `data_due_scan()`; `platform_settings` keys; `app_config` switch name `data_center` | US1 |
| M1b | `20270115100050_data_center_reads.sql` | `platform_data_overview`, `platform_data_groups`, `platform_data_samples`, `platform_data_rules` (any platform admin) | US1 |
| M2 | `20270115100100_data_center_stop_deletes.sql` | `growth_nightly` anchor patch: the 21 removals replaced by comments, the scan call added (research R2). After it, the live function contains no `delete from` and no age-based `= null` | US1 |
| M3 | `20270115100200_data_center_audit_actions.sql` | `platform_audit` action check rebuilt from the live list with the actions of research R17 (own file: constraint rebuild) | US1 |
| M4 | `20270115100300_data_center_actions.sql` | `platform_data_confirm`, `platform_data_cancel`, `platform_data_retry`, `data_batch_step` (hard, soft, column, restore from attic) with the prep steps, `platform_data_restore` (attic), `growth_tick` anchor patch (marker `(data center) tick`, SQL part) | US2 |
| M5 | `20270115100400_data_center_r2.sql` | `platform_r2_set`, `platform_r2_status`, `r2_credentials()` (service role), `data_archive_claim`, `data_archive_rows`, `data_archive_file_done`, `data_archive_group_done`, `data_archive_fail`, `data_restore_rows`; `growth_tick` patch extended (marker `(data center) archive`: the engine call) | US3, US4 |
| M6 | `20270115100500_data_center_ai_calls.sql` | `ai_calls` paths in `data_batch_step` / `data_archive_file_done` (stub, reviews), `ai_call_get` anchor patch (archived stub), `platform_data_rule_set` floor check | US5 |
| M7 | `20270115100600_data_center_rules.sql` | `platform_data_rule_set`, `platform_data_postpone`, auto-approve at the end of `data_due_scan` (R15) | US6 |

File numbers follow the order of application; a later story built earlier takes the earlier number.

## Database functions

| Function | Called by | Does |
|---|---|---|
| `_data_due_where(rule_key)` | every function below | The fixed `where` fragment of a rule (age on `time_column`, `extra` condition, `ai_calls` retention), built with `format('%I')` from the rule's columns; never text from the console |
| `_data_owner_need()` | every change | The caller is a platform admin with `is_owner`, else `not_allowed`; returns the user id. Service role / engine passes as `null` only inside `data_due_scan` auto-approve |
| `data_due_scan()` | `growth_nightly` | Research R3: per enabled rule, upsert groups (rows, bytes "about", oldest, newest, first due, last checked), skip held / in-batch ranges, close emptied groups, mark groups of deleted clinics; auto-approve (M7); write `platform_settings.data_center_summary`; each rule in its own `begin … exception` (`data_scan_failed` once an hour). Removes nothing. Server only |
| `platform_data_overview()` | console | Per table of any rule and the always-kept tables (`patients`/`contacts`, `visits`, `invoices`, `payments`, `messages`, `events`, `audit_log`, `platform_audit`, `data_attic`): rows (`reltuples`, exact `count(*)` for rule tables under 1 M), size (`pg_total_relation_size`), due rows and bytes, rule key or "kept forever"; plus the summary and the database total (`pg_database_size`). Any platform admin |
| `platform_data_groups(rule default null, org default null, state default 'due')` | console | Groups with clinic name, rule note, allowed actions, `on_devices`, default action. Any platform admin |
| `platform_data_samples(group_id, limit default 20)` | console | Up to 20 due rows, oldest first, `to_jsonb(row)` with every string value cut to 200 characters; `ai_calls` without `request` headers (none hold a key, research of 017) |
| `platform_data_confirm(group_ids uuid[], action text, reason text default null, typed text default null)` | console | Owner only. All groups of one rule, state `due`; action allowed by the rule; `archive` needs R2 tested; `hard` needs reason 3–300 and `typed = sum(rows)`; freezes each group's range and count (R4); creates the batch (`waiting`) and its groups; groups `in_batch`; `platform_audit data_confirmed`. Errors: `not_allowed`, `already_confirmed`, `not_due`, `action_not_allowed`, `r2_not_ready`, `reason_required`, `typed_mismatch` |
| `platform_data_cancel(batch)` | console | Owner; only `waiting` with `rows_done = 0`; groups back to `due`; audited |
| `platform_data_retry(batch)` | console | Owner; `failed` or `reconfirm` (with the new count typed again for `hard`) → `running`; audited |
| `data_batch_step(batch)` | `growth_tick` | Research R6: advisory lock, next ≤ 5,000 keys `for update skip locked`, count guard, prep, remove / move to attic / clear column / restore from attic, progress; ends the group and the batch (`done`, `platform_audit data_batch_done`). Server only |
| `platform_data_restore(batch)` | console | Owner. For a `done` `soft` batch: a `restore_attic` batch; for a `done` `archive` batch: a `restore_archive` batch (refused for a deleted clinic); audited `data_restore_confirmed` |
| `platform_data_history(before default null, limit default 50)` | console | Batches with groups, files count, actor names, prefix, errors |
| `platform_r2_set(settings jsonb)` | console via `platform-admin r2_set` | Owner. Validates (account id 32 hex, bucket 3–63 `[a-z0-9-]`, key id 32 hex, secret 64 hex, jurisdiction); `vault.create_secret` / `update_secret` of `r2_credentials`; display copy without the secret (last 4 only); clears the last test; `platform_audit r2_settings_set` (no value). Write-only |
| `platform_r2_status()` | console | Display copy and last test |
| `r2_credentials()` | `data-center` (service role) | The Vault JSON. Revoked from `authenticated` |
| `data_r2_test_result(ok boolean, detail jsonb)` | `data-center test` | Writes the last test into the display copy; `platform_audit r2_tested` |
| `data_archive_claim()` | `data-center work` | Next archive or archive-restore batch group with `lease_until < now()`, `for update skip locked`; sets lease 3 min; returns batch, group, rule, table, key columns, range, `next_file`, `last_key`, prefix, environment |
| `data_archive_rows(batch_group, after_key jsonb, max_rows int default 5000, max_bytes int default 8388608)` | `data-center work` | The next rows of the frozen range in key order as JSON lines text (`to_jsonb(row)::text`), with count, first and last key; stops at either limit |
| `data_archive_file_done(batch_group, file jsonb)` | `data-center work` | In one transaction: count the range `[first_key, last_key]` = `file.rows` (else raise `rows_changed`); prep; delete (or stub for `ai_calls`); insert `data_archive_files` (`removed`); progress; renew lease |
| `data_archive_group_done(batch_group, manifest_sha256)` | `data-center work` | Group `done`; batch `done` when all are; audited |
| `data_archive_fail(batch_group, error jsonb, orphan jsonb default null)` | `data-center work` | Attempts + 1; `failed` after 3 or on a 4xx; records an orphan file; audited `data_batch_failed` |
| `data_restore_rows(batch, table, lines jsonb)` | `data-center work` (archive restore) | `jsonb_populate_record` insert `on conflict do nothing`, counts restored / already there / refused (first error kept); `ai_calls`: re-fill the stub by id |
| `platform_data_rule_set(rule_key, changes jsonb)` | console | Owner. `age ≥ floor` (`ai_calls` ≥ 1 year), `default_action` allowed, `enabled`, `auto_approve` (needs `typed = 'AUTO ' || rule_key` to turn on), `note`; `platform_audit data_rule_set` with old and new |
| `platform_data_postpone(group_ids uuid[], days int)` | console | Owner; 30, 90 or 365; `data_holds` + group `postponed`; audited |
| `growth_nightly()` (patched) | `pg_cron` 01:15 UTC | Without the 21 removals; calls `data_due_scan()` |
| `growth_tick()` (patched) | `pg_cron` every minute | When the `data_center` switch is on: ≤ 4 `data_batch_step` / 20 s; one `_engine_call('data_center', 'data-center', {"action":"work"})` while an archive or archive-restore batch is open |

## Edge Functions

**`data-center`** (new; `verify_jwt` off; deploy with `--no-verify-jwt`, as 017's engine functions):

| Entry | Action | Does |
|---|---|---|
| engine (`x-engine-secret`, `engine_secret_ok`) | `work` | Research R10 and R13: loop until done or 110 s: claim, read rows, gzip (`CompressionStream`), SHA-256, PutObject with `x-amz-checksum-sha256`, HeadObject + GetObject verify, `data_archive_file_done`; manifest at the end; restore: GetObject, verify against the file's sha256, gunzip, `data_restore_rows` in chunks of 1,000. R2 errors: 5xx/network retried 3× (1 s, 4 s, 15 s), 403 → `key_refused`, 404 bucket → `bucket_not_found` |
| console (platform owner token) | `test` | PutObject + GetObject of `v1/<env>/_test/<iso time>.txt` with a checksum; `data_r2_test_result`; answers `ok` or the code |
| console (platform admin token) | `peek` | `{batch_group}`: the first file, verified, first 50 lines, values cut to 200 characters |

`_shared/r2.ts`: `r2Client(creds)` (aws4fetch `AwsClient`, `service: "s3"`, `region: "auto"`), `putObject(key, bytes,
sha256b64, contentType)`, `headObject(key)`, `getObject(key)`, `objectKey(...)`; `_shared/jsonl_gz.ts`:
`gzipLines(text) → Uint8Array`, `gunzipLines(bytes) → string[]`, `sha256(bytes) → {hex, b64}`.

**`platform-admin`** (existing) gains console actions that run as the caller (the database checks rights):
`data_overview`, `data_groups`, `data_samples`, `data_confirm`, `data_cancel`, `data_retry`, `data_restore`,
`data_history`, `data_rules`, `data_rule_set`, `data_postpone`, `r2_status`, `r2_set` (the secret goes straight to
`platform_r2_set`; never logged or returned).

## Sync streams

No change. Rows removed or moved to the attic leave devices through PowerSync's normal removal (research R7); no new
table is published.

## Runbook (`docs/SUPABASE.md`)

A "Slice 021" section: the tables, the rules and their ages, the scan, the batch step, the archive function and its
secret, the switch, the R2 setup steps (owner action B1–B2), the 019 M7b status correction, and a new **§4
convention**: "No job deletes or clears data by age. A life rule is a row in `data_rules`; removal happens only in a
confirmed batch (specs/021)."
