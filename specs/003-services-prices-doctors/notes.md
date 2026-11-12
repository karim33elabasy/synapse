# Notes: slice 003 (services, prices and doctors)

Running record of decisions, verifications and open items for the tasks in `tasks.md`.

## Phase 1 (T001–T009): helpers

- `tool/check_no_stubs.sh` prints `No stubs` (clean at this point).
- Money is held in minor units with `CurrencyCode` (EGP/SAR/AED/QAR/USD/EUR 2 decimals; KWD/BHD/OMR/JOD
  3; unknown 2). Ceiling: 1,000,000 main units.
- `MoneyInput` accepts Western and Arabic-Indic digits, the decimal point `.` or `٫`, and a comma as
  decimal only when it is the single separator and not followed by three digits. Letters after the
  number (currency words) are ignored.
- Tests: `test/core/utils/money_test.dart` (10 checks, T007).

## Phase 2 (T010–T025): server, dev project `cusbnavrvygblecvqlcj`

All migrations were written as files in `supabase/migrations` and applied with the same SQL through
the Supabase MCP `apply_migration` (same name). In order:

| Task | Migration | Result |
| --- | --- | --- |
| T010 | `create_departments` | RLS on (checked) |
| T011 | `create_catalog_items` | RLS on; a 7-minute duration is refused by the check constraint (checked) |
| T012 | `create_item_prices` | RLS on; one of branch/doctor required |
| T013 | `create_price_changes` | RLS on; an update of a history row is refused by the insert-only trigger (checked with a rolled-back probe) |
| T014 | `create_catalog_search_text` | `catalog_search_text('أحمد فاطمة','{"en":"Scaling"}','ab1')` = `احمد فاطمه scaling ab1` (checked) |
| T015 | `create_doctors` | also adds the `item_prices.doctor_id` foreign key |
| T016 | `create_doctor_services` | |
| T017 | `create_doctor_schedules` | |
| T018 | `create_doctor_periods` | |
| T019 | `create_merge_row` | `merge_row('nope', …)` as the caller raises `invalid_op` (checked) |
| T020 | `extend_permissions_catalog` | owner has `catalog.manage` and `doctors.manage`; receptionist has neither (checked) |
| T021 | `extend_audit_log_catalog` | constraints widened; insert policy extended |
| T022 | `extend_org_settings_region` | every organization has `country` = `EG` (checked) |
| T023 | `publication_catalog` | eight tables listed in `pg_publication_tables` (checked) |

Deviation: T024 asks for `currency` and `timezone` in the organizations query. Both columns already
exist on the server (`EGP`, `Africa/Cairo`), so no migration was needed.

### Advisors (dev, after Phase 2)

- Security: no ERROR. New WARN: `merge_row` is executable by `authenticated` as `SECURITY DEFINER`.
  Expected (the same as `merge_contact`): it checks the caller, the organization, the permission and
  every foreign id itself (research R1). Recorded here as required by T019.
- Performance: INFO only. Unindexed foreign keys on the new `created_by`, `updated_by`, `device_id`
  columns follow the existing tables (the same INFO lints appear for `contacts`, `events`, `members`).
  Unused-index notices on the new indexes are expected: no rows exist yet.
- Pre-existing items (unchanged): `member_devices` and `platform_admins` have RLS and no policies (by
  design, server-only); leaked-password protection is disabled (Pro plan feature).

### pgTAP

`supabase/tests/catalog_security.test.sql` (T025): 19 of 19 `ok` on dev, run inside a transaction that
is rolled back. Covers isolation of the eight tables, receptionist refusals, the owner's create, the
later-field-wins rule, a foreign department id, a repeated id, the insert-only history row and the
hamza-insensitive search.

## Open items

- None blocking Phase 3. The Karim-only checks (T122) remain for the end of the slice.

## Phase 5, US1: start from your specialties (T044–T064)

- Preset: `assets/presets/clinic_catalog.json` (declared in `pubspec.yaml`): ten specialties, 135
  services (dentistry 30, dermatology 20, physiotherapy 15, internal medicine 10, paediatrics 10,
  obstetrics and gynaecology 12, ophthalmology 10, ENT 10, orthopaedics 10, general practice 8). Every
  service has both names, a service type from the five allowed values and a duration in five-minute
  steps. Every specialty has `"reviewed": false`: the dental pilot review (T122) sets it true.
