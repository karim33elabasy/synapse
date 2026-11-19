# Tasks: Doctor Absence (slice 011)

**Input**: Design documents from `specs/011-doctor-absence/` ([plan.md](plan.md), [spec.md](spec.md),
[research.md](research.md), [data-model.md](data-model.md), [contracts/](contracts/), [quickstart.md](quickstart.md),
[supabase-steps.md](supabase-steps.md)).

**Baseline**: code at `ececb10`. A first version of absence already exists (see research.md §0). These tasks **extend**
`lib/features/doctor_day` and `lib/features/call_items`; they do not rebuild them.

**Tests**: required by Constitution X. Shared JSON case files in `contracts/` are run by the Dart tests; pgTAP covers
permission and branch scope. Keep tests focused: the owner asked for no extra test volume beyond the rules and flows
below.

**House rules for every task**:
- UI strings only via `tool/add_strings.py` (ar-EG, ar-EG-male, ar-SA, ar, en), then
  `python3 tool/make_male_arabic.py --adopt` and `--check`.
- Server functions are patched by exact anchors on `pg_get_functiondef` text; the migration raises if an anchor moved.
- Each migration is recorded in `docs/SUPABASE.md` in the same commit.
- New synced columns go to `powersync/sync-config.yaml` **and** `lib/core/db/schema.dart`.
- Screen files stay under 300 lines and data sources under 400.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: US1–US6 from spec.md

---

## Phase 1: Setup

- [X] T001 Add the table and column constants `doctor_absences`, `absence_decisions`, `DoctorAbsencesCols`, `AbsenceDecisionsCols`, `covered_for_doctor_id` and the new `doctor_day_status` / `call_items` columns in `lib/core/db/tables.dart` and `lib/core/db/cols/` (new file `lib/core/db/cols/absence_cols.dart`) **(`call_items` columns come with US3, T048.)**
- [X] T002 [P] Add the event type keys `doctor_absence_set`, `doctor_absence_changed`, `doctor_absence_ended`, `absence_decision`, `absence_decision_reversed` and `absence_call_outcome` in `lib/core/db/event_keys.dart`
- [X] T003 [P] Add `Permission.doctorsAbsence` (key `doctors.absence`) to `lib/core/auth/domain/entities/permission.dart` and to the catalogue `lib/core/auth/domain/entities/permission_catalogue.dart`; add its label and hint with `tool/add_strings.py` to `lib/core/strings/permission_strings.dart` ("Record doctor absence" / «تسجيل غياب الدكتور»)

---

## Phase 2: Foundational (blocks every story)

- [X] T004 Write migration `supabase/migrations/20261129100000_doctor_absences.sql` (M1): **(Written and verified on dev in a rolled-back block; not applied: the Supabase tool asked for a confirmation nobody could answer. Apply the file.)**
  - table `doctor_absences`, with exactly the columns and checks in data-model.md, quoted verbatim: "`to_date >= from_date`", "`0 <= from_min < to_min <= 1440`", "Part of a day only when `from_date = to_date`", reason in "`sick | travel | conference | personal | emergency | other`", "`reason_text` ≤ 200, required when the reason is `other`", "`default_substitute_id` must not be `doctor_id`", "state `open | ended`";
  - RLS through `(select my_org_ids())`; index `(org_id, doctor_id, from_date)`;
  - permission `doctors.absence` added to the owner and receptionist presets and to every role whose permissions contain `appointments.manage`;
  - `merge_row` support per contracts/server-contract.md: error keys `absence_branch_scope`, `absence_in_past`, `absence_dates`, `absence_too_long`, `absence_window`;
  - audit actions `doctor_absence_set`, `doctor_absence_changed`, `doctor_absence_ended`.
  Apply on dev `cusbnavrvygblecvqlcj`.
- [X] T005 Write migration `supabase/migrations/20261129100100_day_status_window.sql` (M2): **(Written and verified in a rolled-back block; not applied, as T004.)**
  - add `doctor_day_status.absence_id`, `from_min`, `to_min`, `start_min`, `ends_min`;
  - migrate rows with `status = 'leaves_at'` to `available` + `ends_min`;
  - `merge_row` accepts the new columns, allows a window only on `absent`, and requires `doctors.absence` for absent rows.
  Apply on dev.
- [X] T006 Add `doctor_absences` and the new `doctor_day_status` columns to `powersync/sync-config.yaml` and `lib/core/db/schema.dart`
- [X] T007 Extend `DoctorDayStatusEntity`, its model and `DayStatusKind` handling to the window, `start_min`, `ends_min` and `absence_id`. Keep reading the old `late_min` and `leaves_at`. Files: `lib/features/doctors/domain/entities/doctor_day_status_entity.dart`, `lib/features/doctors/data/models/doctor_day_status_model.dart`
- [X] T008 Update `DayStatusRules` (`openPeriods`, `refuseNew`, `canTakeNext`, `canAddArrival`) so an `absent` row with a window only acts inside the window, and `start_min` / `ends_min` bound the day, in `lib/features/doctors/domain/rules/day_status_rules.dart`; fix the existing tests in `test/features/doctors/`
- [X] T009 Replace `Permission.appointmentsManage` with `Permission.doctorsAbsence` for recording, changing and ending an absence in `lib/features/doctor_day/presentation/doctor_day_actions.dart` and the cubit `_canManage` guard in `lib/features/doctor_day/presentation/manager/doctor_today_cubit.dart`

