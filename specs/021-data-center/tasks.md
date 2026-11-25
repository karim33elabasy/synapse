---
description: "Tasks for 021 Data center (nothing deleted automatically; delete, hide or archive to R2 on the owner's confirmation)"
---

# Tasks: Data Center (Nothing Is Deleted Automatically; Review, Delete, Hide or Archive to Cloudflare R2)

**Input**: `specs/021-data-center/` (plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md). The
owner's decisions 1–17 are at the end of spec.md, all built on the proposed answer.

**Tests**: few, by the owner's instruction (constitution X as amended in 1.4.0), removal being the risky part. Only:
- the pgTAP file T004 (`supabase/tests/021_data_center.test.sql`), extended per story;
- the Deno test T021 (`supabase/functions/_shared/r2_test.ts`);
- the 016–019 pgTAP files run again (T008).

**Organization**: by user story, as in plan.md's phases. Tasks are deliberately large: one task is a whole piece a
person can try. **Everything builds and is tested on dev with the aged-rows seed of T001**; tasks marked **Owner
step** need Karim (an R2 bucket and token, the walk) and never block US1, US2 or US6.

**Conventions for every task** (as in 016–019):
- **Migration numbers** start at `20270115100000` and follow M1–M7 of
  [contracts/server-contract.md](contracts/server-contract.md); a migration that reached dev is never edited (fix
  forward). Dry-run each on dev in a transaction ended by a forced raise before applying. **M1 and M2 are applied in
  the same session** (the stop and the scan together).
- **Server functions.** Security definer, `search_path = ''`, revoked from `public` and `anon` (server-only ones also
  from `authenticated`). Patch live functions (`growth_nightly`, `growth_tick`, `ai_call_get`) at exact anchors read
  from `pg_get_functiondef` with the marker `(data center)`: raise when an anchor is not found exactly once, skip when
  already applied. Rights: reads `_platform_need(null, false)`; every change `_data_owner_need()` (platform owner).
- **Predicates.** Only `_data_due_where(rule_key)` builds a rule's `where` (identifiers with `format('%I')`); no text
  from the console ever reaches dynamic SQL.
- **Removal.** Only `data_batch_step` and `data_archive_file_done` remove rows; both in steps of ≤ 5,000 keys, under the
  batch's advisory lock, inside the frozen range, after the count guard, with the rule's prep first.
- **Secrets.** The R2 secret goes only to Vault (`platform_r2_set`) and out only to the Edge Function
  (`r2_credentials()`); never in a log, an audit row, an error or the console.
- **Console.** Plain JS in `admin/index.html` following its existing cards, tables, hints and the "Delete clinic"
  typed dialog; `node --check` clean; the browser never calls R2.
- **`docs/SUPABASE.md`** gets its "Slice 021" section in the same task as each backend change.

## Format: `[ID] [P?] [Story] Description`

---

## Phase 1: Setup

**Purpose**: aged rows to work on, the test skeleton, and the dry run of the stop.

- [ ] T001 Write `supabase/seed/data_center_sample/old_rows.sql` (for a throwaway sample clinic id passed as a psql variable; refuses a clinic not in sample mode; fixed ids `_uuid_v5(org || 'data_center_sample|…')`, safe to run again): for each of the 22 rules of research §B, rows aged past the rule spread over three months (e.g. 1,000 `wa_raw_events` per month aged 2–4 months, 500 `flow_sends` aged 13–15 months with `flow_tasks` pointing at some, ended `flow_runs` 13 months old with and without sends, `tag_history` and `conversation_ratings` 13–15 months, `flow_step_stats` 25 months, `ad_spend_days` 26 months, closed `growth_alerts`, marks, weekly reports, readings, `ad_outcomes` with `meta_answer` answered 10 days ago, `flow_sends.variables` 40 days old, `ai_calls` 13 and 11 months old with `ai_call_reviews`), plus fresh rows of each table that are not due; an undo block. `cron.job_run_details` is not seeded (the real job writes it).
- [ ] T002 [P] Create the empty pgTAP file `supabase/tests/021_data_center.test.sql` (plan count, `pg_temp` helpers: `count_of(table)`, `as_owner()`, `as_admin()`, `as_member()`; groups 1–6 as headers matching US1–US6); runs through `tool/pgtap_wrap.py`.
- [ ] T003 Run trial T4 of `specs/021-data-center/quickstart.md` (M1–M2 drafts and T001 in one rolled-back transaction on dev; counts before = after `growth_nightly()`; the function holds no `delete from`) and record the anchor list of the 21 removals as read from the live definition in `specs/021-data-center/research.md` §G.

