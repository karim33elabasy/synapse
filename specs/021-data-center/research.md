# Research: 021 Data center

Sources are Cloudflare's, Supabase's, MDN's and the repository's own unless marked "third party". Read on
**2026-11-25**. "Unverified" means not confirmed in an official document or on dev; each such point names the trial
of [quickstart.md](quickstart.md) (T1–T4) that settles it before anything depends on it. The live state of dev was
read on 2026-11-25 through the Supabase MCP (read-only queries).

## A. What changed against the input and the runbook

| The input / runbook said | Research found | Decision |
|---|---|---|
| 019's night patch `20270105100610_growth_nightly` is "written, not applied" (`docs/SUPABASE.md` Slice 019, change log 2026-11-25) | On dev the live `growth_nightly()` contains the marker `(growth) nightly` and **19** `delete from` statements (12 from 016/017, 3 from 018, 4 from 019) | All 21 removals of §B are live. The runbook line is corrected in the polish task. M1 of this spec removes them all from the live function (R2) |
| "`ai_calls` being built now" | `20270110100000_ai_log` is applied on dev: `retention_until` (+1 year), `deleted_at`, `archived_at`, `archive_ref` and a partial index `ai_calls_retention_idx (retention_until) where deleted_at is null` exist; `ai_calls_list` / `ai_call_get` already skip `deleted_at`; `ai_call_reviews.call_id` references `ai_calls(id)` | Soft delete of AI calls uses `deleted_at`; archive keeps a stub row (R14); hard delete removes reviews first (R6) |
| "Grep for every automatic delete" | 11 database functions contain `delete from` (dev, 2026-11-25): `growth_nightly` (19) is the only scheduled one; `growth_tick` has none; the other cron jobs (`expire-approvals`, `close-past-booking-conflicts`) only update statuses. Edge Functions remove nothing on a schedule (`platform-admin delete_clinic` removes logo files after a typed, manual clinic deletion) | Inventory §B (scheduled, replaced) and §C (normal actions, kept) |
| "PowerSync deletes propagate to devices" | Of the 22 rule tables only 6 are synced: `flow_runs` (`is_recent`, `in_reports`), `ad_spend_days` (`is_recent`), `growth_alerts` and `growth_weekly_reports` (`is_recent`), and **unwindowed** `flow_step_stats` and `growth_suggestion_marks` | Only the two unwindowed tables can make rows vanish from a PC's reports; the dialog warns (R7) |
| "Summaries" | `tag_history` and `conversation_ratings` are folded into `tag_history_monthly` / `conversation_ratings_monthly` in the same statement as the delete. **Nothing reads the two monthly tables** (grep of migrations and `lib/`) | The fold moves into the batch step and runs for every action (R6), so the monthly tables stay complete whatever the owner chooses |
| Dev data for row estimates | Dev is almost empty (largest rule table `cron.job_run_details`: about 2,500 rows, 0.6 MB; most others 0 rows) | Volumes in §B are estimates from the product's own numbers; trial T1 measures them on the first pilot month |
| R2 integrity: "SHA-256 / ETag" | Cloudflare R2 release notes 2023-06-16: "S3 putObject now supports sha256 and sha1 checksums"; 2023-06-21: "Multipart ETags are now MD5 hashes"; the S3 compatibility page lists `Content-MD5` for PutObject; nothing documents the single-part ETag as MD5 for the S3 API (unverified) | Send `x-amz-checksum-sha256` (R2 refuses a mismatch) **and** verify by reading the file back (R11). The ETag is recorded, never relied on |
| Edge Function limits | Supabase: 256 MB memory, **2 s CPU per worker** (async I/O excluded), wall clock 150 s free / 400 s paid, idle timeout 150 s | Files of ≤ 5,000 rows or ≤ 8 MB uncompressed; one run works ≤ 110 s and returns; the minute tick calls again (R10) |

## B. Inventory: every automatic removal today (all in `growth_nightly`, `pg_cron` `growth-nightly` 01:15 UTC)

