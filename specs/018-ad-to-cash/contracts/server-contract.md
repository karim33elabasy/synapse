# Server Contract: 018

Migrations are numbered from `20261230100000` (after 017's last, `20261220100700`). Existing functions are patched at
exact anchors (raise when the anchor is not found exactly once; skip when already applied; read the live definition
first with `pg_get_functiondef`), as the rules of `docs/SUPABASE.md` require. All functions are `security definer`,
`search_path = ''`, revoked from `public` and `anon`; server-only ones also from `authenticated`. A migration that
reached dev is never edited (fix forward).

## Migrations

| # | File | What |
|---|---|---|
| M1 | `20261230100000_ads_tables.sql` | Tables of [data-model.md](../data-model.md) with checks, indexes, RLS (`_select` on `my_org_ids()` for `ad_settings` / `ad_accounts`; `my_org_ids()` **and** `has_permission(org_id, 'reports.money_ads')` for `ad_objects`, `ad_spend_days`, `ad_fx_rates`; none for the server-only ones), the `powersync` publication; `ad_settings` seeded per clinic (Gulf → `send_outcomes = false`; since M10 every clinic `true`) and in `create_clinic` (anchor patch); permission `reports.money_ads` in `permission_catalogue()` and `role_templates()` (owner) with a backfill of `owner` and `synapse_team` roles; `_check_role_input` anchor patch (`owner_only_permission`); `platform_audit` / `audit_log` checks extended from their live lists; `platform_settings.ads_event_map` |
| M2 | `20261230100100_ads_connect.sql` | Connection, Vault, sample and live modes, broken state (US1) |
| M3 | `20261230100200_ads_pull.sql` | Pull targets, runs, saves, Pull now limit, rates (US2) |
| M4 | `20261230100300_ads_pull_jobs.sql` | `growth_nightly` / `growth_tick` anchor patches (marker `(ads)`): nightly pull, hourly retries, life rules, `is_recent` (US2) |
| M5 | `20261230100400_ads_report.sql` | `ads_report` (US3) |
| M6 | `20261230100500_ads_outcomes.sql` | Outcome triggers, guards, claim with the built payload, results, `merge_contacts` patch, `merge_row` route for `ad_settings.send_outcomes` (US4) |
| M7 | `20261230100600_ads_send_wake.sql` | `growth_tick` anchor patch: the sender every 10 minutes while outcomes wait (US4) |
| M8 | `20261230100700_ads_checks.sql` | `ads_nightly_checks()` and its call from `growth_nightly` (US5) |
| M9 | `20261230100800_ads_console.sql` | The admin console's read functions (`platform_ads_list`, `platform_ads_clinic`, `platform_ads_outcomes`) (US5) |

File numbers follow the order in which the migrations are applied, so a later story built earlier takes the earlier
number; a migration that reached dev is never edited (fix forward).

## Edge Function `meta-ads` (new; `verify_jwt` off, it checks every caller itself)

Graph version from `GRAPH_VERSION` (default `v26.0`). Shared code `supabase/functions/_shared/meta_ads.ts`
(transports, Insights reader, money parser, event sender; research R20). Errors are `{ "code": … }` only; no token,
phone or click id is ever logged.

**Entry 1: the jobs** (header `x-engine-secret`, checked with `engine_secret_ok`; called by `_engine_call`):

| Action | From | Does |
|---|---|---|
| `pull` | `growth_nightly` (all), `growth_tick` (retries) | Loop until done or 110 s: `ads_pull_targets()` → per target: token (`ads_token_for`) or the sample transport; `ads_pull_start(account, kind, from, to)` → run id; read all Insights pages of the range (R1, R5, R6); stop on throttling (`ads_pull_end(run, 'throttled', code)`); else `ads_pull_save(run, rows jsonb)` (one transaction). A 190/102 → `ads_mark_broken(org, reason)` |
| `send` | `growth_tick` (outcomes waiting; at most every 10 min) | Loop until done or 110 s: `ads_claim_outcomes(500)` → batches per clinic with the ready events (built in SQL, R10/R15) and the dataset, test flag; `POST /{dataset}/events` (or sample answer); on a refused batch, each event alone once (R16); `ads_outcome_results(results jsonb)` |

**Entry 2: the admin console** (`Authorization` of a platform admin, checked with `is_platform_admin`; every action
writes `platform_audit`):

| Action | Body | Does |
|---|---|---|
| `connect` | `org_id`, `ad_account_ids` (1–5), `dataset_id?`, `page_id?`, `token` | Checks (R8): `debug_token` scopes, `GET /act_{id}` each, the dataset (`GET /{dataset}` or `GET /{WABA}/dataset`, R11); refused with the first missing thing (`no_ads_read`, `no_events_permission`, `account_not_assigned`, `dataset_not_found`, `account_in_other_clinic`, `no_whatsapp`); then `ads_connect(...)` (token to Vault, accounts, settings, `first_pull_from`) and starts the first pull in the background. Answers the accounts' name, currency and zone |
| `connect_sample` | `org_id`, `variant?` | `ads_connect_sample(org, variant)`: the recorded account (no token) |
| `set_variant` | `org_id`, `variant` | Sample clinics only |
| `go_live` | `org_id` | `ads_go_live(org)`: deletes the clinic's sample rows; then `connect` is required |
| `reconnect` | `org_id`, `token` | Same checks; replaces only the token (FR-006) |
| `disconnect` | `org_id`, `ad_account_id?` | One account or all: `ads_disconnect`; history kept; Vault secrets deleted when none is left |
| `pull_now` | `org_id` | `ads_pull_now_allowed(org)` (4 an hour, FR-013), then the `pull` loop for that clinic |
| `set_rate` | `org_id`, `month`, `from_currency`, `rate` (decimal string) | `ads_set_rate` (to `rate_ppm`, R21) |
| `set_test` | `org_id`, `on`, `test_event_code?` | `test_mode`; the code to Vault (write-only) |
| `set_sending` | `org_id`, `on` | The team's side of the switch (FR-037) |
| `set_event_map` | `map` | Platform-wide `ads_event_map` (R12) |
| `status` | `org_id?` | `platform_ads_list()` or `platform_ads_clinic(org)` |
| `outcomes` | `org_id`, `state?`, `limit` | `platform_ads_outcomes`: counts per state and reason, a sample of refused ones (hashed fields only, FR-039) |

## Database functions

| Function | Called by | Does |
|---|---|---|
| `ads_token_for(org)` | `meta-ads` (service role) | Token and test code from Vault, WABA id and dataset |
| `ads_connect(org, accounts jsonb, dataset, dataset_name, page, token, expires)` | `meta-ads connect` | Refuses an account connected to another clinic; Vault secret create/replace; `ad_accounts` upsert; `ad_settings` `mode = live`, `state = connected`; `first_pull_from` = earliest ad touch of the clinic, at most 12 months back |
| `ads_connect_sample(org, variant)` / `ads_go_live(org)` / `ads_disconnect(org, account)` | `meta-ads` | Mode switches of the data model's state rules |
| `ads_mark_broken(org, reason)` | `meta-ads` | `state = broken`, `platform_audit ads_token_broken` once a day |
| `ads_pull_targets()` | `meta-ads pull` | Per connected account of clinics in `live`/`sample` mode, switch `ads` on, licence writable: the range of R4 (nightly: yesterday−27 … yesterday; first: `first_pull_from` … yesterday in 31-day pieces; gap: from `pulled_through`+1, at most 90 days), skipping accounts with a `running` run younger than 10 min or 4 tries tonight |
| `ads_pull_start(account, kind, from, to, admin?)` / `ads_pull_end(run, state, code)` | `meta-ads` | Run rows |
| `ads_pull_save(run, rows jsonb)` | `meta-ads` | One transaction: upsert `ad_objects` (names, parents, `removed_at_meta`), delete the account's `ad_spend_days` in the range, insert the rows (`spend_minor` already integer), set `pulled_through`, `spend_updated_at`, `state = connected`; run `done` |
| `ads_pull_now_allowed(org)` | `meta-ads pull_now` | 4 runs of kind `now` an hour |
| `ads_set_rate(org, month, from_ccy, rate_ppm)` | `meta-ads set_rate` | `ad_fx_rates` upsert; `platform_audit` |
| `ads_report(org, from, to, include_returning)` | console, pgTAP | Research R22, rows per campaign / ad set / ad / buckets ("ad not in a connected account", "from a boosted post", "direct message", "unknown") with every column of FR-016 and the tracking rate (FR-020). Callable by `reports.money_ads` members and platform admins only. The device's `ad_report_sql.dart` returns the same numbers for the same data |
| `_ads_outcome_make(org, contact, kind, source_id, event_time, value_minor, currency, branch)` | triggers below | The guards of R19 at queue time (`skipped` with a reason, `too_late`, else `waiting`); `source_key` made inside (person and first touch, or the payment id); unique key → nothing on repeat. No row when the clinic is not on a connection with a dataset or the person has no first touch |
| triggers `contacts_ads_qualified`, `appointments_ads_booked`, `queue_tickets_ads_arrived`, `payments_ads_paid` | inserts / temperature change | Data model "When an outcome is made"; errors caught |
| `ads_claim_outcomes(limit)` | `meta-ads send` | `for update skip locked` on `waiting`; the guards again (send phase); age check → `too_late`; builds each event (R10, hashed `ph` with `extensions.digest`, `ctwa_clid` of the first touch, WABA id, page id, value as a decimal string of the clinic currency's exponent); groups by clinic with dataset, test flag and mode |
| `ads_outcomes_summary(org, limit)` / `ads_set_event_map(map)` | `meta-ads outcomes` / `set_event_map` | The console's outcomes of a clinic until M9; the platform-wide event names (each a name of Meta's list or null) |
| `ads_outcome_results(results jsonb)` | `meta-ads send` | Per event: `accepted`, `refused` (code, message, raw answer), or `waiting` again; a restricted-event refusal adds the name to `blocked_events`; alerts |
| `ads_nightly_checks()` | `growth_nightly` | Alerts of FR-040 as `platform_audit` rows, each once a day per clinic (`detail.day`, unique key `platform_audit_ads_alert_day`): `ads_token_expiring` (≤ 14 days; an ended token → broken `token_expired`), `ads_token_broken` (a reminder each night while broken), `ads_pull_failed` (no pull done in 26 hours after a failure; nights in a row), `ads_spend_stale` (an account 2+ days behind with no failing pull), `ads_no_result` (an ad with spend on each of the last 3 account days and no new lead whose first touch is it), `ads_tracking_broken` (the latest stored spend day with spend and fewer than half of its new WhatsApp leads carrying an ad id), `ads_outcomes_refused` (any refusal yesterday, per reason) |
| `platform_ads_list()` / `platform_ads_clinic(org)` / `platform_ads_outcomes(org, state, limit)` | console (`meta-ads status` / `outcomes`) | FR-039: state, last pull, spend yesterday and this month (per account currency), tracking rate (30 days), outcomes this week per state and reason (top refusal reasons, a sample with hashed fields only), Meta's match quality (null until read from Meta), the alerts (48 h in the list, 14 days per clinic). Platform admins and the service role only |
| `growth_tick()` (patched) | `pg_cron` | After the engine block, in its own `begin … exception`: `_engine_call('ads_send', 'meta-ads', {"action":"send"})` when an outcome waits and none was called in 10 min; `_engine_call('ads_pull', 'meta-ads', {"action":"pull"})` once an hour while a target is due (retries) |
| `growth_nightly()` (patched) | `pg_cron` | `ads_nightly_checks()`; life rules of the data model; `is_recent` on `ad_spend_days`; `meta_answer` cleared after 7 days; one `_engine_call('ads_pull', …)` |
| `merge_contacts` (patched) | members | Outcomes follow the survivor (a duplicate key keeps the earlier row) |
| `_check_role_input` (patched) | `save_role` | `reports.money_ads` in a custom role → `owner_only_permission` |
| `merge_row` (patched) | devices | `ad_settings.send_outcomes` only, permission `reports.money_ads`; writes `send_outcomes_at/by` and `audit_log ads_send_outcomes_set`; every other column and table of this spec refused |

## What a member may read

| Rows | Who |
|---|---|
| `ad_settings`, `ad_accounts` | any member of the clinic (Settings › Ads shows state and names) |
| `ad_objects`, `ad_spend_days` (13 months), `ad_fx_rates` | `reports.money_ads` (owner, Synapse team) — RLS and stream |
| `ads_report` | `reports.money_ads`, platform admins |
| `ad_outcomes`, `ad_pull_runs`, `ad_secrets`, Vault | no member; server functions and platform admins (console) |

## Tests (few, by the owner's instruction; constitution X)

One pgTAP file, `supabase/tests/018_ads.test.sql`, through `tool/pgtap_wrap.py`:
1. **Attribution:** the seeded sample clinic (`supabase/seed/ad_sample/`) and `ads_report` equal
   `specs/018-ad-to-cash/fixtures/expected_report.json` for October 2026 (first ad only; "also touched"; refund nets;
   returning via ad apart and only with the switch; post touch and unknown ad buckets; direct and unknown; dashes where
   a division has no base; 90-day vs total).
2. **Spend saves:** a range saved twice gives the same totals; a corrected day replaces; a renamed ad keeps its history;
   a removed ad keeps spend; a failed run writes nothing; an account of clinic A cannot be connected to clinic B.
3. **Outcomes:** one qualified / booked / arrived per person and first ad (a re-booking after a cancel adds nothing);
   one paid per payment, none for refunds, credit use, opening balance; same payment uploaded twice → one row;
   do-not-message and stop skip at queue and at send (set between the two); not from an ad → skipped `not_from_ad`;
   a Gulf clinic sends like any other (owner 2026-11-25, M10); `too_late` after 7 days; the built event has `action_source = business_messaging`,
   a 64-hex `ph`, the click id, and no key outside the allowed list (no name, plain phone, service, doctor, note);
   test mode carries the flag; merge keeps one.
4. **Visibility and isolation:** a receptionist, doctor, accountant and branch manager read no `ad_spend_days`,
   `ad_objects`, `ad_fx_rates` and cannot call `ads_report`; `save_role` refuses `reports.money_ads`; a member of
   clinic A reads none of clinic B's ad rows; `merge_row` refuses every ad column but `send_outcomes`.

`every_synced_table_has_rls.test.sql` covers the new synced tables. A Deno test
`supabase/functions/_shared/meta_ads_test.ts` covers the money parser (exponents 0/2/3, no float), paging, the
conversations action, removed ads, throttling stop, and the per-event retry on a refused batch, on the sample files.
