# Implementation Plan: Doctor Absence

**Branch**: `claude/magical-bohr-1puzrr` (spec dir `011-doctor-absence`) | **Date**: 2026-11-19 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/011-doctor-absence/spec.md`, plus the planning brief: "plan well to that spec
to start its execution according to our needs, based on the last version of the code we have, and fulfil different
poly-clinic needs in Egypt".

## Summary

Slice 011 is **not a green field**. During the beta rounds of 2026-11-18/19 a first version of doctor absence was built
under other names: a per-day, per-branch override (`doctor_day_status`), a "Dr X today" sheet that plans and applies a
choice per patient, a synced call list (`call_items` + `reminder_calls`), money steps for patients who already paid
(`money_tasks`, approval kind `collect`), lateness for today, the "when closed" clinic rule, and the booking / queue /
room guards. [research.md](research.md) §0 holds the requirement-by-requirement gap map (FR-001…FR-037: 6 done,
24 partial, 7 missing).

This plan **keeps what works and closes the gaps**. It does not rebuild the feature on the spec's entity names. The
changes, in story order:

- **US1 · Record any absence and keep the list.** Absences can start on a future day, cover part of a day (a period or
  a from–to time), and are grouped under one `doctor_absences` record with reason, note, branches and an optional
  default substitute. The day rows stay as they are, as the booking guard. The affected list is a **live query that
  every PC sees**, not sheet state.
- **US2 · Decide per patient, saved and reversible.** Each choice is an `absence_decisions` row. **Substitute now
  means "covers in place"**: the booking keeps its date, time, period and number, `doctor_id` becomes the substitute,
  and `covered_for_doctor_id` keeps the absent doctor, so screens show "Dr Mona (for Dr Hany)". The substitute list
  only shows doctors who offer the booked service. Any choice can be undone until the patient is told.
- **US3 · One call per patient.** Call items are grouped per patient per absence, and gain "Wrong number" (which flags
  the phone), "Not needed — absence ended", the new price, a script line, and a prepared WhatsApp message. "Do now"
  shows one summary line per absence.
- **US4 · Late or leaving early, any day.** Lateness and leaving early can be recorded ahead. A late period or
  booking-order doctor gets "starts at 7 pm" call items. Leaving early lists the bookings after the new end, or beyond
  the shortened capacity, last numbers first.
- **US5 · Here now.** Mostly built. Close the gap where an absent doctor's booked patient can still be marked arrived.
- **US6 · Later bookings, shorten, end.** A booking that syncs in later joins the list and raises "Do now" on every PC.
  An absence can be shortened or ended in one step for all its days and branches.

**Poly-clinic needs** (Egyptian multi-specialty and multi-branch clinics) drive several choices:

- substitutes are filtered by the service and department;
- each branch's reception decides and calls only its own rows (owner sees all);
- prices follow the substitute (FR-016) with old and new shown before deciding;
- absences can span branches;
- the new "Record doctor absence" permission lets an owner give it to a head receptionist only.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50 (stable); SQL (Postgres 17 on Supabase)

**Primary Dependencies**: flutter_bloc, get_it, dartz, equatable, go_router, easy_localization, powersync,
supabase_flutter, url_launcher (already used for `tel:`; reused for the WhatsApp link). No new package.

**Storage**: PowerSync local SQLite on each device; Supabase Postgres as the authority (RLS + `merge_row`).

**Testing**: flutter_test, bloc_test, mocktail; shared JSON case files for Dart and SQL rules; pgTAP for permission and
branch-scope checks.

**Target Platform**: Windows desktop first. macOS, Android tablet and iOS are built from the same code.

**Project Type**: offline-first desktop/tablet app with a Postgres backend.

**Performance Goals**:
- Every desk and sheet tap is answered from local SQLite in under 100 ms.
- The affected list of a 30-day absence with 300 bookings builds in under 300 ms on a pilot PC.
- A booking that syncs in later appears on the list within 1 minute (SC-004).

**Constraints**:
- Fully offline for recording, deciding and calling (FR-029).
- Never move, cancel or reassign a booking by itself (FR-011).
- Money is append-only (no money row written by the absence flow itself).
- Server checks the permission and branch scope again.

**Scale/Scope**:
- 2 pilot clinics; up to 10 branches, 60 doctors, 1,000 bookings per day per clinic.
- About 6 changed screens and sheets, 3 new tables, 4 altered tables, about 9 migrations.

## Constitution Check

*GATE: passes before Phase 0. Re-checked after Phase 1 design (below the table).*

| Principle | Result | How |
|---|---|---|
| I. Runnable vertical slices | PASS | Six stories, each ending in the running app (Doctors › Dr X › Away…, the absence screen, the desk, the call list). Tasks will be grouped by story. |
| II. Offline-first | PASS | All new tables sync through PowerSync and are written locally. The affected list and "Do now" are live local queries. Deterministic ids make two offline PCs write the same decision row (R4). The offline test is quickstart scenario Q6. |
| III. Money is append-only | PASS | The flow never writes money. A paid patient's refund, credit or difference goes through the existing slice-005 use cases and `money_tasks`/approvals (already built). |
| IV. Database is the authority | PASS | New permission `doctors.absence` checked in `merge_row`. Branch scope checked server-side for `absence_decisions` and `call_items`. Range rules (no past start, to ≥ from) are CHECK constraints plus a guard. `docs/SUPABASE.md` is updated with each migration. |
| V. Nothing is lost | PASS | Absence set, change, end; every decision and its reversal; every call outcome: an `audit_log` row where sensitive, plus an `events` row (FR-037). Decisions are insert-only with `reverses_id`. |
| VI. Reception UX contract | PASS | Each decision in ≤ 2 taps (SC-003). "Same for all" for a selection or a day. "Do now" says the next step. Plain words from the glossary. |
| VII. Arabic and English | PASS | All strings through `tool/add_strings.py` (ar-EG, ar-EG-male, ar-SA, ar, en). Scripts and WhatsApp text are templated per language. |
| VIII. Clean architecture | PASS with care | The feature stays in `lib/features/doctor_day` and `lib/features/call_items`. `doctor_today_sheet.dart` is split (it is over the 300-line limit today; see Complexity Tracking). |
| IX. Generic core | PASS | No specialty-specific code. Substitute fit uses `doctor_services` and `department_id`, which are generic. |
| X. Tests | PASS | Shared case files: `contracts/affected-cases.json`, `contracts/substitute-cases.json`, `contracts/late-cases.json`. Cubit and repository tests per story; offline two-PC test; pgTAP for permission and branch scope. |
| XI. Scope discipline | PASS | Out of scope stays out: automatic messages, HR leave, recurring absences, branch holidays, reports. New ideas go to `docs/backlog.md`. |
| XII. Phase 2 guard rails | PASS | The WhatsApp message is opened by a person on the clinic's own WhatsApp. Nothing is sent automatically. |
| XIII. Premium design | PASS | Only `App*` widgets and tokens. The new "for Dr X" label is one shared widget used on every surface. |

**Post-design re-check (after Phase 1)**: still PASS. Two notes are recorded in Complexity Tracking:

- the existing over-long sheet file;
- the design gallery now ships in release builds at the owner's request, which differs from Principle XIII's "debug
  builds" wording and needs a constitution amendment.

## Project Structure

### Documentation (this feature)

```text
specs/011-doctor-absence/
├── spec.md              # the spec (2026-11-18)
├── plan.md              # this file
├── research.md          # Phase 0: gap map (§0) and decisions R1–R16
├── data-model.md        # Phase 1: tables, columns, states, local mirrors
├── quickstart.md        # Phase 1: runnable validation scenarios Q1–Q9
├── supabase-steps.md    # migrations in order, sync-config, owner's dashboard steps
├── contracts/
│   ├── server-contract.md      # merge_row rules, guards, RPCs, permission and scope checks
│   ├── domain-contract.md      # Dart rules: AffectedFinder, SubstituteFit, DecisionApplier, CallGrouping
│   ├── ui-contract.md          # screens, states, taps, keys, strings
│   ├── affected-cases.json     # which bookings an absence covers (all 5 booking policies)
│   ├── substitute-cases.json   # who can cover a booking
│   └── late-cases.json         # late / leaves-early outcomes per policy
└── tasks.md             # Phase 2 (/speckit-tasks, not created here)
```

### Source Code (repository root)

```text
lib/features/doctor_day/
├── domain/
│   ├── entities/        absence_entity.dart (new), absence_decision.dart (new), absence_plan.dart (kept)
│   ├── rules/           affected_finder.dart (new), substitute_fit.dart (new), absence_planner.dart, late_planner.dart
│   └── usecases/        doctor_day_usecases.dart (+ RecordAbsence, ChangeAbsence, EndAbsence, Decide, UndoDecision,
│                        WatchAbsence, WatchAffected)
├── data/                local_doctor_day_datasource.dart (split: local_absence_datasource.dart new),
│                        models/absence_model.dart, absence_decision_model.dart
└── presentation/
    ├── absence_form_sheet.dart (new: one day, several days, part of a day; branches; reason; default substitute)
    ├── absence_screen.dart (new: list grouped by day, select, decide, "Same for all", call list button)
    ├── doctor_today_sheet.dart (slimmed: today actions open the new form or screen)
    └── widgets/covered_for_label.dart (new, shared: "Dr Mona (for Dr Hany)")