"Where" is the migration that wrote the statement (the live function is the sum of 016's
`20261215100200_growth_jobs`, re-created by 017's `20261220100200_engine_jobs`, patched by 018's
`20261230100300_ads_pull_jobs` at marker `(ads) pull` and by 019's `20270105100610_growth_nightly` at marker
`(growth) nightly`). Rows per month are **estimates per clinic** for a busy pilot clinic (about 3,000 WhatsApp
messages, 1,500 contacts, 20 live ads, 15 flows a month) and **for 10 clinics**; bytes from typical row widths
(unverified, T1). "Sync" says whether devices hold the rows today.

| # | Table (rule key) | Current automatic rule | Where (migration, marker) | Prep in the same step | Sync | Rows / month (1 → 10 clinics) | Size / month (10 clinics) |
|---|---|---|---|---|---|---|---|
| 1 | `wa_raw_events` (`wa_raw_events`) | delete `received_at` older than **7 days**, 20×5,000 a night | 016 `growth_jobs` §2; 017 `engine_jobs` | — | no | 9,000 → 90,000 (inbound + 2–3 status webhooks per outbound) | ~180 MB (raw JSON ~2 KB) |
| 2 | `tag_history` (`tag_history`) | delete `at` older than **12 months** (month start), ≤ 50,000 a night, **folded** into `tag_history_monthly` | 016 §4; 017 | fold into `tag_history_monthly` | no | 3,000 → 30,000 | ~6 MB |
| 3 | `engine_queue` (`engine_queue`) | delete `processed_at` older than **7 days**, 20×5,000 | 017 `engine_jobs` | — | no | 5,000 → 50,000 (up to 1,500 more a night per clinic with an "every night" flow) | ~15 MB |
| 4 | `engine_seen` (`engine_seen`) | delete `at` older than **12 months** | 017 | — | no | 3,000 → 30,000 | ~4 MB |
| 5 | `rule_fires` (`rule_fires`) | delete `at` older than **90 days** (after `rules.fired_30d` is recounted) | 017 | — | no | 3,000 → 30,000 | ~6 MB |
| 6 | `flow_sends.variables` (`flow_sends_variables`, column) | set **null** when `created_at` older than **30 days** | 017 | — | no | 2,000 → 20,000 rows touched | ~4 MB freed |
| 7 | `flow_sends` (`flow_sends`) | delete `created_at` older than **12 months** | 017 | `flow_tasks.send_id = null` for those sends | no | 2,000 → 20,000 | ~8 MB |
| 8 | `flow_runs` (`flow_runs`) | delete `ended_at` older than **12 months** and no `flow_sends` left | 017 | `flow_tasks.run_id = null` | yes, but only `is_recent` (90 days) / `in_reports` (200 days): never on a PC by then | 800 → 8,000 | ~3 MB |
| 9 | `flow_step_stats` (`flow_step_stats`) | delete `day` older than **24 months** | 017 | — | **yes, unwindowed (`automation`)** | 1,500 → 15,000 | ~3 MB |
| 10 | `spend_days` (`spend_days`) | delete `day` older than **24 months** | 017 | — | no | 30 → 300 | < 0.1 MB |
| 11 | `ai_usage` (`ai_usage`) | delete `day` older than **24 months** | 017 | — | no | 30 → 300 | < 0.1 MB |
| 12 | `conversation_ratings` (`conversation_ratings`) | delete `at` older than **12 months** (month start), **folded** into `conversation_ratings_monthly` | 017 | fold into `conversation_ratings_monthly` | no | 1,500 → 15,000 | ~3 MB |
| 13 | `cron.job_run_details` (`cron_history`, platform) | delete `end_time` older than **7 days** | 016 §7; 017 (the anchor 019 patches before) | — | no | platform: ~46,000 (`growth-tick` 43,200 + `expire-approvals` 2,880 + 2 nightly) | ~12 MB |
| 14 | `ad_spend_days` (`ad_spend_days`) | delete `day` older than **25 months** | 018 `ads_pull_jobs` `(ads) pull` | — | yes, only `is_recent` (13 months): never on a PC by then | 600 → 6,000 | ~2 MB |
| 15 | `ad_pull_runs` (`ad_pull_runs`) | delete `started_at` older than **12 months** | 018 | — | no | 60 → 600 | < 0.5 MB |
| 16 | `ad_outcomes` (`ad_outcomes`) | delete `created_at` older than **12 months** | 018 | — | no | 300 → 3,000 | ~3 MB |
| 17 | `ad_outcomes.meta_answer` (`ad_outcomes_answer`, column) | set **null** when answered more than **7 days** ago | 018 | — | no | 300 → 3,000 rows touched | ~1 MB freed |
| 18 | `wa_quality_readings` (`wa_quality_readings`) | delete `read_at` older than **90 days** | 019 `growth_nightly` `(growth) nightly` | — | no | 30 → 300 | < 0.1 MB |
| 19 | `growth_alerts` (`growth_alerts`) | delete closed (`closed_at` not null) older than **12 months** | 019 | — | yes, only `is_recent` (90 days after closing): never on a PC by then | 20 → 200 | < 0.1 MB |
| 20 | `growth_suggestion_marks` (`growth_suggestion_marks`) | delete `created_at` older than **12 months** | 019 | — | **yes, unwindowed (`growth`)** | 10 → 100 | < 0.1 MB |
| 21 | `growth_weekly_reports` (`growth_weekly_reports`) | delete `week_start` older than **25 months** | 019 | — | yes, only `is_recent` (52 weeks): never on a PC by then | 4 → 40 | < 0.1 MB |
| 22 | `ai_calls` (`ai_calls`, platform, **new rule**) | none (kept; `retention_until = created_at + 1 year`) | `20270110100000_ai_log` | reviews first on hard delete; stub on archive (R14) | no | platform: ~3,000 (a few rating batches a day per clinic) | ~60 MB (full source, request, answer ≈ 20 KB) |

