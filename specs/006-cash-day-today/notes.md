# Slice 006 notes

## Server (dev project, applied via MCP)
- Migrations 20261115100000–101000 applied (cash accounts, days/closings/transfers + payments FK, review flags,
  views, record_money, permissions, set_clinic_rules, merge_row, audit log + publication). Migrations 2 and 3 were
  applied as one call, audit log and publication as one call. The review_flags and audit_log constraint changes
  went through without a confirmation prompt.
- pgTAP `cash_security`: 6/6 ok.
- Advisors: no new findings.
- Owner step: deploy the new `powersync/sync-config.yaml` (four cash queries added) in the PowerSync dashboard.

## Built (all 60 tasks)
- App: cash domain/data/UI (open day dialog with blind count and notes-and-coins grid, close sheet in 3 steps, closing report PDF, transfers and reversal, cash days list with owner close-other-PC), Today screen with the five actions (F2/F3/F4/F9/F6), appointments, queue, money card and the colleague (guided flows, local ticks), Settings -> Cash day (all R9 settings and transfer destinations), logo upload + cache + print on receipts and closing reports, `balance_reminded`, diagnoses list, admin console cash block.
- Server on dev: 14 migrations (`20261115100000` to `20261115101300`), pgTAP `cash_security` 6/6.
- Gate: format, analyze, UI rules, no-stubs clean; 677 tests pass.

## Deviations and deferrals
- Collect tile opens the patient search (then the profile's Collect button); Arrive on a Today row opens the queue.
- The visit slip does not print the logo yet.
- Failures thrown inside a local transaction now keep their identity (`rethrowAsStorage` passes a `Failure` through); before, they were wrapped as a storage error.
- Opus review of money logic (record_money, CashMath, datasource) and `/code-review high` not run yet.

## Owner manual checks
1. Deploy `powersync/sync-config.yaml` (four cash queries) in the PowerSync dashboard.
2. Quickstart 1-19 on two real PCs (open, collect, close, late entry, transfer, Today, colleague, settings).
3. Print the Arabic closing report; upload a logo and print a receipt.

## Code review fixes (10 findings)
1. Logo: `brand.logo_version` (migration `20261115101400_brand_logo_version`, applied on dev) is raised on every upload; the cache key is path + version, so a replaced logo downloads again on every PC.
2. `balance_reminded` shows as its own history entry ("Told at arrival what they owe").
3. Without an appointment the reminder is written once per patient per day.
4. Upload and cache check the file's own bytes (PNG/JPEG); `pdfLogo` drops an unreadable image, so printing never fails on a bad logo.
5. Printing waits at most 3 s for a logo download, and a failure is not retried for 5 minutes (the old copy prints meanwhile).
6–8. Diagnoses: toggle errors are shown, rows with only a plain name keep it, names are checked in both languages with their own message, and Add has a busy state.
9. Test clinic: uses the clinic's day change hour and moves cash only on the day it opened itself.
10. Receipts and closing reports get the logo in their repositories (no extra PDF parameter); the cache uses the device-settings helpers.
