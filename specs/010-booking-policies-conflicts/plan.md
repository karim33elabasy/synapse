# Implementation Plan: All booking policies and conflicts

**Branch**: `main` (spec dir `010-booking-policies-conflicts`) | **Date**: 2026-11-17 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/010-booking-policies-conflicts/spec.md`, plus the planning brief:
"add the doctor role in the app and the one-screen reception concept, the app is higher level than the assistant
and very easy to use for her, with the Supabase performance and its implementation".

## Summary

Slice 004 booked by fixed time only, with one settings row per doctor. This slice makes booking work the way clinics
in Egypt and the Gulf actually run, and turns the app into the receptionist's **supervisor**:

- **US1–US3:** five booking policies (Fixed time, Mixed, Period, Booking order, Walk-in only), each setting resolved on
  its own across four levels (institution → branch → specialty → doctor).
- **US4:** one reception **desk** that replaces Today. Every job she has is one tap from it, and the app tells her what
  to do next ("Do now") instead of waiting to be asked.
- **US5–US6:** overbooking with permission or approval, and offline double bookings shown as conflicts that are never
  fixed silently.
- **US7:** a **Doctor** role that signs in to a room screen, records services and taps "Ready for next".

The **key choices** (the full reasons are in [research.md](research.md)):

- **R1 · Sparse policy rows, not wide tables.** One `booking_policy_settings` row per (level, scope, key). A missing
  row means "follow the level above". This is what makes "each setting follows on its own" (Clarification 6) cheap.
- **R2 · One resolver, written twice, tested once.** `resolve_booking_policy()` in SQL and `PolicyResolver` in Dart
  both pass `contracts/policy-resolver-cases.json`.
- **R3 · "Apply to lower levels" is one RPC.** `set_booking_policy(p_org, p_scope, p_key, p_value, p_apply_down)`
  writes the value, clears or keeps the chosen lower rows, and audits each change in one transaction.
- **R4 · Bookings remember their rules.** Each appointment stores `booking_mode` and a small `policy_snapshot`, so a
  later policy change never rewrites an existing booking (FR-008).
- **R5 · Periods and numbers live on the appointment.** New `period_id` and `booking_no`; the times check is relaxed for
  period and booking-order bookings.
- **R6 · Numbers are "next unused, never reused".** Max + 1 over every booking in the same doctor, branch, date and
  period, cancelled included. Computed locally so it works offline; duplicates from two offline PCs become conflicts,
  never silent renumbers (`contracts/numbering-cases.json`).
- **R7 · Queue order reuses `DueKey`.** Period = by arrival; booking order = by number, latecomers placed after the
  patient now in the room, with the reason "Arrived late" (`contracts/queue-order-cases.json`).
- **R8 · Conflicts are derived the same way everywhere.** A pure `ConflictDetector` (Dart) and
  `detect_booking_conflicts()` (SQL) give identical deterministic ids from the same data
  (`contracts/conflict-cases.json`). The server materialises them in `booking_conflicts` for alerts, badges and
  history; the PC shows its local result at once, offline too.
- **R9 · Overbooking is a permission plus an approval kind.** `appointments.overbook`, approval kind `overbook`, and
  `is_extra / extra_reason / extra_by / extra_approved_by` on the appointment.
- **R10 · The desk reads only local SQLite.** One `DeskCubit` built from five PowerSync watch queries. No server call
  sits on any desk tap, so every tap is instant online or offline.
- **R11 · "Do now" and "To pay" are derived, not stored.** They are queries over data that already syncs, so they can
  never drift from the truth and need no new tables.
- **R12 · "Next in" and "Out" are guarded and undoable.** The write checks the expected ticket status first
  (compare-and-set), and a 5-second Undo restores the exact previous state.
- **R13 · Doctor = a member linked to a doctor.** `members.doctor_id`, a preset role `doctor`, and a new permission
  `room.use`. `merge_row` limits a doctor to visits of their own `doctor_id`.
- **R14 · "Ready for next" is a tiny `room_signals` row** per doctor, branch and day, so the signal is one upsert that
  every desk sees within seconds.
- **R15 · Way of working is just another policy key.** `work_mode` (`reception_all` / `doctor_records`) resolves
  through the same levels (institution, branch, doctor), so no second settings system.
- **R16 · Supabase stays fast.** Partial composite indexes for every new hot path, RLS via `(select my_org_ids())`,
  one statement-level detection pass per changed day, a nightly pg_cron close, and `get_advisors` clean after each
  migration (see [supabase-steps.md](supabase-steps.md)).

## Technical Context

**Language/Version**: Dart 3.12+ / Flutter 3.44+ (Windows first; the room screen also runs on Android tablets and
laptops); SQL on Postgres 17 (Supabase).

**Primary Dependencies**: flutter_bloc (Cubits), get_it, go_router, dartz, easy_localization, powersync ^2.6.1 with
SQLCipher. No new packages.

**Storage**: Supabase Postgres as the authority; PowerSync local SQLite on each device. Five new or changed synced
tables: `booking_policy_settings`, `booking_conflicts`, `room_signals` (new); `appointments`, `members`, `contacts`
(new columns).

**Testing**: `flutter test` (unit, cubit, widget, golden in Arabic and English); pgTAP under `supabase/tests`; shared
JSON case files read by both Dart and pgTAP; the two-PC offline harness from slice 004 for conflicts.

**Target Platform**: Windows 10/11 desktop for reception; Windows, Android tablet or laptop for the room screen.

**Project Type**: Offline-first desktop app with a Supabase backend.

**Performance Goals**:

- Desk first paint ≤ 300 ms from the local DB with 200 bookings and 80 tickets in the day.
- Any desk tap (Next in, Out, Arrived, Walk-in save) reflects on the same PC in ≤ 100 ms and on other online PCs in
  ≤ 3 s (PowerSync round trip).
- Policy resolution for a whole day of doctors ≤ 5 ms in Dart (resolved once per doctor and cached per day).
- Server conflict detection ≤ 20 ms per changed (doctor, branch, date) at 500 bookings that day; merge_row p95
  unchanged (+≤ 5 ms).

**Constraints**: works fully offline on one PC (FR-048); no automatic change to any booking (FR-040); every change
audited (FR-050); Arabic and English with RTL (FR-049).

**Scale/Scope**: up to 20 branches, 150 doctors and 1,500 bookings a day per institution; 7 user stories, 60 FRs,
14 SCs.

## Constitution Check

*GATE: must pass before Phase 0 research. Re-checked after Phase 1 design.*

| #    | Principle                         | How this plan satisfies it                                                                                                   | Status |
|------|-----------------------------------|------------------------------------------------------------------------------------------------------------------------------|--------|
| I    | Runnable vertical slices          | Each story ships DB → sync → domain → UI and is demoable alone; build order below keeps the app runnable after every step.  | Pass   |
| II   | Offline-first                     | Numbering, overbooking (with on-PC PIN approval), conflict detection, desk, room screen all run on local SQLite.            | Pass   |
| III  | Money append-only                 | "To pay" is derived; fee taking reuses slice 005 invoices and payments unchanged. No money table is edited.                 | Pass   |
| IV   | DB is authority                   | All writes go through `merge_row` and security-definer RPCs; the server re-checks overbook permission and doctor scope.     | Pass   |
| V    | Nothing is lost                   | Conflicts never cancel, move or renumber (FR-040); numbers are never reused; Undo restores exact previous state.            | Pass   |
| VI   | Reception UX contract             | One desk, one tap for Next in, keyboard shortcuts for Walk-in (F2) and Phone booking (F3), "Do now" drives the next action. | Pass   |
| VII  | Arabic and English                | All new strings in both locales; booking numbers use the clinic digit setting; goldens in both directions.                   | Pass   |
| VIII | Feature-first clean architecture  | New `features/desk`, `features/room`, `features/conflicts`; policy logic in `core/region` domain; no UI → data shortcuts.   | Pass   |
| IX   | Generic core, vertical presets    | Policies, way of working and the Doctor role are generic; the dental preset only sets defaults.                              | Pass   |
| X    | Tests                             | Four shared JSON case files run in both Dart and pgTAP; cubit tests for every desk action; two-PC conflict harness.         | Pass   |
| XI   | Scope discipline                  | Steps engine stays in slice 013; clinical notes, prescriptions and charting stay out of the room screen.                    | Pass   |
| XII  | Phase 2 guard rails               | No online booking, no WhatsApp sending; `source` values are kept for later slices only.                                     | Pass   |
| XIII | Premium, consistent design        | Desk and room screen use the existing design tokens and widgets in `core/widgets`; no new visual language.                  | Pass   |
| —    | Header rule "doctors do not sign in" | Doctors sign in, for the room screen and "My day" only. **Justified exception**, see Complexity Tracking; amendment v1.3.0 applied (2026-11-17). | Pass (amended) |

**Re-check after design (Phase 1)**: all rows still pass. The data model adds no editable money table; every new write
path is listed in [contracts/server-contract.md](contracts/server-contract.md) with its permission; the only exception
remains the doctor sign-in, now bounded by `room.use` and the own-doctor check in `merge_row`.

## Decisions taken for the owner

These were not asked in clarification; each has a safe default the owner can change in Settings.

1. **Default policy** for a new institution is Fixed time with the slice 004 defaults (FR-010). Demo clinics are reset,
   not migrated (Clarification 2).
2. **Booking numbers restart per period**, not per day, so the patient's number matches the period they were told.
3. **Cancelled numbers are not reused**, so a number told to a patient always means one booking.
4. **Overbook default limit** is 3 extra bookings per period or per hour, settable per level.
5. **Late after** for booking order is 15 minutes after the period start, settable per level.
6. **Do now wait limit** is 30 minutes (Clarification / FR-029), settable at branch level.
7. **Way of working** defaults to "Reception does everything" so nothing changes until the owner adds a doctor user.
8. **The doctor sees** only their own room, their own visits today and read-only past visits (Clarification 8). No
   money totals except their own "My day".
9. **Conflict alerts** go to every user with `appointments.manage` in the branch, once per conflict.
10. **Undo** on Next in / Out lasts 5 seconds and is per PC.

## Scenarios for clinics in Egypt and the Arab countries

| #  | Scenario | What happens | Covered by |
|----|----------|--------------|------------|
| 1  | Cairo dental clinic: the doctor works "evening period 6–10 pm, by number, max 25". | Reception books by name and phone; the patient is told "number 7, evening". Arrivals queue by number. | US1, US2, R5–R7 |
| 2  | Riyadh polyclinic: dermatology by fixed time, paediatrics by period, set once at the specialty level. | Each doctor inherits from the specialty; one doctor overrides slot length only. | US3, R1–R2 |
| 3  | Number 4 arrives after number 9 has gone in. | Placed right after the patient in the room, labelled "Arrived late". | FR-022, R7 |
| 4  | Two PCs offline both give number 12 for the same evening. | When synced, one conflict "same number twice"; reception gives one the next free number and is reminded to tell the patient. | US6, R6, R8 |
| 5  | A VIP asks for an already-full evening. | Receptionist without Overbook taps "Ask for approval"; the owner enters a PIN on the same PC; booking is marked extra with a reason. | US5, R9 |
| 6  | Phone booking for an aunt who only gives a first name. | Saved with name and phone, marked "Complete on arrival"; the desk asks for the rest at check-in. | FR-027, Clarif. 7 |
| 7  | Fee paid on arrival (common in Egypt). | Arrived → fee prompt → ticket; "To pay" holds any later services. | FR-028, FR-028a, Clarif. 4 |
| 8  | Doctor has an assistant who taps "Ready" on a tablet. | `room_signals` upsert; every desk card turns "Ready" and "Do now" tops with "Call next for Dr. X". | US7, R14 |
| 9  | Doctor's period removed after bookings were made. | Conflict "period no longer exists"; bookings untouched until moved. | FR-038, R8 |
| 10 | Kuwait clinic, Arabic UI, Arabic-Indic digits. | Booking numbers, period labels and the day strip use the clinic digit setting. | FR-049 |
| 11 | Internet drops for the whole evening. | Desk, numbering, approvals by PIN, room screen on its own device all keep working; conflicts appear after sync. | FR-048, R10 |

## Project Structure

### Documentation (this feature)

```text
specs/010-booking-policies-conflicts/
├── spec.md
├── plan.md                 # this file
├── research.md             # R1–R16 decisions
├── data-model.md           # tables, columns, states, indexes
├── quickstart.md           # Q1–Q14 validation run
├── supabase-steps.md       # migration order, advisors, perf checks
├── notes.md                # filled during implementation
├── contracts/
│   ├── server-contract.md
│   ├── domain-contract.md
│   ├── ui-contract.md
│   ├── policy-resolver-cases.json
│   ├── queue-order-cases.json
│   ├── numbering-cases.json
│   └── conflict-cases.json
└── checklists/requirements.md
```

### Source code (repository root)

```text
supabase/
├── migrations/
│   ├── 20261121100000_booking_policy_settings.sql
│   ├── 20261121100100_appointments_policy_columns.sql
│   ├── 20261121100200_members_doctor_link_and_role.sql
│   ├── 20261121100300_permissions_overbook_booking_room.sql
│   ├── 20261121100400_room_signals.sql
│   ├── 20261121100500_booking_conflicts.sql
│   ├── 20261121100600_detect_booking_conflicts.sql
│   ├── 20261121100700_approvals_overbook.sql
│   ├── 20261121100800_rpc_set_booking_policy.sql
│   ├── 20261121100900_merge_row_booking.sql          # exact-anchor rewrite
│   └── 20261121101000_cron_close_past_conflicts.sql
└── tests/
    ├── 010_policy_resolver.test.sql
    ├── 010_numbering.test.sql
    ├── 010_conflicts.test.sql
    ├── 010_overbook.test.sql
    ├── 010_doctor_scope.test.sql
    └── fixtures/permission_keys.txt                    # +3 keys