**Summary:** 21 automatic removals, all in one function (`growth_nightly`), all live on dev: 19 row deletes over 18
public tables plus pg_cron's history, and 2 column clears; 2 of the deletes fold into monthly counts first and 2 unlink
call tasks first. Plus one new rule (`ai_calls`, 1 year). Expected growth once nothing is deleted: **about 300,000 rows
and 300 MB a month for 10 clinics**, of which `wa_raw_events` is ~60% and `ai_calls` ~20%. On the free plan (500 MB
database) this is a real limit within 1–2 months for busy clinics, which is why US1 shows sizes every morning and why
archive (US3) is P1.

**Not retention, unchanged:** the nightly `is_recent` / `in_reports` flags (messages, conversations 30 days; runs and
tasks 90 days; runs in reports 200 days; ad spend 13 months; alerts 90 days; weekly reports 52 weeks) decide what
devices keep. They remove nothing on the server (§D).

## C. Removals that are part of a normal action (kept; owner list item 13)

Found by listing every function whose live definition contains `delete from` on dev (11 functions):

| Function | What it removes | Why it stays |
|---|---|---|
| `_untag` (016) | a `contact_tags` row when a tag ends or is removed (also the nightly "temporary tag ran out" and "lead tag on a non-lead") | current state of a person; every change is written to `tag_history` first (which is itself a rule, §B 2) |
| `link_lead` (016) | the lead's `contact_tags` when it is linked to a patient | the tags move to the patient in the same call |
| `merge_contacts` (016, 018) | the merged person's duplicate `contact_tags`, and the later of two identical `ad_outcomes` | a merge, recorded in `audit_log` |
| `_engine_listeners_rebuild` (017) | the clinic's `engine_listeners` cache, rebuilt at once | a derived cache |
| `record_money` (007) | a `review_flags` row `over_discount_limit` when an approval now covers it | the flag was raised by an earlier line of the same invoice; the approval is the record. *Candidate for "resolve instead of delete" (backlog)* |
| `platform_disconnect_whatsapp` (016), `ads_disconnect` (018) | the connection's Vault secrets and their ids | secrets must not outlive the connection |
| `ads_go_live` (018) | the sample account's rows when a clinic leaves sample mode | sample data only |
| `admin_delete_clinic` (console) and `platform-admin delete_clinic` (Edge) | the whole clinic, its staff accounts and logo files | manual, typed clinic name and reason, audited; "archive the clinic first" goes to the backlog |
| `admin_remove_platform_admin` | a platform admin row | manual, audited |

## D. Device-local removals (kept; owner list item 12)

- **PowerSync windows:** a row leaving a stream's query (`is_recent`, `in_reports`) is removed from the PC by the
  sync client. The server keeps it. Copies, not data.
- **App-local tables** (`lib/`): `device_settings`, `member_sessions`, `local_counters`, `device_registration`,
  `upload_queue`, `sync_issues` rows are deleted by the app as part of their own logic (signing out, a finished
  upload, a resolved issue); these tables never sync to the server.
