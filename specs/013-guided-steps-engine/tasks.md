---
description: "Tasks for 013 Guided Steps Engine"
---

# Tasks: Guided Steps Engine

**Input**: `specs/013-guided-steps-engine/` (plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md)

**Tests**: The owner asked for few tests. There are four Dart test files and one pgTAP file:

- the engine, `T010`;
- the loader, `T009`;
- Do now parity, `T040`;
- the benchmark, `T071`;
- pgTAP, `T072`.

**Organization**: Tasks are grouped by user story. Every story ends with the desk showing it in Arabic and in English.

**Conventions for every task**:

- Strings go through `python3 tool/add_strings.py lib/core/strings/guide_strings.dart GuideStrings rows.json` (keys
  `guide.*`). After adding them, run `python3 tool/make_male_arabic.py --adopt` and then `--check`.
- Server functions use `security definer`, set an empty `search_path`, and are revoked from public and anon.
- Live functions are patched at exact anchors: the patch raises when an anchor is not found exactly once, and skips
  when it is already applied.
- Use cases return `Either<Failure, T>` and are registered in `lib/core/utils/services_locator.dart`.
- No new package. Files stay under 400 lines.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no open dependency).
- **[Story]**: US1–US7 from spec.md.

---

## Phase 1: Setup

- [X] T001 Add column constants in `lib/core/db/cols/`, then add the same columns to `lib/core/db/schema.dart`:
  - create `guide_marks_cols.dart` (`GuideMarksCols`) with the columns `id, org_id, branch_id, flow, step,
    subject_kind, subject_id, state, reason, created_by, updated_by, created_at, updated_at, server_received_at,
    deleted_at, device_id`;
  - add `helpMode`, `helpDays` and `helpLastDay` to `members_cols.dart`;
  - add `Tables.guideMarks` to `lib/core/db/tables.dart`.
- [X] T002 [P] Create the folders `lib/features/guide/{domain/registry,data,presentation/{manager,widgets,settings}}`
  and the asset `assets/guide/flows.json` with `{"version": 1, "flows": []}`. Register `assets/guide/` in
  `pubspec.yaml`.
- [X] T003 [P] Create `lib/core/strings/guide_strings.dart` (class `GuideStrings`) with the first batch: the panel
  header "Next steps", "{done} of {n}", "Skip", "+{n} more", "Nothing to do now", "Card closed: {reason}", "Only a {}
  can do this" and "Ask {}". Use `add_strings.py` with all five variants.

---

## Phase 2: Foundational (blocks every story)

- [X] T004 Write migration `supabase/migrations/20261201100000_guide_marks.sql` (G1, contracts/server-contract.md):
  - `create table public.guide_marks`:
    - `id uuid primary key`;
    - `org_id uuid not null references organizations`;
    - `branch_id uuid not null`, with FK `(branch_id, org_id)` to branches;
    - `flow text not null check (flow ~ '^[a-z_]{2,40}$')` and `step` the same;
    - `subject_kind text not null check (subject_kind in ('ticket','appointment','visit','cash_day','absence','member_day','practice'))`;
    - `subject_id text not null`;
    - `state text not null check (state in ('done','skipped'))`;
    - `reason text check (char_length(reason) <= 200)`;
    - the standard audit columns and `deleted_at`;
    - an index on `(org_id, subject_id)`.
  - RLS: select only for `org_id in (select my_org_ids())`.
  - `_guide_required_steps() returns text[]` (immutable), holding the required steps from contracts/flow-definition.md:
    `patient_arrived.collect_fee`, `patient_left.collect_rest`, `doctor_absent.decide_each`,
    `doctor_absent.call_each`, `day_start.open_day`, `day_start.count_open`, `day_end.count_close` and
    `day_end.close_day`. Revoke it from public, anon and authenticated.
  - Patch `merge_row` by anchors so that:
    - `guide_marks` is whitelisted with the columns in contracts/server-contract.md;
    - the writer is an active member whose branches include `branch_id` (`not_permitted` otherwise);
    - `state = 'skipped'` on a required step returns `invalid_value`.