**Checkpoint**: the app runs. Existing "Away today", "Late" and "Back today" still work, now behind the new permission.

---

## Phase 3: User Story 1 — Record an absence and see every affected patient (P1) 🎯 MVP

**Goal**: record any absence (a future day, several days, part of a day, one or all branches) and see a live,
every-PC list of affected bookings.

**Independent test**: quickstart Q1 and Q2.

### Tests

- [X] T010 [P] [US1] Unit tests for `AbsenceRules.validate` (`inPast`, `toBeforeFrom`, `tooLong` > 90 days, `windowOnRange`, `windowOrder`, `reasonNoteMissing`, `substituteIsSelf`) in `test/features/doctor_day/absence_rules_test.dart`
- [X] T011 [P] [US1] Case-file test running `specs/011-doctor-absence/contracts/affected-cases.json` through `AffectedFinder.find` in `test/features/doctor_day/affected_finder_test.dart`
- [X] T012 [P] [US1] pgTAP `supabase/tests/011_absence_rules.test.sql`: refused without `doctors.absence`; past start refused (`absence_in_past`); a receptionist of branch A cannot record for branch B only (`absence_branch_scope`) **(Run through `tool/pgtap_wrap.py` with M1-M3 in the same rolled-back block: 9/9 ok.)**

### Implementation

- [X] T013 [P] [US1] Create `AbsenceEntity` (fields per data-model `doctor_absences`, plus derived `state` `decisionsNeeded | allDecided | ended` and counts) in `lib/features/doctor_day/domain/entities/absence_entity.dart`
- [X] T014 [P] [US1] Create `AffectedRow` (booking or ticket, patient, phones, service, date, time or period and number, branch, paid minor, hereNow, live decision, told) in `lib/features/doctor_day/domain/entities/affected_row.dart`
- [X] T015 [P] [US1] Implement `AbsenceRules.validate(draft, clinicToday)` per contracts/domain-contract.md in `lib/features/doctor_day/domain/rules/absence_rules.dart`
- [X] T016 [US1] Implement `AffectedFinder.find`: covers `coalesce(covered_for, doctor_id)`, the window and period overlap, all-branches expansion, walk-ins and here-now first, excludes the patient in the room; order per contract. File: `lib/features/doctor_day/domain/rules/affected_finder.dart`
- [X] T017 [US1] Create `AbsenceModel` (row ↔ entity, `branch_ids` jsonb text ↔ list) in `lib/features/doctor_day/data/models/absence_model.dart`
- [X] T018 [US1] Create `LocalAbsenceDatasource`:
  - `record(draft)`: writes the `doctor_absences` row plus one `doctor_day_status` row per branch and day, with `absence_id` and the window, in one transaction, using the existing deterministic ids `statusIdOf`;
  - writes one `audit_log` `doctor_absence_set` row and one `events` `doctor_absence_set` row per affected contact;
  - `watchAbsence(id)`, `watchAbsencesOfDoctor(doctorId)`;
  - `watchAffected(absenceId)`, joining appointments, tickets, contacts (phones), services, `PaidFor` totals and live decisions.
  File: `lib/features/doctor_day/data/local_absence_datasource.dart` (under 400 lines).
- [X] T019 [US1] Add `AbsenceRepo` with an implementation (Either / Stream<Either>) in `lib/features/doctor_day/domain/repo/absence_repo.dart` and `lib/features/doctor_day/data/absence_repo_impl.dart`; register in `lib/core/utils/services_locator.dart`
- [X] T020 [US1] Add the use cases `RecordAbsenceUsecase`, `WatchAbsenceUsecase`, `WatchAffectedUsecase` and `WatchDoctorAbsencesUsecase` in `lib/features/doctor_day/domain/usecases/absence_usecases.dart`; register them
- [X] T021 [US1] Create `AbsenceFormCubit` (draft, validation problems, save → absence id and affected count) in `lib/features/doctor_day/presentation/manager/absence_form_cubit.dart`
- [X] T022 [US1] Build the absence form sheet per contracts/ui-contract.md in `lib/features/doctor_day/presentation/absence_form_sheet.dart`:
  - one day / several days / part of a day (period chips + from–to);
  - branches (this / all / pick, with unreachable branches disabled and a hint);
  - reason + note;
  - default substitute: leave the picker as a placeholder until T040; the field is optional.
  Strings via `tool/add_strings.py` under `doctors.absence.*`.