- **Temporary files:** `inbox_media_store.discardAll` (opened media copies), `PracticeSandbox.cleanupOnStart`
  (the practice copy of the database), `ModelStore` (voice model staging), `upload_queue` (a file after its upload).
- **Soft delete in the app** (`_deleted = TRUE` → server `deleted_at`) is a user action, already a soft delete.
- **Development only:** `deleteDevOnly` refuses outside dev tools.

## E. Decisions

**R1. Rules as data (`data_rules`), groups computed nightly (`data_due_groups`), never deleting.** One row per rule of
§B with: `rule_key`, `table_schema`, `table_name`, `kind` (`rows` | `column`), `time_column`, `age` (interval),
`floor` (interval; the shortest age the console accepts), a fixed `extra` condition key (`ended_no_sends`,
`closed`, `answered`, `processed`, none) interpreted by code (never SQL text from the console), `key_columns`
(`{id}` or the composite primary key), `org_column` (`org_id`, or null for platform tables), `prep` key
(`fold_tag_history`, `fold_ratings`, `unlink_send`, `unlink_run`, `ai_reviews`), `on_devices` (`none`,
`windowed`, `unwindowed`), `allowed_actions`, `default_action`, `enabled`, `auto_approve` (false), `soft_mode`
(`deleted_at` | `attic` | none for columns and pg_cron). The due predicate of each rule lives in one SQL function
`_data_due_where(rule_key)` returning a fixed `where` fragment built from the rule's columns and its `extra` key, so
the scan, the samples, the batch work and pgTAP use the same text.
*Why:* the owner can see and tune rules (US6) without code; the predicates stay reviewed code.
*Rejected:* a free-text `where` in the table (SQL injection surface on a security-definer function); one function
per table (22 copies of the same loop).

**R2. Removing the 21 removals from the live `growth_nightly`.** Migration M2 reads `pg_get_functiondef`, and for each
removal replaces its exact statement (anchor text read from the live definition, each must occur exactly once;
raise otherwise) by a comment `-- (data center) <rule_key>: due, not deleted (specs/021)`. The flags, folds' sources,
counters, engine work, spend pull, wa_health call and late entries stay. The two unlink updates
(`flow_tasks.send_id/run_id = null`) and the two folds move into the batch step (R6). Then it appends, before the
anchor `-- (growth) nightly` block's end, one call `perform public.data_due_scan();` in its own `begin … exception`
(one `platform_audit data_scan_failed` an hour). Marker `(data center)`; skips when already applied. A pgTAP check
asserts the live function contains no `delete from` and no `= null` on `variables` / `meta_answer`.
*Why:* the anchor-patch convention of 017–019; one migration flips the behaviour atomically.
*Note:* 019's M7b is live; future specs that patch `growth_nightly` must not add deletes (runbook §4 convention, FR-004).

**R3. The nightly scan `data_due_scan()`.** For each enabled rule: `insert … on conflict (rule_key, org_key, month) do
update` of `count(*)`, `min/max(time_column)`, estimated bytes (`count × avg row width` from `pg_stats`/
`pg_column_size` of a 200-row sample, labelled "about"), `last_checked_at`; `first_due_at` kept. Rows excluded: in
an open batch's frozen range (R4), in `data_holds` (postponed or restored, key range by month), and for `ai_calls`
younger than `retention_until`. Groups whose count fell to 0 close as `cleared`. Each rule in its own
`begin … exception`. Uses existing indexes on the time columns (all of §B have one, or a primary key starting with
`org_id, day`); `ai_calls` uses `ai_calls_retention_idx`. Budget: < 5 min for 10 clinics × 12 months (T3).
Auto-approve (R15) runs at the end of the scan. The scan writes `platform_settings.data_center_summary`
(groups, rows, bytes, running, failed, `at`) read by the console's Overview.

**R4. Batches (`data_batches`) and their groups (`data_batch_groups`).** Confirming creates one batch per action with
one or more groups; each group gets a **frozen range**: `org_key`, `month_start`, `month_end`, and `upper_bound =
least(month_end, now() - age)` at confirmation, plus `rows_confirmed`. The batch's work only touches rows matching the
rule predicate **and** the frozen range. Before removing, each step checks `count(rows in range) ≤ rows_confirmed −
rows_done` (otherwise state `reconfirm` and stop: FR-012). States: `waiting` → `running` → (`verifying` for archive)
→ `done` | `failed` | `paused` | `reconfirm` | `cancelled` (owner, only before any row moved). A group may belong to
one open batch only (partial unique index on `data_batch_groups (group_id) where open`).

