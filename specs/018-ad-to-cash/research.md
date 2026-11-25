# Research: 018 From the ad to the cash drawer

Sources are Meta's, Supabase's and PowerSync's own documents unless marked "third party". Read on **2026-11-25**.
"Unverified" means not confirmed in an official document; each such point names the trial of
[quickstart.md](quickstart.md) (T1–T6) that settles it before anything depends on it. Nothing in this spec needs a
live account to be built: every Meta answer has a recorded sample (R20).

## A. What changed against the spec and the growth-engine plan

| The spec / plan said | Research found | Decision |
|---|---|---|
| Pull the last **7 days** again each night (FR-009, owner decision 12) | Meta: "Insights refresh every 15 minutes and **do not change after 28 days** of being reported"; metrics may keep moving for a couple of days after an ad stops | Each nightly pull re-reads the **last 28 days** (one paged request per account, cheap). Days younger than 7 days keep the "may still change" mark (most corrections). Spec FR-009, US2, the edge case, the assumption and decision 12 edited (R4) |
| Send Meta **qualified, booked, arrived, paid** (FR-028, plan §8.4) | The Conversions API for business messaging accepts a fixed list: `Purchase`, `LeadSubmitted`, `QualifiedLead`, `InitiateCheckout`, `AddToCart`, `ViewContent`, `OrderCreated`, `OrderShipped`, `OrderDelivered`, `OrderCanceled`, `OrderReturned`, `CartAbandoned`, `RatingProvided`, `ReviewProvided`. No `Schedule`, no `Lead`, no custom names (third party: refused with subcode 2804066) | Our four outcomes stay; the **Meta event name of each is a platform setting** (R12). Default: qualified → `LeadSubmitted`, booked → `QualifiedLead`, paid → `Purchase`, **arrived → not sent** (kept in the log as `no_meta_event`, counted in the app). Trial T2 confirms which names the clinic's dataset accepts. Spec FR-028 edited; owner decision added. **Owner's decision 2026-11-25:** qualified → `QualifiedLead`, booked → `OrderCreated`, arrived → `OrderDelivered` (now sent), paid → `Purchase` (M10) |
| "Meta can remove duplicates by the outcome's stable id" (FR-029) | For business messaging, Meta's FAQ: "Meta does **not** assist with deduplicating events"; `event_id` dedup is documented for browser/app ↔ server pairs | We never send twice ourselves (a unique key per outcome, R13). `event_id` is still sent (harmless, and useful in Events Manager) |
| Meta refuses events older than a limit; business-messaging limit to be confirmed | Server events: "`event_time` can be up to **7 days** before you send"; one older event makes Meta **refuse the whole request** | Limit 7 days less a 1-hour margin; checked when claiming, so a batch never carries an old event (R14). No documented exception for `business_messaging`: trial T2 |
| Health advertisers may be restricted (spec "What is known") | Third party (several, consistent): tiers "Core setup", restricted standard events, full restriction; `Purchase` and `Schedule` named in clinic notices; sending through CAPI does not bypass it; Meta's Business Tool Terms forbid sharing health information | Outcomes carry no service, diagnosis, doctor or note (FR-030). Trial T3 reads the dataset's restriction notice; a refused event name is turned off per clinic (R12, R16). In-app report never depends on it |
| Graph v26.0 (016's `GRAPH_VERSION`) | Graph/Marketing API **v27.0** released 2026-11-04; v26.0 (2026-07-29) still supported ("until TBD"); v25.0 until 2027-02-23 | Keep `GRAPH_VERSION` (default `v26.0`) for every call, as 016/017. Moving to v27.0 is one secret change, done after trial T1 runs on both (R1) |
| Spend visibility "owner and Synapse team" (017 decision 2) | PowerSync streams can gate by a role's permission (`->> 'x' = 1`, 016 lesson); RLS can also require it | New permission `reports.money_ads`, held only by the owner and `synapse_team` roles and refused by `save_role` for any other role; a new `ads` stream and RLS both require it (R17) |

## B. Meta Marketing API: reading spend

**R1. Version and endpoint.**
- *Decision:* `GET https://graph.facebook.com/{GRAPH_VERSION}/act_{AD_ACCOUNT_ID}/insights` with
  `level=ad`, `time_increment=1`, `time_range={"since":"YYYY-MM-DD","until":"YYYY-MM-DD"}`,
  `fields=account_currency,campaign_id,campaign_name,adset_id,adset_name,ad_id,ad_name,spend,impressions,clicks,actions,date_start,date_stop`,
  `limit=500`, following `paging.next` until it is absent. Account facts from
  `GET /act_{id}?fields=name,currency,timezone_name,timezone_offset_hours_utc,account_status,business`.
- *Why:* one request (with pages) gives every ad × day with its ad set and campaign ids and names, so ads, ad sets
  and campaigns are joined by id (FR-011) without a second read of the object tree.
- *Permission:* `ads_read` (Meta: "Prerequisites: an app and the `ads_read` permission").
- *Unverified:* that ads deleted or archived at Meta still return their past rows without a `filtering` on
  `ad.effective_status`. Trial T1 reads one deleted ad both ways; if they are missing, the request adds
  `filtering=[{"field":"ad.effective_status","operator":"IN","value":["ACTIVE","PAUSED","DELETED","ARCHIVED","CAMPAIGN_PAUSED","ADSET_PAUSED","IN_PROCESS","WITH_ISSUES"]}]`.

**R2. Currency and money units.** `spend` comes back as a decimal **string** in the ad account's currency
(`account_currency`). It is converted once, in the function, to integer minor units by the ISO 4217 exponent
(EGP, USD, SAR, AED, QAR 2; KWD, BHD, OMR 3; JPY 0) with decimal string arithmetic, never a float (constitution III).
A currency not in the table stops the save with `unknown_currency`. Stored as `spend_minor bigint` with the account's
currency on the account row.

**R3. Reporting day and time zone.** Meta: "We report ad insights data in the **ad account's timezone**." Spend days
are the account's days (FR-012). The nightly job runs at 01:15 UTC (016's `growth-nightly`), which is after midnight
in every pilot zone (Cairo UTC+2/+3, Riyadh UTC+3, Dubai UTC+4), so "yesterday" in the account's zone is complete.
The account's `timezone_name` is stored; when it differs from the clinic's `organizations.timezone` the report says so
(spec edge case).