- [X] T023 [US1] Create `AbsenceCubit` (watch absence + affected rows, grouping by day) in `lib/features/doctor_day/presentation/manager/absence_cubit.dart`
- [X] T024 [US1] Build `AbsenceScreen` per ui-contract in `lib/features/doctor_day/presentation/absence_screen.dart`, with the row widget in `lib/features/doctor_day/presentation/widgets/affected_row_tile.dart`:
  - header: doctor, dates, reason, state chip;
  - rows grouped by day with counts, here now first;
  - each row: name, phone, time or number, service, branch, paid amount, state chip "Needs a decision".
  Add the route in `lib/core/router/app_router.dart`.
- [X] T025 [US1] Wire the entry points: Doctors › Dr X "Away…" and the desk card menu "Away…" open the form; after saving, open the absence screen or show "No patients are affected"; slim `lib/features/doctor_day/presentation/doctor_today_sheet.dart` (today actions only) under 300 lines **(Done for Doctors > Today > Dr X; the Desk card has no doctor menu yet, so its "Away..." entry is not added.)**
- [X] T026 [US1] Write migration `supabase/migrations/20261129100200_day_guard_window.sql` (M3): the booking guard respects the window and `start_min`/`ends_min`, and raises `doctor_away` with detail `{doctor_id, date, next_working_date}`. Map it in the booking failure to "Dr X is away on Tuesday. Next working day: Thursday 21 Nov". Files: `lib/features/booking/` failure mapping + strings. **(Migration written and verified in a rolled-back block, not applied, as T004. App side done: `DayRefusal.away` gives `DoctorAwayFailure` with the next working day, shown by the book and walk-in sheets and the calendar.)**
- [X] T027 [US1] Show "Away · reason" blocks:
  - the calendar and the doctor's week view (`lib/features/booking/presentation/calendar_screen.dart` and its widgets);
  - the desk card chip, with the reason, in `lib/features/doctor_day/presentation/widgets/day_status_look.dart`.
- [X] T028 [US1] Record migrations M1–M3 in `docs/SUPABASE.md` (new section "Doctor absence, ranges and windows (specs/011)")

**Checkpoint**: Q1 and Q2 pass in Arabic and English.

---

## Phase 4: User Story 2 — Decide for each patient (P1)

**Goal**: substitute in place, new time or cancel; saved, shown on every PC, reversible until told.

**Independent test**: quickstart Q3 and Q4.

### Tests

- [X] T029 [P] [US2] Case-file test for `specs/011-doctor-absence/contracts/substitute-cases.json` through `SubstituteFit.rank` in `test/features/doctor_day/substitute_fit_test.dart`
- [X] T030 [P] [US2] Unit tests for `DecisionPlan.applySameForAll` (reasons `substituteNoService`, `substituteAway`, `noFreePlace`, `notForWalkIn`), `liveDecision` and `rowState` in `test/features/doctor_day/decision_plan_test.dart` **(Also `attach`: decided rows that moved or were cancelled stay listed; reason `notHereNow` added for "Send home" on a row not here.)**
- [X] T031 [P] [US2] pgTAP `supabase/tests/011_covered_for.test.sql`: **(Run through `tool/pgtap_wrap.py` with M4-M5 in the same rolled-back block: 8/8 ok.)**
  - a doctor change on an appointment is refused unless `covered_for_doctor_id` is set in the same write;
  - a covered booking keeps `booking_no` with no duplicate-number conflict;
  - a decision for another branch is refused (`decision_branch_scope`).

### Implementation

- [X] T032 [US2] Write migration `supabase/migrations/20261129100300_absence_decisions.sql` (M4): **(Written and verified in a rolled-back block; not applied: the Supabase tool asked a question nobody could answer. Apply the file. Extra columns `was_doctor_id`, `was_date`, `was_starts_min`, `was_status`, `note`, `decided_by` so "Change choice" can put a booking back.)**
  - table `absence_decisions`, insert-only, with the columns in data-model.md, quoted verbatim: kind "`substitute | new_time | cancel | send_home | keep`"; "Exactly one of `appointment_id` and `ticket_id` is set"; "`substitute_doctor_id` required when `kind = substitute`";
  - RLS; branch-scope check;
  - `reverses_id` / `round` check (error key `stale_decision`);
  - `absence_decision` and `absence_decision_reversed` events.
  Apply on dev.
- [X] T033 [US2] Write migration `supabase/migrations/20261129100400_covered_for.sql` (M5): **(Written and verified as T032; not applied.)**
  - add `appointments.covered_for_doctor_id` and `queue_tickets.covered_for_doctor_id`;
  - `merge_row` rule from the server contract;
  - period and number uniqueness and slice-010 conflict detection key on `coalesce(covered_for_doctor_id, doctor_id)`.
  Apply on dev.
- [X] T034 [US2] Add `absence_decisions` and the `covered_for_doctor_id` columns to `powersync/sync-config.yaml` and `lib/core/db/schema.dart`. Map `covered_for_doctor_id` in the appointment and ticket models (`lib/features/booking/data/models/appointment_model.dart`, `lib/features/queue/data/models/ticket_model.dart`) and entities.
- [X] T035 [P] [US2] Create the `AbsenceDecision` entity and model in `lib/features/doctor_day/domain/entities/absence_decision.dart` and `lib/features/doctor_day/data/models/absence_decision_model.dart`. Ids: `uuid_v5(org, 'absence_decision|<absence>|<appointment or ticket>|<round>')`.
- [X] T036 [P] [US2] Implement `SubstituteFit.rank`:
  - service via `doctor_services`; department fallback when the booking has no service;
  - branch; not absent;
  - groups `onShiftSameDept` / `onShift` / `notOnShift`, least busy first;
  - default substitute marked `suggested`.
  File: `lib/features/doctor_day/domain/rules/substitute_fit.dart`