**R5. Soft delete.** `ai_calls` has `deleted_at` and every reader already filters it: soft delete sets `deleted_at`
(and restore clears it). The other 19 row tables have no `deleted_at`, and adding one would require patching every
reader (019's `growth_report` reads `flow_runs`/`flow_step_stats`, 018's report reads `ad_spend_days`, sync streams, …).
Decision: **move the rows into `data_attic`** (`batch_id`, `rule_key`, `table_name`, `org_id`, `row_key jsonb`,
`row jsonb` = `to_jsonb(t.*)`, `moved_at`), server-only (RLS on, no policy, revoked). Rows leave their table, so every
screen, report and device stops seeing them with no reader change; they stay in the database; restore =
`insert … select (jsonb_populate_record(null::<table>, row)).* … on conflict do nothing`. Column rules (§B 6, 17)
and pg_cron history have no soft delete (`allowed_actions` = hard, archive).
*Rejected:* `deleted_at` on 19 tables (large, risky patch surface); a second schema with typed copies (DDL per table
to maintain on every column change).
*Cost:* attic rows take about the same space as before (jsonb, TOASTed); the dialog says "frees no space".

**R6. Executing hard delete, soft delete and column clears in SQL (`data_batch_step(batch)`).** Called from
`growth_tick` (marker `(data center) tick`) while a batch is `waiting`/`running` with action `hard`/`soft` (or a
restore from the attic), at most 4 steps and 20 s a minute. Each step, in one transaction: `pg_try_advisory_xact_lock(
hashtextextended('data_batch:' || id, 0))` (skip if taken); select the next ≤ 5,000 keys of the range in key order
`for update skip locked`; run the rule's **prep** for exactly those keys (in this fixed order per rule: `ai_calls`:
delete `ai_call_reviews` of those calls (hard) — kept for soft and archive-stub; `flow_sends`: `flow_tasks.send_id =
null`; `flow_runs`: `flow_tasks.run_id = null` (runs with sends are not due by the predicate); `tag_history` /
`conversation_ratings`: fold into the monthly table with the same SQL as today); then `delete … returning` (hard),
`insert into data_attic … ; delete` (soft), or `update set col = null` (column); add the returned count to
`rows_done`. Idempotent and resumable: a step that fails rolls back whole; the next step re-selects what is left.
Never more than `rows_confirmed`.

**R7. Sync impact.** Hard delete, soft delete (attic) and archive all remove the row from its table; PowerSync sends
the removal to devices that hold it. For windowed tables (§B 8, 14, 19, 21) no device holds rows that old. For
`flow_step_stats` (24 months) and `growth_suggestion_marks` (12 months), synced unwindowed, the rows disappear from
PCs: the automation screens' per-step numbers and the suggestion marks of those months. The dialog says so
(`on_devices = 'unwindowed'`), and the rule's default for `flow_step_stats` is archive. Bring back re-inserts the rows
and PowerSync sends them again. `ai_calls` soft delete changes no stream (server-only). No device writes any rule
table row older than its age (they are server-written or past the merge window), so no upload can resurrect a removed
row. The work runs in steps of ≤ 5,000 rows so one PowerSync checkpoint never carries a huge diff.

**R8. Cloudflare R2 from a Supabase Edge Function.** R2's S3 API at `https://<ACCOUNT_ID>.r2.cloudflarestorage.com`,
SigV4 region `auto` (Cloudflare, *S3 API compatibility*). Client: **`aws4fetch`** (Cloudflare's own example for
Workers: "no Node.js dependencies … uses the fetch and SubtleCrypto APIs"), imported as `npm:aws4fetch@1.0.20` (pin
checked at T2), wrapped in `supabase/functions/_shared/r2.ts` (`put`, `head`, `get`, `testWrite`). Operations used:
PutObject (with `x-amz-checksum-sha256`, `content-type: application/gzip` or `application/json`), HeadObject,
GetObject, and for Test a PutObject + GetObject of `v1/<env>/_test/<timestamp>.txt` (left in place: Synapse never
deletes in R2, FR-023).
*Rejected:* AWS SDK v3 (heavy, Node polyfills, CPU at cold start); hand-written SigV4 (about 80 lines; kept as the
fallback if T2 finds a problem with the package).

