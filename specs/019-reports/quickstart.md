# Quickstart: 019

How to prove the spec works. Details are in [contracts/](contracts/) and [data-model.md](data-model.md). Everything
except T1 runs on the **018 sample clinic extended with the 019 sample** (research R23) with no owner action.

## Trials

| # | Trial | Needs | Pass | If it fails |
|---|---|---|---|---|
| T1 | On the test number (016's live trial connection), console › clinic › Messages › **Refresh health** and one `wa_health` engine call: `GET /{phone_number_id}?fields=quality_rating,whatsapp_business_manager_messaging_limit,messaging_limit_tier,throughput,status,name_status` on `GRAPH_VERSION` (v26.0) | Synapse team; the number connected | Fields answered and recorded in research §G (quality value, which limit field answers, its tier, throughput level); one `wa_quality_readings` row; `channel_connections.quality / messaging_limit / checked_at` updated | Drop the field that errors from the request (the reader keeps the others); the limit shows a dash |
| T2 | On dev after M1–M9: a throwaway sample clinic in `Africa/Cairo` and one in `Asia/Riyadh`; let `growth_tick` run through a Saturday morning (or move `growth_settings.last_daily_day` back and call `growth_daily`) | — | One weekly report per clinic, `prepared_at` before 08:00 local; a second run adds nothing; months prepared; `last_daily_at` set | Move the daily start hour; check the pull-done condition (R22) |
| T3 | Seed 20,000 contacts, 200 ads, 12 months of spend, 30 flows with 40,000 runs, 60,000 payments into a local PowerSync database (as 018's T5); time the dashboard, the card and the funnel for a month and for the PC's longest period | — | Under 2 s each on the build machine (SC-009); numbers in research §G | Add the missing local index; group per person first |
| T4 | Dry run on dev in one rolled-back transaction: M1–M4 on a throwaway sample clinic with both seeds; compare `growth_earned` / `growth_report` with `fixtures/expected_growth.json`, and the Dart test's PC figures with the same sheet | — | Every figure equal (SC-002, SC-004); disagreements and their resolution in research §G | Fix the sheet or the rule, record why |

## What the owner, Sherif and the Synapse team provide

Spec owner actions: deploy the sync streams (B1, including 018's still pending); Sherif reviews the texts of the ten
suggestions, five alerts and nine loss reasons and the default numbers (B2); Sherif checks the report group of each
flow of the test clinic and of the six presets (B3); Sherif or Karim checks the hand-worked sheet once (B4); the
feedback round with a doctor (B5). None is needed for the sample path.

## Run

- Migrations M1–M10 through the Supabase MCP (dry run in a transaction ended by a forced raise first), then
  `supabase/tests/019_growth.test.sql` through `tool/pgtap_wrap.py`; `016_growth`, `017_engine`, `018_ads` again.
- Redeploy `platform-admin` (verify_jwt off) and `wa-send` (JWT on) with `_shared/wa_health.ts`.
- Deploy `powersync/sync-config.yaml` (the `growth` stream; `ads`, `automation`, `clinic` additions) only after M1–M2.
- Load the sample: a throwaway clinic › console › Ads › **Connect sample account**, then
  `supabase/seed/ad_sample/sample_people.sql`, then `supabase/seed/growth_sample/sample_flows.sql`. For the alerts, a
  second throwaway sample clinic with `sample_people.sql` and `supabase/seed/growth_sample/sample_alerts.sql`. Never
  on a live clinic.
- `flutter test test/features/growth/ test/goldens/growth_components_test.dart`, the UI rule check.

## Walk (Karim or Sherif, on the sample clinic; clock 25 Nov 2026)

| # | Do | See |
|---|---|---|
| Q1 | As the owner: Reports | Growth listed first: dashboard, funnel, flows and messages, weekly reports, From ad to cash |
| Q2 | Growth › Last month (October) | Card: 30,000 £ (22 people) = ads 25,500 + flows 500 + brought back 4,000; since the start 32,000 (23); still counting marks; spent 13,785.50, after 16,214.50 |
| Q3 | This month (November) | 2,000 £ = flows 1,000 (L01) + brought back 1,000 (E02 1,500 − E09's refund 500); message cost on "last month's rate" |
| Q4 | Open the card › October › Ads › P02 | 2,000 counted once under ads with "also followed by 72-hour race" |
| Q5 | Open brought back › E02 | 1,200 in October and 1,500 in November through «Crown after root canal», also «6-month recall» |
| Q6 | Look for E08, E10, L02, T01, R01 | None of them in any part (reminder flow, 158 days, booked before entering, test number, returning via ad) |
| Q7 | **How is this counted?** | The three parts, 90 / 120 days, the order, refunds, what never counts; no "caused by" |
| Q8 | PC offline; reopen Growth | October and November from the PC with the same figures; "since the start, prepared on …" |
| Q9 | Tiles for October; open each | Each list's count equals its tile; spend and ROAS open From ad to cash on October with the same figures |
| Q10 | Choose a branch | Every tile filtered except spend, ROAS and WhatsApp ("whole clinic") |
| Q11 | Custom range May–June (offline, then online) | Offline: dashes "this period needs the internet" for earned and flows; online: figures from the server |
| Q12 | Funnel, October, source "from ads" | Steps equal the sheet; leads, booked, arrived and paid equal From ad to cash's account plus its "ad not in a connected account" bucket for October (34 leads) |
| Q13 | Mark a journey lost with reason "price"; then book that person | The loss table +1 under price; after the booking the person leaves the table |
| Q14 | Flows and messages, October | Groups and sums; brought back 3 (3 since the start), 4,000 £; F2's message "many people stop" (8%), F1's "read but not answered" |
| Q15 | Change F4's report group to "bring back" (Automation › F4 › settings) | E08's past run keeps "care" (taken at entry); nothing changes in October's card |
| Q16 | Second sample clinic (alerts seed); console › Growth › **Prepare now** | Five alerts, one each, each with its button; ad alerts only on the owner's screen |
| Q17 | **Prepare now** again | No second alert of any kind |
| Q18 | Remove each condition (seed's undo block), prepare the next day | Each alert closed and in the history |
| Q19 | Hide the late-messages alert | Gone for 7 days though the condition holds |
| Q20 | Suggestions on the sample clinic | Recall not booked (5 people), change a message (2), turn on reminders (F4 paused) …, ordered by money at stake |
| Q21 | **Make call tasks** on recall not booked; press again; a second PC offline the same day | 5 "Do now" calls with the reason; then none more |
| Q22 | Mark a suggestion "Not now" | Hidden for 14 days; the mark with who and when |
| Q23 | Console › weekly for 7 Nov; open Reports › Weekly reports | One report, figures equal the dashboard for 7–13 Nov (earned 2,500 £ against −500 £ the week before); top 3 suggestions; the bell notice |
| Q24 | Record a payment dated 10 Nov now; next night | Report unchanged, "1 late entry arrived after this report was prepared"; the dashboard for that week updated |
| Q25 | Sign in as receptionist, doctor, accountant, branch manager (with `reports.growth` given by the owner) | No spend, ROAS, message cost, earned amount, ad alert or weekly report anywhere (SC-008); the branch manager sees dashboard, funnel and flows without money; their devices hold no `earned` months (dev gallery › sync tables) |
| Q26 | Console › Overview › Growth | Each clinic's earned this month equals its card; open alerts by kind; last weekly report date |
