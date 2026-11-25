# Quickstart: 018

How to prove the spec works. Details are in [contracts/](contracts/) and [data-model.md](data-model.md). Everything
except T1–T4 and T6 runs on the **recorded sample account** (research R20) with no owner action.

## Trials

| # | Trial | Needs | Pass | If it fails |
|---|---|---|---|---|
| T1 | On the test clinic's ad account, `GET /act_{id}` and `/insights` (R1) for the last 28 days at `level=ad`, `time_increment=1`, once without and once with the `effective_status` filter; time a 12-month read; save one answer page (ids replaced) as a new sample file | B1, B2 | Fields as in R1; spend as a string in the account's currency; days in the account's zone; a deleted ad's past rows returned (with or without the filter); the conversations action type of R7 present; throttle headers recorded in research §G | Add the filter; drop `meta_conversations`; async for the first pull (backlog) |
| T2 | With the test code, send one each of `LeadSubmitted`, `QualifiedLead`, `Purchase` (EGP 1.00) and one of `OrderCreated` for the test lead (with its click id), and one `Purchase` without a click id (hashed phone, page id); one event 8 days old in its own request | B2, B4 | Shown in Events Manager › Test events; the 8-day event refused with its code; the accepted names written in R12 and the event map; any refusal code for a name recorded | Change `ads_event_map`; outcomes without a click id off (`page_id` cleared) |
| T3 | Events Manager › the dataset › data-sharing restrictions notice | B3 | Screenshot in research §G: no restriction, or the list of restricted events → `blocked_events` for the clinic | Restricted names off for that clinic; the in-app report is unchanged |
| T4 | `GET /debug_token` of the new system-user token; one `/insights` read and one test event with it, the app in its current mode (no App Review) | B2 | `ads_read` and `whatsapp_business_manage_events` in the scopes; both calls work | Spend and the report go live; outcomes wait for App Review (owner step written in the guide) |
| T5 | Seed 20,000 contacts, 200 ads, 12 months of spend and 60,000 payments into a local PowerSync database (as 017's next-steps test); time `ad_report_sql.dart` for a month and for 12 months | — | Under 2 s on the build machine (SC-010); numbers recorded in research §G | Add the missing local index; pre-group per contact in a CTE kept in memory |
| T6 | After the first live month + 7 days: report spend per ad for the month against Ads Manager | live account | Within 1% (SC-003) | Check zone, currency exponent and the 28-day refresh |

## What the owner, Sherif and the Synapse team provide

Owner actions B1–B6 of spec.md: a test ad account and a small click-to-WhatsApp ad on the test number (B1); the
system user assigned the ad account and the dataset, a new token with `ads_read`, `whatsapp_business_management` and
`whatsapp_business_manage_events`, the dataset linked to the WhatsApp account (B2); the restriction screenshot (B3);
the test event code (B4); the privacy wording (B5); Sherif's campaign names, currencies and monthly rate (B6).
None is needed for the sample path.

## Run

- Migrations M1–M9 through the Supabase MCP (dry run in a transaction ended by a forced raise first, as 017), then
  `supabase/tests/018_ads.test.sql` through `tool/pgtap_wrap.py`.
- Deploy `meta-ads` with `verify_jwt` off (it checks the engine secret or the platform admin itself; `_engine_call`
  sends no `Authorization` header — 017's lesson).
- Deploy `powersync/sync-config.yaml` (the `ads` stream; `ad_settings`, `ad_accounts` in `clinic`) only after M1.
- Load the sample: console › clinic › Ads › **Connect sample account**, then `supabase/seed/ad_sample/sample_people.sql`
  on the test clinic (a throwaway clinic on dev; never on a live clinic).
- `flutter test test/features/ad_cash/`, `deno test supabase/functions/_shared/meta_ads_test.ts`, the UI rule check.

## Walk (Karim or Sherif, on the test clinic)

| # | Do | See |
|---|---|---|
| Q1 | Console › the test clinic › Ads › **Connect sample account** | "Connected (sample)", "Sample clinic ads", EGP, Africa/Cairo; the first pull runs; Settings › Ads in the app shows the state and name, no token, no money |
| Q2 | Connect the same sample account id to a second clinic | Refused "this ad account belongs to another clinic"; neither clinic sees the other's accounts |
| Q3 | Enter a token without `ads_read` on a live attempt (or the `broken_token` variant) | Refused / broken with "the token cannot read ads" in words |
| Q4 | Wait for the night (or **Pull now**) | October stored per ad (31 days × 8 ads where they spent); totals equal the sample file |
| Q5 | Variant `day8_corrected`, **Pull now** | Day 8 replaced, totals equal the corrected file, nothing doubled; the renamed ad shows its new name with its history; the deleted one "removed at Meta" |
| Q6 | **Pull now** five times in an hour | The fifth is refused with "4 an hour" |
| Q7 | As the owner: Reports › From ad to cash, October, after the sample seed | Every figure equals `fixtures/expected_report.json` (SC-002); campaigns are the sums of their ads; tracking tile; buckets; marks |
| Q8 | Open the ad with the two-touch person and the ad with the refund | First ad gets the person; the second shows "also touched"; 2,000 − 500 = 1,500 |
| Q9 | Switch to "New and returning via ad" | The returning person joins, only their money from the touch on |
| Q10 | Open an ad › People | Stage, first-touch date, money; a row opens the profile |
| Q11 | Turn the PC's network off; reopen the report | Same figures, "Spend updated on …" |
| Q12 | Sign in as receptionist, doctor, accountant, branch manager; walk every screen (and the role editor as owner) | No spend, cost, ROAS or money per ad anywhere (SC-007); the Reports tab has no "From ad to cash"; the permission is locked in the role editor; their devices hold no `ad_spend_days` rows (dev gallery › sync tables) |
| Q13 | Console › rates: USD account variant, October 50.10 | Spend in USD, costs and ROAS in EGP with "1 USD = 50.10 EGP"; November uses "last month's rate" |
| Q14 | Take one sample lead through Ready, a booking, an arrival and a payment of 1,500 (offline PC, then sync) | Console › outcomes: qualified (QualifiedLead), booked (OrderCreated), arrived (OrderDelivered) accepted (sample); paid (Purchase 1500.00 EGP) accepted; hashed phone only |
| Q15 | Sync the same arrival and payment again from a second PC; cancel and re-book | No new outcome |
| Q16 | Mark another lead "do not message", then book and pay | Skipped `do_not_message` |
| Q17 | A payment recorded offline 8 days ago syncs now | `too_late`; it still counts in the report |
| Q18 | Owner: Settings › Ads › turn **Send outcomes** off; book a lead | Skipped `sending_off`; `audit_log` row; a Gulf test clinic starts on like any other (owner 2026-11-25) |
| Q19 | Variant `broken_token` | Next pull fails: console "broken", `ads_token_broken` in the platform audit, the owner's report "Spend not updated since …"; reconnecting fills the missing days |
| Q20 | An ad with spend 3 days and no lead; a spending day where most new leads have no ad id (sample seed day) | `ads_no_result` and `ads_tracking_broken` in the console the next morning |
| Q21 | Live (after T2): test mode on, Q14 again | The events in Events Manager › Test events, not in the ads |
| Q22 | Console › **Go live** on the test clinic | Sample spend, runs and outcomes gone; the clinic is "Not connected" until the live connect |
