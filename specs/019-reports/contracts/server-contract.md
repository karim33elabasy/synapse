# Server Contract: 019

Migrations are numbered from `20270105100000` (after 018's last, `20261230101140`). Existing functions are patched at
exact anchors with the marker `(growth)` (raise when the anchor is not found exactly once; skip when already applied;
read the live definition first with `pg_get_functiondef`: 017 and 018 patched `growth_tick`, `growth_nightly`,
`merge_row`, `merge_contacts`, `create_clinic`, `_check_role_input` several times). All functions are `security
definer`, `search_path = ''`, revoked from `public` and `anon`; server-only ones also from `authenticated`. A migration
that reached dev is never edited (fix forward). Each is dry-run on dev in a transaction ended by a forced raise before
it is applied (017/018 practice).

## Migrations

| # | File | What |
|---|---|---|
| M1 | `20270105100000_growth_tables.sql` | Tables `growth_settings`, `growth_months`, `growth_alerts`, `growth_suggestion_marks`, `growth_weekly_reports`, `wa_quality_readings` with the checks of [data-model.md](../data-model.md); new columns on `contacts`, `opportunities`, `flows`, `flow_runs`, `flow_step_stats`, `flow_tasks`; RLS (`_select` on `my_org_ids()` for `growth_settings`; plus `has_permission(org_id, 'reports.growth')` for `growth_suggestion_marks` and `kind = 'counts'` / `audience = 'growth'` rows; plus `reports.money_ads` for `earned` / `money_ads` rows and `growth_weekly_reports`; none for `wa_quality_readings`); the `powersync` publication; `growth_settings` seeded per clinic (start date as the data model) and in `create_clinic` (anchor patch); permission `reports.growth` in `permission_catalogue()` with backfill of `owner` and `synapse_team`; `_check_role_input` anchor patch (`growth_needs_inbox_automation`); `copy_role` keeps it only with the two; `platform_audit` / `audit_log` checks extended from their live lists; `platform_settings.growth_thresholds`; `flows.report_group` backfilled (preset content, else the first rule's event, else `care`); `presets.content.report_group` for the six presets |
| M2 | `20270105100100_growth_marks.sql` | Milestones (R5): triggers `messages_growth_talked`, `contacts_growth_ready`, `flow_runs_growth_group` (group and `in_reports` at insert), `flows_growth_group` (suggested group at insert); anchor patches of `engine_on_status` and `engine_task_outcome` (`reached_at`), of the stop / not-interested paths (`stopped_at`, `flow_step_stats.stopped`); backfill of all five from history; `merge_contacts` patch (earliest milestones); `merge_row` routes: `opportunities.lost_reason_code` (`patients.edit`), `flows.report_group` (`automation.manage`), `growth_alerts.hidden_until` (audience permission), `growth_suggestion_marks` insert, `flow_tasks` insert with `suggestion_key` (`reports.growth`, one open per person and rule) |
| M3 | `20270105100200_growth_earned.sql` | `growth_attributed_payments`, `growth_earned`, `growth_prepare_months` (US1) |
| M4 | `20270105100300_growth_report.sql` | `growth_report` sections `dashboard`, `funnel`, `flows`, `messages` (US2–US4) |
| M5 | `20270105100400_growth_quality.sql` | `wa_health_targets`, `wa_health_save` (US5) |
| M6 | `20270105100500_growth_checks.sql` | `growth_checks` (US5) |
| M7 | `20270105100600_growth_jobs.sql` | `growth_daily` (months, checks; the weekly step called only once M9 exists, `to_regprocedure`); `growth_tick` / `growth_nightly` anchor patches; `growth_late_entries` stub (US5) |
| M8 | `20270105100700_growth_suggestions.sql` | `growth_suggestions` (US6) |
| M9 | `20270105100800_growth_weekly.sql` | `growth_weekly_prepare`, `growth_late_entries` (replaces the stub) (US7) |
| M10 | `20270105100900_growth_console.sql` | `platform_growth_list`, `platform_growth_clinic`, `platform_growth_set` (US8) |
File numbers follow the order in which the migrations are applied; a later story built earlier takes the earlier
number.

## Database functions

| Function | Called by | Does |
|---|---|---|
| `growth_attributed_payments(org, from date, to date)` | `growth_earned`, `growth_report`, pgTAP | Research R1–R4, R10: one row per `payment` / `deposit` / `refund` with `paid_at` in the clinic days `[from, to]`: `payment_id`, `contact_id`, `paid_at`, `amount_minor`, `branch_id`, `part` (`ads`, `flows_new`, `brought_back`, null), `source_kind`, `source_id`, `source_label` (ad name or flow name), `also` jsonb. Server-only (`authenticated` revoked) |
| `growth_earned(org, from, to, branch default null)` | app (online), console, pgTAP | jsonb: per part net, people (R8), still counting; total; spend (ads, messages, R9) and after-spend for `reports.money_ads`; `people` list (FR-016) when asked. Callable by `reports.money_ads`, platform admins, service role; else `not_allowed` |
| `growth_prepare_months(org)` | `growth_daily` | Upsert `growth_months` for every closed month from the start date: `earned` parts and spend; `counts` (brought back people, leads, bookings, arrivals, funnel steps); a row written only when it changed; `growth_settings.months_prepared_at` |
| `growth_report(org, from, to, branch default null, sections text[], source default null, campaign default null)` | app (online, R6), weekly job, console, pgTAP | jsonb per section with the definitions of R11, R12, R15: `dashboard` (tiles with the previous period), `funnel` (steps, skipped, median, loss table; `source`, `campaign` filters), `flows` (per flow and group, brought back), `messages` (per step and template with warnings). Money keys (spend, ROAS, message cost, brought-back amount, campaign filter) only for `reports.money_ads`; the rest for `reports.growth`; else `not_allowed` |
| `wa_health_targets()` | `platform-admin wa_health` | Connections with a `phone_number_id`, `status` connected, clinic switch `growth` on, licence writable, not read in the last 20 hours: id, org, phone number id |
| `wa_health_save(connection, reading jsonb)` | `platform-admin wa_health`, `wa-send refresh_health` | Map R16 (`GREEN` → `high`, …), insert a `wa_quality_readings` row, copy `quality`, `messaging_limit`, `checked_at` to `channel_connections`; a 190/102 answer → 016's broken state. Service role only |
| `growth_checks(org, as_of date)` | `growth_daily`, pgTAP | Research R19: opens, keeps or closes `growth_alerts` for the five kinds with the clinic's thresholds; reads 018's `platform_audit` ad rows of `as_of`; one open row per kind and subject (unique key) |
| `growth_suggestions(org, as_of date)` | weekly job, console, pgTAP | Research R20: the rules of FR-036 that hold, each with count, money at stake, estimate flag, subject, button kind; ordered by money at stake then rule order; ignores marks when asked (`p_include_marked`) |
| `growth_weekly_prepare(org, week_start date)` | `growth_daily` (Saturday), console, pgTAP | Research R21: one row per clinic and week (unique key; a repeat does nothing): figures from `growth_report` / `growth_earned` for the week and the week before, open alerts, top 3 of `growth_suggestions`, `state`; opens a `weekly_ready` alert (`money_ads`) |
| `growth_late_entries()` | `growth_nightly` | For reports of the last 8 weeks: count of `payments`, `appointments`, `queue_tickets` of the week's dates with `server_received_at > prepared_at`; updates `late_entries` only when it changed |
| `growth_daily(org)` | `growth_tick` | Research R22: once per clinic day when local time ≥ 04:00 and (no ad connection, or today's pull ended, or ≥ 06:00): `growth_prepare_months`, `growth_checks(org, yesterday)`, on the week's first day `growth_weekly_prepare(org, last week)`; each step in its own `begin … exception` (one `platform_audit growth_error` an hour); `growth_settings.last_daily_*` |
| `growth_tick()` (patched, marker `(growth) daily`) | `pg_cron` every minute | After 018's blocks: up to 20 clinics whose `growth_daily` is due, oldest first |
| `growth_nightly()` (patched, marker `(growth) nightly`) | `pg_cron` 01:15 UTC | `flow_runs.in_reports` cleared after 200 days; `growth_alerts.is_recent`, `growth_weekly_reports.is_recent`; life rules of the data model; `growth_late_entries()`; one `_engine_call('wa_health', 'platform-admin', {"action":"wa_health"})` |
| `merge_row` (patched) | devices | The routes of M2; every other column of the new tables refused (`server_only`) |
| `merge_contacts` (patched) | members | Earliest `talked_at` / `ready_at` kept; open suggestion tasks of the merged person move or close as duplicates |
| `_check_role_input` (patched) | `save_role` | `reports.growth` without `inbox.view` and `automation.view` → `growth_needs_inbox_automation` |
| `platform_growth_list()` / `platform_growth_clinic(org)` | console (`platform-admin growth_status`) | FR-045: per clinic "earned you" this month (`growth_earned`), open alerts by kind, last weekly report date, start date, `last_daily_at`; per clinic the months, alerts of 30 days, weekly reports, thresholds (effective and overridden). Platform admins and the service role only |
| `platform_growth_set(org, changes jsonb)` | console (`platform-admin growth_set`) | FR-046: `start_date`, `week_start`, `thresholds` (known keys, numbers in range); `platform_audit` `growth_start_set` / `growth_week_set` / `growth_thresholds_set` with old and new; months re-prepared on the next daily run |

## Edge Functions

**`platform-admin`** (existing; verify_jwt off; checks the engine secret or the platform admin itself):

| Entry | Action | Does |
|---|---|---|
| engine (`x-engine-secret`, `engine_secret_ok`) | `wa_health` | Loop until done or 110 s: `wa_health_targets()` → per connection the token (`wa_token_for`), `readHealth(transport, phoneNumberId)` of `_shared/wa_health.ts` (R16), `wa_health_save`; at most 5 calls a second; a Meta error other than 190/102 → `platform_audit wa_health_failed` once a day per clinic |
| console (platform admin) | `growth_status` | `platform_growth_list()` or `platform_growth_clinic(org)` |
| console | `growth_set` | `platform_growth_set(org, changes)` |
| console | `growth_prepare` | `growth_daily(org)` now (to try a change); audited |

**`_shared/wa_health.ts`** (new): `readHealth(fetchLike, graphVersion, phoneNumberId, token)` → `{ quality_raw, limit_tier,
throughput, status, name_status }` or `{ code }`; the fields of R16; `whatsapp_business_manager_messaging_limit` first,
`messaging_limit_tier` as fallback. **`wa-send refresh_health`** uses it and saves through `wa_health_save` (its answer
to the console is unchanged). Errors are `{ "code": … }` only; no token is logged.

## What a member may read

| Rows / call | Who |
|---|---|
| `growth_settings` | any member of the clinic |
| `growth_months` `counts`, `growth_alerts` `growth`, `growth_suggestion_marks`, `growth_report` without money keys | `reports.growth` |
| `growth_months` `earned`, `growth_alerts` `money_ads`, `growth_weekly_reports`, `growth_earned`, money keys of `growth_report` | `reports.money_ads` (owner, Synapse team) |
| `wa_quality_readings`, `growth_attributed_payments`, jobs | no member; server functions and platform admins |

## Tests (few, by the owner's instruction; constitution X)

One pgTAP file, `supabase/tests/019_growth.test.sql`, through `tool/pgtap_wrap.py` (`--@include` lines load
`supabase/seed/ad_sample/sample_people.sql` and `supabase/seed/growth_sample/sample_flows.sql` on a throwaway sample
clinic):
1. **Earned you:** `growth_earned` for October and November 2026, since the start and the sample week equals
   `specs/019-reports/fixtures/expected_growth.json` (parts, people, still counting, spend, message cost, after
   spend); each case of spec US1 (ad first then flow "also"; flow new; brought back; reminders never; refund in a later
   month in the same part; test run and test number never; booking before entry never; 120-day window; returning via
   ad never under ads; boosted post never under ads); **SC-003 property check**: 1,000 generated payments and refunds
   over random mixes give a sum of parts ≤ the total and every payment id at most once; PC parity is the Dart test.
2. **Dashboard, funnel, flows:** `growth_report` equals the sheet for October (tiles, funnel steps and loss table,
   per-flow and per-group sums, brought back, the two message warnings); the lost-reason route; report group suggested
   from the rule and copied at entry.
3. **Alerts and suggestions:** on a second throwaway clinic with `sample_alerts.sql`: each of the five kinds opens once,
   stays one row on a second run the same day, closes when its condition is removed; the no-show check silent with
   under 4 weeks; hide for 7 days; `growth_suggestions` gives each of the ten rules when its condition holds and not
   otherwise (one at a time), ordered by money at stake; the suggestion task route makes one open task per person and
   rule (a second insert and a second PC the same day add nothing; "do not message" people still get calls).
4. **Weekly report:** one row per clinic and week (a second call does nothing); figures equal the sheet's week; a
   payment synced afterwards leaves the figures and raises `late_entries` to 1; a week with nothing → `no_activity`;
   the `weekly_ready` alert.
5. **Visibility and isolation:** a receptionist, doctor, accountant and a branch manager with `reports.growth` read no
   `earned` months, `money_ads` alerts or weekly reports and get `not_allowed` from `growth_earned` and no money keys
   from `growth_report`; without `reports.growth` they read no `growth` rows; `save_role` refuses `reports.growth`
   without the two permissions; a member of clinic A reads none of clinic B's rows; `merge_row` refuses every new
   column outside the routes; `wa_quality_readings` unreadable by members.

`every_synced_table_has_rls.test.sql` covers the new synced tables.