**R9. Format and layout.** **gzip-compressed JSON Lines**: one line per row, `to_jsonb(row)` as Postgres renders it
(timestamps ISO with zone, numerics as numbers, `bigint` money as numbers, jsonb as is, bytea none in these tables),
written by the server function `data_archive_rows` so the Edge Function never shapes rows. Compression with the web
standard `CompressionStream('gzip')` (MDN: Baseline since May 2023; Deno implements it; T2 confirms on Supabase's
runtime). Files: `part-00001.jsonl.gz` … of ≤ 5,000 rows or ≤ 8 MB uncompressed. Manifest `manifest.json` per batch
group: format version, environment, project ref, rule, table, clinic id and name, month, frozen range, columns with
types (from `information_schema.columns` at archive time), files (name, rows, bytes raw / gz, sha256 hex, first and
last key), totals, confirmed by / at, batch id. Layout:
`v1/<env>/<org_id | platform>/<table>/<yyyy-mm>/<batch_id>/part-NNNNN.jsonl.gz` and `…/manifest.json`. Clinic first
so one clinic's archives are one prefix (export or erase for that clinic later); month and batch keep each group
self-contained. Readable without Synapse: `zcat part-00001.jsonl.gz | head`, DuckDB `read_json_auto('…jsonl.gz')`.
*Rejected:* Parquet (needs a WASM writer in Deno, more CPU per file than the 2 s budget comfortably allows, type
mapping for jsonb columns; gains little at these volumes); CSV (jsonb columns and newlines).
*Ratio:* JSON of this kind compresses about 8–12× with gzip (unverified, measured at T2).

**R10. The archive work (`data-center` Edge Function, action `work`).** New function `supabase/functions/data-center`
(`verify_jwt` off; accepts the engine secret from `_engine_call`, or a platform admin's token for `test`,
`peek`, `restore`). `growth_tick` calls `_engine_call('data_center', 'data-center', {"action":"work"})` once a minute
while any batch is `waiting`/`running`/`verifying` with action `archive` or `restore_archive`. One run, until 110 s:
1. `data_archive_claim()` → one batch group and its next file number with a **lease** (`lease_until = now() + 3 min`,
   `for update skip locked`); none → return.
2. `data_archive_rows(batch_group, after_key, limit 5,000, max_bytes 8 MB)` → lines (text) + first/last key + count.
3. gzip in memory, SHA-256 (`crypto.subtle.digest`), PutObject with `x-amz-checksum-sha256` (base64); retry 3× with
   1 s, 4 s, 15 s on 5xx / network; 4xx → `failed` with R2's code.
4. **Verify:** HeadObject (`content-length` = gz bytes), GetObject, SHA-256 of the bytes equal, gunzip, count lines =
   rows, first and last line keys equal.
5. `data_archive_file_done(batch_group, file)` records the file (`data_archive_files`) and, **in the same
   transaction**, runs the rule's prep and deletes exactly the rows of keys `[first, last]` in the frozen range,
   checking the count equals the file's rows (else raise → nothing removed, the file stays as `orphan` and the group
   goes `failed` with "rows changed during archive").
6. Next file; when no rows are left, write `manifest.json` (PutObject + verify) and mark the group `done`.
A crash between 3 and 5 leaves an object with no `data_archive_files` row; the next run re-creates the same file name
(same rows, same bytes, PutObject overwrites) and verifies again. Lines are ordered by key so a file is reproducible.
CPU: gzip of 8 MB and two SHA-256 passes stay well under 2 s (unverified, T2 measures).

**R11. Integrity.** Three independent checks before any row leaves Supabase: (a) R2 itself refuses a PutObject whose
`x-amz-checksum-sha256` does not match the body (R2 release notes 2023-06-16); (b) a read-back of the whole object
with its own SHA-256; (c) the decompressed line count and first/last keys against the database count of the same
range, inside the delete's transaction. The file record keeps sha256, ETag (informational), bytes and rows; the
manifest repeats them, so a later auditor can check any file.

