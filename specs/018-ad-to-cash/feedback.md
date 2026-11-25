# Feedback and walks: 018

## T029 — Visibility walk (SC-007, FR-024, FR-025)

### 2026-11-25 — code walk (done in the build; the signed-in walk is still to do)

The build container cannot sign in to a clinic, so this first walk reads the code and the server rules. The
signed-in walk below is an **owner step**.

| Where | What was checked | Result |
|---|---|---|
| Server rows | `ad_objects`, `ad_spend_days`, `ad_fx_rates` `_select` policies need `has_permission(org, 'reports.money_ads')` (M1); `ad_outcomes`, `ad_pull_runs`, `ad_secrets` have no client grant | pgTAP group 4 (4.11–4.21): receptionist, doctor, accountant and branch manager read 0 rows; clinic B reads none of A. Written, not run on dev yet |
| `ads_report` | `not_allowed` unless `reports.money_ads`, a platform admin or the service role (M5) | Dry run on dev 2026-11-25: the receptionist was refused, the owner read the report. pgTAP 1.1 |
| PCs | the `ads` sync stream (`->> 'reports.money_ads' = 1`) is the only one carrying spend, objects and rates | `powersync/sync-config.yaml` (T006). The local tables exist on every PC but stay empty without the permission |
| Granting | `_check_role_input` raises `owner_only_permission`; `copy_role` drops the key; the role editor shows it locked | pgTAP 4.8–4.10; role editor cubit test (T008) |
| App screens | every Dart reference to spend, ROAS or the ad tables outside `lib/features/ad_cash/` | Only the local schema (`ad_schema.dart`, `ad_cols.dart`, `tables.dart`), the connector (refuses ad uploads but `send_outcomes`), the strings file and the dev gallery's made-up sample figures (`ad_cash_samples.dart`, a developer screen). Nothing on Today, Desk, Inbox, Automation, the profile (016's ad name only), Settings › Ads (state and names, no money) |
| Route and entry | `/reports/ad-to-cash` answers "not found" without `reports.money_ads`; the Reports tab lists the entry only with it | `ad_cash_routes.dart`, `reports_routes.dart` |
| Printouts and exports | the report is not in `ReportCatalogue`, so it has no print, PDF or Excel (R24, decision 16 provisional); no printout template reads an ad table | grep of `lib/core/documents` and `lib/features/reports` |

### Owner step — the signed-in walk

On the sample clinic (console › Connect sample account, then `supabase/seed/ad_sample/sample_people.sql`), sign in as
receptionist, doctor, accountant and branch manager: walk Today, Desk, Inbox, Automation, a sample person's profile,
Reports, Settings and every printout; confirm no spend, cost, ROAS or money per ad, and in the dev gallery's sync
tables no `ad_spend_days`, `ad_objects` or `ad_fx_rates` rows on those PCs. Then as the owner: open Roles and confirm
`reports.money_ads` is locked. Record the result here.
