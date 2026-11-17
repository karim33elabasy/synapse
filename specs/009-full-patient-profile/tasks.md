# Tasks: Full patient profile (slice 009)

**Input**: `specs/009-full-patient-profile/` — `data-model.md` (DM), `contracts/server-contract.md` (SC),
`contracts/domain-contract.md` (DC), `contracts/ui-contract.md` (UI), `quickstart.md` (Q1–Q14), three case files in
`contracts/*.json`, `supabase-steps.md`, and `notes.md` (made in T001).

**Who implements**: Claude Sonnet 5.5, one phase at a time. Every task names the file to write and where its
contract is. **(Opus review)** = stop and ask the owner to switch to Opus before going on. Do not start a phase until
the previous **Checkpoint** passes. A task that fails twice: write it in `notes.md` under "Left for Opus" and move on.

**Owner's requests**: (1) production ready, no stubs; (2) country rules for Egypt and the Arab countries, chosen in
Settings; (3) easy for a receptionist: registration does not change, adding a family member takes about 20 seconds;
(4) Supabase only through the MCP, one approval per call; (5) save quota: targeted tests while working, the full
gate once per checkpoint.

## Save context (read this first)

- **Do not read** `spec.md`, `research.md` or `plan.md`. Everything needed is in this file and the four contracts.
- **Do not read a contract whole.** Each task gives a section, such as `SC §7` (SC = server-contract, UI = ui-contract, DC = domain-contract, DM = data-model). Open only that section:
  `grep -n '^## ' <file>` for the line numbers, then `sed -n 'A,Bp' <file>`.
- Never open `country_profiles.g.dart`, `*.g.dart`, or a whole strings file. Use `grep -n`.
- Record real paths you find in `notes.md` once, then reuse them instead of searching again.
- Start each phase in a fresh session; `notes.md` carries the state.

## Rules for the implementer