**R12. Credentials and cost.** Vault secret `r2_credentials` (JSON `{account_id, access_key_id, secret_access_key,
bucket, jurisdiction}`) written by `platform_r2_set(jsonb)` (platform owner; `vault.create_secret` /
`update_secret`, as `platform_ai_set_key`), read only by `r2_credentials()` (service role, revoked from
`authenticated`) for the Edge Function. Non-secret display copy in `platform_settings.data_center_r2` (account id,
bucket, key id's last 4, secret's last 4, saved by / at, last test result). The token should be an **Account token**
with **Object Read & Write** scoped to the one bucket (Cloudflare, *Authentication*: "you can scope your token to a
set of buckets"; the secret "You will not be able to access … again after this step"). Cost (Cloudflare, *R2
pricing*): Standard $0.015 / GB-month, Class A $4.50 / million, Class B $0.36 / million, **egress free**; free tier
10 GB-month, 1 M Class A, 10 M Class B a month. Expected: ~30–40 MB of archives a month for 10 clinics (300 MB raw at
~8–10×), a few hundred writes and reads → inside the free tier for years. Infrequent Access ($0.01 / GB-month, 30-day
minimum, $0.01 / GB retrieval, no free tier) is not worth it at this size. Limits: 5 GiB per single PutObject, keys ≤
1,024 bytes (Cloudflare, *Limits*), far above our files.

**R13. Restore.** *From the attic:* `data_restore_attic(batch)` in SQL steps (as R6) inserting
`jsonb_populate_record(null::<table>, row)` with `on conflict do nothing`, counting `restored` and
`already_there`, then deleting the attic rows of that step. *From R2:* the Edge Function action `work` also serves
`restore_archive` batches: per file GetObject → SHA-256 equal to the file record (else stop, "file damaged") →
gunzip → lines in chunks of 1,000 to `data_restore_rows(batch, table, lines jsonb[])` (same insert). Columns: unknown
keys are ignored by `jsonb_populate_record`, missing columns get null — the function then applies column defaults
for `not null` columns with a default; a row that still fails is counted `refused` with the first error (shown).
Refused when the clinic no longer exists (`organizations`). Restored ranges get a `data_holds` row for 90 days.
*Look inside:* action `peek` (platform admin) streams the first file, returns the first 50 lines (text cut to 200
characters per value). No query over archives (out of scope).
`ai_calls` archive restore: re-fills `source`, `request`, `response`, `meta` of the stub rows by id and clears
`archived_at` / `archive_ref`.

**R14. `ai_calls`.** The predicate adds `retention_until < now()` and `deleted_at is null` (soft) — `floor` 1 year,
and `platform_data_rule_set` refuses an age below it (FR-024). Grouped as platform (`org_key = 'platform'`) per month
of `created_at` (a call has `org_ids[]`). **Archive keeps a stub:** the step uploads full rows, then `update ai_calls
set source = '{}', request = '{}', response = null, meta = meta - 'items' - 'sent' - 'results' …, archived_at = now(),
archive_ref = '<object key>#<line>'` instead of deleting — the AI log's list and `ai_agreement` read `purpose`,
`model`, `outcome`, tokens and `ai_call_reviews`, which stay; `ai_call_get` shows "archived" with the reference. Hard
delete removes `ai_call_reviews` of those calls, then the calls. Soft delete sets `deleted_at`.
*Owner decision 11.*

**R15. Auto-approve.** `data_rules.auto_approve` default false for all 22; setting it true needs the platform owner
and the typed text `AUTO <rule_key>` (`platform_data_rule_set`), audited with old and new. At the end of the scan, for
each auto-approved rule, each due group older than one night becomes a batch with the rule's default action,
`confirmed_by = null`, `auto = true`, `reason = 'auto-approved rule'`; a default of `archive` without working R2 is
skipped and reported in the summary; a default of `hard` runs only if the rule's default is `hard` (never escalates).

**R16. Rights.** Reading (`platform_data_overview`, `platform_data_groups`, `platform_data_samples`,
`platform_data_history`, `platform_data_rules`) needs `_platform_need(null, false)` (any platform admin). Every
change (`platform_data_confirm`, `platform_data_cancel`, `platform_data_restore`, `platform_data_postpone`,
`platform_data_rule_set`, `platform_r2_set`) needs the **platform owner** (`platform_admins.is_owner`), checked in
SQL (`_data_owner_need()`), and writes `platform_audit`. A clinic's hidden "Synapse team" member has no access. The
console hides the buttons for non-owners and says why.

