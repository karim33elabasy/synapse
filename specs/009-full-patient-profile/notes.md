# Slice 009 implementation notes

## Environment
- flutter: /Users/karimelabasy/src/flutter/bin/flutter
- Supabase project: cusbnavrvygblecvqlcj (MCP only)

## Real paths
- PowerSync schema: lib/core/db/schema.dart (opened via lib/core/db/power_sync_app_database.dart)
- upload_classifier: lib/core/sync/data/upload_classifier.dart
- upload_remote: lib/core/sync/data/upload_remote.dart
- synapse_connector: lib/core/sync/data/synapse_connector.dart
- patient profile screen: lib/features/patients/presentation/patient_profile_screen.dart
- edit_patient_sheet: lib/features/patients/presentation/widgets/edit_patient_sheet.dart
- phone_matches_panel: lib/features/patients/presentation/widgets/phone_matches_panel.dart
- router: lib/core/router/app_router.dart
- ClinicRules: lib/core/region/clinic_rules.dart (repo: clinic_rules_repo.dart, impl: clinic_rules_repo_impl.dart, watcher: clinic_rules_watcher.dart)
- tables: lib/core/db/tables.dart
- settings cubit/sections: lib/features/settings/presentation/manager/clinic_rules_cubit.dart, widgets/clinic_rules_sections.dart

## Applied migrations

## Advisors

## pgTAP

## Gate runs

## Quickstart

## Left for Opus

## Gate runs (appended)
- Phase 1: format, analyze, UI rules, no-stubs green. `flutter test`: 72 failures that also fail on the untouched baseline (verified with git stash on profile_and_search_test): profile tests do not register `WatchPatientDiagnosesUsecase` (slice 008 billing section), plus gallery golden, search_speed, queue timeout. Not caused by slice 009. Profile ones get fixed in T035 when the profile screen changes; the rest are listed for Opus.

## Left for Opus

- **T022** `supabase/tests/patient_profile.test.sql`: failed twice. 31 of 34 pass. Remaining failures are test expectations, not server bugs:
  - Test 26 expects 4 starter flags; the seeded count is 2. Check `seed_patient_flags` against DM section 4 and fix whichever is wrong.
  - Tests 30 and 31 expect 42501 on update and delete of `consent_changes`. Under RLS the statements affect 0 rows and raise nothing. Change the test to assert the row is unchanged (test 32 already does).

## Applied migrations (hosted project)
- 20261120100000 .. 20261120101000 and 20261120101050 (T014-T021, T023-T026) applied; T026 pgTAP 25/25 ok.
- 20261120101100 (T027) applied. Hosted versions (apply timestamps): 20261117075446 patient_helpers, 075518 contacts_profile_columns, 075653 payers_flags, 075816 contact_alerts, 075829 channel_consents, 075830 contact_merges, 080025 patient_permissions, 080053 patient_audit_checks, 080852 merge_contact_profile, 081627 merge_row_profile, 081919 merge_contacts, 090615 alert_added_audit_fix, 091335 patient_profile_sync.
- The Dart `ContactSearchText.build` mirror from SC section 3 does not exist in the repo; the server `contact_search_text` is the only implementation.

## Advisors (T027, security, 2026-11-17)
- No new issues from slice 009.
- Pre-existing INFO: rls_enabled_no_policy on member_devices, platform_admins, platform_audit, platform_purges.
- Pre-existing WARN: clinic_exists executable by anon; leaked-password protection disabled (dashboard setting).
- Expected WARN: authenticated SECURITY DEFINER RPCs (merge_contacts, merge_contact, merge_row, ...).
- Hardening idea: revoke execute on public._contact_root(uuid) from authenticated.
- Performance advisors not run yet.

## Deploy (owner action)
- T028: `powersync/sync-config.yaml` changed (6 new tables, new contacts columns, new `alerts` stream). The owner must deploy the sync rules to the PowerSync instance before the new tables sync.