- **Branch** `009-full-patient-profile`. Never `main`. Commit only when the owner asks; trailer
  `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.
- **Gate** (background, then wait with `until grep -q EXIT /tmp/gate.log; do sleep 3; done`):
  `rm -f /tmp/gate.log; (dart format --set-exit-if-changed . && flutter analyze && dart run tool/check_ui_rules.dart && bash tool/check_no_stubs.sh && flutter test) > /tmp/gate.log 2>&1; echo EXIT $? >> /tmp/gate.log`
  While working run only `flutter analyze <paths>` and `flutter test <one file>`.
- **Strings**: only with `python3 tool/add_strings.py` into `lib/core/strings/patients_strings.dart` (prefix
  `patients.`) and `settings_strings.dart`; en + ar, Egyptian Arabic, feminine voice. Copy the Arabic in UI §11
  exactly. No literals in widgets.
- **UI checker bans**: `Text('…${x}')`, `TextStyle(`, `EdgeInsets.only(left:|right:)`, `EdgeInsets.fromLTRB`,
  `Alignment.centerLeft/Right`, `Colors.*`, `Color(0x…)`. Use `EdgeInsetsDirectional`, `AlignmentDirectional`,
  theme tokens and the `App*` widgets in `lib/core/widgets`.
- **Screens** show five data states; copy `lib/features/settings/presentation/money_settings_screen.dart`.
- **Dates and time**: `ClinicTime` (`lib/core/utils/clinic_time.dart`), never `DateTime.now()`. Western digits.
- **Tables**: names only from `lib/core/db/tables.dart`. **get_it**: add under a `// slice 009 patients` marker in
  `lib/core/utils/services_locator.dart` and in `test/core/utils/services_locator_test.dart`.
- **Cubits**: `close()` uses `unawaited(sub.cancel())`. **Writes**: hide buttons with
  `LicenceWriteScope.canWrite(context)`.
- **Widget tests**: `Stream.value` / `Stream.multi` (never `async*`), window 1280 × 800 via
  `tester.view.physicalSize`, reset in `addTearDown`; a side sheet needs about 6 × `pump(250 ms)`.
- **Shell files** (`lib/features/shell`): run `git status --short lib/features/shell` first; one task per file.
- **SQL**: SECURITY DEFINER with `set search_path = ''` and qualified names; `raise exception using errcode = …,
  message = …`; `array_append`; no `declare` inside `if`; revoke helpers from `public, anon, authenticated` unless SC
  says otherwise; the audit row goes in the same transaction; policies use `(select auth.uid())` and
  `(select public.my_org_ids())`; index every FK column.
- **Migration flow**: write the file in `supabase/migrations/` → MCP `apply_migration` (project
  `cusbnavrvygblecvqlcj`, `name` = file name without the version and `.sql`) → `get_advisors` security then
  performance, no new ERROR, WARNs into `notes.md`. If the MCP hangs, follow `supabase-steps.md`.
- **pgTAP flow**: `python3 tool/pgtap_wrap.py <file> > /tmp/run.sql`, then `execute_sql`. The output arrives as an
  "error"; every line must be `ok`. Read ids before `set local role authenticated`.

## Format

`- [ ] T000 [P] [USn] what to do, file path, contract section`. `[P]` = a different file with no open dependency.

---

## Phase 1: Setup

- [X] T001 Create `specs/009-full-patient-profile/notes.md` with sections: Environment (`which flutter`), Real paths, Applied migrations, Advisors, pgTAP, Gate runs, Quickstart, Left for Opus. Fill Real paths now with: the PowerSync schema file, `upload_classifier.dart`, `upload_remote.dart`, `synapse_connector.dart`, the patient profile screen, `edit_patient_sheet`, `phone_matches_panel`, the router file, the `ClinicRules` file (use `grep -rl`)
- [X] T002 Add the `hijri` package to `pubspec.yaml` with `flutter pub add hijri`; the diff must touch only that line and `pubspec.lock`
- [X] T003 [P] Add 7 constants to `lib/core/db/tables.dart`: `contactAlerts, payers, patientFlags, contactFlags, channelConsents, consentChanges, contactMerges`; all except `consentChanges` and `contactMerges` go in `withMetadata` (DM §12)
- [X] T004 [P] Create folders with `.gitkeep`: `lib/core/region/`, `lib/features/patients/domain/rules/`, `test/core/region/`, `test/features/patients/`
- [X] T005 Add routes `/settings/patient-rules`, `/settings/payers`, `/settings/flags` in the router file, each showing `AppEmptyState` for now, and three entries on the Settings screen; copy the money settings route
- [X] T006 Add every string of this slice in one `tool/add_strings.py` run: all keys in UI §11 plus labels for 11 family roles, 5 alert kinds, 4 payer kinds, 4 consent channels, 3 consent values, 4 consent sources, 5 `heard_from` values, 4 timeline groups, the errors in SC §10, and `ar_SA` only where UI §11 gives a different text

**Checkpoint**: gate green; log it in `notes.md`.

---

## Phase 2: Foundational (blocks every story)

### 2a. Country rules

- [X] T007 Write `tool/gen_country_profiles.dart`: reads `specs/009-full-patient-profile/contracts/country-profiles.json`, writes `lib/core/region/country_profiles.g.dart`; `--check` exits 1 when the file differs. Run it
- [X] T008 [P] Write `lib/core/region/country_profile.dart`: `CountryProfile` and `NationalIdRule` with the fields in DC §1; `CountryProfile.of(code)` falls back to `XX` with that code's dial prefix from `phone_numbers_parser`
- [X] T009 Write `lib/core/region/national_id_check.dart`: `NationalIdCheck.check(raw, rule, mode)`, sealed `NationalIdResult` (`empty, ok, badShape, badChecksum, badDate, badPlace`) and `EgyptianId.decode` (DC §1). Test `test/core/region/national_id_cases_test.dart` loops over all 32 cases in `contracts/national-id-cases.json`
- [X] T010 Write `lib/core/region/patient_rules.dart`: `PatientRules` + `validate(map)`, and add `patients` to `ClinicRules`. Ranges word for word: `adult_age` 15–21 (default 18); `national_id_label` each ≤ 40 chars; `national_id_check` `strict | loose | off`; `hijri` bool; `payer_kinds` non-empty subset of `insurance, company, syndicate, government`; `pregnancy_recheck_months` 6–12 (default 10); `heard_from` subset of `walk_in, referral, ad, website, other`, order kept; unknown keys refused (DM §7)
- [X] T011 [P] Change `lib/core/utils/phone_util.dart`: `clinicRegion` from the profile, new `localForms(e164)`. Test `test/core/utils/phone_forms_test.dart` with the 12 shared rows (SC §3)
- [X] T012 [P] Add `DeterministicId.global(key)` to `lib/core/utils/deterministic_id.dart` = `Uuid().v5('7b0e2a8c-0d9f-5c3e-9a41-0f9e5d6c0009', key)`. Test `test/core/utils/deterministic_id_test.dart` with the uuid pairs in `contracts/merge-cases.json`
- [X] T013 [P] Add `AppDateFormatter.withHijri(date, locale)` to `lib/core/utils/app_date_formatter.dart`: Gregorian line plus an Umm al-Qura line when `PatientRules.hijri`; Western digits in both

### 2b. Server (Opus review)

Each migration follows the migration flow. Open only the SC section named.

- [X] T014 `supabase/migrations/20261120100000_patient_helpers.sql`: `uuid-ossp` in `extensions`; `_uuid_v5(text)`; `_country_profile(text)`; `_contact_root(uuid)` raising `P0010 merge_chain_too_long` beyond 8 hops (SC §1)
- [X] T015 `…100100_contacts_profile_columns.sql` (SC §2, DM §1). Checks word for word: `national_id ~ '^[0-9A-Z]{4,20}$'`; `email ~ '^[^@\s]+@[^@\s]+$' and email = lower(email)`, ≤ 254 chars; `family_role` in `mother, father, son, daughter, husband, wife, brother, sister, grandparent, grandchild, other`; `guardian_relation` the same list plus `legal_guardian`; `guardian_name` ≤ 120 chars; `payer_member_no` ≤ 40 chars; `guardian_contact_id <> id`; `merged_into_id <> id`; `lifecycle` gains `'merged'`; `alert_kinds text[]`. Indexes `contacts_national_id_idx (org_id, national_id) where national_id is not null and merged_into_id is null and deleted_at is null` (not unique), `contacts_merged_into_idx`, `contacts_guardian_idx`
- [X] T016 `…100200_payers_flags.sql` (SC §2, DM §3–4): `payers` (`kind` in the 4 kinds; `name` 1–80 chars, unique per org among live rows, case-insensitive); `patient_flags` (`name` 1–30 chars, unique per org among live rows; `color_index between 0 and 7`); `contact_flags`; FK from `contacts.payer_id`; `seed_patient_flags(org)` for `vip` (VIP / مميز) and `often_late` (Often late / يتأخر عادة), run for every org and called from `create_organization`
- [X] T017 `…100300_contact_alerts.sql` (SC §2, DM §2): `kind` in `allergy, chronic, medication, pregnancy, other`; `char_length(btrim(text)) between 1 and 200`; `(kind = 'pregnancy') = (recheck_on is not null)`; select needs `patients.alerts.view`, write needs it **and** `patients.edit`; trigger `contact_alerts_kinds_trg` keeps `contacts.alert_kinds` = sorted distinct kinds of live alerts
- [X] T018 `…100400_channel_consents.sql` (SC §2, DM §5): `channel` in `whatsapp, sms, call, email`; `status` in `unknown, agreed, refused`; `source` in `desk, phone_call, paper_form, patient_request`; `consent_changes` append-only (no update or delete policy), insert needs `patients.edit` and `_licence_can_write(org)`
- [X] T019 `…100500_contact_merges.sql` (SC §2, DM §6): `reason` 0–200 chars; no insert policy (only through `merge_contacts`); read needs `patients.view`
- [X] T020 `…100600_patient_permissions.sql`: `patients.alerts.view` and `patients.merge` in `permission_catalogue()`; Owner and Manager get both, Doctor and Receptionist get `patients.alerts.view` (SC "Migrations" row 7)
- [X] T021 `…100700_patient_audit_checks.sql`: first `grep -ln 'audit_log_action_check\|audit_log_entity_check' supabase/migrations/*` and start from the **latest** full lists; add the 6 entities and 12 actions in DM §10 (SC §8); select any failing row first and stop if one exists
- [ ] T022 Write `supabase/tests/patient_profile.test.sql` groups 1–3, 5–7 and 11 (SC §11) and run them (pgTAP flow)
- [X] T023 `…100800_merge_contact_profile.sql`: exact-replace patch of `merge_contact` (SC §4); copy the `do $mig$` shape of `supabase/migrations/20261118101400_*.sql`; each old text must match exactly once, else raise. Adds `P0009 contact_merged`
- [X] T024 `…100900_merge_row_profile.sql`: exact-replace patch of `merge_row` (SC §5): 5 new tables, FK checks, `P0011 pregnancy_needs_female`, consents win by `changed_at`, audits with `{kind}` only (alert text never enters `audit_log`); in the same file, the `set_clinic_rules` patch for the `patients` key (SC §6): same ranges as T010, unknown key → `22023 invalid_patient_rules`, audit `patient_rules_changed`
- [X] T025 `…101000_merge_contacts.sql`: `merge_contacts(p_id, p_a, p_b, p_choices, p_reason, p_device_ts)` in the 10 steps of SC §7, checks in the written order, `P0012 merge_ticket_open`, idempotent `{already: true}`
- [X] T026 Add pgTAP groups 4, 8 and 9 to `supabase/tests/patient_profile.test.sql` using `contracts/merge-cases.json`, and run the whole file
- [X] T027 `…101100_patient_profile_sync.sql`: 7 tables into publication `powersync` with grants (SC §9); `contact_search_text` gains `national_id`, `email` and the local phone forms, with a backfill in batches of 1,000 (SC §3); add pgTAP group 10; final `get_advisors`; `list_migrations` into `notes.md`

### 2c. Sync

- [X] T028 Edit `powersync/sync-config.yaml` (SC §9): 6 tables by org, and `contact_alerts` through the `alerts_org` parameter query. Write "owner must deploy sync rules" in `notes.md`
- [X] T029 Add the 7 tables, the new `contacts` columns and the 11 local indexes of DM §9 to the PowerSync schema file
- [X] T030 Edit `upload_classifier.dart` and `upload_remote.dart` (DC §5): 5 tables → `mergeRow`; `consent_changes` → `insertIgnoringDuplicates`; `contact_merges` → new `mergeContacts` calling `rpc('merge_contacts')`. Add one case per route to the existing classifier test
- [X] T031 Map P0009–P0012 in `synapse_connector.dart` to "Needs attention" with the texts of SC §10; `merge_ticket_open` offers "Try again". Check `LicenceWriteGuard` covers all 7 tables

### 2d. App foundation

- [X] T032 [P] Entities in `lib/features/patients/domain/entities/`: extend `PatientEntity`; add `FamilyRole, FamilyMember, PatientAlert, AlertKind, Payer, PatientFlag, ContactFlag, ChannelConsent, ConsentChange, MergeRequest, TimelineEntry, TimelinePage` (DC §3)
- [X] T033 `lib/features/patients/data/datasources/contact_roots_sql.dart`: recursive CTE, root plus every id whose chain ends at root, at most 8 hops; `ContactRoot.ids(rootId)`. Switch the existing balance, visits, appointments and invoices reads of a patient to that id set
- [X] T034 Profile datasource and repository in `lib/features/patients/data/` (copy the existing patients datasource): streams for family, alerts, payer, flags, consents; writes return `Either`
- [X] T035 `WatchPatientProfile` use case, `PatientProfileCubit` in `lib/features/patients/presentation/manager/`, and the three-zone shell in `patient_profile_screen.dart` (UI §1, keys in §9): header line, quick actions hidden when not allowed, empty panels; ≥ 1200 px three zones, 800–1199 right column under left, < 800 one column. Register in get_it

**Checkpoint (Opus review)**: gate green; `dart run tool/gen_country_profiles.dart --check` passes; all pgTAP `ok`. Stop for review.

---

## Phase 3: US1 Family and guardian (P1, MVP)

**Goal**: link relatives, see what the family owes, record a child's guardian.
**Independent test**: Q1 and Q2.

- [X] T036 [P] [US1] `lib/features/patients/domain/rules/family_rules.dart`: `AgeRule.isChild`, `GuardianRule.missing`, `FamilyRule.join` (`a.familyId ?? b.familyId ?? a.id`, two families → `FamilyConflict`), `FamilyTotals.of` (DC §2). Test `test/features/patients/family_rules_test.dart`
- [X] T037 [US1] Use cases `JoinFamily`, `LeaveFamily` (sets `family_id` and `family_role` to null, writes an `events` row `family_left` with the old id), `SetGuardian` (link not self, or name + phone + relation) in `lib/features/patients/domain/usecases/`
- [X] T038 [US1] Family panel `presentation/widgets/family_panel.dart`: members with role and balance, family total worked out live, `[+ Add]` (UI §3)
- [X] T039 [US1] `presentation/widgets/add_family_member_sheet.dart`: search an existing patient or register a new one with the phone pre-filled; role chips; Ctrl+Shift+F; Enter saves, Esc cancels (UI §3)
- [X] T040 [US1] Add "Add as family member" to the existing `phone_matches_panel` when the phone already exists (UI §3)
- [X] T041 [US1] Guardian section in `edit_patient_sheet` and the yellow "No guardian" chip on the header; it never blocks saving (UI §3, FR-005)
- [X] T042 [US1] Widget test `test/features/patients/family_panel_test.dart`: two members and total; the chip shows for a child with no guardian

**Checkpoint**: gate green; walk Q1–Q2. This is the MVP; tell the owner.

---

## Phase 4: US2 Medical alerts (P1)

**Goal**: the alert strip is seen wherever the patient is handled.
**Independent test**: Q3–Q6.

- [X] T043 [P] [US2] `domain/rules/alert_rules.dart`: `AlertRule.canAdd`, `AlertRule.needsRecheck`, `AlertStrip.of` (order allergy → medication → chronic → pregnancy → other; kind words only without `patients.alerts.view`; never empty when `alertKinds` is not empty) (DC §2). Test `test/features/patients/alert_rules_test.dart`
- [X] T044 [US2] Use cases `AddAlert`, `EditAlert`, `RemoveAlert` (soft delete), `KeepPregnancy` (`recheck_on = recorded_at + pregnancy_recheck_months`); text 1–200 chars after trim
- [X] T045 [US2] `lib/core/widgets/patient_alert_strip.dart` wrapping `AppAlertStrip` (danger), "+2 more" after 2 lines, plus `alert_sheet.dart` (Ctrl+Shift+A) and the alerts panel on the profile (UI §2)
- [X] T046 [US2] Put the strip in the booking sheet, the check-in dialog and the queue card (icon + count) (UI §2)
- [X] T047 [US2] Put the strip in the visit screen header and on the printed visit slip (UI §2)
- [X] T048 [US2] Pregnancy recheck prompt "Still pregnant?" on opening the profile when `needsRecheck` (UI §2)
- [X] T049 [US2] Widget test `test/features/patients/alert_strip_test.dart`: with and without `patients.alerts.view`

**Checkpoint**: gate green; walk Q3–Q6.

---

## Phase 5: US3 Merge duplicates (P1) (Opus review)

**Goal**: two records of one person become one, with nothing lost.
**Independent test**: Q7 and Q8.

- [X] T050 [P] [US3] `domain/rules/merge_rule.dart`: `survivor`, `blockers`, `fields`, `apply` (dropped phone → `phone2` if empty, else a note "Old phone: …") (DC §2). Test `test/features/patients/merge_cases_test.dart` loops over `contracts/merge-cases.json`
- [X] T051 [US3] Use cases `PreviewMerge` (with counts per side) and `MergePatients`: id = `DeterministicId.global('merge' + least + greatest)` on the two roots; writes `contact_merges` and applies `MergeRule.apply` locally in one transaction
- [X] T052 [US3] `presentation/widgets/merge_patients_dialog.dart`: 3 steps (suggestions; only the differing fields; type MERGE / «دمج»), toast, hidden without `patients.merge` (UI §7, §10)
- [X] T053 [US3] Opening a merged id opens the root with the banner; "from P-…" tag source; search hides merged rows but still finds the old code (UI §7)
- [X] T054 [US3] Widget test `test/features/patients/merge_dialog_test.dart`: confirm stays disabled until the word is typed; blocker text for an open ticket

**Checkpoint (Opus review)**: gate green; walk Q7–Q8. Stop for review.

---

## Phase 6: US4 Timeline (P2)

**Goal**: one list of everything that happened to the patient.
**Independent test**: Q9.

- [X] T055 [P] [US4] `data/datasources/patient_timeline_sql.dart`: the `union all` of DM §9 over the root id set, row `(at, id, grp, type, branch_id, actor_id, args)`, `order by at desc, id desc`, keyset `where (at, id) < (:at, :id)`, limit 40; `changes` from `audit_log` only with `admin.view_audit_log`
- [X] T056 [US4] `WatchTimeline` use case and `TimelineCubit` (load more, filter)
- [X] T057 [US4] `presentation/widgets/patient_timeline.dart`: filter chips with Alt+1…5 saved in `device_settings`, skeleton row, end line "Start of record", "from P-…" tag (UI §6)
- [X] T058 [US4] Test `test/features/patients/timeline_sql_test.dart`: order, a second page with no repeats, merged-in rows included

**Checkpoint**: gate green; walk Q9.

---

## Phase 7: US5 Details, payer, flags, consent, settings (P2)

**Goal**: the rest of the profile and the three Settings pages.
**Independent test**: Q10–Q13.

- [X] T059 [P] [US5] `domain/rules/consent_rule.dart` (`addresses`, `effective`) and `duplicate_id_rule.dart` (DC §2), with one test file `test/features/patients/consent_rule_test.dart`
- [X] T060 [US5] `UpdatePatientDetails` and `FindByNationalId`; Identity and Contact sections in `edit_patient_sheet`: national ID field with the label from `PatientRules`, strict blocks and loose warns, EG fills birth date and gender when empty, duplicate warning with [Open] [Keep both] and [Merge] only with `patients.merge` (UI §5, §10)
- [X] T061 [US5] `SetPayer`, `AddPayer` and the Payer section: combo limited to `payer_kinds`, add inline, member number ≤ 40 chars (UI §4)
- [X] T062 [US5] `ToggleFlag` (id `DeterministicId.of(org, contact|flag)`, off = soft delete, on again clears `deleted_at`) and flag chips on the header using `AppColors.tagPalette` (UI §4)
- [X] T063 [US5] `SetConsent` (upsert `channel_consents` with a deterministic id, insert `consent_changes`) and the consent panel per address and channel (UI §4)
- [X] T064 [US5] Hijri second line on birth date and timeline dates through `AppDateFormatter.withHijri`
- [X] T065 [US5] `lib/features/settings/presentation/patient_rules_page.dart` with `SavePatientRules`: country change fills the defaults and shows "Changed: … [Undo]"; live example line running `NationalIdCheck`; five data states (UI §8.1)
- [X] T066 [P] [US5] `lib/features/settings/presentation/payers_page.dart` with `SavePayer`: table, add inline, switch off instead of delete (UI §8.2)
- [X] T067 [P] [US5] `lib/features/settings/presentation/flags_page.dart` with `SaveFlag`: 8 tag colours, order by drag (UI §8.2)
- [X] T068 [US5] Widget test `test/features/settings/patient_rules_page_test.dart`: changing country to SA sets Hijri on and the Iqama label; Undo restores

**Checkpoint**: gate green; walk Q10–Q13.

---

## Phase 8: Polish

- [X] T069 Run `dart run tool/gen_country_profiles.dart --check` and `bash tool/check_no_stubs.sh`; `grep -rn "DateTime.now()" lib/features/patients lib/core/region` must be empty
- [X] T070 Look at the profile and the three Settings pages at 1366, 1024 and 800 px, light and dark, en and ar; fix overflow and mirrored padding
- [X] T071 Add a "Slice 009" section to `docs/SUPABASE.md`: 12 migrations, 2 permissions, 4 error codes, the sync rule change (at most 25 lines)
- [X] T072 Walk Q1–Q14 on dev with results in `notes.md`; run the gate once; ask the owner whether to commit

---

## Dependencies

- Phase 1 → Phase 2 (2a → 2b → 2c → 2d) → stories. Inside 2b the migrations run in file order.
- US1, US2, US4 and US5 need only Phase 2. US3 needs only Phase 2, but its "Merge" button in T060 needs T052.
- T046, T047 and T041/T060/T061 touch shared files (`edit_patient_sheet`, booking, queue, visit): never in parallel.

## Parallel opportunities

- Phase 1: T003, T004. Phase 2a: T008, T011, T012, T013. Phase 2d: T032 beside 2c.
- The first rule task of each story (T036, T043, T050, T055, T059) can be written together.
- T066 and T067 together. Server migrations are never parallel.

## Implementation strategy

1. Phases 1–2, then US1 = **MVP**; show the owner.
2. US2, then US3 (Opus review), each shippable alone.
3. US4, US5, Polish.

## Test budget

| Kind | Files | Count (about) |
|---|---|---|
| Shared case files | national ID, merge, phone forms, deterministic id | 4 files, 60 cases |
| Rule unit tests | family, alert, consent | 3 files, 25 tests |
| SQL and classifier | timeline, upload classifier | 2 files, 10 tests |
| Widget tests | family, alert strip, merge dialog, patient rules page | 4 files, 10 tests |
| pgTAP | `patient_profile.test.sql` | 1 file, 60 checks |

No goldens.
