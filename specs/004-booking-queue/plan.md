# Implementation Plan: Booking and Queue

**Branch**: `claude/stoic-gates-nedwap` (spec directory `004-booking-queue`) | **Date**: 2026-11-12 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/004-booking-queue/spec.md`, and the owner's direction for
this plan: *"Take the important decisions; the app is mainly for the Egyptian market and the Gulf
countries, so make settings changeable according to the clinic owner's system."*

**Model to use at each step**: [workflow-guide.md](workflow-guide.md).

## Summary

The slice replaces the reception's paper book. Receptionists book patients at real free times
(computed on the PC from slice 003's working hours), check them in with a ticket number that never
repeats across PCs, take walk-ins, and run each doctor's queue with "Call next", moves with a reason
and urgent cases. The calendar shows the day per doctor; "Confirm tomorrow" cuts no-shows. Two PCs
that booked the same time offline see the clash.

The owner controls how the clinic works:
- the country (Egypt, Saudi Arabia, UAE, Kuwait, Qatar, Bahrain, Oman), which suggests the time zone,
  week start, currency and phone format, each changeable;
- the clock (12 or 24 hours);
- clinic-wide booking defaults and per-doctor settings;
- the reasons offered for moves and cancellations.

The key technical choices:
- **Queue order:** the owner's rule per doctor (three choices, "first due, first served" by
  default), built on stored keys that merge field by field, so every PC agrees (research R3).
- **Walk-ins:** nothing reserved; the receptionist decides, helped by a "how busy" line (R16).
- **Booked times:** stored as the clinic's local day and clock time, so summer-time changes in Egypt
  never move them (R2).
- **Ticket numbers:** the PC's code plus a daily serial from the local counter (R4).
- **Clashes:** found on each PC from synced data, no server trigger (R9).

## Technical Context

**Language/Version**: Dart 3.12+ on Flutter 3.44+; SQL (Postgres 17 on Supabase)

**Primary Dependencies**: existing only (`flutter_bloc`, `get_it`, `dartz`, `go_router`, `powersync`,
`supabase_flutter`, `easy_localization`, `uuid`, `timezone` from slice 003, `phone_numbers_parser`).
No new package.

**Storage**: Supabase Postgres (dev project `cusbnavrvygblecvqlcj`) with RLS; PowerSync local SQLite
on each PC. Four new tables, new keys in `organizations.settings`, and one new function; see
[data-model.md](data-model.md).

**Testing**: `flutter_test`, `bloc_test`; pure rule tests; real-database data-source tests
(`TestDatabase`); widget flows with fakes; the locator test that builds every use case; pgTAP
(`booking_security.test.sql`); the offline two-PC test (tag `sync`).

**Target Platform**: Windows desktop first, tablet layouts below 900 px.

**Project Type**: desktop app + Supabase backend (single repository).

**Performance Goals**:
- every booking, arrival, call and move shows its result in under 1 s with 60 tickets and 6 doctors
  (SC-005);
- free times for a 6-hour period computed in under 50 ms;
- changes reach another online PC within 5 s, and within one minute after reconnecting (SC-006).

**Constraints**: offline for every action; no repeated ticket number across PCs; the clinic's time
zone and day for "today" and lateness; Arabic and English, RTL and LTR; keyboard-complete; design
system only.

**Scale/Scope**: per clinic up to 10 branches, 60 doctors, about 200 appointments per branch per day;
9 user stories; 4 new tables; about 8 screens, sheets and settings sections.

**Unknowns**: none blocking. To prove while building: the PowerSync stream picking up the four tables
(slice 002's instance), and `merge_row`'s new permission split (`queue.manage` may change only the
stage of an appointment) under pgTAP.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| # | Principle | Result | How |
| --- | --- | --- | --- |
| I | Runnable vertical slices | Pass | Nine stories, each ends in a usable screen; tasks will follow story order |
| II | Offline-first | Pass | Local first; live queries; ticket numbers from the device (R4); field-level merge for the queue (R3); offline two-PC test (R15) |
| III | Money is append-only | Not affected | No money in this slice; currency is locked once prices exist (R1) |
| IV | The database is the authority | Pass | RLS on four tables; `merge_row` whitelist and permission split; `set_clinic_rules` validates; pgTAP; `docs/SUPABASE.md` updated with each migration |
| V | Nothing is lost | Pass | Reason + `audit_log` for moves, urgent, undo, cancel, time change, no-show; `queue_moves` readable by the owner; `events` for every booking step (R10) |
| VI | Reception UX contract | Pass | Book, arrival, walk-in and call next are the largest actions with shortcuts; next-step line after arrival; plain messages for every refusal |
| VII | Arabic and English | Pass | Strings classes and JSON; owner-added reasons in each language; RTL calendar and arrows |
| VIII | Clean architecture | Pass | `booking` and `queue` features plus `core/region`; one use case per action; locator test covers registration |
| IX | Generic core | Pass | Appointments and queue are generic (`kind`, `source`); country behaviour is data (`RegionDefaults`), not code branches |
| X | Tests | Pass | Rules, data sources, cubits, widget flows, locator, pgTAP, offline test |
| XI | Scope discipline | Pass | Other policies, conflicts screen, absence, payment, printing, messages, VAT, Hijri and Gulf wording deferred (spec Assumptions) |
| XII | Phase 2 guard rails | Not applicable | `events` rows only |
| XIII | Premium, consistent design | Pass | Existing components; new ones (time-chip grid, queue row) in the gallery with goldens |

Gate result: **pass**. Re-checked after Phase 1 design: **unchanged**. No exceptions to justify.

## Decisions taken for the owner (Egypt and the Gulf)

Taken in this plan and recorded in [research.md](research.md). Each can be revisited in
`/speckit-clarify`.

1. **The country is a preset, never a lock** (R1). Egypt, Saudi Arabia, UAE, Kuwait, Qatar, Bahrain
   and Oman fill the time zone, week start, currency and phone format; the owner changes any of them.
2. **Phone numbers follow the clinic's country** (R1). Today every number is read as Egyptian; Gulf
   clinics need their own local formats. Stored in international form, so nothing breaks if the
   country changes.
3. **Currency is locked once prices exist** (R1). Changing it would silently corrupt every price.
4. **12- or 24-hour clock is a clinic setting** (R1). Egypt and most Gulf reception desks use 12 hours;
   some Gulf clinics prefer 24.
5. **Digits stay Western** in both languages (design system decision); not a setting.
6. **Booked times are local wall-clock times** (R2), safe across Egypt's summer-time changes.
7. **The queue rule is the owner's choice** (R3, clarified): per clinic and per doctor, "first due,
   first served" (default, never reshuffles), "booked patients first once their time comes", or
   "booked patients always first".
8. **Nothing is reserved for walk-ins** (R16, clarified): the receptionist decides each walk-in,
   helped by a "how busy" line (waiting, next free time, still booked today).
9. **Ticket numbers are short and spoken** (`A-12`), unique per PC and day (R4); the queue also shows
   each patient's place.
10. **Booking settings per doctor, defaults per clinic** (R5), with "Apply to all doctors".
11. **The owner edits the reason lists** in each language (R6); history keeps the words used at the
   time.
12. **"Confirm tomorrow" skips the weekend by itself** (R13): Thursday shows Saturday in Egypt and
   Sunday in Saudi Arabia, with no weekend setting.
13. **Left for later**: VAT on invoices (slice 005), Hijri dates and a Gulf Arabic wording (backlog),
   printed tickets and a waiting-room screen (backlog), WhatsApp reminders (Phase 2).

## Project Structure

### Documentation (this feature)

```text
specs/004-booking-queue/
├── spec.md
├── plan.md                 # this file
├── research.md             # decisions R1–R16
├── data-model.md           # tables, settings keys, rules
├── quickstart.md           # validation scenarios
├── workflow-guide.md       # which model for which step
├── contracts/
│   ├── server-contract.md  # migrations, merge_row, set_clinic_rules, sync, pgTAP
│   ├── domain-contract.md  # rules, use cases, failures, repositories
│   └── ui-contract.md      # routes, screens, shortcuts, states
├── checklists/requirements.md
└── tasks.md                # next step: /speckit-tasks
```

### Source Code (repository root)

```text
lib/
├── core/
│   ├── region/                      # ClinicRules, RegionDefaults.forCountry, clinic phone region
│   ├── strings/                     # BookingStrings, QueueStrings, SettingsStrings additions
│   └── router/                      # /calendar, /queue
├── features/
│   ├── booking/
│   │   ├── domain/                  # entities, rules (FreeTimes, ClashFinder, status, follow-up, next working day), repo, use cases
│   │   ├── data/                    # local datasource, models, SQL, repo impl
│   │   └── presentation/            # book sheet, calendar (day, week, confirm tomorrow), booking tab for the doctor profile
│   ├── queue/
│   │   ├── domain/                  # ticket entity, QueueOrder, DueKey, TicketNumber, use cases
│   │   ├── data/
│   │   └── presentation/            # arrivals, queue, walk-in, moves
│   └── settings/presentation/       # Region and calendar, Booking and queue sections
supabase/
├── migrations/                      # the nine migrations of contracts/server-contract.md
└── tests/booking_security.test.sql
powersync/sync-config.yaml           # four new queries
test/
├── core/region/                     # ClinicRules, RegionDefaults
├── features/booking/                # rules, data source (TestDatabase), flows
└── features/queue/                  # rules, data source, flows
```

**Structure Decision**: the single Flutter app and its `supabase/` folder, as in slices 001–003. Two
features because booking (planning ahead) and the queue (today's flow) are used by the receptionist at
different moments and change for different reasons; the clinic rules go to `core/region` because
patients, doctors, booking and later invoices all read them.

## Build order (one user story at a time)

1. **Foundation**: the nine migrations with pgTAP; the local schema and sync for the four tables;
   `core/region` with the clinic phone region applied to patients and doctors; strings.
2. **US1 Book**: `FreeTimes`, `BookAppointmentUsecase`, the book sheet, the patient's appointments.
3. **US2 Arrive** and **US3 Walk-in**: `TicketNumber`, `DueKey`, arrivals, walk-in.
4. **US4 Queue**: `QueueOrder`, call next and the stages; the offline two-PC test.
5. **US5 Moves and urgent**: moves with reasons, `queue_moves`, audit.
6. **US6 Calendar**: day and week, drag to move, cancel, no-show.
7. **US7 Settings**: the doctor's Booking tab, Region and calendar, Booking and queue, reason lists.
8. **US8 Confirm tomorrow**.
9. **US9 Time clash**: `ClashFinder` and the alert.
10. **Polish**: glossary, `docs/SUPABASE.md`, Master Plan §6.4 (booking settings per doctor and the
    new columns), screen checklist, final gate.

## Complexity Tracking

No constitution violations to justify.