## Left for Opus (final)
Baseline failures not caused by slice 009:
- `ClinicClosedNotice` not registered in the test GetIt locator (slice 008): welcome_flow, lock_flow (ar), sync_status_bar (ar), needs_attention (ar), gallery_access tests.
- Golden failures: core_components, sync_components, lock_components, screens "gallery en".
- book_arrive_call_test, two_devices_test, search_speed, queue timeout.
- T022 expectations 26, 30, 31 (see above).

Slice 009 gaps:
- T070 done by code review only (no theme-token violations found by grep); not visually checked at 1366/1024/800 px.
- T072: Q1–Q14 not walked on dev (needs a running app); left for the owner (Claude-in-Chrome prompt given 2026-11-17).

Closed 2026-11-17 (second pass):
- T053: opening a merged id now redirects to the root (`AppRoutes.patientFromMerged`, query `from`) and the root shows "You opened {code}. It was merged into this file." (`patients.merge.redirected_from`, 4 locales). The merged file's own banner and Open button stay as a fallback. The timeline "from P-…" chip was already there.
- Timeline filter saved in `device_settings` (key `timeline_filter`; empty = all groups) through `TimelineCubit.readSavedFilter`/`saveFilter`; skipped when no `AppDatabase` is registered (tests). Codec test: `test/features/patients/manager/timeline_filter_codec_test.dart`.
- `AppColors.tagPalette` (8 fg/bg pairs, light and dark) replaces `flagTone`; `AppStatusChip(tagIndex:)` uses it for flag chips and the flags settings picker.
- Gate: `flutter analyze` clean; `flutter test` 1221 pass + 3 new, 0 fail.

Fixed 2026-11-17:
- Merged-row chip: `patient_timeline_sql.dart` now emits `from_code` (the merged contact's code) with `merged_id`.
- Consent source strings now match the server check and `ConsentSource` (desk, phone_call, paper_form, patient_request) in all four locales; the consent row shows the source under the address.
- T068: the Iqama label is asserted as a unit test of `PatientRules.labelFor` (SA says Iqama, EG does not); the widget test cannot render translated text under `pumpComponent`.

## Gate runs (T072)
- Static gate (format, analyze, UI rules, no-stubs, country profiles): all pass.
- Patient + translations tests: 106 pass.
- Full `flutter test`: remaining failures are the baseline ones listed above (goldens, ClinicClosedNotice locator, queue/sync timing); not caused by slice 009.
- Q1–Q14 dev walkthrough: not done (needs a running app); left for the owner.

## Opus review (2026-11-17)
Security hardening (applied to the hosted project through MCP):
- `20261120101200_patient_security_hardening`: `_contact_root` only follows contacts in the caller's clinics; `consent_changes_insert` checks `created_by`/`updated_by` are the caller; `merge_contacts` clears a self-guardian.
- `20261120101300_append_only_and_search_text`: history and ledger tables (`consent_changes`, `contact_merges`, `events`, `audit_log`, `price_changes`, `queue_moves`) and `channel_consents` lose UPDATE/DELETE/TRUNCATE for clients; anon loses all writes on them; `contacts.search_text` is kept by a BEFORE trigger on every write path, and stale rows were backfilled.
- Kept by design: `clinic_exists` callable by anon (pre-sign-in check); deny-all RLS on platform tables; authenticated SECURITY DEFINER RPC warnings.
- Owner action: enable leaked-password protection (Dashboard → Auth).
- Backlog: about 165 foreign keys without a covering index (performance advisor); cross-device merge race (two PCs merging the same pair offline).

Test notes:
- pgTAP test 6 expects 2 starter flags (spec), not 3; the test was wrong, not the seed.
- plan.md lists "Prefers Arabic" as a starter flag; spec.md does not. spec.md wins.
- pgTAP: patient_profile 37/37, contacts_events_isolation 17/17, patient_merge 25/25, merge_contact 33/33.
- Full `flutter test`: only baseline failures remain (goldens, ClinicClosedNotice locator, book_arrive_call timing). search_speed failed once under full-suite load (383 ms) and passes alone (worst 41 ms).