**R17. Audit.** `data_batches`, `data_batch_groups` and `data_archive_files` are kept forever (no rule on them; they
are small: tens of rows a month). `platform_audit` gets new actions: `data_rule_set`, `data_confirmed`,
`data_auto_confirmed`, `data_batch_done`, `data_batch_failed`, `data_batch_paused`, `data_batch_cancelled`,
`data_reconfirm`, `data_postponed`, `data_restore_confirmed`, `data_restored`, `r2_settings_set`, `r2_tested`,
`data_scan_failed` — extended from the live check list by a constraint rebuild in its own migration (as 019's
`growth_audit_actions` and `ai_log_audit`). Each detail holds rule, clinic, months, rows confirmed / done, action,
archive prefix, file count, sha256 of the manifest.

**R18. The switch.** `app_config.switches` gets `data_center` (016's remote switch, console › Switches). Off: the
tick does not call `data_batch_step` or the Edge Function; batches show `paused`; the nightly scan still runs (it
removes nothing). On: everything continues.

**R19. Console UX** (details in [contracts/ui-contract.md](contracts/ui-contract.md)). A new nav entry **Data
center** with tabs Overview · Due · Running · History · Rules · Settings, following the existing console's look
(cards, tables, `.hint`, typed dialogs as in "Delete clinic"). The Overview page gains a "Data center" card with the
nightly summary.

## F. Sources (read 2026-11-25)

- Cloudflare, *R2 pricing* — developers.cloudflare.com/r2/pricing/ (Standard $0.015 / GB-month; IA $0.01; Class A
  $4.50 / M; Class B $0.36 / M; free tier 10 GB, 1 M A, 10 M B; egress free; IA 30-day minimum, $0.01 / GB retrieval).
- Cloudflare, *S3 API compatibility* — developers.cloudflare.com/r2/api/s3/api/ (endpoint
  `https://<ACCOUNT_ID>.r2.cloudflarestorage.com`; region `auto`; PutObject, HeadObject, GetObject implemented;
  `Content-MD5` listed).
- Cloudflare, *aws4fetch example* — developers.cloudflare.com/r2/examples/aws/aws4fetch/ (client construction,
  `service: "s3"`, `region: "auto"`; no Node dependencies).
- Cloudflare, *Authentication / API tokens* — developers.cloudflare.com/r2/api/tokens/ (Object Read & Write, bucket
  scope, Access Key ID = token id, secret shown once).
- Cloudflare, *R2 release notes* — developers.cloudflare.com/r2/reference/changelog/ (2023-06-16 PutObject sha256 /
  sha1 checksums; 2023-06-21 multipart ETags MD5; 2025-07-03 CRC-64/NVME).
- Cloudflare, *Limits* — developers.cloudflare.com/r2/platform/limits/ (5 GiB single-part upload, keys 1,024 bytes).
- Cloudflare, *Object lifecycles* — developers.cloudflare.com/r2/buckets/object-lifecycles/ (rules delete or move to
  IA; we add none).
- Cloudflare, *Bucket locks* — developers.cloudflare.com/r2/buckets/bucket-locks/ (prevent delete and overwrite by
  prefix for a period or indefinitely; override lifecycle; a locked bucket cannot be emptied). Owner decision 14.
- Supabase, *Edge Functions limits* — supabase.com/docs/guides/functions/limits (256 MB, 2 s CPU per worker,
  150 s / 400 s wall clock, 150 s idle).
- MDN, *CompressionStream* — developer.mozilla.org/en-US/docs/Web/API/CompressionStream (Baseline since May 2023).
- Repository: migrations listed in §B and §C; `docs/SUPABASE.md` Slices 016–019; `admin/index.html`;
  `supabase/functions/platform-admin/index.ts`; `lib/` (§D). Dev database read-only queries (2026-11-25): live
  `growth_nightly` (19 `delete from`, markers `(ads) pull` and `(growth) nightly`), `cron.job` (4 jobs), functions
  containing `delete from` (11), table sizes.

## G. Trial results

*Empty until the trials of quickstart.md run.*