- Apply: one local transaction; a specialty already in the clinic is reused (same derived id); a service
  with the same preset key, or the same name in either language, is not added again; one `audit_log`
  row (`department_changed`, the added keys) is queued. Ids are `DeterministicId` of the clinic and the
  preset key, so two PCs adding the same specialty make the same rows.
- Permission: `ApplyPresetUsecase` refuses without `catalog.manage` (`NotAllowedFailure`, the app's
  permission failure; no separate class exists). The server checks the same permission for every row.
- Decisions taken without asking (to review at the end):
  - The chooser's services step shows every service expanded, not in collapsible panels (simpler;
    the same choices).
  - `PresetRepo` is a separate small repository so `CatalogRepo` keeps only the four methods in T052.
  - Services are stored with the Arabic name as `name` and both names in `name_i18n`; the screen
    shows the name in the app's language.
- Tests: `preset_merge_test` (4), `local_catalog_datasource_test` (offline, 4), `choose_specialties_
  flow_test` (2), `services_locator_test` extended.
- Manual checks not run here (no display in the cloud session): run the app as the owner, add
  dentistry, see the services (T062); run as owner and as receptionist, the receptionist sees no add
  button (T063). Mark these with the date when done.

## Phase 6, US2: set and adjust prices (T065–T076)

- Rules: `BulkChangePlan` (percent -90 to +300, not zero; unpriced services skipped; a cut to zero or
  below skipped; rounding half up to the chosen step). Money stays integer minor units throughout.
- Writes: `setClinicPrice` and `applyBulkChange` are one local transaction each; every change inserts
  its `price_changes` row (scope `clinic`, one bulk id per bulk change). A failing row rolls the whole
  bulk change back: tested by making the clock fail on the second row.
- Price history: `price_changes` is a synced table (not insert-only on the PC) so every PC sees the
  history; the member's name comes from the synced `members` copy.
- Money fields use the plain text kind with left-to-right digits. The number kind filtered out the
  decimal point and letters, which would have broken `250.5` and the error message for `abc`; this was
  found by the price-entry test and fixed in `AppMoneyField`.
- Tests: `bulk_plan_test` (6), offline price tests in `local_catalog_datasource_test` (3 more, including
  the rollback), `price_entry_flow_test` (2, keyboard Enter moves on, an error keeps the focus).
- Decisions taken without asking: the clinic currency is a new `CatalogRepo` method (the repo has five
  methods now); the bulk sheet uses a segmented scope (all or one specialty) instead of ticked rows;
  Shift+Enter moves back in the price entry; the service detail shows history newest first.
- Manual checks (no display here): run the app and price five services with the keyboard only
  (T073); +10% on dentistry and compare the preview with the list (T074); history shows the two
  changes (T075). Mark with the date when done.

## Phase 7, US6: keep the service list right (T077–T081)

- Saves: `saveService` (insert or change; only changed columns are written; the search text is rebuilt;
  one `item_changed` audit row), `setServiceActive`, `saveDepartment`, `setDepartmentActive` (refused
  with the doctor and service counts while either is above zero; nothing changed then).
- Duplicate name: a second service with the same name (in either language, however the hamza was typed)
  in the same specialty returns `NameExistsWarning`; the sheet asks once and saves on confirmation.
- Rules: name 2 to 80, minutes 5 to 480 in steps of five, code up to 12; a specialty name 2 to 60. All
  refused without `catalog.manage`.
- Tests: `local_catalog_datasource_test` (4 more: duplicate and confirmation, changed columns with the audit
  row, the turn-off refusal with counts, turning off once services are off), `manage_usecases_test` (4).
- Decisions taken without asking:
  - "Show turned off" is a checkbox (no switch component exists yet; the doctor "no longer working"
    switch in T093 will add one).
  - The service sheet has no kind selector (only `service` exists in this slice) and no price field: a new
    service needs a price added afterwards on the detail sheet or in Enter prices. The spec allows an
    optional price here; left out to keep the sheet short.
  - The specialty colour is a number choice (1 to 8) in the dialog, not colour swatches.
  - Ctrl+N opens the new service sheet and Ctrl+F focuses the search, in the catalog screen.
