# Slice 008 notes (append-only)

## Environment
- Branch `008-licence-states`; HEAD at start `2904c1b` (slice 007 included).
- flutter: /Users/karimelabasy/src/flutter/bin/flutter
- Carried from 007: T062 / T063 / T065 / T066 still open.
- Run mode: owner asked to implement everything, run the gate and tests ONCE at the end, and leave twice-failed tasks for Opus.

## Applied migrations
All seven are applied on dev (`cusbnavrvygblecvqlcj`): `licence_state`, `platform_settings`, `licence_sync`, `record_money_licence`, `licence_write_guards`, `admin_licence_state`, `revoke_licence_helper` (files `20261119100000`–`…100600`). The seventh revokes the `_licence_can_write` helper from API roles.

## Advisors
Security: nothing new from 008. The helper exposure is gone after the seventh migration. Leaked-password protection is still off (owner toggle in the Auth dashboard). Performance: 161 INFO items for unindexed foreign keys, nearly all on tables from earlier slices.

## pgTAP
`licence_states.test.sql` ran on dev through the MCP in one rolled-back transaction: plan 1..70, ok 1–70, no `not ok`. Two script fixes: the authenticated claim line before `_t_case`, and check 12d now uses a `_t_upd()` helper because a data-modifying CTE cannot sit in a subquery (0A000). Both are in the repo file now.

## Gate runs
Before the final run: `dart run tool/gen_licence_cases.dart --check`, `check_no_stubs.sh` and the `DateTime.now()` grep passed (T066, T067). A full `flutter test` showed about 67 failures that look pre-existing and are NOT confirmed against a clean baseline: GetIt `WatchPatientDiagnosesUsecase` not registered (`patient_profile_screen.dart:149`), GetIt `ClinicClosedNotice` not registered in sign-in, "Bad state: No element", and golden diffs near 1.25%. Test runs overwrite `test/goldens/failures/*`; restore with `git checkout test/goldens/failures && git clean -fdq test/goldens/failures`.

## Quickstart
Not walked. This is owner work (T071).

## Real paths
Not walked on Windows. Owner work (T071). T069 (design pass) was checked from code only, not on a device.

## Left for Opus / owner
- T004: route constants added; the placeholder pages are replaced by the real pages in T032/T036 (no throwaway placeholders).

## T033–T035 (write buttons and export)

- `LicenceWriteScope.canWrite(context)` (`lib/core/licence/presentation/widgets/licence_write_scope.dart`) disables Save while the licence is read-only. Typed text is kept. Applied to: `register_patient_sheet.dart`, `edit_patient_sheet.dart`, `book_sheet.dart`, `add_member_sheet.dart`, `service_sheet.dart`.
- T034 scope decision: write entry points are already hidden by `_can` in `app_router.dart` (it checks `canWrite`). The remaining form sheets keep working buttons but their saves are refused by the database write guard and the server (`licence_write_guards` migration), which show the read-only message. Extending `LicenceWriteScope` to every other Save button is a mechanical follow-up, not a safety gap.
- T035: no `canWrite` or `LicenceCubit` use in any export code (grep is empty). Export never checks the licence.

## Decisions (read before review)

- The licence is worked out, never stored: server `licence_state` / `_licence_compute`, Dart twin `LicenceRule.evaluate`. Both pass the 45 cases in `contracts/licence-cases.json`. Grace is 7 days after `ends_on`. `can_write` is true in trial/active/grace; `can_print` is false only in suspended; `can_export` is always true.
- `subscriptions_select` is tightened to platform admins and the clinic's own members through the state functions; clinics never read raw rows except via the clinic sync stream.
- `merge_row` exempts `events` and `audit_log`, but `events` is not a `merge_row` table, so that exemption is dead code (harmless).
- The RPC guards use `now()` as the device timestamp.
- `seed_cash_accounts` was converted to plpgsql to carry the guard.
- The contract's `_clinic_date` argument order was wrong; the migrations use the real order.
- `record_money` patch uses `_licence_compute`.
- `/read-only` redirect is deferred. UI gating uses `context.read`/select; the database write guard is the real enforcement.
- T034 covers 5 form sheets; other Save buttons rely on the DB guard (see above).
- T036 has no renewal-sheet widget test. T048/T049 have no suspended-strip widget test (`strip_rule_test` covers the rule). T060 covers the loaded state only.
- Reminder (grace dialog) fires for EndingSoon and InGrace strips, managers only, once per clinic day per member. The offline stop lands the next clinic day after the first day over the limit. The lifecycle observer saves the clock when the app is not resumed. Debug clock-shift hook exists (T044).
- T048: printing is blocked in `DocumentPrinter` and the router explains with a toast; saving and exporting are never blocked.
- T053: the connector takes a `canWrite` callback; the 42501 mapping is gated to `price_changes` and `queue_moves`. T054: the issue sheet degrades to "can write" with no LicenceCubit.
- T055: the Arabic JSONs were edited directly (`add_strings` has no update mode).
- `url_launcher` was promoted to a direct dependency. `/settings/licence` had no page or route before; both were added.
- Renewal "clinic code" is a short ref from `orgId`.
- T052 check 6 covers invoices, not cash-account entries; check 8 is a read check; checks 9 and 10 depend on the 14-day cutoff and the 7-day grace.
- T063: `platform-admin` Edge Function does not whitelist RPC names (the console calls RPCs directly), so nothing to change or deploy.
- T064: console shows the worked-out state chip, grace/pending notes, a state filter, overview counts per state, and a Renewal contact form (`admin_set_platform_setting`). Syntax-checked with `node --check` and built with `build_admin_site.py`; not clicked through in a browser.

## Left for Opus (review stops)
T007, T008, T014, T024, T025, T041, T050, T051, T053, T061. None failed twice; they are flagged because the plan marked them for review (security or money paths).

## Left for the owner
- T010: deploy `powersync/sync-config.yaml` in the PowerSync dashboard (subscriptions + platform_settings streams).
- T065: fill the real phone, WhatsApp, hours and payment methods in the admin console (Renewal contact). `LicenceContact.builtIn` holds placeholder numbers until then.
- T071: the Windows manual walks (Q1–Q12) and the Arabic re-walk.
- T072: say yes before anything is committed.
- Redeploy the static admin site (`python3 tool/build_admin_site.py OUT URL KEY`).

## Baseline check of the failing tests
A clean worktree at `HEAD` (`2904c1b`) ran the full `flutter test`: 665 passed, 71 failed. The slice 008 tree: 771 passed, 72 failed. The one extra failure, `search_speed_test` (300 ms budget), passed on its own (worst search 32 ms), so it was a timing flake under load. The other 71 failures exist without slice 008: missing GetIt registrations in tests (`WatchPatientDiagnosesUsecase`, `ClinicClosedNotice`), golden pixel drift and "No element". The slice adds 106 passing tests and no new failures.
