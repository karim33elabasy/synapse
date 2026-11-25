# 019 Growth Reports: feedback and walks

## T043 Visibility walk (SC-008, FR-003 to FR-005): code and rules walk, 2026-11-25

A walk of the code, the database rules and the sync rules, not a signed-in walk. What was checked, and where:

| Check | Where | Result |
|---|---|---|
| No Growth money outside `reports.money_ads` screens | `lib/core/router/growth_routes.dart` (`GrowthRoutes.allowed`: `/reports/growth/earned` and `/reports/growth/weekly…` need `canOpenMoney`, the rest `canOpenGrowth`); `growth_screen.dart` builds the "earned you" card only with `reports.money_ads` (not merely hidden); `dashboard_usecases.dart` / `growth_usecases.dart` work out spend, ROAS, the campaign filter and the earned figures only for `Permission.reportsMoneyAds`; `flows_report_tables.dart` shows message cost only when the report carries money | OK |
| Routes and entries guarded | `growth_routes.dart` / `growth_weekly_routes.dart` return `NotFoundScreen` when blocked; the Reports tab lists Growth through `GrowthRoutes.listed` (permission and the use case registered); the desk's dashboard section and the weekly bell line follow the same checks | OK |
| The server refuses what the screen does not show | pgTAP `019_growth.test.sql` group 5 and 1.16–1.18, 2.17–2.21, 3.9, 3.66, 4.16–4.18 (178/178 on dev, 2026-11-25): `growth_earned` and the campaign filter refuse `reports.growth` alone; `growth_report` gives no money keys without `reports.money_ads`; receptionist, doctor and accountant read only `growth_settings`; clinic B reads none of clinic A; `wa_quality_readings` and every inner function are server only | OK |
| No printout reads a growth table | `grep` of `lib/` for `growth_months`, `growth_weekly_reports`, `growth_alerts` in print, PDF or receipt code: none (FR-043: nothing about the weekly report leaves the app) | OK |
| Streams as research R13 | `powersync/sync-config.yaml`: `growth_settings` in the clinic stream (every member); `growth_months` `kind = 'earned'`, `growth_alerts` `audience = 'money_ads'` and `growth_weekly_reports` only in the `ads` stream (`reports.money_ads = 1`); `growth_months` `kind = 'counts'`, `growth_alerts` `audience = 'growth'` and `growth_suggestion_marks` in the `growth` stream (`reports.growth = 1`); `wa_quality_readings` never synced | OK |
| Function grants (T045) | `has_function_privilege` on dev: only `growth_earned`, `growth_report`, `growth_suggestions` and `platform_growth_*` are executable by `authenticated` (each checks the permission or the platform admin itself); every `_growth_*`, `growth_*` job and `wa_health_*` function is not; none is executable by `anon` | OK |

**Owner step (open):** the signed-in walk Q25 as receptionist, doctor, accountant and branch manager (given
`reports.growth`) on the sample clinic, now that M1–M10 are applied on dev, once the streams are deployed.

## T047 Doctor feedback round (B5, SC-010)

**Owner step (open):** the feedback round with a doctor, recorded here.
