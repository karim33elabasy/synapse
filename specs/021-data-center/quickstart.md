# Quickstart: 021

How to prove the spec works. Details are in [contracts/](contracts/) and [data-model.md](data-model.md). Everything
except T2's live part and Q11–Q16 runs on dev with seeded old rows and no owner action.

## Trials

| # | Trial | Needs | Pass | If it fails |
|---|---|---|---|---|
| T1 | Sizes: after M1, `platform_data_overview()` on dev; after the first pilot month on production, again | — | Rows and bytes per rule table recorded in research §G; the §B estimates corrected | Adjust defaults and the Overview's warning threshold |
| T2 | R2 round trip from the deployed `data-center` (`test`, then one archive of 12,000 seeded `wa_raw_events` rows): `aws4fetch` pin loads, `CompressionStream('gzip')` works on Supabase's runtime, PutObject with `x-amz-checksum-sha256` accepted, a wrong checksum refused, CPU time and wall time per 5,000-row file, gzip ratio | the owner's test bucket and token (B1–B2) | Recorded in research §G; a wrong checksum gives a 400 and nothing is removed | Fall back to hand-written SigV4 in `_shared/r2.ts`; smaller files (2,000 rows / 4 MB) |
| T3 | Scan speed: seed 12 months × 10 throwaway clinics at §B's volumes (about 3.6 M rows) on a local Supabase; time `data_due_scan()` | local stack | < 5 min (FR-009) | Add the missing time index; count per month with an index-only scan |
| T4 | Dry run on dev in one rolled-back transaction: M1–M2 applied, `growth_nightly()` run on seeded old rows | — | Counts before = after for every rule table; one group per rule, clinic and month; the function holds no `delete from` | Fix the anchor list (each removal must be found exactly once) |

## Run

- Migrations M1–M7 through the Supabase MCP (dry run in a transaction ended by a forced raise first; **M1 and M2
  together**), then `supabase/tests/021_data_center.test.sql` through `tool/pgtap_wrap.py`; `016_growth`,
  `017_engine`, `018_ads`, `019_growth` again (their life-rule checks now expect "due", not "deleted").
- Deploy `data-center` with `--no-verify-jwt`; redeploy `platform-admin`.
- `deno test supabase/functions/_shared/r2_test.ts` (SigV4 header shape against a fixed vector; gzip → gunzip →
  same lines; SHA-256 hex/base64).
- Seed: `supabase/seed/data_center_sample/old_rows.sql` on a throwaway clinic (rows of every rule table aged past
  their rule, fixed ids, safe to run again; refuses a clinic not in sample mode).
- `node --check` on the console script; open `admin/index.html` against dev.

## Walk (Karim, on dev; console)

| # | Do | See |
|---|---|---|
| Q1 | Run `growth_nightly()` (or wait for 01:15 UTC) after seeding | No row removed (Overview counts unchanged) |
| Q2 | Console › Overview | "N groups need your decision" with rows and size |
| Q3 | Data center › Overview | Every rule table with rows, size, due; payments / visits "kept forever" |
| Q4 | Due › a `wa_raw_events` group › sample | 20 rows, oldest first, values cut |
| Q5 | As a non-owner admin | Every action disabled with "Only the platform owner can confirm" |
| Q6 | Delete for good one `flow_sends` group; type a wrong number | Button disabled "Type N to confirm" |
| Q7 | Type it right with a reason | Running shows progress; History "Delete for good · N of N · Karim · reason"; `flow_tasks.send_id` cleared first |
| Q8 | Hide a `flow_step_stats` group | Dialog warns about PCs; rows gone from the table, present in `data_attic`; a synced PC's automation numbers for that month disappear |
| Q9 | History › Bring back that group | All rows back, equal; not in Due for 90 days |
| Q10 | Confirm a group, then seed 30 more matching rows inside its range, then let it run | State "Count changed — confirm again"; nothing beyond the confirmed rows removed |
| Q11 | Settings › R2 with the test bucket › Save › Test | "Connected"; the secret field empty; "ends in …" |
| Q12 | Archive a 12,000-row `wa_raw_events` group | 3 files + manifest under the prefix; History files with sha256; rows gone |
| Q13 | During Q12, redeploy the function mid-way | The batch resumes; no duplicate file record; total rows = 12,000 |
| Q14 | Look inside | 50 rows equal to the originals |
| Q15 | Bring back | 12,000 restored, 0 already there; a second time: 0 restored, 12,000 already there |
| Q16 | Change the secret to a wrong one; Test; archive | "R2 refused the key"; archive refused "Set up R2 first" |
| Q17 | Seed `ai_calls` 13 and 11 months old with reviews | Only the 13-month month is due |
| Q18 | Archive it | Stubs remain with "archived"; AI log agreement unchanged; Look inside shows the full call |
| Q19 | Rules › `ai_calls` age 6 months | Refused "kept at least 1 year" |
| Q20 | Rules › `cron_history` auto-approve on (type `AUTO cron_history`); next night | A batch "auto-approved" in History; turned off again |
| Q21 | Switches › Data center off with a batch running | "Paused"; on again → continues |
| Q22 | Admin activity | One line per confirm, end, restore, rule change, R2 change and test, with rows and prefix |
