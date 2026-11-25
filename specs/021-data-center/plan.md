# Implementation Plan: Data Center (Nothing Is Deleted Automatically; Review, Delete, Hide or Archive to Cloudflare R2)

**Branch**: `021-data-center` (work on the current branch) | **Date**: 2026-11-25 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/021-data-center/spec.md`, the owner's decision of 2026-11-25 ("never
delete anything automatically"; three actions; `ai_calls` at least one year; everything auditable), the live state of
dev read on 2026-11-25 (`growth_nightly` with 19 deletes and the markers of 018 and 019; the AI log M1 applied), and
the owner's standing notes: few, large specs; few tests; build on and collect decisions at the end. Migrations continue
after `20270110100100`.

## Summary

Every automatic removal in SYNAPSE lives in one nightly function, `growth_nightly`: **21 removals** (19 row deletes
over 18 public tables and pg_cron's history, 2 column clears), all live on dev ([research.md](research.md) §B). This
spec turns each into a **data rule** that only marks rows as **due**, computes **due groups** per rule, clinic and
month every night, and lets the platform owner choose, in a new console page **Data center**, one of three actions:
**Delete for good** (typed count and reason), **Hide** (soft delete) or **Archive to R2** (compressed files,
read back and checked, then removed). Every confirmed action is a **batch** worked in resumable steps of 5,000 rows,
recorded forever, and written to `platform_audit`. Hidden and archived batches can be **brought back**. The Gemini
call log is a rule with a one-year floor; archiving it keeps a stub so reviews and agreement figures keep working.
Auto-approve exists per rule and is **off everywhere**.

**Owner's decisions** are spec.md "Owner decisions" 1–17, all built on the recommended answer. Research changed the
input in three points (research §A): 019's night patch is **already live** (four more deletes running; runbook
corrected); `ai_calls` already has `deleted_at` / `archived_at` / `archive_ref` and readers filter `deleted_at`; and
R2's PutObject accepts SHA-256 checksums (since 2023-06-16), so integrity is checked by R2 on upload **and** by our
own read-back.

**How it is built.**
- **Stop first** (MVP): M1 (rules, groups, scan) and M2 (the 21 removals replaced by comments, the scan added) are
  applied together, so from that night nothing is removed and everything due is visible (US1).
- **SQL owns the rules and the removals** (constitution IV): due predicates in one function (`_data_due_where`), the
  scan, the frozen ranges, the batch step (hard, attic, column, restore) with the prep steps of today's job (folds,
  unlinks), the count guard, all rights. pgTAP proves that nothing is removed without a batch.
- **Soft delete = the attic** for 19 tables without a "hidden" mark (rows move to `data_attic` as jsonb: hidden from
  every reader and device with no reader patched), `deleted_at` for `ai_calls` (research R5).
- **R2 through one new Edge Function** `data-center` (`aws4fetch`, gzip JSON lines via `CompressionStream`, SHA-256,
  read-back verify, lease, ≤ 110 s per run, woken each minute by `growth_tick` through `_engine_call`), credentials in
  Vault (research R8–R13).
- **Console only**: a Data center page (Overview, Due, Running, History, Rules, Settings) and an Overview card; no
  Windows app change ([contracts/ui-contract.md](contracts/ui-contract.md)).

## Technical Context

**Language/Version**: Postgres 15 (dev 17) PL/pgSQL; TypeScript on Deno (Supabase Edge Functions); the admin console's
plain JavaScript (`admin/index.html`). No Dart change.

**Primary Dependencies**: existing (pg_cron, pg_net, Vault, supabase-js in Edge Functions and the console). **One new
package:** `npm:aws4fetch@1.0.20` in the `data-center` Edge Function only — SigV4 signing for R2's S3 API with
`fetch` and `SubtleCrypto`, no Node dependencies, Cloudflare's own documented client (research R8); fallback:
hand-written SigV4 in `_shared/r2.ts` if trial T2 finds a problem.

**Storage**: Postgres (new server-only tables of [data-model.md](data-model.md)); Vault secret `r2_credentials`;
Cloudflare R2 bucket (owner's account).

**Testing**: few, by the owner's instruction (constitution X), deletion being the risky part: one pgTAP file
`supabase/tests/021_data_center.test.sql` (no removal by the night; groups; hard / hide / column with interruption and
resume; count guard; prep order; restore from the attic; `ai_calls` floor and stub; rights; audit lines) and one Deno
test `supabase/functions/_shared/r2_test.ts` (signing shape, gzip round trip, SHA-256). The 016–019 pgTAP files run
again. `node --check` on the console.

**Target Platform**: Supabase (dev now, production before the pilot); the console in a desktop browser.

**Project Type**: backend + web admin console of an offline-first desktop product.

**Performance Goals**: nightly scan < 5 min for 10 clinics × 12 months (T3); a batch step ≤ 5,000 rows in < 5 s; an
archive file (5,000 rows / ≤ 8 MB) uploaded and verified in < 10 s and < 2 s CPU (T2); a month of decisions in < 10
min (SC-006).

**Constraints**: free plans (database 500 MB on dev: the Overview shows the total; R2 free tier 10 GB); no automatic
removal anywhere; the R2 secret never leaves Vault except to the Edge Function; the browser never calls R2; batches
resumable after any crash; PowerSync removals in steps of ≤ 5,000 rows.

**Scale/Scope**: 7 new tables, 22 rules, 8 migrations, 1 new Edge Function (+2 shared modules), `platform-admin`
+13 pass-through actions, `growth_nightly` and `growth_tick` patched, console: one page with six tabs, one Overview
card, one switch row, the AI log's archived state; target 10 clinics.

## Constitution Check

| Principle | Check | Status |
|---|---|---|
| I. Runnable vertical slices | Each story ends with something Karim opens and uses: the console's Data center page (not the Windows app). The product owner is the user here, and the admin console is the product's place for platform work (admin-console spec). No Windows screen is needed: the app only stops seeing rows the owner removed | Pass with a recorded exception (Complexity Tracking) |
| II. Offline-first | No daily-work screen changes. The console is an allowed online exception. Devices receive removals through normal sync, in steps | Pass |
| III. Money is append-only | No money table has a rule; none is touched. `spend_days`, `ad_spend_days`, `ai_usage` are cost statistics, not clinic money; they keep today's ages and need confirmation | Pass |
| IV. The database is the authority | Predicates, scan, batches, guards and rights in SQL; the Edge Function only moves bytes and calls SQL that re-checks counts in the delete's transaction; secrets in Vault; `docs/SUPABASE.md` "Slice 021" and a §4 convention | Pass |
| V. Nothing is lost | The point of the spec: no removal without the owner; hard delete needs a reason and typed count; every action and its result in `platform_audit`; batches kept forever; hide and archive restorable | Pass |
| VI. Reception UX contract | Reception sees nothing new | Pass |
| VII. Arabic and English | Console is English-only (as every console page); no app strings | Pass |
| VIII. Feature-first clean architecture | No Dart code | Pass (n/a) |
| IX. Generic core | Rules are per table, not per specialty | Pass |
| X. Tests are part of the slice | Deletion and restore are the risky set and are tested (pgTAP + Deno); little else | Pass |
| XI. Scope discipline | Clinic archive-before-delete, R2 deletion, Parquet, archive queries, data-subject erasure, `review_flags` resolve-instead-of-delete → `docs/backlog.md`. Near-zero cost: R2 free tier | Pass |
| XII. Phase 2 guard rails | No message is sent; the engine's queue only stops being deleted | Pass |
| XIII. Premium design | Console follows its own existing look; not a Flutter screen | Pass (n/a) |

Re-checked after design: still passing. No NEEDS CLARIFICATION remains; trial T2 (R2 from Supabase's runtime) has a
fallback (hand-written signing, smaller files) that keeps every story.

## Project Structure

### Documentation (this feature)

```text
specs/021-data-center/
├── spec.md, plan.md, research.md (A–G, R1–R19), data-model.md, quickstart.md (T1–T4, Q1–Q22)
├── contracts/server-contract.md, contracts/ui-contract.md
└── checklists/requirements.md
```

### Source Code

```text
supabase/migrations/20270115100000_data_center_tables.sql        # M1 (US1)
supabase/migrations/20270115100050_data_center_reads.sql         # M1b (US1)
supabase/migrations/20270115100100_data_center_stop_deletes.sql  # M2 (US1) — applied with M1
supabase/migrations/20270115100200_data_center_audit_actions.sql # M3 (US1)
supabase/migrations/20270115100300_data_center_actions.sql       # M4 (US2)
supabase/migrations/20270115100400_data_center_r2.sql            # M5 (US3, US4)
supabase/migrations/20270115100500_data_center_ai_calls.sql      # M6 (US5)
supabase/migrations/20270115100600_data_center_rules.sql         # M7 (US6)
supabase/functions/data-center/index.ts                          # work, test, peek
supabase/functions/_shared/r2.ts, _shared/jsonl_gz.ts, _shared/r2_test.ts
supabase/functions/platform-admin/index.ts                       # data_* and r2_* pass-through actions
supabase/seed/data_center_sample/old_rows.sql                    # aged rows of every rule table (sample clinic)
supabase/tests/021_data_center.test.sql
supabase/tests/016_growth.test.sql … 019_growth.test.sql         # expectations of the night adjusted if needed
admin/index.html                                                 # Data center page, Overview card, switch row, AI log archived
docs/SUPABASE.md, docs/backlog.md
```

**Structure decision.** All server logic is SQL next to the existing growth jobs; R2 work is a separate Edge Function
because it streams large bodies under its own CPU/time budget and must not share `platform-admin`'s request path;
console reads and confirmations go through `platform-admin` like the AI log (one place for the console's auth and
CORS).

## Phases (for /speckit-tasks)

1. **Setup.** The aged-rows sample seed; the pgTAP skeleton; trial T4's dry run.
2. **Foundation.** M1 + M2 + M3 (the stop and the scan) — also US1's core, kept here because every story needs it.
3. **US1 (P1): Nothing removed; see what is due.** Read functions, console page Overview/Due (read-only), Overview
   card, runbook convention. **MVP.**
4. **US2 (P1): Delete for good / Hide, with audit and bring back from the attic.** M4, tick patch, dialogs, Running,
   History.
5. **US3 (P1): Archive to R2.** M5, `data-center` (`work`, `test`), shared modules, Settings tab, trial T2.
6. **US4 (P2): Look inside and bring back from R2.** `peek`, `restore_archive` path, History actions.
7. **US5 (P2): AI call log.** M6, the stub, the AI log page's archived state.
8. **US6 (P3): Rules, postpone, auto-approve.** M7, Rules tab, switch row.
9. **Polish.** Advisors, runbook, backlog, the walk Q1–Q22.

## Complexity Tracking

| Exception | Why needed | Simpler alternative rejected because |
|---|---|---|
| No Windows app screen (principle I) | The user of this feature is the platform owner, and the console is where platform work lives; the clinics see no change | A Windows screen would show platform-wide data to a clinic app that must only see its own clinic |
| `data_attic` stores whole rows as jsonb | Soft delete for 19 tables without `deleted_at`, hidden from every reader and device without patching them | `deleted_at` on 19 tables means patching every report, stream and function that reads them (019's report, 018's report, sync streams…) |
| A new Edge Function and package (`aws4fetch`) | R2 is S3 with SigV4; uploads of MB-sized bodies under the 2 s CPU limit need a lean signer | AWS SDK v3 is heavy; Postgres cannot call R2 with SigV4 safely (pg_net has no signing and would put the secret in SQL) |
| Removal work spread over many minutes | Resumable steps keep locks short and PowerSync checkpoints small | One big delete would lock and flood devices |
| Fewer tests than principle X's Phase 1 rule | The owner's instruction (amendment 1.4.0) | n/a |