- [X] T005 Write migration `supabase/migrations/20261201100100_help_and_guide_rules.sql` (G2):
  - add to `members`:
    - `help_mode text check (help_mode in ('on','off'))`;
    - `help_days smallint not null default 0 check (help_days between 0 and 999)`;
    - `help_last_day date`.
  - Add `set_my_help(p_mode text)`. It works on every active member row of `auth.uid()`, like `set_my_language`, and
    raises `invalid_input` or `not_allowed`.
  - Add `note_help_day(p_day date) returns smallint`. It adds one when `help_last_day is distinct from p_day`, and
    returns `invalid_input` when `p_day` is more than one day from the clinic's date.
  - Patch `set_clinic_rules` by anchors so it accepts the key `guide`, merged key by key, with these checks:

    | Key | Check |
    |---|---|
    | `long_wait_min` | 5–240 |
    | `close_warn_min` | 0–180 |
    | `offline_warn_h` | 1–48 |
    | `doctor_late_min` | 5–120 |
    | `close_at` | `^([01][0-9]|2[0-3]):[0-5][0-9]$` or null |
    | `off_flows`, `off_steps` | text arrays; `off_steps` has none of `_guide_required_steps()` |

    Any failed check returns `invalid_input`.
  - Grant both RPCs to authenticated.
- [X] T006 Update `powersync/sync-config.yaml`: add a `guide_marks` stream with every column (`WHERE org_id IN
  my_org`), and add `help_mode, help_days, help_last_day` to the `members` query. Record G1 and G2 in
  `docs/SUPABASE.md` under "Slice 013".
- [X] T007 Create the domain types:
  - `lib/features/guide/domain/flow_def.dart`:
    - `FlowDef` (key, trigger, subjectKind, titleKey, urgency, canTurnOff, steps);
    - `StepDef` (key, textKey, hintKey, condition, action, needs, alt, required, appliesWhen, urgency);
    - `FlowDefs.parse(String json)`. It validates: unknown keys; conditions, actions, triggers and applies-when not
      found in their registries; a required step with a `manual` condition; duplicate step keys. On any of these it
      returns `Left(ValidationFailure)`.
  - `lib/features/guide/domain/guide_card.dart`:
    - `GuideCard` (id `flow:subject`, flow, titleKey, titleArgs, branchId, steps, urgency, since, `progress`);
    - `GuideStep` (key, textKey, args, hintKey, action, actionArgs, state);
    - `enum GuideStepState { todo, done, skipped, askRole, hidden }`, with the role name kept for `askRole`.
- [X] T008 Create the registries, moving the logic that exists today:
  - `lib/features/guide/domain/guide_facts.dart` (`GuideFacts`). It holds:
    - `DeskSnapshot`, the booking settings resolver `settingsOf(doctorId)` and `workModeOf`;
    - `TodayData`;
    - absence summaries;
    - the cash day state for this PC;
    - `SyncStatusEntity`;
    - `LicenceState`;
    - `PracticeCounts` with their start values;
    - `GuideSettings`;
    - marks by id;
    - `now`.
  - `registry/triggers.dart`: the trigger keys in contracts/flow-definition.md. Each returns its subjects as
    `(id, branchId, titleArgs, since)`.
  - `registry/conditions.dart`: every condition key in the contract. The bodies of `doNow()` in
    `lib/features/desk/domain/do_now.dart` move here as `attention_cleared:<kind>`, and the fixed steps of
    `lib/features/desk/guided/guided_flows.dart` become conditions.
  - `registry/applies_when.dart`: the seven keys. They read the doctor's resolved settings (research P3).
  - `registry/actions.dart`: `enum GuideAction` with every key in the contract, which includes every `DoNowAction`.
- [X] T009 [P] Write `test/features/guide/flow_def_loader_test.dart`:
  - the shipped `assets/guide/flows.json` loads;
  - every text and hint key has an English string;
  - a broken file (unknown condition, required plus manual, duplicate step) is refused.