**R4. How far back data changes.** "Insights refresh every 15 minutes and do not change after 28 days." Each pull
range is therefore `[min(yesterday − 27, first missing day), yesterday]`, capped at 90 days for a gap (FR-010) and at
12 months for the first pull (back to the clinic's earliest ad touch). A range longer than 31 days is split into
31-day pulls. Each saved range **replaces** every stored day of that account in that range in one transaction (rows
absent in Meta's answer become zero), so a correction is never added on top and a half-read range is never stored
(FR-014). Retention at Meta: totals 37 months; unique-count and hourly breakdowns 13 months; frequency 6 months
(Meta, 2025-10-16, effective 2026-01-12). We use totals only, so 12 months back is safe.

**R5. Sync or async.** Meta: "Try sync calls first and then use async calls in cases where sync calls time out";
async jobs (`POST /act_{id}/insights` → `report_run_id`, poll `async_status`) "can take up to an hour". A pilot
clinic has tens of ads: 28 days × 200 ads = 5,600 rows, 12 pages of 500. *Decision:* sync with paging; on a
timeout or error code 1 / 2 the pull for that account is retried next hour with the range halved (at least 7 days);
async is in `docs/backlog.md` for large accounts. *Unverified:* the time of a 12-month first pull on a real account
(T1).

**R6. Rate limits.** Business-use-case limit `ads_insights` per ad account per hour: `600 + 400 × active ads − 0.001 ×
user errors` on the development tier, base 190,000 on full access. Headers `x-fb-ads-insights-throttle`
(`app_id_util_pct`, `acc_id_util_pct`, `ads_api_access_tier`) and `x-business-use-case-usage`. Error codes: `4`
(subcodes 1504022 / 1504039: app limit), `17` (subcode 2446079: user limit), `80000`/`80003`/`80004`/`80014` (ad
account limit), `613`. *Decision:* one account at a time, sequential pages; stop the account's pull when either
utilisation is ≥ 75% or on any of these codes, mark the run `throttled` and retry next hour (at most 4 tries a night,
then `failed` and an alert). "Pull now" at most 4 times an hour per clinic (FR-013). A night's work for 10 clinics is
about 10–40 calls.

**R7. Meta's count of conversations started.** From `actions` the row with `action_type =
onsite_conversion.messaging_conversation_started_7d` (third party and Ads Manager column name; the 7-day *view*
attribution windows were removed on 2026-01-12, click windows remain). Stored as `meta_conversations` beside our own
count, for comparison only (FR-020). *Unverified:* the exact action type returned for click-to-WhatsApp ads on this
account (T1); if absent, the column stays null and the report shows a dash.

**R8. Token and access.** The clinic's own business (016's path, plan §8.1): the same system user is assigned the ad
account (task "View performance" is enough for `ads_read`) and the dataset; a new system-user token is generated with
`ads_read`, `whatsapp_business_management` and `whatsapp_business_manage_events`. Kept in Vault as its own secret
(`ads_token:<org>`), separate from the WhatsApp token even when the value is the same, so either can be replaced
alone. On connect the function checks: `GET /debug_token` scopes contain `ads_read` and
`whatsapp_business_manage_events`; `GET /act_{id}` answers; the dataset answers (R11). A failure names what is
missing (FR-003): `no_ads_read`, `no_events_permission`, `account_not_assigned`, `dataset_not_found`,
`account_in_other_clinic`. *Unverified:* whether a business-owned app needs App Review / Advanced Access for
`whatsapp_business_manage_events` when it only touches its own business's assets (Meta's page asks for advanced access
and the Marketing API access tier). Trial T4. *If it does:* outcomes wait (US4 is P2); spend and the report (P1)
need only `ads_read`.

## C. Click-to-WhatsApp: how the ad arrives (confirmed, no change)

**R9. The referral.** Meta's webhook reference: `messages[].referral` is present only when the person clicked a
click-to-WhatsApp ad and wrote; fields `source_url`, `source_id` ("Facebook ID for an ad or a post"), `source_type`
(`ad` or `post`), `headline`, `body`, `media_type`, `image_url` / `video_url` / `thumbnail_url`, `ctwa_clid`. For ads
in **WhatsApp Status** "WhatsApp omits the `referral.ctwa_clid` property entirely." 016 already stores `source_id` as
`ad_touches.ad_id`, `ctwa_clid` as `click_id`, `headline`, `source_url`, `source_type` and `touched_at`; the first
touch with an ad id becomes `contacts.first_touch_id` (`_wa_message`, `attach_conversation`, `merge_contacts`). A
direct message writes an `ad_touches` row with no ad id and leaves `first_touch_id` empty. *No change needed.*
- *Decision:* a touch whose `source_type = 'post'` carries a **post** id, not an ad id; it never matches an ad and is
  shown under "ad not in a connected account" with the label "from a boosted post" (FR-019).

## D. Conversions API for business messaging: sending outcomes

**R10. Endpoint and shape.** `POST https://graph.facebook.com/{GRAPH_VERSION}/{DATASET_ID}/events` with
`Authorization: Bearer <token>` and body `{ "data": [ … up to 1,000 events … ], "test_event_code"?: "…",
"partner_agent"?: "synapse" }`. Each event:

```json
{ "event_name": "Purchase", "event_time": 1764000000, "event_id": "<uuid v5>",
  "action_source": "business_messaging", "messaging_channel": "whatsapp",
  "user_data": { "whatsapp_business_account_id": "<WABA>", "ctwa_clid": "<click id>",
                 "page_id": "<page>", "ph": ["<sha256>"] },
  "custom_data": { "currency": "EGP", "value": 1500.00 } }
```

- With a `ctwa_clid`, matching is by the click; without one (Status ads, R9) Meta asks for `page_id` and
  `whatsapp_business_account_id` plus at least one hashed customer field, and "attributes an event to an ad
  interaction from the past seven days". We always add the hashed phone (`ph`) when the person has one.
- `custom_data.value` is the major-unit decimal of the payment in the clinic's currency (R2 in reverse), `currency`
  the clinic's ISO code; only `Purchase` carries them.
- Nothing else is sent: no `fn`, `ln`, `em`, `external_id` (not used for matching on this path), `content_*`, URL or
  free text (FR-030).

**R11. The dataset.** Meta: `GET` (or `POST`, which creates it if missing) `/{WABA_ID}/dataset` returns the dataset
linked to the WhatsApp account. *Decision:* the console's dataset field is optional; when empty, `connect` reads it
with a `GET` and stores it (never a `POST`: creating a dataset is the owner's choice, guide step). WABA id is 016's
`channel_connections.business_id`.

**R12. Event names (a setting).** `platform_settings` key `ads_event_map`:
`{"qualified":"QualifiedLead","booked":"OrderCreated","arrived":"OrderDelivered","paid":"Purchase"}` (owner's
decision of 2026-11-25, migration M10 `ads_owner_choices`; the first default was qualified → `LeadSubmitted`, booked →
`QualifiedLead`, arrived not sent). Paid takes only `Purchase` (value and currency); `Purchase` is for paid only
(`ads_set_event_map` refuses otherwise); refunds are never sent. Per clinic
`ad_settings.blocked_events` lists names Meta refuses for that dataset (set by the team after T3 or automatically on
a refusal naming a restriction, R16). An outcome whose name is null or blocked is logged `no_meta_event` / `blocked`
and never sent. *Why:* the list is fixed by Meta, "booked" and "arrived" have no exact match, and health restrictions
differ by dataset; a setting changes without an app update.
- *Rejected:* custom event names (refused for business messaging); `Schedule` (not in the list; also the event
  named in clinic restriction notices).

**R13. Stable ids and one send per outcome.** `event_id = _uuid_v5('ad_outcome|' || kind || '|' || source)` where
`source` is the contact id and first touch id for qualified, booked and arrived, and the payment id for paid.
`ad_outcomes` has a unique key on `(org_id, kind, source_key)`, so a repeat upload, two PCs, an edit or a late sync
insert nothing new (FR-029). A cancelled and re-made booking finds the first `booked` row and adds nothing.

**R14. Age limit and timing.** `event_time` is the real moment (booking `created_at`, arrival time, `paid_at`,
the moment the temperature became Ready), capped at `now()`. When claimed for sending, an outcome with
`event_time < now() − 7 days + 1 hour` becomes `too_late` (FR-032); one older event would make Meta refuse the whole
batch. The sender runs from `growth_tick` at most once every 10 minutes when outcomes wait (FR-035: within 1 hour).

**R15. Hashing.** Meta's customer-information rules: phone as digits only with the country code, no `+`, no leading
zeros, then SHA-256 lowercase hex. Computed in SQL with `extensions.digest(... , 'sha256')` from
`contacts.phone_e164`, so a plain phone never leaves the database for this purpose and the pgTAP file can check the
payload (FR-030). The click id is sent as is (Meta: not hashed).

**R16. Meta's answer.** Success: `{"events_received": n, "fbtrace_id": …}` (and `messages` warnings). Failure: the
whole request is refused with `error.code` / `error_subcode` / `error_user_msg`. *Decision:* on a refused batch the
sender retries once per event alone, so one bad event does not hold the others; each event ends `accepted`,
`refused` (Meta's code and short message kept 12 months, the raw answer 7 days) or back to `waiting` (network, 5xx,
throttling). A refusal whose message names a restricted or blocked event adds that name to
`ad_settings.blocked_events` and raises an `ads_outcomes_refused` alert. Codes for a broken token (190, 102) mark the
connection `broken` like 016. *Unverified:* the exact subcodes for "event name not allowed" (2804066, third party) and
for a health restriction (T2, T3).

**R17. Test events.** `test_event_code` at the top level of the body sends to Events Manager › Test events only
(standard Conversions API; not mentioned on the business-messaging page). Stored in Vault (`ads_test_code:<org>`),
used while `ad_settings.test_mode` is on (FR-036). *Unverified* for business-messaging events: T2.

**R18. Automatic events.** Meta can detect `LeadSubmitted` and `Purchase` in click-to-WhatsApp chats itself
("automatic events", opt-in under Business Suite › WhatsApp accounts › Privacy and data sharing; not in the EU, UK,
Japan or Korea). *Decision:* leave it off for clinics (guide step): it reads conversations and would count purchases
twice beside ours.

**R19. Who is sent (provisional decisions 2 and 3).** Only people whose first touch has an ad id with
`source_type` `ad` (or empty, older rows) (FR-033); not "do not message", not "stop" (`channel_identities.permission`
withdrawn by a stop) at queue and at send (FR-031, constitution XII); clinics whose `organizations.settings ->>
'country'` is SA, AE, KW, QA, BH or OM no longer start off: the owner decided on 2026-11-25 to "send everything
normally in Egypt and the Gulf" (decision 2; M10 turned on every switch nobody had touched, made the country trigger a
no-op and removed the `gulf_off` reason, which stays only on rows written before); the clinic's switch, the team's switch, the platform switch `ads` in `app_config` (016's remote switch)
and the licence (`_licence_can_write`) all must allow it (FR-037).

## E. Recorded sample account

**R20. One code path, two transports.** `supabase/functions/_shared/meta_ads.ts` holds the Insights reader, the
account check and the event sender behind a `MetaTransport` interface: `liveTransport(token)` (fetch to Graph) and
`sampleTransport(variant)` reading JSON files from `supabase/functions/_shared/fixtures/meta_ads_sample/`
(`account.json`, `debug_token.json`, `dataset.json`, `insights_<variant>_p<n>.json`, `events_ok.json`,
`events_refused.json`). A clinic in `sample` mode uses the sample transport for everything; its event sender never
calls Meta and records `accepted (sample)` (FR-007, FR-036). The variant (`base`, `day8_corrected`, `broken_token`,
`throttled`) is chosen in the console to drive the US2 and US5 tests. The same files feed the Deno test.
- **The sample** (made to the spec's tests): ad account `act_000000000000001` "Sample clinic ads", EGP,
  `Africa/Cairo`; October 2026 (31 days); 3 campaigns, 5 ad sets, 8 ads (one renamed on day 20, one deleted on
  day 25); with a seed SQL `supabase/seed/ad_sample/sample_people.sql` of 40 people on those 8 ads (bookings,
  arrivals, payments, one refund, one returning patient, one person with two ad touches, one with a post touch, two
  direct messages, two unknown) and a hand-worked sheet `specs/018-ad-to-cash/fixtures/expected_report.json` (SC-002).
- **Switching to live** deletes the clinic's sample spend, objects, runs and outcomes in one transaction (spec edge
  case); a clinic is never both.

## F. Money, currency, the report and who sees it

**R21. Conversion rate (owner decision 11).** `ad_fx_rates (org, month, from_currency, to_currency, rate_ppm)`:
how many minor units of the clinic's currency one minor unit of the account's currency is worth, × 1,000,000, as an
integer (no floating point on devices; SQLite has no exact numeric). Entered by the Synapse team per clinic and month
in the console. A month without a rate uses the latest earlier month's and the report marks it "last month's rate";
with no rate at all, costs and ROAS show a dash with "rate not entered". Conversion rounds half away from zero per
ad-month, then sums. No outside rate service (spec assumption).

**R22. Attribution (decisions 4–6).** One query, the same on the server (`ads_report`, for the console and the pgTAP
file: the database is the authority, constitution IV) and on the device (`ad_report_sql.dart`, offline). For a period
`[from, to]` (clinic days):
- *New lead of an ad:* a contact (not deleted, not merged) whose `first_touch_id` touch has this `ad_id` and
  `touched_at` (in the clinic's day) inside the period; "returning via ad" when the contact has a visit, a queue
  ticket or a payment before `touched_at`.
- *Booked / arrived:* the contact's first `appointments` row created at or after `touched_at` (any later status) /
  first `queue_tickets` row at or after it.
- *Paying patient / money:* sum of `payments.amount_minor` of kinds `payment`, `deposit`, `refund` (credit use and
  opening balance never count, constitution III) with `paid_at ≥ touched_at`; "first 90 days" when `paid_at <
  touched_at + 90 days`; total until today. A paying patient has a positive 90-day net.
- *Conversations:* every ad touch of the ad in the period (also people already known).
- *Spend:* `ad_spend_days` of the ad with `day` in the period (the account's days, R3).
- *ROAS:* 90-day money ÷ spend converted (R21), shown as "×2.4"; cost per lead / booking / paying patient = spend ÷
  count. Any division by zero or a missing rate → dash with a hint (FR-021).
- *Also touched:* contacts with a non-first touch of the ad in the period, counted apart and never in totals.
- *Still counting:* the 90-day column of a period whose last day is less than 90 days ago.
- The refund rule of acceptance US3-3 ("lowers the period in which it was recorded") applies to the cohort view by
  `paid_at`: a refund belongs to the person's 90-day window when its `paid_at` is inside it.

**R23. Local performance.** 20,000 contacts, 200 ads, 12 months of spend (73,000 spend rows), 60,000 payments.
The query groups per contact first (one row per attributed contact with its first booking, arrival and money) and then
per ad, using local indexes `ad_spend_days (ad_id, day)`, `ad_touches (ad_id)`, `contacts (first_touch_id)`,
`payments (contact_id, paid_at)`, `appointments (contact_id, created_at)`, `queue_tickets (contact_id, created_at)`.
Target under 2 s (SC-010), measured in trial T5 like 017's next-steps report.

**R24. Where it shows.** A dedicated page **Reports › From ad to cash** (`/reports/ad-to-cash`), listed in the
Reports tab only for `reports.money_ads`; the generic report framework (`ReportSpec`) is flat and exportable, this one
is a tree with a people drill-down. **No PDF or Excel export in this spec** (FR-024: no printout); owner decision.

**R25. Permission.** `reports.money_ads` in `permission_catalogue()` (group `reports`) and `role_templates()` for
`owner` only; `synapse_team` gets it by backfill like 017. `_check_role_input` (anchor patch) refuses it in any custom
role (`owner_only_permission`), so the owner cannot grant it (spec assumption). The role editor shows it locked with
"Only the clinic owner and the Synapse team".

**R26. Streams and RLS.** New stream `ads` with `r.permissions ->> 'reports.money_ads' = 1`: `ad_objects`,
`ad_spend_days WHERE is_recent` (13 months, cleared nightly), `ad_fx_rates`, and `ad_touches` again (the owner gets
them through `inbox` too; PowerSync keeps one copy). RLS `_select` policies of these new tables require
`public.has_permission(org_id, 'reports.money_ads')`, not only `my_org_ids()`. `ad_settings` and `ad_accounts`
(state, names, currency, zone, last pull; no money, no token) go in the `clinic` stream for Settings › Ads.
`ad_outcomes`, `ad_pull_runs`, `ad_secrets` are server only.

## G. Trial results

To be filled by the trials of the quickstart (T1–T6).

- **T1 (Insights on a live account)** — not run (needs owner action B1/B2).
- **T2 (Conversions API for business messaging)** — not run (needs B2, B4).
- **T3 (health restriction notice)** — not run (owner action B3).
- **T4 (token scopes without App Review)** — not run (B2).
- **T5 (report speed, 20,000 people)** — run 2026-11-25 in `test/features/ad_cash/ad_report_test.dart` (local
  PowerSync database, 20,000 people, 200 ads, 12 months = 73,000 spend days, 60,000 payments, a booking and arrival
  for half): **about 1.1 s** for the 12-month report (target 2 s). The first version took minutes: the people query
  left-joined `payments` and SQLite scanned the whole table per person; per-person sums as correlated subqueries
  use the `payments (contact_id, paid_at)` index.
- **T025 (server report against the expected sheet)** — 2026-11-25, dry run on dev in one rolled-back transaction
  (M1 without section 7 and its `drop … if exists` lines, M2–M4 with the delete lines of function bodies made
  no-ops, M5, a throwaway clinic, `ads_connect_sample`, a `first` pull of the sample's 242 rows through
  `ads_pull_save`, then `supabase/seed/ad_sample/sample_people.sql`): the seed loaded without error (the clinic's
  booking policy did not refuse the past-dated appointments), spend 1,348,550 / 242 rows, and `ads_report` equals
  `expected_report.json` on **every** figure of every campaign, ad set, ad, bucket, the tracking rate and the
  people, new only and with returning. Disagreements and resolutions:
  1. The order of an ad's people: the sheet lists the returning person R01 last; the report orders by first touch
     (R01, touched 10 October, sits between P05 and P06). Resolution: order is presentation, not a figure; both
     the pgTAP file and the Dart test compare people by key. The sheet is unchanged.
  2. "Direct message" and "unknown" were not defined in R22. Resolution (as the sheet already counted them): direct
     = no first ad touch and a first message without an ad in the period (016 writes such a touch for every new
     WhatsApp lead); unknown = no touch at all and recorded in the period. Both are new by definition (never
     "returning").
  3. `paid_total` is "from the touch until today": future-dated rows (none in real life) are not cut at today.

- **T6 (spend parity with Ads Manager, SC-003)** — after the first live month + 7 days.
- **Local full run of M1–M9 and the pgTAP files (T040–T042 prep, 2026-11-25).** The repository's migration files
  cannot rebuild dev by replaying them (dev's history has other timestamps and a few files were changed after they
  reached dev, so anchor patches such as `merge_row_booking` and `payers_flags` miss on a replay). Method instead:
  dev's current schema (through 017) read from the catalogue with `execute_sql` (one composite type, 101 tables with
  defaults, 1,273 constraints, indexes, 317 functions with their grants, 7 views, 147 triggers, RLS and 87 policies,
  table grants, the `powersync` publication, the platform-wide settings rows) and loaded into a local PostgreSQL 16
  beside a stand-in for Supabase (roles, `auth`, `storage`, `vault`, `extensions` with `pgcrypto` / `uuid-ossp` /
  pgTAP 1.3.2, small `pg_cron` / `pg_net` stand-ins). pgTAP through `tool/pgtap_wrap.py` (its `--@include` line
  loads the sample people). Results: before M1–M9, 016 **30/30** and 017 **128/128**; M1–M9 apply cleanly; after,
  018 **97/97**, 017 128/128, 016 30/30, and every other test file has the same result as before; a second apply of
  M1–M9 is clean and leaves functions, policies, indexes, settings and publication identical (checksums), and the
  tests pass again. Five bugs in the test file fixed (none in the migrations). Limits: PostgreSQL 16 locally, 17 on
  dev (the 017 `MAINTAIN` grants were dropped from the copy); Vault, `pg_net` and `pg_cron` are stand-ins, so nothing
  about real HTTP calls or the cron schedule is proven here.

## Sources

- Meta Marketing API: [Insights](https://developers.facebook.com/docs/marketing-api/insights),
  [Insights limits and best practices](https://developers.facebook.com/docs/marketing-api/insights/best-practices)
  (28-day restatement, account time zone, throttling header, async advice),
  [rate limiting](https://developers.facebook.com/docs/marketing-api/overview/rate-limiting) (BUC formulas, error
  codes), [changelog](https://developers.facebook.com/documentation/ads-commerce/marketing-api/marketing-api-changelog.md)
  (v24–v27 dates), [Ads Insights metric availability updates, 2025-10-16](https://developers.facebook.com/blog/post/2025/10/16/ads-insights-api-metric-availability-updates/)
  (37/13/6 months; 7d_view and 28d_view removed 2026-01-12),
  [v26 announcement, 2026-07-29](https://developers.facebook.com/blog/post/2026/07/29/introducing-graph-api-v26-and-marketing-api-v26/).
- Third party on v27.0 (2026-11-04): [ppc.land](https://ppc.land/metas-api-v27-may-add-catalog-products-to-new-ads-by-default/).
- Conversions API: [business messaging onboarding](https://developers.facebook.com/documentation/ads-commerce/conversions-api/business-messaging.md)
  (permissions, dataset endpoint, event list, hashed path, 7-day matching, "Meta does not assist with
  deduplicating"), [server event parameters](https://developers.facebook.com/docs/marketing-api/conversions-api/parameters/server-event)
  (`event_time` 7 days and whole-request refusal, `action_source` values),
  [automatic events](https://developers.facebook.com/documentation/business-messaging/whatsapp/embedded-signup/automatic-events-api).
- WhatsApp webhook referral: [messages reference](https://developers.facebook.com/documentation/business-messaging/whatsapp/webhooks/reference/messages/text).
- Third party on refused event names and the business-messaging list: [Zernio](https://docs.zernio.com/ads/send-whatsapp-conversion),
  [Stape, 2026-07-24](https://stape.io/news/whatsapp-conversion-api).
- Third party on health and wellness restrictions: [Stape, 2026-10-02](https://stape.io/blog/healthcare-ads-facebook-conversion-tracking),
  [Search Engine Land](https://searchengineland.com/meta-ads-restrictions-health-wellness-campaigns-453094),
  [Triple Whale](https://www.triplewhale.com/blog/meta-health-and-wellness-brands).