- [X] T037 [P] [US2] Implement `DecisionPlan` (`applySameForAll`, `liveDecision`, `rowState`) in `lib/features/doctor_day/domain/rules/decision_plan.dart`. Keep `AbsencePlanner` as the proposal that pre-fills choices.
- [X] T038 [US2] Add `LocalAbsenceDatasource.decide(row, choice)` in `lib/features/doctor_day/data/local_absence_datasource.dart` (or a new `local_absence_decisions_datasource.dart` if over 400 lines). One transaction, writing the booking change and then the decision row: **(New file `local_absence_decisions_datasource.dart`; the booking and queue data sources gained `bookIn` / `rescheduleIn` / `cancelIn` / `undoArrivalIn` so the change and the decision row are one transaction.)**
  - **Substitute:** set `doctor_id` = substitute and `covered_for_doctor_id` = absent doctor on the appointment (and on the ticket when here now), keeping date, time, period and number.
  - **New time:** through the existing reschedule path with reason `doctor_absent`. Add `reason` to `RescheduleParams` in `lib/features/booking/domain/`.
  - **Cancel:** the existing cancel use case with `doctor_absent` + the absence's note.
  - **Send home:** the existing path.
  - **Prices:** save `old_price_minor` / `new_price_minor` from `ResolveListPriceUsecase`.
- [X] T039 [US2] Add `LocalAbsenceDatasource.undoDecision(row)` per research R8: **(In `absence_undo_writer.dart`. "Send home" is not reversible from here.)**
  - write the inverse through the normal paths, then a `reverses_id` decision with `round + 1` and `kind = keep`;
  - refuse when a told call item exists for the booking;
  - for New time, if the old place is taken, the row returns to "Needs a decision" with "Old time taken".
- [X] T040 [US2] Add the use cases `DecideAbsenceRowUsecase`, `DecideSameForAllUsecase`, `UndoAbsenceDecisionUsecase` and `SubstituteOptionsUsecase` in `lib/features/doctor_day/domain/usecases/absence_usecases.dart`. Wire the default-substitute picker in the form (T022) to `SubstituteOptionsUsecase`.
- [X] T041 [US2] Extend `AbsenceCubit` with multi-select, "Select day", decide, same for all (result "6 done, 2 not possible: …") and undo, in `lib/features/doctor_day/presentation/manager/absence_cubit.dart`
- [X] T042 [US2] Row choices UI, 2 taps at most, in `lib/features/doctor_day/presentation/widgets/affected_row_tile.dart` and `lib/features/doctor_day/presentation/widgets/decision_menu.dart`: **(The choices open in a dialog: one tap opens it, one tap decides.)**
  - Substitute list with the suggestion and "Accept", plus "Not on shift" marks;
  - New time with "Another doctor…" first;
  - Cancel; Send home (waiting only); Change choice;
  - price chip "300 → 350 EGP".
- [X] T043 [US2] Create the shared `CoveredForLabel` ("Dr Mona (for Dr Hany)") in `lib/features/doctor_day/presentation/widgets/covered_for_label.dart`, add it to the gallery, and use it everywhere a booking or ticket shows a doctor: **(Used in the calendar, queue (arrivals and done list), desk (arriving now, call dialog, change time), room screen (a "For Dr Hany" chip), patient appointments and the visit slip PDF. The receipt shows no doctor and the desk doctor card lists no patients, so nothing changed there.)**
  - calendar, queue rows, desk card, room screen, visit, receipt PDF, patient timeline;
  - search `doctorName` usages in `lib/features/booking`, `lib/features/queue`, `lib/features/desk`, `lib/features/room`, `lib/features/billing`, `lib/features/patients`.
- [X] T044 [US2] Record M4 and M5 in `docs/SUPABASE.md`; update the decision log §5.2 in `docs/SYNAPSE — سجل القرارات والمتطلبات.md` to "substitute covers in place, both names shown"

**Checkpoint**: Q3 and Q4 pass.

---

## Phase 5: User Story 3 — The call list (P1)

**Goal**: one call per patient with what to say, the new price, Told / No answer / Wrong number, WhatsApp, and "Do now"
summaries.

**Independent test**: quickstart Q5 (and Q6 for two PCs).

### Tests