**Checkpoint**: the seed loads; the stop is proven in a rolled-back run.

---

## Phase 2: Foundational (the stop and the scan; blocks every story)

- [ ] T004 Migration M1 `supabase/migrations/20270115100000_data_center_tables.sql`: tables `data_rules`, `data_due_groups`, `data_holds`, `data_batches`, `data_batch_groups`, `data_archive_files`, `data_attic` exactly as `specs/021-data-center/data-model.md` (checks quoted there: `rule_key` `^[a-z][a-z0-9_]{2,39}$`; `age >= floor`; `kind = 'column'` ⇔ `column_name is not null`; `default_action = any(allowed_actions)`; `ai_calls` floor ≥ 1 year; reason 3–300; `object_key` ≤ 1,024 bytes; `sha256` 64 hex; unique `(rule_key, org_key, month)`; partial unique open `group_id`), RLS on, no policy, revoked from anon and authenticated; the 22 rules seeded with today's ages and the floors and defaults of the data model (`on conflict do nothing`); `_data_owner_need()`; `_data_due_where(rule_key)` (research R1, every `extra` key); `data_due_scan()` (research R3: groups per rule, clinic or platform and UTC month, rows, bytes "about", oldest, newest, first due, last checked, holds and open ranges skipped, `cleared`, `clinic_deleted`, `platform_settings.data_center_summary`, one `data_scan_failed` an hour, removes nothing); `platform_settings` keys; switch name `data_center` in `app_config`. Apply to dev **with T005**. Add "Slice 021 — M1" to `docs/SUPABASE.md`.
- [ ] T005 Migration M2 `supabase/migrations/20270115100100_data_center_stop_deletes.sql`: `growth_nightly` anchor patch (marker `(data center)`) replacing each of the 21 removals of research §B (row deletes of `wa_raw_events`, `tag_history` with its fold CTE, `engine_queue`, `engine_seen`, `rule_fires`, `flow_sends` with its `flow_tasks.send_id` unlink, `flow_runs` with its `run_id` unlink, `flow_step_stats`, `spend_days`, `ai_usage`, `conversation_ratings` with its fold, `cron.job_run_details`, `ad_spend_days`, `ad_pull_runs`, `ad_outcomes`, `wa_quality_readings`, `growth_alerts`, `growth_suggestion_marks`, `growth_weekly_reports`; clears of `flow_sends.variables` and `ad_outcomes.meta_answer`) by `-- (data center) <rule_key>: due, not deleted (specs/021)`, keeping every flag, counter, engine and pull step; add `perform public.data_due_scan();` in its own `begin … exception` block; the returned json keeps its keys (`raw_deleted`, `queue_deleted` now 0). Each anchor read from the live definition (T003), each found exactly once or raise. Apply to dev with T004; correct `docs/SUPABASE.md` Slice 019's "M7b not applied" line (it is live) and add "Slice 021 — M2".
- [ ] T006 Migration M3 `supabase/migrations/20270115100200_data_center_audit_actions.sql`: rebuild `platform_audit`'s action check from the live list adding `data_rule_set`, `data_confirmed`, `data_auto_confirmed`, `data_batch_done`, `data_batch_failed`, `data_batch_paused`, `data_batch_cancelled`, `data_reconfirm`, `data_postponed`, `data_restore_confirmed`, `data_restored`, `r2_settings_set`, `r2_tested`, `data_scan_failed` (pattern of `20270110100100_ai_log_audit.sql`; a value already present is not added twice). Apply after review.
- [ ] T007 Extend T002 group 1 in `supabase/tests/021_data_center.test.sql`: with T001's seed, `growth_nightly()` leaves every rule table's count unchanged; the live definition has no `delete from` and no `variables = null` / `meta_answer = null`; one group per rule, clinic and month with the seed's counts, oldest and newest; a second scan adds no group; fresh rows are never in a group; `ai_calls` 11 months old not due; new tables unreadable by `authenticated`; `data_due_scan` not callable by `authenticated`.
- [ ] T008 Run `016_growth`, `017_engine`, `018_ads`, `019_growth` again on dev; adjust only expectations that asserted a nightly removal (none expected: research §A), recording any change in `docs/SUPABASE.md` Slice 021.

