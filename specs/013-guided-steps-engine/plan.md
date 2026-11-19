# Implementation Plan: Guided Steps Engine

**Branch**: `013-guided-steps-engine` (work on `claude/magical-bohr-1puzrr`) | **Date**: 2026-11-19 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/013-guided-steps-engine/spec.md`, plus the owner's note "plan well to
serve any polyclinic in Egypt".

## Summary

The desk gets one list, **Next steps**, that tells a receptionist the next thing to do and has a button that does it.
It replaces the slice 006 colleague panel and the slice 010 Do now list.

**Flows are data.** A versioned file, `assets/guide/flows.json`, builds each flow from fixed registries of triggers,
conditions and actions. A pure engine evaluates the flows over the live desk snapshot.

**Every situation in research §2 is covered without a new clinic flag.** That section lists the situations of a
polyclinic in Egypt: two shifts, a cashier window, doctors with different fee and work rules, the room assistant, rush
hour, free follow-ups, patients leaving unpaid, late or absent doctors, internet and power cuts, staff turnover,
several branches and walk-ins. The flows cover them by reading each doctor's own settings and each member's
permissions.

**Ticks sync.** Steps that only a person can tick are written as synced `guide_marks`, so the PC across the desk sees
them.

**Help.** A per-member Help switch, which follows the person and turns off by itself after 10 sign-in days, shows the
existing `help` texts inline.

**Coverage is checked.** A UI rule enforces a hint on every field and button of the daily screens, and a reason on
every disabled Save.

**Owner settings.** The owner can turn flows and optional steps off and set four numbers.

**Practice.** The slice 012 practice run moves onto the engine.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50 (Windows first, Android tablet for the room)

**Primary Dependencies**:
- flutter_bloc, get_it, dartz, easy_localization, go_router;
- PowerSync, supabase_flutter.

No new package.

**Storage**:
- local: SQLite through PowerSync, plus the new synced table `guide_marks`;
- server: Postgres (Supabase dev `cusbnavrvygblecvqlcj`), migrations G1 and G2;
- `organizations.settings.guide`;
- `members.help_*`.

**Testing**:
- flutter_test, with the unit tests below as the main ones:
  - engine cases;
  - Do now parity;
  - loader;
  - benchmark;
- pgTAP file `013_guide.test.sql`, run through MCP in a block that rolls back;
- no new golden tests;
- the owner asked for few tests.

**Target Platform**: Windows desktop (reception, cashier), Android tablet (room)

**Project Type**: Offline-first desktop app with a Supabase backend

**Performance Goals**:
- the engine evaluates 200 items in under 20 ms;
- "Next steps" opens in under 300 ms;
- a tick shows on another PC within 10 s of sync, and within 1 s on its own PC.

**Constraints**:
- works fully offline;
- the PC keeps no state that another PC must see;
- money steps cannot be skipped;
- every step text exists in five language variants;
- no new clinic flag where a permission or an existing setting answers the question.

**Scale/Scope**:
- 8 flows, 4 of them with several steps;
- 21 attention kinds;
- about 30 conditions and 25 actions;
- about 120 new strings;
- hint coverage on about 9 daily screen folders.

## Constitution Check

| Principle | Check | Status |
|---|---|---|
| I. Runnable vertical slices | Each user story ends with "Next steps" doing something visible on the desk. Tasks are grouped by story. | Pass |
| II. Offline-first | The engine runs over local live queries. Marks are synced rows that wait in the upload queue. The Help day count is queued. Only the owner's settings page is online, like all clinic rules. | Pass |
| III. Money append-only | The engine writes no money row. Money steps open the existing collect and refund sheets. Required money steps cannot be skipped (on the device and on the server). | Pass |
| IV. Database is the authority | `guide_marks` has RLS, a branch check and a required-step check in `merge_row`. The guide settings are checked in `set_clinic_rules`. Required steps are listed in SQL and in the definition, and a test compares them. | Pass |
| Plain words, Arabic first | All texts go through `add_strings.py` and `make_male_arabic`. Amounts are formatted. The glossary is updated. | Pass |
| Few tests (owner) | One engine test file, one parity test, one loader test, one benchmark and one pgTAP file. | Pass |

Re-check after design: still passing, and nothing goes in Complexity Tracking.

## Project Structure

### Documentation (this feature)

```text
specs/013-guided-steps-engine/
├── spec.md
├── plan.md               # this file
├── research.md           # gap map, polyclinic situations P1–P12, decisions R1–R13
├── data-model.md         # guide_marks, members.help_*, settings.guide, engine types
├── quickstart.md         # Q1–Q15 walks
├── contracts/
│   ├── flow-definition.md   # flows.json shape, registries, v1 flows
│   ├── server-contract.md   # G1, G2, pgTAP
│   └── ui-contract.md       # Next steps, Help, settings page
└── checklists/requirements.md
```

### Source Code (repository root)

```text
assets/guide/flows.json                       # the definition (version 1)

