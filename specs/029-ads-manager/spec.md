# 029 - Ads Manager (clinic owner entry to Meta ads)

Goal (strategy): the owner sees what each unit of ad spend returned in COLLECTED revenue and can act on it without
leaving the app. Builds on specs/018 (spend pull, From ad to cash report, outcomes to Meta) and the shared Meta
connection (spec 028); every inbound lead goes through the Person API (specs/031 `person_touch`), never a parallel store.

## Stories
- US1 Connect: the owner picks which of the ad accounts the shared Meta login can read (no second login); sees why an
  account cannot be used (read-only token, belongs to another clinic). Re-picking replaces the list; history stays.
- US2 Structure and safe actions: campaigns / ad sets / ads with status; pause / resume and daily budget (campaign,
  ad set) with confirm, guard rails (budget_check: bounds, max step), a daily action cap, and an audit row per action.
  Without the manage scope, or for objects the app cannot change, a deep link opens Ads Manager on the account.
- US3 What the numbers say: cost per patient who came, funnel leakage (leads -> booked -> came -> paid), best / worst
  campaign and service, in plain language, computed on the PC from collected revenue (offline). Honest "unattributed".
- US4 Leads: instant-form leads (webhook + nightly catch-up) become people with the campaign attached; speed-to-lead
  (minutes until first reply) shown to the owner.
- US5 Visibility: spend and the manager are for `reports.money_ads` only; sample mode is labelled as sample and never
  reaches Meta (actions are logged as `sample`).

## Built
- Server: migrations 20270540010000 (ad_actions, ad_leads, connected-accounts read, token hand-over from the shared Meta
  connection, action log + daily cap, lead ingest, speed-to-lead), ...0100 (audit actions), ...0200 (lead ingest via the
  person function). Edge `meta-ads` entry 3 (`my_*` actions, clinic.ts) and jobs `lead` / `leads`; nightly step `leads`.
  Shared logic in `_shared/ads_manager.ts` with Deno tests.
- App: `AdsManagerRepo` / remote / cubit; connect card, manage sheet, insights card, services card on Reports > From ad
  to cash and Settings > Ads; strings in all 5 languages; "open in Ads Manager" deep link.

## Deferred (design only)
- Scheduled incremental pull per campaign/ad set with rate-limit back-off beyond specs/018's nightly range pull.
- Website fbclid/UTM and click-to-WhatsApp referral as first/last touch in the attribution (needs person_touch sources
  from the site and inbox agents); until then those people sit in "unattributed".
- Conversions API value with consent + dedup: `meta_value_*` exists from specs/023; no new work here, no sends in tests.
- AI summaries of the numbers (only if metered through ai_log): the rule-based insights cover the need.
- Creating campaigns / creatives from the app.

## Migration review
`20270322010100_site_booking_keys_cleanup` and `20270323010300_site_reports_capi` (DELETE/DROP) are already applied on the
project (20261209150037 / 150058) by an earlier step; not re-applied here. Nothing in this spec adds destructive SQL.