- [X] T045 [P] [US3] Unit tests for `CallGrouping`: **(Reads the real `assets/translations` en / ar-EG. Also `test/features/call_items/absence_calls_datasource_test.dart` (decide → call, marks, Wrong number flag, Change choice → not needed, the Desk's undecided count per branch) and `call_group_tile_test.dart`.)**
  - grouping by `group_key`;
  - `changeText` / `script` in ar and en, including the new price;
  - three no-answers → `couldNotReach`; told beats no answer.
  File: `test/features/call_items/call_grouping_test.dart`
- [X] T046 [P] [US3] Desk test: "N patients need a decision about Dr X's absence" and "Call N patients about Dr X's absence" are derived per absence and branch, in `test/features/desk/domain/absence_duties_test.dart`

### Implementation

- [X] T047 [US3] Write migration `supabase/migrations/20261129100500_call_items_groups.sql` (M6): **(Applied on dev; pgTAP `supabase/tests/011_call_items.test.sql` 10/10. The catalogue has no `appointments.view` permission, so the call list needs `appointments.manage` **or** `queue.manage` (merge_row's internal `call_list`), with the branch check `call_branch_scope`. Also `reminder_calls.outcome` gains `wrong_number`; a final call outcome is kept against a late `no_answer`; the built-in flag is seeded by `seed_patient_flags` with id `_uuid_v5(org || 'flag' || 'check_phone')` and may be set without `patients.edit`.)**
  - `call_items` adds `absence_id`, `group_key`, outcome "`told | no_answer | wrong_number | could_not_reach | not_needed`", `old_price_minor`, `new_price_minor`;
  - `change` adds `substitute` and `starts_later`;
  - permission lowered to `appointments.view` with a branch-scope check;
  - built-in contact flag key `check_phone`;
  - `set_clinic_rules` accepts `settings.patient_whatsapp` (E.164 or null).
  Apply on dev.
- [X] T048 [US3] Add the new `call_items` columns to `powersync/sync-config.yaml` and `lib/core/db/schema.dart`. Map them in `lib/features/call_items/domain/call_item.dart` and `lib/features/call_items/data/local_call_items_datasource.dart`.
- [X] T049 [US3] On each decision (T038), open or update the patient's call item, with `group_key = <absence>|<contact>` and the change and prices copied from the decision, in `lib/features/call_items/data/local_call_items_datasource.dart`. Replace the per-booking `source_id = today's day row` with `absence_id` for absence calls (fixes the multi-day source bug, research §0). **(Absence calls leave `source_id` empty; the old "Dr X today" calls are unchanged. "Change choice" closes the booking's open call as `not_needed`; a later choice opens the next round.)**
- [X] T050 [P] [US3] Implement `CallGrouping` (`group`, `changeText`, `script`, `whatsappText`) in `lib/features/call_items/domain/call_grouping.dart`. Move the text helpers from `lib/features/call_items/presentation/call_item_text.dart` into translation-key builders. **(The rules take a `CallWords` (translate, clock, money); `call_item_text.dart` now delegates to `CallGrouping.itemChange`. Also `whatsappLink`.)**
- [X] T051 [US3] Mark outcomes for a whole group in one transaction, in `lib/features/call_items/data/local_call_items_datasource.dart` and `lib/features/call_items/domain/call_items_usecases.dart`:
  - one `reminder_calls` attempt per item;
  - `outcome` set; `events` `absence_call_outcome`;
  - Wrong number also writes `contact_flags` `check_phone`.
  **(`LocalCallItemsDatasource.markGroup` + `MarkCallGroupUsecase`. Told, Wrong number and Could not reach close the items; "Could not reach" writes no attempt. One `absence_call_outcome` event per mark of the patient.)**
- [X] T052 [US3] Extend the call dialog / list UI (where `showCallDialog` lives under `lib/features/call_items/presentation/`):
  - one row per patient, with phones, change text, script line and new price;
  - buttons Told, No answer (count, then "Could not reach"), Wrong number (confirm);
  - WhatsApp, only when `settings.patient_whatsapp` is set: `url_launcher` opens `https://wa.me/<patient>?text=…`, without marking told.
  **(A new side sheet `lib/features/call_items/presentation/absence_call_list_sheet.dart` with `widgets/call_group_tile.dart`, opened by "Call these patients (N)" on the absence screen and by the Desk; the desk `showCallDialog` stays for the other calls.)**
- [X] T053 [US3] Replace the per-call-item "Do now" lines for absence calls with the two per-absence summaries in `lib/features/desk/domain/duties.dart` and `lib/features/desk/domain/do_now.dart`. Show them to members with `appointments.view` in the branch. **(Members who work the call list (`CallListAccess`); undecided count from `DeskSql.absenceNeeds`. The lines open the absence screen, or its call list (`?calls=1`).)**
- [X] T054 [US3] Add the clinic WhatsApp number field (Settings › Clinic › Patient messages) in `lib/features/settings/presentation/widgets/clinic_rules_sections.dart`. Add a row to the settings search registry `lib/features/settings/presentation/search/settings_search_index.dart`.
- [X] T055 [US3] Show the "Check phone" flag on the patient profile header (the existing flags chip row in `lib/features/patients/presentation/`); record M6 in `docs/SUPABASE.md`

**Checkpoint**: Q5 passes; the call list works on two PCs.

---

## Phase 6: User Story 6 — Later bookings, shorten, end (P2, built before US4 per plan)

**Goal**: no patient is forgotten offline; an absence can be changed or ended in one step for all its days and
branches.

**Independent test**: quickstart Q6 and Q9.

- [X] T056 [P] [US6] Offline two-device test: PC 1 records an absence and PC 2 books inside it, both offline; after sync the booking is listed as "Needs a decision" and the summary appears. Use the two-device harness in `test/features/sync_issues` / `test/core/sync`. New file `test/features/doctor_day/absence_offline_test.dart`. **(The live harness `test/sync/two_devices_test.dart` needs the dev servers and is not part of a plain run, so the test uses two local databases and copies each PC's rows into the other, as a sync would; it checks the list on both PCs and the Desk's `absenceNeeds` count. The same file covers Q9: shorten, then end.)**
- [X] T057 [US6] `ChangeAbsenceUsecase` (extend or shorten, never before today) in `lib/features/doctor_day/domain/usecases/absence_usecases.dart` + datasource, all in one transaction:
  - writes added day rows and sets removed ones to `available`;
  - closes open, untold call items of removed days with outcome `not_needed`;
  - audit `doctor_absence_changed` + events.
  **(`AbsenceChangeWriter.change` in `lib/features/doctor_day/data/absence_change_writer.dart`; rules `AbsenceRules.validateChange` (the same as the server guard: the first day only later and only while ahead).)**
- [X] T058 [US6] `EndAbsenceUsecase`, all in one transaction:
  - every today and future day row of the absence → `available`;
  - absence `state = ended` with `ended_reason`;
  - untold call items → `not_needed`; decided bookings unchanged;
  - audit `doctor_absence_ended` + events.
  Replace "Back today" in `lib/features/doctor_day/presentation/doctor_today_sheet.dart` with "End absence" / "Back today only".
  **(`AbsenceChangeWriter.end`. An ended absence lists only its decided rows. In "Dr X today" a day row of a recorded absence shows "End absence" and "Back today only" (an absence starting today then starts tomorrow, one of one day ends; one that started earlier clears today's row only). Rows written by the old Apply flow keep "Back today". The menu moved to `widgets/doctor_today_menu.dart` (the sheet is now under 300 lines). The old Apply path ("Leaving now", "Not available") is kept: it is the only flow for patients here now with money steps, so it was not retired.)**
- [X] T059 [US6] Absence screen header actions "Change dates" (reuses the form in edit mode) and "End absence" (asks for a reason), in `lib/features/doctor_day/presentation/absence_screen.dart` **(`widgets/absence_header_actions.dart`: a small dialog with the first / last day instead of the whole form in edit mode, since only the dates may change after recording; End asks a reason with two presets.)**
- [X] T060 [US6] Same-doctor overlap: the form offers to join a new absence into an overlapping one, and `AffectedFinder` never lists a booking twice, in `lib/features/doctor_day/presentation/manager/absence_form_cubit.dart` **(`AbsenceFormCubit.joinable`: whole days, same branches, starting on or after the open absence's first day and at most a day after its last. The server never lets the first day move earlier, so an earlier start is recorded separately.)**
- [X] T061 [US6] Substitute's own absence: covered bookings appear on it (`coalesce(covered_for, doctor_id)`), verified by the affected-cases "covered booking" case. No code if T016 is correct; add a test case only if it fails. **(The case passes in `affected_finder_test.dart`; no code.)**

**Checkpoint**: Q6 and Q9 pass.

---

## Phase 7: User Story 4 — Late arrival or leaving early (P2)

**Goal**: record late or leaving early on any day, with the right outcome per booking policy.

**Independent test**: quickstart Q7.

- [X] T062 [P] [US4] Case-file test for `specs/011-doctor-absence/contracts/late-cases.json` through `LatePlanner` in `test/features/doctor_day/late_planner_test.dart` **(4/4; a new `LatePlanner.shiftChange` runs the cases; the old `LatePlanner.plan` stays for "Coming late" today.)**
- [X] T063 [US4] Extend `LatePlanner` per contracts/domain-contract.md, in `lib/features/doctor_day/domain/rules/late_planner.dart`:
  - fixed time: push, with overflow listed;
  - period or booking order: `starts_later` calls;
  - leaving early: fixed time lists bookings after the end; period / booking order cut capacity and list the last numbers first.
  **(`shiftChange` (pure, case file) and `forRows` (a day's bookings, planned from each one's time before a push, read from its call item's `was_starts_min`, so planning again gives the same list). Capacity: `maxPerPeriod` when given, else the period's highest number, cut in proportion to the time left.)**
- [X] T064 [US4] Late / Leaves-early form for any day (today or future, no past), writing `start_min` / `ends_min` on the day row. Combines with closed and limited. Audit `doctor_shift_changed`. Files: `lib/features/doctor_day/presentation/shift_change_sheet.dart` and the cubit `lib/features/doctor_day/presentation/manager/shift_change_cubit.dart`. **(Opened by "Late / leaves early…" in "Dr X today" (needs `doctors.absence`; it replaces "Coming late" there, which stays for members without it). The day, a new start and/or end inside the doctor's hours that day. The day row keeps its status (closed, limited) and gets `start_min` / `ends_min`.)**
- [X] T065 [US4] Bookings listed by leaving early or overflow go to the same decision list (the absence screen in "shift change" mode, keyed by the day row), and `starts_later` call items are created per patient, in `lib/features/doctor_day/data/local_absence_datasource.dart` and `lib/features/call_items/data/local_call_items_datasource.dart` **(Decisions need a `doctor_absences` parent (FK), so a shift change writes a `doctor_absences` row of kind `shift` (M8), one per doctor, branch and day with a deterministic id: "keyed by the day row". `LocalShiftChangeDatasource.save` (new file) writes the day row, the record, the pushes (normal reschedule, latest first) with a `later` call each, the `starts_later` calls, audit and history in one transaction. The absence screen opens on the record: its rows are the listed bookings, with the usual choices and call list. Test: `shift_change_datasource_test.dart`.)**
- [X] T066 [US4] Desk card shows "Dr Hany arrives 7:00 pm" / "Leaves 9:00 pm" for any day; the period's shown hours change ("from 7 pm") in booking. Files: `lib/features/doctor_day/presentation/widgets/day_status_look.dart` and the booking period labels. **("Arrives 7:00 pm" from `start_min`; "Leaves …" also beside closed / limited; the Today tab's "from …" uses the new start. Booking already offers the cut period through `DayStatusRules.openPeriods` (T008).)**
- [X] T067 [US4] Write migration `supabase/migrations/20261129100700_shift_change_audit.sql` (M8): audit action `doctor_shift_changed` and events. Record it in `docs/SUPABASE.md`. **(Applied on dev. Also `doctor_absences.kind` (`absence | shift`), whitelisted in `merge_row` and immutable in `_doctor_absence_guard`; synced (`powersync/sync-config.yaml`, `schema.dart`).)**

**Checkpoint**: Q7 passes.

---

## Phase 8: User Story 5 — An absence on the day, with patients here (P2)

**Goal**: the hard case at the desk works safely.

**Independent test**: quickstart Q8.

- [X] T068 [US5] Write migration `supabase/migrations/20261129100800_arrivals_absent_guard.sql` (M9): `_arrivals_stopped` also refuses a new arrival or ticket for a doctor absent at that time (inside the window), but not a ticket that already exists. Mirror it in `DayStatusRules.canAddArrival` (T008). Record it in `docs/SUPABASE.md`. **(Applied on dev after a rolled-back check. The app: `canAddArrival(nowMin:)` and the queue's arrival check, which says "Dr X is away …" (`DoctorAwayFailure`). Urgent visits still pass, as the triggers skip them before the check.)**
- [X] T069 [US5] A substitute for a waiting patient moves the ticket by `covered_for` (the ticket keeps arrival time and is placed by the substitute's queue rule) instead of `moveTicketToDoctor`'s plain doctor change, in `lib/features/doctor_day/data/local_absence_datasource.dart`. Keep "Undo last step" working: write the `queue_moves` step through `lib/core/db/queue_step_log.dart`. **(In `local_absence_decisions_datasource.dart` (where "Substitute" is written since US2): the ticket keeps `due_key` and number and gets `covered_for`; one `doctor_changed` step is written, read before the booking changes. `QueueStepLog` now snapshots and restores `covered_for_doctor_id` on the ticket and the booking, so "Undo last step" clears the cover too. Test in `absence_today_test.dart`.)**
- [X] T070 [US5] Paid amount on every affected row (not only after Apply), with the existing money steps ("keep as credit" / refund through slice 005 and `money_tasks`) offered after a New time / Cancel decision for a paid patient, in `lib/features/doctor_day/presentation/widgets/patient_money_steps.dart` and the absence screen **(The paid amount was already on every row (US1). New `widgets/absence_money_step.dart`: a row decided New time, Cancel or Send home with money paid shows "What about his money?": Keep as credit / Give money back through `SettleMoneyUsecase` (slice 005 refund, credit and void, ids from the decision so a second press moves nothing). The "Ask a manager" path of the old sheet is not wired here: a member without the money permission gets the refusal.)**
- [X] T071 [US5] Widget test: an absence from now with 2 waiting patients (1 paid) and 4 booked — here now first, the room patient is not listed, and "Next in" is hidden for the absent doctor. File: `test/features/doctor_day/absence_today_test.dart`. **(On a real local database plus the row widget: the list order and paid amount, `canTakeNext` / `canAddArrival` false and the queue refusing the arrival, the substitute step and its undo, the money button.)**

**Checkpoint**: Q8 passes.

---

## Phase 9: Polish & cross-cutting

- [X] T072 [P] Room screen: "You are marked away" inside a part-day window (not only whole days) in `lib/features/room/presentation/room_page.dart` **(Already true since T008: `RoomView.away` comes from `canTakeNext` with the clinic minute. A case was added to `test/features/room/domain/room_view_test.dart`; no code change.)**
- [X] T073 [P] Add the absence screen, form and call list to the settings search / app search where relevant, and the absence screen entry to the doctor's profile in `lib/features/doctors/presentation/` **(The profile's Details tab shows "Away…", "Late / leaves early…" and the doctor's absences ahead (`widgets/doctor_absence_section.dart`). The settings search has no doctors page, so only the Roles entry gained "doctor absence" words (the "Record doctor absence" permission); there is no app-wide search of screens to add the absence screen to.)**
- [X] T074 [P] Update `docs/flows.md` §11–12 (absence and lateness) and remove the fixed Known gaps (#9 undo of booked patients; the multi-day call source) **(#9 is marked fixed for absences recorded with "Away…"; the quick sheet of "Dr X today" keeps the gap. The multi-day call source was not listed in flows.md; it is noted under #9.)**
- [X] T075 [P] Constitution PATCH amendment in its own commit: Principle XIII "The component gallery is a running screen in debug builds" → "available in all builds; sample-data tools only in debug builds". Bump to 1.3.1 in `.specify/memory/constitution.md`. **(Own commit; `docs/DESIGN_SYSTEM.md` updated with it.)**
- [X] T076 Run all checks: **(2026-11-19: `flutter analyze lib test` 275 issues (base 278, none new); UI rules OK; no stubs; male Arabic check OK; tests of doctor_day, call_items, desk, doctors, booking, queue, room, core, settings and patients: 1237 passed, 3 failed, all goldens (fonts). `get_advisors` security and performance after M9: nothing new from this slice (M8 adds a column and a check, M9 patches a function already revoked from `anon` and `authenticated`); the older findings (security-definer functions callable by `authenticated`, unindexed foreign keys, unused indexes) are left as they were.)**
  - `flutter analyze lib test` (no new issues);
  - `dart run tool/check_ui_rules.dart`;
  - `bash tool/check_no_stubs.sh`;
  - `python3 tool/make_male_arabic.py --check`;
  - `flutter test test/features/doctor_day test/features/call_items test/features/desk test/features/doctors test/features/booking test/features/queue`;
  - `get_advisors` on dev after the last migration.
- [X] T077 Walk quickstart Q1–Q9 in Arabic and English, at desktop and tablet widths. Hand the owner the deploy list: `powersync/sync-config.yaml`, then roles check, then WhatsApp number (supabase-steps.md "Owner's manual steps").
  **(No screen in this environment, so Q1–Q9 were checked by tests on a real local database: Q1/Q2 `local_absence_datasource_test.dart`; Q3/Q4 `absence_decisions_datasource_test.dart`, `decision_plan_test.dart`, `substitute_fit_test.dart`; Q5 `absence_calls_datasource_test.dart`, `call_group_tile_test.dart`, `call_grouping_test.dart`; Q6 and Q9 `absence_offline_test.dart` (two local databases); Q7 `shift_change_datasource_test.dart`, `late_planner_test.dart`; Q8 `absence_today_test.dart`. Still for a person, in Arabic and English, desktop and tablet: every new screen's look (absence form and its join question, the absence screen's Change dates / End absence, the late / leaves-early sheet, the money button, the profile section, "Dr X today"), two real PCs over PowerSync after the sync config is deployed, the server refusals on upload (a `shift` record, a covered ticket's undo), and the WhatsApp link. Deploy list for the owner: `powersync/sync-config.yaml` (now also `doctor_absences.kind`), then Settings › Roles, then the WhatsApp number.)**

---

## Dependencies & execution order

- **Setup (T001–T003)** → **Foundational (T004–T009)** → stories.
- **Story order:**
  - **US1 → US2 → US3:** US2 needs US1's list; US3 needs US2's decisions.
  - **US6:** after US3; it needs decisions and call items.
  - **US4:** after US2; it reuses the decision list. Can run in parallel with US3 and US6 if staffed.
  - **US5:** after US2.
- **Polish:** after all stories.

**Within a story**: tests and pure rules [P] first, then migration → schema/sync → model → datasource → use cases →
cubit → UI → docs.

## Parallel examples

- **US1:** T010, T011, T012, T013, T014 and T015 together. Then T016 → T017 → T018.
- **US2:** T029, T030, T031, T035, T036 and T037 together, while T032 and T033 (migrations) are applied.
- **US3:** T045, T046 and T050 together, then T047 → T048 → T049 → T051 → T052.
- **US4 vs US3:** T062 and T063 can run while US3's UI is built.

## Implementation strategy

1. **MVP = US1** (T001–T028). Reception can record any absence, the booking refuses it with "next working day", and
   every PC sees the list.
   - The old "Dr X today" Apply flow stays available meanwhile, so the clinic is never without a way to act.
2. **US2 + US3** complete the spec's "done when": a choice for every patient, then the calls.
   - Retire the old Apply path in `doctor_today_sheet.dart` once T038–T042 pass.
3. **US6 → US4 → US5**, each demoed in the running app before the next.
4. **Each story ends** with:
   - checks green;
   - a commit;
   - a push to the dev branch;
   - main only when the owner asks.