lib/features/call_items/   per-patient grouping, wrong number, not needed, script line, WhatsApp, price
lib/features/desk/         Do now summary per absence; desk card "Away · reason"; covered-for label
lib/features/booking/      "Dr X is away on Tuesday — next working day Thursday"; part-day windows
lib/features/queue/, room/ covered-for label; arrivals refused for an absent doctor
lib/core/auth/             Permission.doctorsAbsence
supabase/migrations/       20261129* (see supabase-steps.md)
powersync/sync-config.yaml doctor_absences, absence_decisions; new columns
test/features/doctor_day/, test/features/call_items/, supabase/tests/
```

**Structure Decision**: extend the two existing features (`doctor_day`, `call_items`) and touch `desk`, `booking`,
`queue` and `room` only where they display or guard. No new feature folder: absence already lives in `doctor_day`, and
moving it would churn working code for no user gain.

## Phasing for implementation (one story at a time, app running after each)

| Order | Story | Main gaps closed (FR) | Server steps |
|---|---|---|---|
| 1 | US1 Record and list | 001, 002, 004, 005, 006, 007, 008, 009, 010, 034 | M1 absences + permission, M2 day-row window + absence_id, M3 guard update |
| 2 | US2 Decide | 012, 013, 014, 016, 017, 020 | M4 absence_decisions, M5 covered_for on appointments/tickets + merge_row |
| 3 | US3 Call list | 023, 024, 025, 027, 028, 037 | M6 call_items: contact grouping, outcomes, price, scope |
| 4 | US6 Later bookings, shorten, end | 030, 031, 032 | M7 end/shorten RPC helpers (optional, see R11) |
| 5 | US4 Late / leaves early | 003, 021, 022 | M8 start_min / ends_min on day row |
| 6 | US5 Here now | 015, 019, 035 + arrival guard fix | M9 arrivals guard for `absent` |

US6 moves ahead of US4 because "no patient is forgotten" (offline later bookings) is the spec's first promise, and it
reuses US1–US3 directly.

## Complexity Tracking

| Exception | Why needed | Simpler alternative rejected because |
|---|---|---|
| Two records for one absence (`doctor_absences` parent + per-day `doctor_day_status` rows) | The day rows are the proven offline-merge unit and the booking guard's input (one row per branch/doctor/date with a deterministic id). The spec needs a range, a default substitute and one state. | Replacing day rows with ranges would rewrite the booking guard, `blocked_since`, the when-closed rule and the room/queue guards that already work. A range-only check in SQL is also harder to merge offline. |
| `doctor_today_sheet.dart` is over 300 lines today | Built in the beta rounds. | This slice splits it (form sheet, absence screen, today actions) as part of US1; it is not a new exception. |
| Design gallery in release builds | Owner request on 2026-11-19 (Speech test needed on clinic PCs). Sample-data buttons remain debug-only. | Principle XIII says "debug builds"; needs a PATCH-level constitution amendment in its own commit (tracked in tasks.md as a docs task). |