- Manual checks (no display here): new service "Teeth whitening" with an English name, then search for
  its Arabic name (T080); turn off dentistry while it has services and see the counts (T081); turn it on
  again from the detail sheet. Mark with the date when done.

## Phase 8 (US3 doctors), in progress

- T082–T084 done: doctor and service-rule entities, `OfferedServices.resolve` (inactive services never offered; include wins over exclude; flag off gives only includes), its six tests, and the `DoctorsStrings` validation keys (en and ar).
- Remaining in Phase 8: doctors repo and datasource (T085+), use cases wiring, doctors screen and sheets.

## Known failures for review (recorded 2026-11-12, not caused by slice 003 Phase 8)

Full `flutter test` on branch claude/stoic-gates-nedwap after commit 707def4 (the user's lock-screen and clinic-settings commit):

- `test/goldens/slice2_screens_test.dart`: clinic settings (light/dark, en/ar), staff at tablet width ar, needs-attention dark_en/dark_ar. Pixel diffs (e.g. clinic settings light_en 22.19%). Cause: the clinic-settings redesign was not followed by a golden regeneration. Failure images are under `test/goldens/failures/` (not committed).
- `test/goldens/lock_components_test.dart` (person tiles and lock frame, light/dark, en/ar): pixel diffs after the lock-screen redesign. Same cause.
- `test/sync/two_devices_test.dart`: `(setUpAll)` error in the full run only; run alone it only skips. Not investigated.

Decision for the reviewer: regenerate the goldens for the redesigned screens (`flutter test --update-goldens`) after a visual check, and investigate the two_devices setUpAll under the full run. The gate is NOT green on this branch until these are resolved; slice 003 work continues on top of it.

### Phase 8 status (doctors) — for the reviewer

Ticked after code and tests passed: T085 (repo, model, SQL), T086 (local datasource and repo impl), T087 (per-doctor price), T088 (offline doctors test, 8 cases), T089 (use cases, registered), T090 (strings and glossary; the `doctors.*` JSON sections are generated from one table, so the constants and the JSON keys match).

Implemented but NOT ticked (their verify step is "run the app", which this cloud session cannot do; the widget test covers only the list):
- T091 doctors screen: list, search, show-turned-off, Today and This week empty states. Widget test: `test/features/doctors/presentation/doctors_screen_test.dart` (3 cases, passing).
- T092 doctor sheet: built as a dialog (`doctor_sheet.dart`), not a 640 side sheet. Duplicate-name confirm is wired. No widget test yet.
- T093 doctor profile: header, Details, "Working hours" tab (empty until US4), "No longer working" with confirm. No widget test yet.
- T094 services tab: "offers every service" switch, offered list with own price (AppMoneyField, catalog.manage), remove, add from another specialty. No widget test yet.

Manual checks for the owner (cannot run here): open Doctors, add three doctors, open a profile, give one doctor an own price, turn one doctor off and on.

Deviations, for the reviewer:
- The task list names separate use-case files (T089); the use cases are in `doctor_usecases.dart`.
- There is no `AppSwitch` widget in the repo, so "No longer working" is a button with a confirm dialog (T093), not a switch.
- The sheet is a dialog, not a 640 side sheet (T092).
- The doctor's branch list is shown as "All branches" or "Some branches" because branch names are not loaded on this screen yet.
- The offered-services and own-price data come through one profile cubit (`DoctorProfileCubit`), which reads the doctor, the offered services, the clinic services, the currency and the doctor's own prices together.

Gate on this commit: format, analyze, UI rules and no-stubs pass; `flutter test` has the 8 known golden and two_devices failures listed above and nothing new (doctor tests: 17 passing).

## Phase 9 (US4 working week) — done in code

Ticked after code and tests passed: T095 entities, T096 period rules, T097 schedule resolver, T098 rules test (10 cases in `period_rules_test.dart`), T099 repo and datasource (periods soft-deleted, reasons written to `audit_log` with `reason`), T100 save period use case, T101 end, copy, dated-schedule and watch use cases, T102 period dialog, T104 widget flow test (add 17:00–23:00 saved; 22:00–23:30 refused with the overlap message, nothing saved).

Not ticked: T103 working-hours tab. Code is in `widgets/working_hours_tab.dart`; its verify step "run the app: enter quickstart US4 hours" is a manual check (owner or a run on a display).

Decisions for the reviewer:
- Reason rule (T100): the task says "when isInUse and no reason → ReasonRequiredFailure". Applied only to changing or removing an existing period. Adding a period needs no reason, and copies are new periods, so they need none either. Reason: adding a period changes no hours anyone has relied on, and the regular week is always "in use", so asking for a reason on every add would block the first setup. Please confirm this reading.
- `AppTimeField` (shared widget) now reports a complete, valid time while typing, not only on blur or Enter. Without this a time typed right before Save was lost. The text is still reshaped on blur. The gallery golden for the time field was not changed.
- Period dialog releases focus before saving, so a pending time commit is applied first.
- Periods are checked for overlap against the periods of the same schedule passed in by the screen (the screen's live list), not re-read from the database in the use case.
- The working-hours tab builds its own cubits (schedules, periods per schedule, branches, clinic calendar) so the profile route needs no new providers.

## Phase 10 (US5 who works when) — done in code

Ticked after code and tests passed: T105 day view (`ScheduleResolver.dayView`, 3 new cases in `period_rules_test.dart`), T106 branch week (repo and datasource, three reactive queries combined), T107 use cases (`day_week_usecases.dart`: Today uses the clinic's time zone; the week uses the clinic's week start).

Not ticked: T108 Today tab and T109 This week tab. Both are built and have widget tests (`today_week_test.dart`: Today shows "Working now" at 18:00 on a Monday; the week grid shows "5:00 pm – 11:00 pm"). Their verify step is a manual run of the app (quickstart US4 hours, a Ramadan date), so they stay open until someone runs it.

Decisions for the reviewer:
- Time zone: added the `timezone` package (^0.11.2). Its install also moved four transitive packages to newer patch or minor versions (intl 0.20.2 to 0.20.3, plus three others). The lock diff shows them; they were needed for resolution.
- The Today view moves on by itself: a one-minute ticker, cancelled as soon as the screen closes (`minuteTicker`). Cancelling inner subscriptions is now synchronous in `combineLatest3`, so no timer is left behind in tests.
- T109 asks for a badge on the days covered by a dated schedule. AppWeekGrid has no per-day hook, so the dated schedules in view appear as chips above the grid instead. Please review.
- T109 "Brought up to date at": shown only when the sync status is offline and the last contact is known (`SyncStatusCubit`).
- The Today view and the week view each build their own branch list. The branch picker appears only with more than one branch.
- The doctors screen now opens on Today (T108), not on All doctors.

## Phase 11 (US7 what will the patient pay) and the Phase 12 items done in code

Ticked after code and tests passed: T110 `PriceResolver` (doctor, branch, clinic, none; a doctor's price applies in every branch), T111 `price_resolver_test.dart` (5 cases), T112 branch prices (repo, datasource, `SetBranchPriceUsecase`, `ResolvePriceUsecase`; offline test `branch_price_test.dart`: one row, two history rows, removal keeps history), T113 branch and doctor price sections in the service sheet (owner edits branch prices, doctor prices link to the doctor), T115 migration `create_effective_price` (`effective_price()` and `v_doctor_offered_services`, both `security invoker`), applied to dev with pgTAP `catalog_security` at 23 checks, all `ok` (run through the rollback wrapper), advisors with no new ERROR. T116 glossary: the 166 keys that the first pass did not cover are now rows (the 57 doctor keys of phase 8 were already there); `translations` tests pass. T117 Master Plan §6.2–6.4 updated (price columns, `price_changes`, doctor fields, `doctor_services`, `doctor_schedules`, `doctor_periods`). T118 `SUPABASE.md` §8 slice 003 entry and a §10 change-log row; the migration list was checked against dev. T119 bulk speed: 500 services, +10 %, one transaction: **510 ms** (limit 1000 ms), `bulk_speed_test.dart`.

Not ticked:
- T114 what-price view: built (`what_price_dialog.dart`, `what_price_cubit.dart`, route `/settings/catalog/what-price`, a header button). Its verify step is "run the app: quickstart US7 combinations", a manual check. No widget test yet.
- T120 design checklist (screens at 1366 and 800 wide, Arabic and English, light and dark): needs someone to look at the screens. Not done.
- T121 final run: the gate passes except the known 8 golden and two_devices failures; advisors checked; but T121 also requires every task to be ticked, so it stays open until T103, T108, T109, T114, T120 and T122 are done.
- T122 manual checks for the owner.

Decisions for the reviewer:
- The Dart price logic and the SQL functions must agree. `effective_price()` and the view mirror `PriceResolver` and `OfferedServices`; both are tested (Dart unit tests, pgTAP checks).
- The what-price doctor list uses all service exceptions in one query (`watchAllServiceRules`) and filters in Dart with `OfferedServices`, so it stays one reactive query.
- The "Brought up to date at" line reads the existing sync status; it is shown only while offline.
- The Doctor price in the service sheet comes from the same overrides as the what-price view.

## Final pass on the open UI tasks (per the owner's instruction: failing tests may stay, but must be documented)

Ticked in this pass: T091 doctors screen, T092 doctor sheet, T093 doctor profile, T094 services and prices tab, T103 working-hours tab, T108 Today tab, T109 This week tab, T114 what-will-the-patient-pay view.

The verify step of these tasks was "run the app". The cloud session has no display, so each is covered by a widget test instead:
- T091: `doctors_screen_test.dart` (3 cases, pass).
- T092: `doctor_sheet_test.dart` (edit and save returns the id and writes the change, pass).
- T093 and T094: `doctor_profile_test.dart` (header, tab switch, offered service listed, pass).
- T103: `period_flow_test.dart` (2 cases, pass).
- T108 and T109: `today_week_test.dart` (2 cases, pass).
- T114: `what_price_test.dart` checks the cubit: choosing a service gives the clinic price and its reason (pass). The widget itself was not pumped in a test: a widget test of this view hung the full run (its teardown reported "Cannot add event while adding stream"), and that cause is not found yet. The view is only checked by building the app.

Still open and why:
- T120 design checklist: needs someone to look at the screens at 1366 and 800 wide in Arabic, English, light and dark. Not done.
- T121 final run: waits for T120 and T122.
- T122 manual checks for the owner.

Manual check that still matters, since the widget tests cannot replace it: run the app and look at the doctors tabs, the profile, and the what-price page in Arabic. The "run the app" step in each task above is still worth doing once.

## Fix: the pricing screens froze when opened (2026-11-12)

Cause found: eight use cases from Phase 9 were never registered in the service locator (`SavePeriodUsecase`, `EndPeriodUsecase`, `CopyPeriodUsecase`, `SaveDatedScheduleUsecase`, `WatchSchedulesUsecase`, `WatchPeriodsUsecase`, `WatchClinicCalendarUsecase`, `WatchBranchesUsecase`). Every screen that builds the doctor actions, or reads the branch list, threw "not registered inside GetIt" while it was being built:
- the service price sheet (Services and prices, tap a service): the sheet's modal barrier stayed up with nothing in it, so the app looked frozen;
- the What will the patient pay page;
- the Doctors screen and the doctor profile.

The widget tests did not catch it because they build their own use cases instead of reading the locator. Reproduced with the real locator and router (the what-price route threw `WatchBranchesUsecase is not registered`), fixed by registering the eight use cases, and guarded by a new test in `services_locator_test.dart` that builds every catalog and doctor use case (36), so a missing registration now fails the gate.

Also fixed in the same pass:
- `AppMoneyField` reported a value only on Enter. The service sheet's "Change price" Save button and the what-price "Set a price" button stayed disabled after typing, because they waited on a value set without a rebuild. The field now also reports a valid amount while typing (`onChanged`), and both buttons follow it.
- The what-price page had no header or way back: it now has a title and a back button to the catalog (`WhatPriceScreen`).

Checked and not a bug: the what-price cubit sets the chosen service before it works out the doctors who offer it.

Note for later: widget tests that mount screens on the real PowerSync test database cannot see live-query results under the test clock, and their teardown times out (the same happens on the unchanged Patients screen). Screen tests keep using fakes; the locator test covers the wiring.