powersync/sync-config.yaml                              # +3 tables in stream `clinic`

lib/
├── core/
│   ├── region/
│   │   ├── booking_policy.dart                         # enum + keys + value types
│   │   ├── policy_resolver.dart                        # pure, shared cases
│   │   └── booking_settings.dart                       # now built from resolved policy
│   ├── db/schema.dart                                  # +3 tables, new columns
│   └── approvals/                                      # + kind overbook
├── features/
│   ├── booking/domain/rules/
│   │   ├── booking_numbers.dart                        # next unused number
│   │   └── period_capacity.dart
│   ├── queue/domain/rules/queue_rules.dart             # + period / booking-order ordering
│   ├── conflicts/                                      # detector, repo, cubit, screen
│   ├── desk/                                           # replaces Today as first screen
│   │   ├── domain/  (do_now.dart, to_pay.dart, desk_snapshot.dart)
│   │   ├── data/    (desk_repository.dart: watch queries)
│   │   └── presentation/ (desk_page.dart, doctor_card.dart, do_now_list.dart, day_strip.dart)
│   ├── room/                                           # doctor room screen + My day
│   └── settings/presentation/booking_policies/         # four-level editor
└── core/router/app_router.dart                         # '/' → desk; '/room' for Doctor role

test/  (mirrors lib/, plus test/shared_cases/ reading specs/010…/contracts/*.json)
```

**Structure decision**: three new feature folders (`desk`, `room`, `conflicts`) keep the reception and doctor surfaces
separate and testable; the policy model sits in `core/region` because booking, queue, settings and room all read it.
Today's widgets (cash card, shortcuts, guided flows) move into `desk` and `features/today` is removed at the end.

## Build order

Each step ends green (analyzer, tests, pgTAP) and runnable.

1. **Policy foundation** (US3): table, resolver SQL + Dart against shared cases, `set_booking_policy`, settings editor.
   `BookingSettings` is built from the resolved policy; `doctor_booking_settings` is dropped (demo data, Clarification 2).
2. **Period and booking-order booking** (US1): appointment columns, numbering, capacity, booking screen adapts.
3. **Queue order** (US2): DueKey rules for period and booking order, "Arrived late".
4. **Desk** (US4): watch queries, doctor cards, Next in / Out with Undo, Arriving now, day strip, Do now, To pay;
   router switches `/` to the desk.
5. **Overbooking** (US5): permission, approval kind, extra columns, server re-check.
6. **Conflicts** (US6): detector both sides, table, statement trigger, alerts, screen, badge, cron.
7. **Doctor** (US7): member link, role, `room.use`, room screen, Ready signal, My day, way of working.
8. **Polish**: Arabic/English goldens, quickstart Q1–Q14, advisors, perf checks, notes.md.

## Complexity Tracking

| Violation | Why needed | Simpler alternative rejected because |
|-----------|------------|--------------------------------------|
| Constitution header: "doctors … do not sign in" | FR-051–FR-059 and the brief ask for a Doctor role with a room screen. Clinics with an assistant or a busy doctor need the doctor (or the assistant at the room PC) to record services and signal "Ready" without walking to reception. | Keeping reception-only recording leaves "To pay" late and wrong (SC-014) and makes reception chase the room. Mitigation: sign-in limited to `room.use`, own-doctor scope in `merge_row`, read-only past visits, off by default (`work_mode = reception_all`). **Amendment v1.3.0 (applied 2026-11-17)**: "Doctors may sign in for the room screen and their own day only; all other doctor data stays managed by the owner." Master Plan line 582 updated to match. |
| Logic written twice (SQL + Dart) for resolver, numbering and conflicts | Offline-first needs the answer on the PC; the DB is the authority and raises alerts. | Server-only breaks FR-048; Dart-only cannot raise one alert across PCs. Drift is prevented by the shared JSON case files run on both sides. |
| Dropping `doctor_booking_settings` | Replaced by sparse four-level rows. | Keeping both would need a sync rule between them; demo data needs no migration (Clarification 2). |