**Checkpoint**: from tonight nothing is removed on dev; due groups exist.

---

## Phase 3: User Story 1 - Nothing is removed by itself; the owner sees what is due (Priority: P1) 🎯 MVP

**Goal**: Karim opens the console and sees totals, what is due and the morning summary.

**Independent test**: the story's independent test; quickstart Q1–Q5.

- [ ] T009 [US1] Migration M1b `supabase/migrations/20270115100050_data_center_reads.sql` (read functions; additive, no removal): `platform_data_overview()` (rule tables and the always-kept tables: rows, `pg_total_relation_size`, due rows and bytes, rule or "kept forever", `pg_database_size`), `platform_data_groups(rule, org, state)`, `platform_data_samples(group_id, limit 20)` (oldest first; every string value cut to 200 characters), `platform_data_rules()`; any platform admin (`_platform_need(null, false)`). Apply to dev; "Slice 021 — reads" in `docs/SUPABASE.md`.
- [ ] T010 [US1] `supabase/functions/platform-admin/index.ts`: pass-through actions `data_overview`, `data_groups`, `data_samples`, `data_rules` (run as the caller; inputs validated: uuid, rule key pattern, state enum, limit ≤ 20); header comment updated. Redeploy `platform-admin`.
- [ ] T011 [US1] Console `admin/index.html`: nav **Data center** after "AI log"; page `data-page="datacenter"` with tabs Overview · Due · Running · History · Rules · Settings (hash-kept); Overview tab table and Due tab table with filters, selection limited to one rule, side panel with the 20 samples, rule note and "On the clinic's PCs"; action buttons rendered **disabled** with "Coming next" until US2 (non-owners: "Only the platform owner can confirm"); the Overview page's **Data center** card from `platform_settings.data_center_summary` ("N groups need your decision · rows · about MB", running, failed, database total, "Nothing is waiting for you"). Copy per `specs/021-data-center/contracts/ui-contract.md`. `node --check` clean.
- [ ] T012 [US1] Runbook convention: `docs/SUPABASE.md` §4 gains "No job deletes or clears data by age. A life rule is a row in `data_rules`; removal happens only in a confirmed batch (specs/021)"; the cron table row of `growth-nightly` rewritten ("marks due, removes nothing"). Walk Q1–Q5 on dev.

**Checkpoint**: MVP — nothing removed, everything due visible; Karim can stop here safely.

---

## Phase 4: User Story 2 - Delete for good or hide, recorded, and bring back from the attic (Priority: P1)

**Goal**: the owner frees or hides a due group and can undo a hide.

**Independent test**: the story's independent test; quickstart Q6–Q10.