- [X] T010 Write `lib/features/guide/domain/guide_engine.dart`, a pure function `GuideEngine.build(defs, facts,
  access, now) → List<GuideCard>`:
  - it evaluates step states in the order of data-model.md, "State of a step";
  - it closes a card when every shown step is done or skipped;
  - it keeps closed-by-cause notes for 10 minutes;
  - it orders by urgency, then by `since`;
  - it caps at 30, with a count of the rest;
  - it groups `long_wait` per doctor.

  `GuideAccess` holds the member's permissions, the member's branches, and which permissions are held by others on
  duty today (from today's sign-ins). Write `test/features/guide/guide_engine_test.dart` with one case per polyclinic
  situation P1–P12 in research §2, and the clinic kinds solo, dental, sessions, with_cashier and charity (SC-008).
- [X] T011 Create `lib/features/guide/data/guide_marks_datasource.dart`:
  - `watchMarks(today)`;
  - `mark(flow, step, subjectKind, subjectId, branchId, state, reason)`, which writes through the local table so it
    uploads by `merge_row`, with the id = uuid v5 of `org|guide_mark|flow|step|subject`;
  - `unmark(id)`, a soft delete.

  Then create `lib/features/guide/data/guide_facts_source.dart`. It joins the existing streams: the desk snapshot of
  `local_desk_datasource.dart`, the today data, the absences, the cash day, the sync status, the licence, the practice
  counts, the guide settings and the marks. It debounces to 150 ms and adds no new SQL besides the marks.
- [X] T012 Create `lib/features/guide/domain/guide_settings.dart` (`GuideSettings.fromJson` with the defaults in
  research R10) and the repo:
  - `lib/features/guide/domain/guide_repo.dart`, with watchCards, mark, unmark, watchHelp, setHelp, noteHelpDay and
    saveSettings;
  - `lib/features/guide/data/guide_repo_impl.dart`;
  - `lib/features/guide/domain/guide_usecases.dart`, with `WatchNextStepsUsecase`, `MarkStepUsecase`,
    `UnmarkStepUsecase`, `WatchHelpUsecase`, `SetHelpUsecase`, `NoteHelpDayUsecase` and `SaveGuideSettingsUsecase`.

  Register everything in `services_locator.dart`. Saving the settings goes through `ClinicRulesRepo.saveClinicRules`
  (`{"guide": ...}`).
- [X] T013 Apply G1 and G2 on Supabase dev through MCP. Verify them with a block that rolls back. Run `get_advisors`
  for security and performance.

**Checkpoint**: the engine builds cards from facts in tests, and marks sync.

---

## Phase 3: User Story 1 · A patient's visit, step by step (Priority: P1) 🎯 MVP

**Goal**: Cards for "patient arrived" and "patient left", whose buttons open the existing sheets.

**Independent test**: Quickstart Q2–Q5 and Q15.

- [X] T014 [US1] Add the flows `patient_arrived` and `patient_left` to `assets/guide/flows.json`, exactly as in
  contracts/flow-definition.md, "The flows shipped in version 1":
  - `collect_fee` is required, with `applies_when: doctor_fee_on_arrival` and `alt: send_to_cashier`;
  - `book_next` has `applies_when: follow_up_offered`;
  - `record_visit` has `applies_when: reception_records`.
- [X] T015 [US1] Add the US1 strings to `GuideStrings`:
  - card titles: "{name} arrived · Dr {doctor} · No. {n}" and "{name} left Dr {doctor}";
  - steps: "Confirm the phone number", "Complete the profile", "Collect the {amount} fee", "Send to the cashier
    ({amount})", "Collect {amount} from {name}", "Number {n} for Dr {doctor}", "Enter what the doctor wrote", "Collect
    the rest ({amount})", "Book the follow-up (free until {date})", "Book the next visit";
  - one hint line for each step.
- [X] T016 [US1] Create `lib/features/guide/presentation/guide_action_runner.dart`. It maps `GuideAction` to the
  existing handlers that `lib/features/desk/presentation/widgets/do_now_list.dart` and the desk sheets use today
  (collect, checkout, record visit, booking with the follow-up date, open file, open queue). `send_to_cashier` writes a
  mark `patient_arrived.send_to_cashier`, and the cashier's trigger shows "Collect {amount} from {name}" until it is
  paid.
- [X] T017 [US1] Create `lib/features/guide/presentation/manager/next_steps_cubit.dart`, which streams
  `WatchNextStepsUsecase` and handles mark, skip and unmark.
- [X] T018 [US1] Create the widgets, following contracts/ui-contract.md:
  - `presentation/widgets/guide_card_view.dart`: title, progress, and steps, where the next step is shown in full and
    done steps collapse;
  - `presentation/widgets/guide_step_tile.dart`: one primary button, "Skip" on optional steps, "Ask {role}" greyed;
  - `presentation/next_steps_panel.dart`: header, list, cap with "+{n} more", closed-card notes, empty, loading and
    error states, and the keyboard keys F7, ↑/↓, Enter and Ctrl+Enter.
- [X] T019 [US1] In `lib/features/desk/presentation/desk_page.dart`, put `NextStepsPanel` where `ColleaguePanel` is
  today. Keep `DoNowList` alongside it until T041. Wire it in `app_router.dart` the same way the desk cubits are wired.
- [X] T020 [US1] Guard against duplicates (FR-028): when the collect action opens for a ticket whose fee was already
  paid on another PC, the collect sheet shows "Already collected by {name} at {time}" and saves nothing. Use the
  existing balance query in the collect sheet.

**Checkpoint**: the MVP works. A patient walks through arrive and leave with only the cards.

---

## Phase 4: User Story 2 · Start and end of the day (Priority: P1)

**Goal**: Start of day, the shift handover and End of day, with unpaid visits carried over.

**Independent test**: Quickstart Q1, Q6 and Q7.

- [X] T021 [US2] Add the flows `day_start`, `shift_takeover` and `day_end` to `flows.json`, per the contract. The
  required steps are open_day, count_open, count_close and close_day. `balances_follow_up` uses yesterday's unpaid
  visits.
- [X] T022 [US2] Implement the conditions and triggers they need in `registry/conditions.dart` and
  `registry/triggers.dart`:
  - `cash_day_open`, `drawer_counted_open`, `drawer_counted_takeover` (manual), `yesterday_calls_done`,
    `today_confirmed`, `no_patients_waiting`, `all_visits_collected`, `drawer_counted_close`, `cash_day_closed`;
  - the `day_end` trigger at the closing time minus `close_warn_min`. The closing time is `GuideSettings.closeAt`, or
    else the end of the last doctor period in the branch (the `lastEnd` already read in `local_today_datasource.dart`).
- [X] T023 [US2] "Close the day" with patients still waiting (spec US2, scenario 4). The close-day action first shows a
  plain dialog with "Move to tomorrow", "Mark not seen" and "Close anyway". It reuses the existing queue actions and
  the cash-day close sheet in `lib/features/cash/presentation/`, and it never refuses.
- [X] T024 [US2] Add the US2 strings: titles, steps, hints and the dialog texts.

---

## Phase 5: User Story 4 · Something needs attention (Priority: P2)

**Goal**: One list. Every Do now item, plus offline, licence, set-aside changes and doctor late.

**Independent test**: Quickstart Q8, Q10 and Q12, and the parity test.

- [X] T025 [US4] Add one `attention` flow per Do now kind to `flows.json`. There are 17 kinds (`DoNowKind` in
  `lib/features/desk/domain/do_now.dart`). Each keeps the same id `'$kind:$subject'`, the same action and the same
  rank, mapped to urgency per FR-014:
  1. money and clashes;
  2. patients waiting;
  3. calls;
  4. tasks;
  5. information.
- [X] T026 [US4] Add the new attention flows and their conditions:
  - `pc_offline`, from `SyncStatusEntity.lastContactAt` older than `offline_warn_h`;
  - `licence_ending`, for `daysLeft ≤ 7`, shown to members with `licence.manage`;
  - `sync_set_aside`, for open sync issues, with the action `open_sync_issues`;
  - `doctor_late`: the period started more than `doctor_late_min` minutes ago, the doctor is not marked in, and no
    ticket was called. Its action `call_doctor` shows the doctor's phone and "Mark in".
- [X] T027 [US4] Group long waits per doctor into one line, and rank urgent tickets first (P12). Both are in
  `guide_engine.dart`; add their cases to `guide_engine_test.dart`.
- [X] T028 [US4] Add the US4 strings, for the new kinds only. The Do now kinds reuse their existing `DeskStrings` keys
  as text keys.

---

## Phase 6: User Story 3 · Doctor absent, walked through (Priority: P2)

**Goal**: One absence card with progress, using the slice 011 screens.

**Independent test**: Quickstart Q9.

- [X] T029 [US3] Add the flow `doctor_absent` to `flows.json`:
  - trigger `absences_open`;
  - steps `decide_each`† (progress "{done} of {n} decided") and `call_each`† (progress "{done} of {n} called");
  - actions `open_absence` and `open_calls`, which open the existing screens in `lib/features/absence/` (or wherever
    slice 011 placed them; follow the routes used by `DoNowAction.openAbsence` and `openCalls`).
- [X] T030 [US3] Add the conditions `absence_all_decided` and `absence_all_called`, plus their progress counts, from
  the absence summaries already used by Do now. The card replaces the two Do now lines `absence_decide` and
  `absence_calls`; the parity test treats them as merged.
- [X] T031 [US3] Add the US3 strings.

---

## Phase 7: Remove the old panels (closes US1, US2, US3, US4)

- [X] T040 Write `test/features/guide/do_now_parity_test.dart`. For each `DoNowKind`, build a snapshot that triggers it
  and check that `GuideEngine.build` returns an item with the same id and the same action. `absence_*` maps to the
  `doctor_absent` card (SC-004).
- [X] T041 Delete `lib/features/desk/guided/` (the colleague panel, guide cubit, today repo and use cases) and
  `lib/features/desk/presentation/widgets/do_now_list.dart`. Keep only the parts still used elsewhere: if
  `local_today_datasource.dart` feeds the facts, move it to `lib/features/guide/data/`. Remove their registrations and
  router wiring, migrate today's PC-local ticks into `guide_marks` once at start, then delete the old store key.
  `flutter analyze` must be clean.

---

## Phase 8: User Story 5 · "What is this?" and the Help switch (Priority: P2)

**Goal**: Help mode across the daily screens, coverage enforced, and Save that names what is missing.

**Independent test**: Quickstart Q11.

- [ ] T042 [US5] Create `lib/core/help/help_mode.dart`, a `HelpMode` `ValueNotifier<bool>` in `getIt`. Then:
  - `AppTextField` and `AppPageHeader` show their `help` text inline while it is on;
  - `AppButton` gains `help` (a tooltip, and a caption in Help mode) and `disabledReason` (a caption under a disabled
    button, and its tooltip);
  - `GuideStepTile` shows the hint line.
- [ ] T043 [US5] Create `lib/features/guide/data/help_remote.dart`, which calls `set_my_help` and `note_help_day`.
  When offline it keeps the pending value in `device_settings` `help_pending` and sends it later. Then create
  `presentation/manager/help_cubit.dart` and `domain/help_state.dart`:
  - Help is on when `help_mode == 'on'`, or when `help_mode` is null and `help_days < 10`;
  - when `help_days` first reaches 10 with the mode null, show the one-time note (its flag is in `device_settings`);
  - `note_help_day` is called once per sign-in day.
- [ ] T044 [US5] Create `presentation/widgets/help_switch.dart`. Put it in the `NextStepsPanel` header and in My panel
  (`lib/features/my_panel/`). Add the note "Help is now off…" with "Keep it on" and "OK".
- [ ] T045 [US5] Add the rule "daily screens have help" to `tool/check_ui_rules.dart`. On the paths listed in
  contracts/ui-contract.md, every `AppTextField(`, every labelled `AppButton(` and every `AppPageHeader(` must pass
  `help:`, and every primary button with a nullable `onPressed` must pass `disabledReason:`. Report the missing ones.
- [ ] T046 [P] [US5] Fill the help texts reported by T045 for `lib/features/desk/`, `lib/features/queue/` and
  `lib/features/booking/`, with new strings in each feature's own `*Strings` class.
- [ ] T047 [P] [US5] Do the same for `lib/features/patients/` (quick register and file header), `lib/features/visits/`
  and `lib/features/room/`.
- [ ] T048 [P] [US5] Do the same for `lib/features/billing/presentation/` (collect and checkout) and
  `lib/features/cash/presentation/` (open, count and close), with a `disabledReason` on each Save.
- [ ] T049 [US5] Add the US5 strings, plus the `make_male_arabic` adopt and check. `check_ui_rules` must report 0
  missing (SC-005).

---

## Phase 9: User Story 6 · The owner shapes the steps (Priority: P3)

**Goal**: Settings › Guided steps.

**Independent test**: Quickstart Q13.

- [ ] T050 [US6] Create `lib/features/guide/presentation/settings/guided_steps_settings_screen.dart`, following
  contracts/ui-contract.md "Settings › Guided steps":
  - one card per flow, each with its switch (shown only when the flow can be turned off) and switches for its steps;
  - required steps show a lock and "Always on: {reason}";
  - the four numbers plus the optional closing time, each with its range;
  - a preview card built with `GuideEngine` and pretend values;
  - online only, with "Needs the internet. What you changed is kept.";
  - read-only for members without `settings.clinic`.
- [ ] T051 [US6] Add the route `AppRoutes.guidedSteps`, an entry in the Settings home under "Clinic", and a settings
  search entry in `settings_search_index.dart`.
- [ ] T052 [US6] Add the US6 strings: one plain description per flow and the reasons on the locked steps.

---

## Phase 10: User Story 7 · Practice on the engine (Priority: P3)

**Goal**: The slice 012 practice run becomes a flow.

**Independent test**: Quickstart Q14.

- [X] T053 [US7] Add the flow `practice` to `flows.json`:
  - trigger `practice`;
  - steps register, book, check_in, call, visit and collect, then `start_for_real`, which runs
    `PracticeLauncher.startForReal`;
  - the conditions `practice_*` compare `PracticeCounts` with the counts at the start.
- [X] T054 [US7] Delete `lib/features/setup/presentation/practice/practice_hints.dart` and its wrapper in
  `app_router.dart`. While practising, "Next steps" shows only the practice card first. Move the existing
  `SetupStrings.practiceStep*` keys to be the flow's text keys, with no string duplicated.

---

## Phase 11: Polish and cross-cutting

- [X] T070 Update the docs:
  - `docs/glossary.md` (the new terms);
  - `docs/backlog.md` (owner-written flows, per-branch guide settings, operating-system notifications for steps);
  - Master Plan §7.2 with an "As built in slice 013" line.
- [X] T071 Write `test/features/guide/guide_engine_benchmark_test.dart`. It seeds 200 open items over 4 doctors and 2
  branches and checks that `build` takes under 20 ms on average over 50 runs (SC-007).
- [X] T072 Create the pgTAP file `supabase/tests/013_guide.test.sql` with cases 1–7 of contracts/server-contract.md.
  Run the same checks on dev through MCP in a block that rolls back, and record the result in `docs/SUPABASE.md`.
- [ ] T073 Do an accessibility and keyboard pass on "Next steps" and the settings page:
  - semantic labels on each step, including its state;
  - the focus order;
  - Enter, Escape and F7.
- [ ] T074 Final gate:
  - `flutter analyze lib test` is clean;
  - `dart run tool/check_ui_rules.dart` passes;
  - `bash tool/check_no_stubs.sh` passes;
  - `python3 tool/make_male_arabic.py --check` passes;
  - `flutter test test/features/guide test/features/desk` passes.

  Then mark the tasks [X], commit and push to the dev branch.
- [ ] T075 Walk quickstart Q1–Q15 on two PCs. This is the owner's task on real machines. The five-receptionist day
  test (SC-001) is the owner's acceptance.

---

## Dependencies and execution order

- **Phase 1, then Phase 2, then the stories.** Inside Phase 2:
  - T004 and T005 before T013;
  - T007 before T008, then T009 and T010;
  - T011 and T012 after T008.
- **US1 (Phase 3)** is the MVP and creates the panel, which every later story fills.
- **US2 and US4** depend only on Phase 2 and US1's panel. They can run in parallel, since they touch different flows
  and conditions; `flows.json` edits are serialised.
- **US3** depends on US4's attention mapping, because it merges the two absence lines.
- **Phase 7 (T040, T041)** after US1–US4.
- **US5** is independent of US2–US4 apart from the panel header; T046, T047 and T048 run in parallel.
- **US6** after Phase 2 (the settings key) and US1 (the engine preview).
- **US7** after US1.

## Parallel examples

- **Phase 1:** T002 and T003 together.
- **Phase 2:** T009 runs alongside T010 once T008 is done.
- **After US1:** US2 (T021–T024), US4 (T025–T028) and the US5 core (T042–T044) in parallel.
- **US5 fills:** T046, T047 and T048 in parallel, since each covers its own feature folders.

## Implementation strategy

1. Phases 1–2: the engine and the server.
2. US1 is the MVP: visit cards on the desk.
3. US2 and US4: a full day and one list. Then US3, and remove the old panels.
4. US5: Help everywhere (this is what makes SC-001 possible).
5. US6 and US7, then the polish.

## Task counts

| Phase | Tasks |
|---|---|
| Setup | 3 |
| Foundational | 10 |
| US1 | 7 |
| US2 | 4 |
| US4 | 4 |
| US3 | 3 |
| Remove old panels | 2 |
| US5 | 8 |
| US6 | 3 |
| US7 | 2 |
| Polish | 6 |
| **Total** | **52** |
