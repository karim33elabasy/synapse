# Research: 019 Growth reports

Sources are Meta's, Supabase's and PowerSync's own documents unless marked "third party". Read on **2026-11-25**.
"Unverified" means not confirmed in an official document; each such point names the trial of
[quickstart.md](quickstart.md) (T1–T4) that settles it before anything depends on it. Nothing in this spec needs a
live clinic to be built: every story runs on the 018 sample clinic extended in R23.

## A. What changed against the spec and the growth-engine plan

| The spec / plan said | Research found | Decision |
|---|---|---|
| Alert when the number's "daily limit went down" (FR-031.5); read "quality and daily limit" (FR-032, plan §8.6) | Meta, *Messaging limits* and *Upcoming messaging limits changes*: since **2025-10-07** the limit is set **per business portfolio** and shared by all its numbers; the phone field `messaging_limit_tier` "has been deprecated", read `whatsapp_business_manager_messaging_limit` (values `TIER_250`, `TIER_2K`, `TIER_10K`, `TIER_100K`, `TIER_UNLIMITED`); "the Flagged state is no longer possible, and a drop in a phone number's quality rating does **not** downgrade its messaging limit" | The daily reading asks for `quality_rating`, `whatsapp_business_manager_messaging_limit` (falling back to `messaging_limit_tier` when absent), `throughput`, `status`, `name_status` (R16). The quality alert stays as written; "the limit went down" stays as a condition but is expected to be rare. Spec FR-031.5 and FR-032 edited (the limit is the clinic's business account's) |
| `phone_number_quality_update` "could replace polling" (input) | Meta's webhook reference: fires when "a business phone number's throughput level changes"; events `ONBOARDING`, `THROUGHPUT_UPGRADE`; `current_limit` / `old_limit` deprecated (removed February 2026), use `max_daily_conversations_per_business`. **No quality rating in it.** Third party (8x8) still lists `FLAGGED` / `DOWNGRADE` from the older version | **Poll once a day** (FR-032). The webhook is not subscribed in this spec (backlog: store its limit notices as readings) (R17) |
| "New patients from ads": "the payer's first touch is a Meta ad (018's first-ad credit)" (FR-010) | 018 keeps a boosted post (`source_type = 'post'`) apart from ads in its report (bucket "from a boosted post") and never sends its outcomes to Meta (018 R19) | **A boosted post is not an ad** here either: "from ads" = first touch with an ad id and `source_type` `ad` or null, connected or not (018's ads plus the "ad not in a connected account" bucket). The leads tile shows boosted posts on their own line, as 018. Spec FR-010 and FR-018 edited (R2) |
| A flow changed to another report group: "past payments keep the group they had when they were paid" (edge case) | Keeping a group per payment needs a history of every flow's group; runs already freeze their version at entry (017) | The run takes the flow's **group at entry** (`flow_runs.report_group`), the same rule as its version. Spec edge case edited (R14) |
| Spec 018 "written and tested locally, waiting for the owner's approval to apply on dev" (Sources) | Applied on dev 2026-11-25 (M1–M12, `meta-ads` deployed) | Sources line updated |
| "Message cost visible only to `reports.money_ads`" (FR-003, decision 14) | 017 already syncs `flow_step_stats.cost_usd_micro` to every `automation.view` role and `messaging_settings.spend_*` to every member (both never shown outside Settings › Messages since the owner's 017 decision) | This spec shows message cost only to `reports.money_ads` and **does not widen** any stream (R13). Moving those columns out of the two streams is a separate change (backlog; owner decision 20) |

## B. "Synapse earned you": attribution

**R1. Parts and order (FR-009 to FR-012).** One SQL function `growth_attributed_payments(org, from, to)` returns
every money row of kinds `payment`, `deposit`, `refund` with `paid_at` in the period (clinic days, R7) and its
attribution: `part` (`ads`, `flows_new`, `brought_back`, or null), `source_kind` (`ad`, `run`), `source_id` (the
first touch or the run), `also` (the reasons not used, as a jsonb array), `branch_id`. Credit use and opening balance
never count (constitution III, as 018). Per payment, in order:
1. **Ads**: the payer's first touch (`contacts.first_touch_id`) is "from an ad" (R2), the payer is not "returning via
   ad" (018 R22: a visit, queue ticket or payment before `touched_at`), and `paid_at` is in `[touched_at, touched_at +
   90 days)`.
2. **Flow**: among the payer's runs that are *eligible* — `report_group` (at entry, R14) in `new_leads`,
   `bring_back`, `next_treatment`; `is_test` false; the person not a test number (R10); `reached_at` not null (a
   message delivered or a call task done, R5); `entered_at ≤ anchor` and `paid_at < entered_at + 120 days`; the
   anchor booking (R3) created **at or after** `entered_at` — the one with the **latest `entered_at`** wins (ties:
   smaller run id). Part `brought_back` when the payer had a visit or an arrived queue ticket before that run's
   `entered_at`, else `flows_new`.
3. Else not counted. Every eligible reason not used is listed in `also` ("also followed by a flow", "also in
   6-month recall").
- *Why:* the order and windows are the owner's decisions 1–2; one function feeds the card, the months, the weekly
  report, the console and pgTAP (constitution IV); the device's `attribution.dart` + `earned_sql.dart` follow it
  line by line.

**R2. "From an ad".** First touch with `ad_id` not null and `source_type` in (`ad`, null), whether or not the ad is in
a connected account (018 R22 buckets "ad" and "not connected"); `source_type = 'post'` is not an ad (A). Direct
messages and unknown sources never count under ads; they may count through a flow.

**R3. The booking a payment pays for (the anchor).** In order: the invoice's `appointment_id`; else the invoice's
visit's `appointment_id`; else the visit itself (its `visited_at`, for a walk-in); else, for a deposit or a payment
with no invoice, the person's latest appointment created at or before `paid_at`; else `paid_at` itself (a walk-in who
pays at once). The anchor time is that appointment's `created_at` (or the visit's / payment's time). "A booking that
existed at entry never counts" (FR-011) is `anchor < entered_at`.

**R4. Refunds (FR-013).** A refund (`kind = 'refund'`, negative amount, `reverses_payment_id`) takes the attribution of
the payment it reverses, computed as of that payment, and counts in the period of the refund's own `paid_at`. A refund
of a payment that never counted has `part = null`. A refund with no `reverses_payment_id` (older rows) never counts.
A part's period figure may be negative and is shown so.

**R5. Milestones instead of the message window.** The PC holds conversations and messages for 30 days only (016), so
facts the funnel and attribution need are stamped once by server triggers on columns that sync with their rows:

| Column | Set when | Never changed after |
|---|---|---|
| `contacts.talked_at` | the first inbound message after the clinic's first outbound message to the person (`messages` insert, direction `in`) | yes (earliest kept on merge) |
| `contacts.ready_at` | the first time `temperature` becomes `hot` (017's Ready; a hand rating reaches the same column) | yes |
| `flow_runs.reached_at` | the first message of the run marked delivered (`engine_on_status`) or the first call task of the run done (`engine_task_outcome`) | yes |
| `flow_runs.stopped_at` | the person writes "stop" (`channel_identities.permission_source = 'stop'`) or becomes `not_interested` within 72 hours after a send of the run; also adds 1 to `flow_step_stats.stopped` of that send's step and day | yes, once per run |
| `flow_runs.report_group` | at insert, from the flow (R14) | yes |

M2 backfills them from the server's full history. They are event moments like 016's `first_touch_id` and
`temperature_at`, not aggregates (plan §16).

**R6. Three sources for a figure, and the PC's horizons (FR-006, FR-047).** The PC holds: money, appointments, queue
tickets, visits, contacts, touches, journeys, flows, `flow_step_stats` — all history; ad spend 13 months (018);
conversations and messages 30 days (016); runs active or ended in the last 90 days (017) **plus** a new flag
`flow_runs.in_reports` (real runs entered in the last 200 days: two months of payments plus the 120-day window, R1),
cleared nightly. For each figure the screen uses, in order:
1. **The PC** (offline) when the period lies inside every horizon the figure needs (`horizons.dart`: earned and
   flows 200 − 120 = 80 days back for the period start; spend 13 months; message-time figures 30 days; others no
   limit);
2. **the server's months** (`growth_months`, nightly) when the period is whole closed months;
3. **online** `growth_report(org, from, to, branch)` for any other range (constitution II "heavy reports"); offline
   it shows a dash with "this period needs the internet" (FR-021).
"Since the start" = the server's closed months (with "prepared on …") + the PC's current month (spec US1-9).
- *Rejected:* syncing all runs and messages (plan §16); a per-day aggregate table per clinic (a second source of
  truth to keep equal).

**R7. Periods, days and weeks.** Clinic days in `organizations.timezone` with the clinic's day-change hour (as 017's
spend days); ad spend in the account's days (018 R3, noted when they differ). Presets: today, this week, last week,
this month (default), last month, custom ≤ 400 days; the previous period has the same length and ends the day before.
The week is **Saturday 00:00 – Friday 24:00** by default (`growth_settings.week_start` 6 = Saturday, decision 9).

**R8. People and marks.** "People behind a figure" = distinct payers whose net counted money in that part and period
is above zero. **Still counting**: the ads part of a period whose start is less than 90 days ago, the flow parts less
than 120 days ago (FR-017). "Since the start" people are distinct over the whole range.

**R9. Spend and message cost beside the card (FR-014).** Ad spend = 018's account spend for the same period,
converted by 018's `ad_fx_rates` rule (`figures.dart`, half away from zero per ad-month). Message cost = sum of
`flow_step_stats.cost_usd_micro` for the period's days (017: the cost of every flow send; Inbox replies are free
service conversations or not counted by 017), converted with the clinic's `ad_fx_rates` row `from_currency = 'USD'`
(the same table and fallback, "last month's rate"): `minor = round_half_away(usd_micro × rate_ppm ÷ 10^10)`. No USD
rate → cost shown in USD with "rate not entered" and the "after spend" figure a dash. The Synapse subscription is
not subtracted (decision 4).

**R10. Test numbers, test runs, merges.** A person is a test number when their phone (digits) is in
`messaging_settings.test_numbers`; their payments and runs never count anywhere; `is_test` runs never count (017
decision 5). Merged people (016 `merge_contacts`): the survivor keeps the earliest first touch (016), every run (017),
the earliest `talked_at` / `ready_at` (M2 patch); a payment is one row, so it counts once.

## C. Dashboard, funnel, flows

**R11. Tiles (FR-018).**
- **Leads**: contacts (not deleted, not merged, not a test number) whose first `ad_touches` row (any, with or without
  an ad id; 016 writes one for every new WhatsApp person) is in the period and who had no visit, queue ticket or
  payment before it; split **from an ad** (R2), **from a boosted post**, **direct message**, **unknown** (a lead with
  `lifecycle = 'lead'` and no touch, created in the period with a message source).
- **Bookings**: appointments created in the period (any status), cancellations shown apart; new = the person had no
  visit or arrived ticket before the booking.
- **Arrivals**: distinct people with a queue ticket `arrived_at` in the period; new / existing as above.
- **Revenue**: the Income report's net for the same period and branch (`income_parts.dart` through the Reports
  domain), so the two can never differ.
- **Ad spend, ROAS**: 018's `AdCashRepo` figures for the period, whole clinic (FR-020).
- **Pending money**: (a) the Debts report's total now (Reports domain); (b) journeys at stage `plan` with
  `subject_kind = 'item'`, valued at the item's current list price (`catalog_items.default_price_minor`, the branch's
  `item_prices` when a branch is chosen), and the count of `plan` journeys without an item.
- **Recall not booked**: people with an eligible run (R1, group `bring_back` or `next_treatment`, reached) that is
  active, or ended in the period with a status other than `goal`, and with no appointment created since `entered_at`.
- **Unanswered**: now — conversations with `waiting_since` not null, and late ones past `channel_connections.
  reply_limit_minutes`; period — share of first replies after the limit and the median first reply (PC within 30
  days, else R6).
- **WhatsApp number**: `channel_connections.quality`, `messaging_limit`, `checked_at` (all members already receive
  this row, 016).

**R12. Funnel and loss (FR-022, FR-023).** Cohort = leads of R11 in the period. Steps: lead → **talked**
(`talked_at` not null) → **Ready** (`ready_at`) → **booked** (an appointment created at or after the first touch) →
**arrived** (a ticket arrived after it) → **paid** (net payments after the touch above zero). A person counts at every
step they reached; earlier steps they skipped are counted "skipped" (spec US3-2). Median time from the first message to
the booking. Loss table for the cohort: journeys `lost` by `opportunities.lost_reason_code` (new column; a journey with
only the old free text counts `other_written`); "not interested" (`temperature = 'not_interested'`) or "stop"
(`channel_identities.permission_source = 'stop'`); "can't reach" (`temperature = 'unreachable'` or
`wa_state = 'no_whatsapp'`); "went quiet" (no booking and `last_inbound_at` older than 30 days); AI concerns (017's
`conversations.ai_concerns` of people who did not book, PC within 30 days else R6). A person who booked after being
lost leaves the loss table (spec US3-4). The campaign filter uses 018's first-touch ad → ad set → campaign and is
offered to `reports.money_ads` only.

**R13. Permissions and streams.** New permission `reports.growth` (group `reports`), in the owner template (every
key) and backfilled to `owner` and `synapse_team` roles; any custom role may hold it, but `_check_role_input` (anchor
patch) refuses it without **`inbox.view` and `automation.view`** (`growth_needs_inbox_automation`): the screens read
those streams' rows, so no row reaches a device that did not already get it. The role editor turns the two on with it.
Streams:
- **`clinic`** (every member): `growth_settings` (start date, week start, thresholds; no money).
- **`automation`** (existing): a second `flow_runs` query `WHERE in_reports` with the same columns (+ the new ones).
- **`growth`** (new, `r.permissions ->> 'reports.growth' = 1`): `growth_alerts WHERE audience = 'growth' AND
  is_recent`, `growth_suggestion_marks`, `growth_months WHERE kind = 'counts'`.
- **`ads`** (018, `reports.money_ads`): `growth_months WHERE kind = 'earned'`, `growth_alerts WHERE audience =
  'money_ads' AND is_recent`, `growth_weekly_reports WHERE is_recent`.
RLS `_select` of each new table requires `my_org_ids()` and the matching permission (row by row on `growth_alerts` and
`growth_months`). Comparisons in streams use `= 1` (016's lesson).

**R14. Report group (FR-024).** `flows.report_group` in `new_leads`, `bring_back`, `next_treatment`, `care`. On
insert a trigger suggests it from the first rule that enters the flow: `lead_created` → `new_leads`;
`service_recorded` / `diagnosis_recorded` → `next_treatment`; `every_night` → `bring_back`; any `appointment_*` or
`no_show` → `care`; none → `care` (the safe side: never counted). Presets carry it in their content
(`race_72h` new_leads, `appointment_reminders` care, `recall_6_months` bring_back, `crown_after_root_canal`
next_treatment, `post_procedure` care, `no_show_follow_up` bring_back; Sherif checks, owner action B3) and
`platform_apply_preset` copies it. M1 backfills existing flows (preset first, else the rule). Editable through
`merge_row` by `automation.manage`. Runs copy it at entry (A).

**R15. Messages (FR-027).** Per step (and per template, summing the steps that send it): sent, delivered, read,
replied, booked from `flow_step_stats`, stops from the new `flow_step_stats.stopped` (R5); rates over sent. Warnings
with at least 40 sent: stop rate ≥ 5% → "many people stop after this message"; read ≥ 60% and replied < 5% → "read but
not answered". Thresholds from `growth_settings.thresholds` (decision 11).

## D. The WhatsApp number

**R16. The daily reading (FR-032).** `GET https://graph.facebook.com/{GRAPH_VERSION}/{phone_number_id}?fields=
quality_rating,whatsapp_business_manager_messaging_limit,messaging_limit_tier,throughput,status,name_status` with
the clinic's token (`wa_token_for`, 016). Values: `quality_rating` `GREEN` / `YELLOW` / `RED` / `UNKNOWN` (Meta's
examples show `UNKNOWN` and `NA`; the colours are third party, AWS and Bird) → stored as `high`, `medium`, `low`,
`unknown`; the limit as Meta's tier text; `throughput.level` as text. Saved by `wa_health_save(connection, jsonb)` as
one `wa_quality_readings` row (90 days) and copied to `channel_connections.quality`, `messaging_limit`, `checked_at`
(the columns 016's `refresh_health` already writes). A drop = a lower rank than the previous reading (high > medium >
low; `unknown` never raises an alert) or a lower tier. *Unverified:* whether `whatsapp_business_manager_messaging_limit`
answers on v26.0 for a phone number node and whether `messaging_limit_tier` still answers (T1); either may be null and
the tile shows a dash for the limit.

**R17. Webhook.** Not used now (A). Backlog: subscribe `phone_number_quality_update` and store its
`max_daily_conversations_per_business` as a reading between polls.

**R18. Where the call lives.** `platform-admin` already has an engine-secret entry with `verify_jwt` off (017's
`spend_reconcile`); it gains `wa_health`: for every connected WhatsApp connection of a clinic with the switch on
(`wa_health_targets()`), the reading above, at most 5 a second, 110 s; a 190/102 marks the connection broken like 016.
The reader is `_shared/wa_health.ts`, also used by `wa-send refresh_health` (one reader, two callers). Called once a
night by `growth_nightly` through `_engine_call`. Sample clinics have no connection: their readings are seeded (R23).

## E. Alerts and suggestions

**R19. Alerts (FR-028 to FR-033).** `growth_checks(org, as_of date)` evaluates the five conditions of FR-031 with the
per-clinic thresholds; one `growth_alerts` row per (clinic, kind, subject) while the condition holds: opened once
(`unique (org_id, kind, subject_key) where closed_at is null`), `last_seen_day` moved each day it still holds, closed
(`closed_at`) the first day it does not; never two per kind and subject a day (SC-005). Subjects: the ad id, the
connection id, `clinic` for the others. Ad alerts (`ad_no_result`, and `tracking` when it is about ad ids or spend)
carry `audience = 'money_ads'`; the rest `growth`. The ad and tracking conditions reuse 018's evaluation (the rows
`ads_no_result`, `ads_tracking_broken`, `ads_spend_stale`, `ads_pull_failed`, `ads_token_broken` that
`ads_nightly_checks` wrote for the day) and add the second ad condition (3 × the 14-day average cost per booking with
no booking) — the team's alerts stay as they are, the owner gets one copy (FR-033). The no-show rate is no-shows ÷
appointments due (cancelled excluded) over 14 days against the 8 weeks before, only with ≥ 4 weeks of history (spec
US5-5). Hiding writes `hidden_until = now + 7 days` (owner or `reports.growth` for its audience) through `merge_row`.
The PC also evaluates the conditions that need only its data (late messages, no-shows) when the dashboard opens and
shows them as "checked on this PC" until the server's row arrives; the PC never writes an alert (FR-029).

**R20. Suggestions (FR-034 to FR-039).** Computed, not stored: `suggestion_rules.dart` on the PC (shown offline) and
`growth_suggestions(org, as_of)` on the server (for the weekly report's top 3 and the console), same thresholds and
order. Money at stake: the amount for debts, plans (list prices) and spend (the weak ad's spend over the account's
average per booking); else people × the clinic's average net payment per arriving patient over 90 days, marked
"estimate". Marks are insert-only rows (`growth_suggestion_marks`: rule, mark `done`/`not_now`, `until = now + 14
days`, who, when) written offline through `merge_row`; the latest mark within its `until` hides the rule.
**Make call tasks** writes `flow_tasks` rows offline (kind `call`, new column `suggestion_key`, title in both languages
with the reason) through a new `merge_row` route, ids `_uuid_v5(org || contact || rule || clinic day)` so two PCs
pressing the same day write one row; the server inserts only when no open task with the same `contact_id` and
`suggestion_key` exists (partial unique index), else drops it silently (the PC's copy disappears at the next sync).
The PC asks once with the count and takes only people still matching the rule at that moment (FR-037). Buttons never
send, pay, edit ads or apply presets (FR-038); "Turn on" opens the paused flow for `automation.manage`, otherwise says
"ask the Synapse team".

## F. Weekly reports

**R21. Preparing and freezing (FR-040 to FR-044).** `growth_weekly_prepare(org, week_start)` stores one
`growth_weekly_reports` row per clinic and week (unique key; a second call does nothing): `figures` (jsonb: earned for
the week and since the start with parts, leads, bookings, arrivals, revenue, spend, ROAS, unanswered and late, no-show
rate, the number's quality — each with the week before), `alerts` (open during the week), `suggestions` (top 3 at
preparation with counts and money at stake), `state` (`ready`, `no_activity`, `clinic_off`), `prepared_at`. It is
called from `growth_tick` once the clinic's local time is Saturday ≥ 04:00 and the night's work is done (R22), so it
is ready well before 08:00 whether or not any PC is on. The row never changes except `late_entries`: nightly, the
count of money rows, appointments and arrivals of that week whose `server_received_at` is after `prepared_at`
(FR-042). A licence that cannot write or a switched-off clinic still gets a `clinic_off` report; the jobs resume
without doubles (unique key).

**R22. The clinic's daily work.** `growth_daily(org)` runs from `growth_tick` once per clinic day, when the clinic's
local time is ≥ 04:00 and either the clinic has no ad connection, or 018's pull for the day ended (`ad_settings.
last_pull_at` today), or it is ≥ 06:00: it prepares the months (`growth_prepare_months`), runs `growth_checks`, and on
Saturday the weekly report. 016's `growth_nightly` (01:15 UTC) keeps the life rules, the `in_reports` / `is_recent`
flags and the `wa_health` call. The weekly notice is a `growth_alerts` row of kind `weekly_ready` (`audience =
'money_ads'`), which the PC's `GrowthAlertsBridge` turns into a bell line and the Windows notice (016), closed after 7
days; nothing leaves the app (FR-043).

## G. The sample, performance and trials

**R23. The sample extended (spec "Sample data").** On the 018 sample clinic (after `ads_connect_sample` and
`supabase/seed/ad_sample/sample_people.sql`), a second seed `supabase/seed/growth_sample/sample_flows.sql` (fixed ids,
safe to run again, refuses a non-sample clinic) adds:
- `growth_settings.start_date = 2026-09-01`; a USD rate for October (`ad_fx_rates` USD→EGP 50.00, `rate_ppm`
  50,000,000), none for November ("last month's rate");
- four flows: F1 `sample_race_72h` (new_leads, sales, active), F2 `sample_recall_6m` (bring_back), F3
  `sample_crown_after_rc` (next_treatment), F4 `sample_reminders` (care; paused on 2026-11-15), each with one
  message step and its rule;
- runs, bookings, arrivals and money (phones `+20100001900NN`; existing patients have a visit and payment in 2026
  before their run; times UTC):

| Key | Who | Run(s) | Booking created → came | Money | Counts as |
|---|---|---|---|---|---|
| P02 (018) | ad A1, touched 10-03 10:00 | F1 10-03 10:05, reached | 10-03 11:00 → 10-06 | dep 500 10-03, 1,500 10-06 | **ads** 2,000, also F1 |
| D01 (018) | direct 10-07 10:00 | F1 10-07 10:05, reached | 10-07 11:00 → 10-10 | 500 10-10 | **flows_new** 500 (Oct) |
| D02 (018) | direct 10-15 | F1 10-15, reached | — | — | funnel only |
| E01 | existing (visit 2026-04-10) | F2 10-01 09:00, reached | 10-04 → 10-12 | 800 10-12 | **brought_back** 800 (Oct) |
| E02 | existing (visit 2026-03-15) | F2 10-02 (replaced 10-10), F3 10-10, both reached | 10-15 → 10-20; 11-01 → 11-10 | 1,200 10-20; 1,500 11-10 | **brought_back** via F3 (also F2): 1,200 Oct, 1,500 Nov; brought back once |
| E03–E07 | existing | F2 10-03…10-07, reached, still waiting | — | — | recall not booked (5) |
| E08 | existing, booked 10-01 for 10-08 | F4 10-06, reached | (before entry) → 10-08 | 400 10-08 | nothing (care; booking before entry); F4's "after the flow" 400 |
| E09 | existing (visit 2026-05-02) | F3 10-11, reached | 10-12 → 10-14 | 2,000 10-14; refund −500 11-05 | **brought_back** +2,000 Oct, −500 Nov |
| E10 | existing (visit 2026-01-20) | F2 2026-06-01 (expired 07-01), reached | 11-02 → 11-06 | 900 11-06 | nothing (158 days > 120) |
| L01 | new, direct 11-08 10:00 | F1 11-08 10:05, reached; talked, Ready | 11-09 11:00 → 11-11 | 1,000 11-11 | **flows_new** 1,000 (Nov, sample week) |
| L02 | new, direct 11-02 10:00 | F1 11-02 12:00, reached | 11-02 10:30 → 11-04 | 600 11-04 | nothing (booked before entering) |
| L03 | new, direct 11-09 10:00 | F1 11-09, reached; "stop" 11-10 | — | — | funnel loss "stop"; F1 `stopped` |
| T01 | test number | F1 test run 11-03 | 11-04 → 11-05 | 700 11-05 | nothing (test) |
| R01 (018) | returning via ad | — | 10-10 → 10-12 | 1,000 10-12 | nothing (returning, no flow) |

- step statistics (`flow_step_stats`, one day each): F1 10-10 sent 40 / delivered 40 / read 32 / replied 1 / booked 6
  / stopped 1 / cost 2,000,000 µUSD ("read but not answered"); F2 10-05 sent 50 / 48 / 30 / 3 / 4 / stopped 4 / cost
  3,000,000 ("many stop", 8%); F3 10-11 sent 12 / 12 / 10 / 5 / 3 / 0 / 1,000,000; F4 10-06 sent 20 / 20 / 18 / 2 / 0
  / 0 / 0; F1 11-08 sent 10 / 10 / 8 / 2 / 2 / 1 / 2,000,000. (`entered` as sent. 017's `payments_engine` trigger adds
  `paid_minor` when the seed inserts payments after runs; the sheet works it by 017's rule.)
- milestones: `talked_at` for 20 and `ready_at` for 12 of October's 37 message leads, as listed in the seed, plus L01;
  lost journeys with codes `price` (2), `later` (1) and one old free-text reason.
- A second file `supabase/seed/growth_sample/sample_alerts.sql`, for **another** throwaway sample clinic (it would
  change 018's October buckets), seeds the five alert conditions of US5's independent test (a connection with readings
  green → yellow, 6 of 20 conversations late yesterday, no-shows 8% → 25%, a spend day with 2 of 10 leads carrying an
  ad id; A8 already spends with no lead).

**Hand-worked figures** (worked by hand here; `specs/019-reports/fixtures/expected_growth.json` holds them with every
other figure of the sheet, T001):

| Figure (EGP minor units) | October 2026 | November 2026 (to 11-25) | Since the start (09-01 → 11-25) |
|---|---|---|---|
| New patients from ads | 2,550,000 (18 people: 018's 2,450,000 new-only paid 90 days + X01 100,000) | 0 | 2,550,000 (18) |
| Leads won by follow-up flows | 50,000 (D01) | 100,000 (L01) | 150,000 (2) |
| Patients brought back | 400,000 (E01 80,000 + E02 120,000 + E09 200,000; 3) | 100,000 (E02 150,000 − E09 refund 50,000; 1) | 500,000 (3) |
| **Synapse earned you** | **3,000,000 (22 people)** | **200,000 (2)** | **3,200,000 (23)** |
| Ad spend | 1,348,550 (018) | 0 | 1,348,550 |
| Message cost | 30,000 (6,000,000 µUSD × 50.00) | 10,000 (2,000,000 µUSD, "last month's rate") | 40,000 |
| After what you spent | 1,621,450 | 190,000 | 1,811,450 |
| Brought back (people who arrived) | 3 (E01, E02, E09) | 1 (E02) | 3 |
| Week 2026-11-07 → 11-13 earned | 250,000 (L01 100,000 flows_new + E02 150,000 brought back) | week before (10-31 → 11-06): −50,000 (E09 refund) | |

**R24. Local performance.** The dashboard groups per person first, as 018 R23, with local indexes `flow_runs
(contact_id, entered_at)`, `payments (contact_id, paid_at)` (018), `appointments (contact_id, created_at)` (018),
`queue_tickets (contact_id, arrived_at)`, `contacts (talked_at)`, `contacts (ready_at)`, `opportunities (stage)`,
`flow_step_stats (flow_id, day)`. Target under 2 s for 12 months, 20,000 people, 200 ads, 30 flows (SC-009), measured
in trial T3 like 018's T5.

## Trial results

To be filled by the trials of the quickstart (T1–T4).

- **T1 (the number's fields on v26.0)** — not run (needs the test number's token through the console; Synapse team).
- **T2 (weekly timing on dev)** — M8 and M9 applied on dev 2026-11-25; written as pgTAP 4.15 and 4.1–4.2 (`_growth_daily_due` at Saturday 03:59 / 04:00 in Riyadh with no ad pull and 05:59 / 06:00 in Cairo with a sample ad connection: false, true, false, true — so the report of the week before is prepared between 04:00 and 06:00 local, before 08:00; a second `growth_weekly_prepare` for the week does nothing). Not yet run on dev: the rolled-back run timed out on a confirmation; the main session runs the file. A live Saturday through `growth_tick` is still to be watched once.
- **US6–US7 sheet check (2026-11-25)** — the weekly report of 7 Nov by M9's rules gives the sheet's figures except the week before's ad spend: 370.50 (October 31st), as T015 found; corrected in the sheet. The sample's suggestions as of 2026-11-25 (recall not booked, 5, 605,000 estimate) are equal on the PC (Dart test) and, by the same rules, in pgTAP 3.31/3.42.
- **T3 (dashboard speed, 20,000 people)** — run 2026-11-25 in `test/features/growth/growth_speed_test.dart` (local PowerSync database, offline): 20,000 people over 12 months on 200 ads, 73,000 spend days, 30 flows with 40,000 runs, 60,000 payments, 2,000 lost journeys; October: dashboard ≈ 1.2 s, card ≈ 1.2 s, funnel ≈ 0.3 s (all under 2 s). The first run showed the funnel at 3.8 s (lost journeys read through the `stage` index, the "booked after lost" check repeated per appointment: now read by person, the last booking compared in Dart) and the card at 6.4 s with 13 months on the PC (the seed's start date then; a real PC joins the server's prepared months) — the card's period and since the start now run side by side, as do the dashboard's independent reads.
- **T4, US2–US3 (2026-11-25)** — M4 on dev: `growth_report`'s dashboard, funnel, flows and messages for October dry-run against the sheet in a rolled-back run (15 checks, every figure equal at the first run), and the PC's tiles and funnel equal the same sheet (`growth_report_test.dart`). The sheet's debts note expected balances from refunds; by the Debts report's own rule (payments on the invoice) the sample owes 0, and both sides use that rule.
- **T4 (PC equals server on the sample)** — run 2026-11-25 as the pgTAP group 1 (M1–M3 on dev, rolled back) and the Dart test T017: `growth_earned` and the PC equal the sheet for October, November to the 25th, since the start and both weeks. One disagreement, resolved in the sheet: the week of 2026-10-31 holds October 31st's ad spend (370.50 EGP: A1 100, A2 50, A3 40.50, A4 60, A5 30, A7 70, A8 20), so after spend is −870.50 (the sheet had spend 0, −500). The first dry run also showed the attribution query re-done per money row; M3b materialises its steps (1,000 rows in 0.3 s).
- **Desk research 2026-11-25** — R16/R17 and §A rows 1–2 from Meta's pages listed below; the quality colours and the
  older webhook events are third party only.

## Sources

- Meta, WhatsApp Business Platform: [Messaging limits](https://developers.facebook.com/documentation/business-messaging/whatsapp/messaging-limits)
  (portfolio limits; `messaging_limit_tier` deprecated; `whatsapp_business_manager_messaging_limit`; read
  2026-11-25), [Upcoming messaging limits changes](https://developers.facebook.com/documentation/business-messaging/whatsapp/upcoming-messaging-limits-changes/)
  (effective 2025-10-07; "Flagged" removed; quality no longer lowers the limit; webhook field changes, February 2026),
  [phone_number_quality_update webhook reference](https://developers.facebook.com/documentation/business-messaging/whatsapp/webhooks/reference/phone_number_quality_update)
  (throughput and limit only; `ONBOARDING`, `THROUGHPUT_UPGRADE`; `current_limit` deprecated),
  [Manage phone numbers](https://developers.facebook.com/documentation/business-messaging/whatsapp/solution-providers/manage-phone-numbers)
  (`quality_rating`, `throughput.level` in the phone-number response; example `UNKNOWN`),
  [Throughput](https://developers.facebook.com/documentation/business-messaging/whatsapp/throughput).
- Third party on quality colours and flagged state (pre-2025 behaviour): [AWS End User Messaging Social](https://docs.aws.amazon.com/social-messaging/latest/userguide/understanding-phone-number-quality-rating.html),
  [Bird](https://docs.bird.com/connectivity-platform/account/how-to-check-my-quality-rating-and-messaging-limits),
  [8x8 webhook page](https://developer.8x8.com/connect/reference/whatsapp-phone-number-quality-change-webhook) (events
  `FLAGGED`, `DOWNGRADE`, `ONBOARDING`; not reachable on 2026-11-25, seen in search results only).
- Internal: `docs/SUPABASE.md` Slices 016–018; `specs/018-ad-to-cash/research.md` R19, R21–R23, R26;
  `supabase/functions/wa-send/index.ts` `refreshHealth` (reads `quality_rating`, `messaging_limit_tier` today).