- [ ] T013 [US2] Migration M4 `supabase/migrations/20270115100300_data_center_actions.sql`: `platform_data_confirm(group_ids, action, reason, typed)` (owner; one rule; groups `due`; action allowed; `hard` needs reason 3–300 and `typed = sum(rows)`; frozen `upper_bound = least(month + 1 month, now() − age)` and `rows_confirmed` per group; errors `not_allowed`, `already_confirmed`, `not_due`, `action_not_allowed`, `r2_not_ready`, `reason_required`, `typed_mismatch`), `platform_data_cancel`, `platform_data_retry`, `platform_data_history`, `platform_data_restore` (soft batches → `restore_attic`; 90-day hold), `data_batch_step(batch)` per research R6 (advisory lock; next ≤ 5,000 keys in key order `for update skip locked`; count guard → `reconfirm`; prep in fixed order: `fold_tag_history` / `fold_ratings` with today's SQL, `unlink_send`, `unlink_run`; then delete / move to `data_attic` / clear the column / restore from the attic with `jsonb_populate_record … on conflict do nothing`; progress; group and batch end with `platform_audit`); `growth_tick` anchor patch (marker `(data center) tick`: when the `data_center` switch is on, up to 4 steps and 20 s; else batches `paused`). Apply to dev; "Slice 021 — M4" in `docs/SUPABASE.md`.
- [ ] T014 [US2] `supabase/functions/platform-admin/index.ts`: `data_confirm`, `data_cancel`, `data_retry`, `data_restore`, `data_history` (validated: action enum `hard|soft|archive`, reason ≤ 300, typed ≤ 20 digits, ≤ 200 group ids). Redeploy.
- [ ] T015 [US2] Console: Due tab actions **Hide** and **Delete for good** with the dialogs of the UI contract (reason required and "Type N to confirm" for hard; the PCs warning when `on_devices = 'unwindowed'`; "frees no space" for hide); **Running** tab (progress, states, Cancel, Retry, Confirm again with the new count, 10 s refresh, paused banner); **History** tab (newest first, 50 a page, rows confirmed → done, by, reason, duration, Bring back for hidden batches, Delete for good / Archive of hidden rows). `node --check` clean.
- [ ] T016 [US2] Extend T002 group 2: hard delete of a `flow_sends` group (call tasks unlinked first, exact count, audit line with actor and reason); typed mismatch refused; non-owner refused; soft delete of `flow_step_stats` (rows in `data_attic`, gone from the table) and bring back (rows equal, hold 90 days, next scan skips them); `tag_history` fold written in the same step; column clear of `flow_sends.variables`; count guard (rows added inside the range → `reconfirm`, nothing extra removed); interruption: a step forced to fail mid-way leaves nothing half done and the next step finishes the batch with the exact total; two concurrent `data_batch_step` calls never process the same key; switch off → `paused`.
- [ ] T017 [US2] Device check (constitution II): on a PC synced as an `automation.view` member of the sample clinic, hide a `flow_step_stats` month (Q8) and see it leave the PC's automation numbers; bring it back and see it return. Record in `docs/SUPABASE.md` Slice 021.

**Checkpoint**: Q6–Q10 pass.

---

## Phase 5: User Story 3 - Archive to R2, verified, then removed (Priority: P1)

**Goal**: the owner archives a group to his R2 bucket with a checked copy.

**Independent test**: the story's independent test; quickstart Q11–Q13, Q16; trial T2.

- [ ] T018 [US3] Migration M5 `supabase/migrations/20270115100400_data_center_r2.sql`: `platform_r2_set(settings)` (owner; account id 32 hex, bucket `^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$`, key id 32 hex, secret 64 hex, jurisdiction `default|eu`; Vault `r2_credentials` create or update; display copy in `platform_settings.data_center_r2` with last 4 only; audit without values), `platform_r2_status()`, `r2_credentials()` (service role only), `data_r2_test_result`, `data_archive_claim()` (lease 3 min, `for update skip locked`), `data_archive_rows(batch_group, after_key, 5000, 8388608)` (JSON lines in key order, first/last key, count), `data_archive_file_done(batch_group, file)` (count of `[first_key, last_key]` in the frozen range = `file.rows` else raise `rows_changed`; prep; delete; `data_archive_files` row `removed`; progress), `data_archive_group_done`, `data_archive_fail` (3 attempts; orphan record), `data_restore_rows(batch, table, lines)`; `platform_data_confirm` accepts `archive` only when the last R2 test passed; `growth_tick` patch extended (marker `(data center) archive`: `_engine_call('data_center', 'data-center', {"action":"work"})` while an archive or archive-restore batch is open and the switch is on). Apply to dev; "Slice 021 — M5" in `docs/SUPABASE.md`.
- [ ] T019 [P] [US3] `supabase/functions/_shared/r2.ts` (`r2Client(creds)` with `npm:aws4fetch@1.0.20` `AwsClient({service: "s3", region: "auto"})`, endpoint `https://<account>.r2.cloudflarestorage.com` or the EU endpoint for jurisdiction `eu`; `putObject(key, bytes, sha256b64, contentType)` sending `x-amz-checksum-sha256`; `headObject`; `getObject`; error mapping 403 → `key_refused`, 404 bucket → `bucket_not_found`, network → `not_reachable`) and `supabase/functions/_shared/jsonl_gz.ts` (`gzipLines`, `gunzipLines` with `CompressionStream` / `DecompressionStream('gzip')`, `sha256` hex and base64 via `crypto.subtle`, `objectKey(env, orgKey, table, month, batchId, seq)` = `v1/<env>/<org_key>/<table>/<yyyy-mm>/<batch_id>/part-NNNNN.jsonl.gz`).
- [ ] T020 [US3] New Edge Function `supabase/functions/data-center/index.ts` (`verify_jwt` off): engine entry (`x-engine-secret` → `engine_secret_ok`) action `work` per research R10 (loop ≤ 110 s: claim → rows → gzip → SHA-256 → put with checksum, retries 1 s / 4 s / 15 s on 5xx → head + get + same SHA-256 + same line count and first/last keys → `data_archive_file_done`; manifest `manifest.json` (format version, environment, project ref, rule, table, clinic, month, range, columns with types, files, totals, confirmed by / at) written and verified at the end → `data_archive_group_done`; failures → `data_archive_fail`); console entry (platform owner token, `_data_owner_need` through an rpc) action `test` (put + get of `v1/<env>/_test/<iso>.txt`, `data_r2_test_result`). Never logs credentials or row content. Deploy with `--no-verify-jwt`.
- [ ] T021 [P] [US3] Deno test `supabase/functions/_shared/r2_test.ts`: the signed request carries `authorization` (`AWS4-HMAC-SHA256 Credential=<key>/<date>/auto/s3/aws4_request`), `x-amz-date`, `x-amz-content-sha256` and `x-amz-checksum-sha256` for a fixed body and clock; gzip → gunzip returns the same lines for 5,000 rows with Arabic text; SHA-256 hex and base64 of a known vector; `objectKey` shape. `deno test` passes.
- [ ] T022 [US3] `platform-admin`: `r2_status`, `r2_set` (the secret straight to `platform_r2_set`, never echoed). Console: **Settings** tab (form, Save, Test with the plain-words result, saved-by line, setup hint) and **Archive to R2** in the Due tab (dialog with the bucket prefix; disabled "Set up R2 first (Settings)" until a passing test); History rows show prefix (copy), files with rows, MB raw → gz and short sha256. `node --check` clean.
- [ ] T023 [US3] Run trial T2 with the owner's test bucket: Test; archive 12,000 seeded `wa_raw_events` rows (3 files + manifest); a deliberately wrong checksum refused with nothing removed; redeploy mid-batch and see it resume (Q13); CPU and wall time per file and the gzip ratio recorded in `specs/021-data-center/research.md` §G. **Owner step (B1–B2):** the bucket and the Object Read & Write token scoped to it, entered in the console by Karim.

**Checkpoint**: Q11–Q13 and Q16 pass with the test bucket.

---

## Phase 6: User Story 4 - Look inside and bring back from R2 (Priority: P2)

**Goal**: an archive can be read and restored.

**Independent test**: the story's independent test; quickstart Q14–Q15.

- [ ] T024 [US4] `data-center`: console action `peek` (any platform admin: first file of a batch group, verified against its sha256, first 50 lines, values cut to 200 characters) and the `restore_archive` path of `work` per research R13 (per file get → sha256 equal to `data_archive_files.sha256` else stop "file damaged" → gunzip → `data_restore_rows` in chunks of 1,000 → counts restored / already there / refused); `platform_data_restore` creates `restore_archive` batches for archive batches and refuses a deleted clinic (`clinic_deleted`). Redeploy.
- [ ] T025 [US4] Console History: **Look inside** panel (50 rows, monospace) and **Bring back** for archived batches with the dialog of the UI contract; restore results "restored · already there · refused (first error)". `node --check` clean.
- [ ] T026 [US4] Extend T002 group 4 (SQL side, with lines given as jsonb): `data_restore_rows` restores, keeps existing rows and counts them, ignores unknown keys, applies defaults for missing `not null` columns, refuses for a deleted clinic; restored range held 90 days. Walk Q14–Q15 with the test bucket.

**Checkpoint**: Q14–Q15 pass.

---

## Phase 7: User Story 5 - The AI call log: one year, then the same flow (Priority: P2)

**Goal**: `ai_calls` past one year can be archived (stub kept), hidden or deleted with its reviews.

**Independent test**: the story's independent test; quickstart Q17–Q19.

- [ ] T027 [US5] Migration M6 `supabase/migrations/20270115100500_data_center_ai_calls.sql`: in `data_batch_step` and `data_archive_file_done`, the `ai_calls` paths of research R14 (soft: `deleted_at = now()`; archive: full rows uploaded, then the stub: `source = '{}'`, `request = '{}'`, `response = null`, `meta` without `items`, `sent`, `results`, `archived_at`, `archive_ref = '<object key>#<line>'`; hard: `ai_call_reviews` of those calls deleted first and counted, then the calls); `data_restore_rows` re-fills stubs by id and clears `archived_at` / `archive_ref`; `ai_call_get` anchor patch (an archived call answers its stub with `archived: true` and `archive_ref`); `platform_data_rule_set` guard prepared (`ai_calls` age ≥ 1 year). Apply to dev; "Slice 021 — M6" in `docs/SUPABASE.md`.
- [ ] T028 [US5] Console AI log page: "archived" chip in the list; detail shows "Full call archived in R2 · Look inside" (peek of the call's file and line) instead of source / request / answer. `node --check` clean.
- [ ] T029 [US5] Extend T002 group 5: 11-month calls never due; archive keeps stubs and `ai_agreement` figures unchanged; soft delete hides calls from `ai_calls_list`; hard delete removes reviews then calls with both counts in History; a rule age below one year refused.

**Checkpoint**: Q17–Q19 pass.

---

## Phase 8: User Story 6 - Rules, postpone and auto-approve (Priority: P3)

**Goal**: the owner tunes the rules; auto-approve exists and stays off unless he types it on.

**Independent test**: the story's independent test; quickstart Q20–Q21.

- [ ] T030 [US6] Migration M7 `supabase/migrations/20270115100600_data_center_rules.sql`: `platform_data_rule_set(rule_key, changes)` (owner; `age ≥ floor`; `default_action` in `allowed_actions`; `enabled`; `note` ≤ 300; `auto_approve` true only with `typed = 'AUTO ' || rule_key`; audit old and new), `platform_data_postpone(group_ids, days in (30, 90, 365))` (hold + `postponed`; audit), auto-approve at the end of `data_due_scan` per research R15 (`auto = true`, `confirmed_by` null, `data_auto_confirmed`; archive skipped without a passing R2 test and reported in the summary; never a hard delete unless the rule's default is hard). Apply to dev; "Slice 021 — M7" in `docs/SUPABASE.md`.
- [ ] T031 [US6] `platform-admin`: `data_rule_set`, `data_postpone`. Console: **Rules** tab (table, edit with the floor shown, auto-approve dialog with `AUTO <rule_key>`), **Not now ▾ 30 / 90 / 365 days** in the Due tab, Switches page row **Data center work** (`data_center`). `node --check` clean.
- [ ] T032 [US6] Extend T002 group 6: age below floor refused; postponed group hidden until its date, then due with its new count; auto-approve without the typed text refused; with it, the next scan makes an `auto` batch with the default action and an audit line; archive default without R2 skipped and reported; switch off pauses. Walk Q20–Q21.

**Checkpoint**: Q20–Q21 pass.

---

## Phase 9: Polish

- [ ] T033 Supabase advisors (security and performance) on dev after M1–M7; fix forward every new warning (indexes on `data_batch_groups.batch_id`, `data_archive_files.batch_group_id`, `data_attic (batch_id, id)`, search paths); check that no `data_*` / `r2_*` server-only function is callable by `authenticated` and that every change function refuses a non-owner platform admin.
- [ ] T034 [P] Docs: `docs/SUPABASE.md` "Slice 021" complete (tables, the 22 rules with ages and floors, the scan, the step, the archive function and its secret's place, the switch, R2 setup steps B1–B2, the corrected 019 M7b status, the §4 convention); `docs/backlog.md` (archive a clinic before deleting it; deleting archives in R2 and a bucket lock (owner decision 14); Parquet; querying archives; data-subject erasure across tables and archives; `review_flags` resolved instead of deleted (owner decision 13)); `admin/README.md` "Data center" paragraph.
- [ ] T035 Final gate: `supabase/tests/021_data_center.test.sql` all groups; `016_growth`, `017_engine`, `018_ads`, `019_growth` again; `deno test supabase/functions/_shared/`; `node --check` on the console script; `python3 tool/build_admin_site.py` builds with the CSP unchanged. **Owner steps:** the walk Q1–Q22 with Karim on dev; his first review of the due groups and the default action per rule (B3); his answers to owner decisions 13 and 14 (B4).

---

## Dependencies

- **Phase 1:** T001 gates every test extension and walk; T003 gives T005 its anchors.
- **Phase 2** blocks all stories. T004 and T005 are applied together (the stop and the scan); T006 after review; T007
  after T004–T005; T008 after T005.
- **US1** (T009–T012) after Phase 2 — the MVP.
- **US2** after US1 (it reuses the read functions and the page).
- **US3** after US2 (batches, History, the tick patch); T019 and T021 can start any time.
- **US4** after US3. **US5** after US2 (hide, hard) and US3 (archive). **US6** after US2 (auto-approve makes batches);
  its switch row and postpone can come earlier.
- **Polish** last.

## Parallel examples

- Phase 1: T001 (seed) beside T002 (test skeleton).
- After Phase 2: T019 + T021 (R2 modules and their test) beside US1's console work (T011).
- US3: T019, T021 beside T018; T022's console part beside T020.
- After US3: US4 (T024–T026) beside US5's SQL (T027) beside US6 (T030–T031).

## Implementation strategy

1. **MVP = Phase 1 + Phase 2 + US1**: from that night nothing is removed anywhere and Karim sees what is due and how
   big the database is getting. This alone satisfies "never delete anything automatically".
2. **Then US2** (delete for good / hide) so the database can be freed before the free plan's 500 MB is reached.
3. **Then US3** as soon as the owner's bucket and token exist (B1–B2); **US4** (restore) right after.
4. **US5** before November 2027 (first AI calls due); **US6** when the owner asks for tuning or auto-approve.
5. Each phase ends with its quickstart lines; the provisional owner decisions (13, 14) are one-line changes or
   backlog items if he answers differently.