lib/features/guide/
├── domain/
│   ├── flow_def.dart                         # FlowDef, StepDef, loader with validation
│   ├── guide_card.dart                       # GuideCard, GuideStep, step states
│   ├── guide_facts.dart                      # GuideFacts: snapshot + today + absences + cash day + sync + licence + practice
│   ├── guide_engine.dart                     # pure build(defs, facts, settings, access, marks, now)
│   ├── registry/
│   │   ├── triggers.dart                     # trigger key → subjects
│   │   ├── conditions.dart                   # condition key → bool (moves do_now logic here)
│   │   ├── applies_when.dart
│   │   └── actions.dart                      # action key → GuideAction (+ args)
│   ├── guide_settings.dart                   # GuideSettings from organizations.settings.guide
│   ├── help_state.dart
│   ├── guide_repo.dart                       # watchCards, mark, unmark, watchHelp, setHelp, noteHelpDay, saveSettings
│   └── guide_usecases.dart
├── data/
│   ├── guide_facts_source.dart               # joins existing desk / today / absence / cash streams (no new queries
│   │                                         #   except marks and settings)
│   ├── guide_marks_datasource.dart           # guide_marks read/write (merge via upload queue)
│   ├── help_remote.dart                      # set_my_help, note_help_day (queued when offline)
│   └── guide_repo_impl.dart
└── presentation/
    ├── manager/next_steps_cubit.dart
    ├── manager/help_cubit.dart
    ├── next_steps_panel.dart                 # the list (cards + lines, cap 30, keyboard)
    ├── widgets/guide_card_view.dart
    ├── widgets/guide_step_tile.dart
    ├── widgets/help_switch.dart
    ├── guide_action_runner.dart              # GuideAction → existing sheets/routes (reuses do_now_list's handlers)
    └── settings/guided_steps_settings_screen.dart

lib/core/
├── help/help_mode.dart                       # ValueNotifier<bool> in getIt, fed by HelpCubit
├── widgets/app_text_field.dart               # shows `help` inline when HelpMode is on
├── widgets/app_page_header.dart              # same
├── widgets/app_button.dart                   # + help, + disabledReason
├── strings/guide_strings.dart                # guide.* (add_strings.py)
└── db/cols/guide_marks_cols.dart, schema.dart (guide_marks), members_cols (help_*)

lib/features/desk/presentation/desk_page.dart # swap ColleaguePanel + DoNowList → NextStepsPanel
lib/features/desk/guided/                     # DELETED after parity (logic moved to guide/registry)
lib/features/desk/domain/do_now.dart          # kept as the attention conditions' source until moved, then deleted
lib/features/setup/presentation/practice/practice_hints.dart   # DELETED (practice flow)

supabase/migrations/20261201100000_guide_marks.sql            # G1
supabase/migrations/20261201100100_help_and_guide_rules.sql   # G2
supabase/tests/013_guide.test.sql
powersync/sync-config.yaml                    # guide_marks stream; members help_* columns
tool/check_ui_rules.dart                      # help coverage + disabledReason rules for daily screens

test/features/guide/
├── guide_engine_test.dart                    # cases per flow × clinic kind (P1–P12)
├── do_now_parity_test.dart
├── flow_def_loader_test.dart
└── guide_engine_benchmark_test.dart
```

**Structure decision.** The new feature folder `lib/features/guide/` follows the clean architecture of the other
features: domain, data and presentation, use cases returning `Either`, and the service locator. The desk only hosts the
panel. Existing screens stay the actions, and the engine opens them. This follows research R2 and R3.

## Phases (for /speckit-tasks)

The phases are numbered in the order they run. Several of them deliver more than one user story.

1. **Foundation.** This phase covers:
   - G1 and G2;
   - the columns and schema;
   - the definition loader;
   - the registries, with conditions moved from `do_now.dart` and `guided_flows.dart`;
   - the engine;
   - the facts source;
   - the marks datasource;
   - `GuideStrings`;
   - the test for the engine and the loader.
2. **US1 (P1): visit cards.** This phase delivers the `patient_arrived` and `patient_left` flows, the cashier routing
   (P2), the per-doctor `applies_when` (P3, P4, P6) and the NextStepsPanel on the desk. At the end of it, the desk shows
   visit cards.
3. **US2 (P1): day cards.** This phase delivers the `day_start`, `shift_takeover` and `day_end` flows, the carry-over
   of unpaid visits (P7) and the closing time.
4. **US4 (P2), then US3 (P2).**
   - US4 delivers the attention flows for the 17 Do now kinds plus `pc_offline`, `licence_ending`, `sync_set_aside` and
     `doctor_late`. The parity test passes, and then the old colleague panel and Do now widgets are deleted.
   - US3 delivers the `doctor_absent` card with its progress.
5. **US5 (P2): Help.** This phase delivers HelpMode, the inline help in core widgets, `help` and `disabledReason`, the
   member help columns and RPCs, the one-time note, hint coverage on the daily screens, and the UI rule.
6. **US6 (P3): Settings › Guided steps.** This phase delivers the page, the preview and the search entry.
7. **US7 (P3): practice flow.** This phase moves practice onto the engine and deletes `practice_hints.dart`.
8. **Polish.** This phase covers:
   - the benchmark;
   - the pgTAP run through MCP;
   - `get_advisors`;
   - the docs (`SUPABASE.md`, glossary, backlog: owner-written flows, per-branch settings);
   - the quickstart walks;
   - the final gate.

## Complexity Tracking

No constitution violations.
