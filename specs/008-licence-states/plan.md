# Implementation Plan: Licence states

**Branch**: `008-licence-states` | **Date**: 2026-11-16 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/008-licence-states/spec.md`

## Summary

Today the licence is a row the platform admin writes and nobody reads. This slice makes it count, in the app,
on the server and in the admin console, with **one rule** used in three places.

The **key choices** (the full reasons are in [research.md](research.md)):

- **R1 · One rule, written twice and tested as one.**
  - The rule is `public.licence_state(org, at)` in SQL and `LicenceRules.stateAt(...)` in Dart.
  - Both run against one shared case table, `contracts/licence-cases.json`. A test fails if they ever disagree
    (SC-004).
- **R2 · The effective row.**
  - The rule uses the latest row by `created_at` that has already started (`starts_on` ≤ today).
  - A Suspended or Expired row set by hand counts only from the clinic day after it was recorded (FR-003a).
  - A future period therefore waits for its start date, and a mid-day suspension waits for the next day.
- **R3 · Clinic day.**
  - Every date in the rule is the clinic date: the clinic's IANA time zone (handles daylight saving), shifted back
    by `day_change_hour`.
  - The SQL side reuses `public._clinic_date`. The Dart side reuses `ClinicTime` and `ClinicRules.dayChangeHour`.
- **R4 · No stored state and no cron job.** The state is worked out whenever it is read, so it changes at
  midnight with no job that could be missed (FR-003).
- **R5 · The licence reaches every PC through sync.**
  - `subscriptions` is added to the PowerSync publication.
  - Its rows are synced **without** `notes` and `created_by`, so the suspension reason never leaves the server
    (FR-020). The amount and currency do sync, for the licence page (FR-027).
- **R6 · A clock the PC cannot cheat.**
  - Each PC keeps four values: its last server contact, the server–PC offset at that contact, the latest time it
    has seen, and the running time it has accumulated since the last contact.
  - "Now" for licence purposes is never earlier than the latest time seen.
  - The days offline are the larger of the wall-clock count and the running-time count, so setting the clock back
    gains nothing (FR-014).
- **R7 · One gate, many doors.**
  - A `LicenceCubit` in `lib/core/licence` publishes `LicenceView` (state, `canWrite`, `canPrint`, strip).
  - The router's `_can` folds `canWrite` into every write permission, so each existing `lock && _can(...)` door
    closes with no per-screen code.
  - A `LicenceWriteGuard` checked in `DbTransaction.insert`/`update` for synced tables catches anything the
    router misses. `insertEvent`, `executeLocal` (device_settings) and `audit_log` stay open (domain-contract §4).
- **R8 · The server is the authority.**
  - Every non-money write path (`merge_row`, `merge_contact`, the log-insert policies and the clinic RPCs) refuses
    a write made in a read-only state with `licence_ended`.
  - `record_money` uses the same rule for its `licence_expired` flag; the old UTC-only, grace-blind check is
    replaced.
  - Both judge a change by the time it was made, which is clamped to its arrival when it claims to be more than
    14 days older (FR-022, FR-023).
- **R9 · Contact details live on the server.** A small `platform_settings` table, synced read-only to every PC,
  holds the renewal phone, WhatsApp and payment methods, so they change with no app update.
- **R10 · The admin console shows the worked-out state.**
  - `admin_list_clinics`, `admin_clinic_detail` and `admin_overview` return `licence_state(...)`.
  - The console groups clinics by state and adds a "No licence" group (FR-004, FR-028).

## Technical Context

**Language/Version**:
- Dart 3.12+ and Flutter 3.44+ (Windows desktop).
- SQL on Postgres 17 (Supabase).
- TypeScript on Deno 2 (Edge Function `platform-admin`, unchanged except one field).
- Vanilla JavaScript for the admin console (`admin/index.html`).

**Primary Dependencies**:
- flutter_bloc, get_it, dartz (`Either<Failure, T>`), go_router and easy_localization.
- powersync with SQLCipher.
- `timezone` 0.11 (already used by `ClinicTime`).
- Supabase: RLS, pgTAP and the existing `_clinic_date`. pg_cron is **not** needed (R4).

**Storage**:
- Server:
  - `public.subscriptions` (exists), now synced.
  - New `public.platform_settings` (global, read-only to clinics).
- PC:
  - The synced `subscriptions` and `platform_settings` tables.
  - `device_settings` keys for the trusted clock and the daily reminder mark (data-model §3).

**Testing**:
- Dart unit tests:
  - `LicenceRules` against the shared case table;
  - `TrustedClock`;
  - `LicenceCubit`;
  - the router gate.
- Widget tests: the strips, the read-only screen and the licence page.
- pgTAP: `supabase/tests/licence_states.test.sql`, which includes the same case table.

**Target Platform**: Windows 10/11 desktop PCs in clinics. The server is Supabase (Frankfurt region, as today).

**Project Type**: An offline-first desktop app with a Supabase backend and a static admin console.

**Performance Goals**:
- The state is worked out in under 1 ms on a PC, and in under 2 ms per clinic in SQL.
- `admin_list_clinics` stays under 300 ms for 2,000 clinics, using the existing index on
  `subscriptions(org_id, created_at desc)`.
- The licence check adds one indexed lookup to `merge_row` and `record_money`.

**Constraints**:
- Works fully offline for up to 14 days.
- Never locks a clinic mid-day (FR-003a).
- Never deletes or hides data, in any state (SC-007).
- Arabic (RTL) and English.
- Clinic time zones with daylight saving (Egypt since 2023).

**Scale/Scope**:
- Up to 2,000 clinics, each with 1–5 branches and 1–15 PCs.
- About 6 new screens or parts of screens and 6 migrations.
- One new reason under "Needs attention" and one improved review flag.

## Constitution Check

*GATE: passed before Phase 0 and re-checked after Phase 1 (below).*

| # | Principle | How this plan meets it | Status |
|---|-----------|------------------------|--------|
| I | Runnable vertical slices | Each story ships end to end (rule → server → PC → screen). US1 alone is a working MVP. | ✅ |
| II | Offline-first | The PC works out the state from its synced row and trusted clock. No screen waits for the network. The 14-day limit is the agreed bound. | ✅ |
| III | Money is append-only | Money is never refused. A late payment is kept and flagged (FR-024). No money row is changed. | ✅ |
| IV | The database is the authority | Every write path (`merge_row`, `merge_contact`, insert policies, clinic RPCs, `record_money`) applies the rule. The app gate is a convenience that a modified app cannot bypass (SC-005). | ✅ |
| V | Nothing is lost | Refused changes go to "Needs attention" with a reason. Typed form text stays on screen. Nothing is deleted in any state. | ✅ |
| VI | Reception UX contract | Read-only never starts mid-day. The strip says why, in one line, with a contact action. No modal blocks reception except the once-a-day owner reminder, which closes in one click. | ✅ |
| VII | Arabic and English | All strings in `licence_strings.dart` in both languages. Dates use Arabic month names. Digits stay Western (0–9), the house rule. | ✅ |
| VIII | Clean architecture | domain (`LicenceRules`, `LicenceView`) ← data (repository over PowerSync and `device_settings`) ← presentation (cubit, strips, pages). | ✅ |
| IX | Generic core | `lib/core/licence` holds no medical or clinic-specific terms. The rule is about an org and a period. | ✅ |
| X | Tests | One shared case table drives both the Dart and the pgTAP tests. There are widget tests for every state and a router test for every write door. | ✅ |
| XI | Scope discipline | No payment gateway, no per-seat limits, no feature tiers, no emails (spec "Out of scope"). No cron job. | ✅ |
| XII | Phase 2 guard rails | The state is per org, so a later per-branch licence can add a column, not a rewrite. `platform_settings` is keyed, ready for more. | ✅ |
| XIII | Premium, consistent design | Uses `AppAlertStrip` (built here, as described in `docs/DESIGN_SYSTEM.md`), `AppBanner`, `AppDialog` and `AppPageHeader`. No ad-hoc colours. | ✅ |

There are no violations, so Complexity Tracking stays empty.

### Re-check after design

- The data model adds **one** server table, `platform_settings`, and **no** new clinic tables.
- `subscriptions` is synced with a column list that leaves out `notes`.
- The contracts keep money unrefused.
- **Gate result:** ✅. Nothing changed from the table above.

## Decisions taken for the owner

The spec left these open. They follow the defaults in research.md. Each can be changed before `/speckit-tasks`.

1. **Which time zone decides the end?** The clinic's own (`organizations.timezone`, default `Africa/Cairo`). A
   period ends at the end of its last clinic day, not at UTC midnight. A Cairo clinic is not cut off at 2 a.m.
   (or 3 a.m. in summer time).
2. **Night shifts.**
   - The clinic day starts at `day_change_hour` (0–6, default 4), as cash days already do.
   - A clinic working until 2 a.m. in Ramadan finishes its night on the same licence day.
3. **A period recorded for the future.** It waits for its start date. Until then the old period's grace or expiry
   applies.
4. **Hand-set Grace.** It ends on that row's `ends_on` with no extra 7 days (spec edge case).
5. **The clinic's weekend** (Friday, or Friday and Saturday) does **not** move dates. Grace is 7 calendar days, and
   a period that ends on a Friday ends on that Friday.
6. **No Hijri dates for the licence.**
   - The dates are Gregorian, as on our invoices.
   - The Arabic strip writes the Gregorian date with Arabic month names and Western digits (house rule).
7. **Contact details.**
   - One record for all clinics: a phone, WhatsApp and a list of payment methods (bank transfer, InstaPay,
     Vodafone Cash, Fawry, cash at our office).
   - We edit it in the admin console. PCs get it through sync.
8. **Day 10 offline warning** is shown to everyone (FR-013), not only the owner, because anyone may be the one
   who can plug the cable back in.
9. **A clinic with no licence row** stays fully working, and the console lists it under "No licence".

## Scenarios for clinics in Egypt and the Arab countries

Each scenario is covered by a case in `contracts/licence-cases.json` (rule) or in [quickstart.md](quickstart.md)
(PC behaviour).

| # | Scenario | What happens | Covered by |
|---|----------|--------------|------------|
| S1 | **Egyptian summer time** (last Friday of April to last Thursday of October). The period ends on a DST switch night. | The end is the clinic date, worked out with the IANA zone, so the 23- or 25-hour day changes nothing. | cases `dst-*` |
| S2 | **Gulf clinic** (Riyadh, Dubai, Kuwait, Doha, Muscat; no DST) or **Levant** (Amman, Beirut). | The same rule with that clinic's zone. A Dubai clinic's day ends 2 hours before a Cairo one's in UTC terms. | cases `tz-*` |
| S3 | **Ramadan night shift**, open until 2–3 a.m. | `day_change_hour` = 4, so 2 a.m. still belongs to yesterday's clinic day. The licence does not end mid-shift. | case `night-shift` |
| S4 | **Weekend on the end date** (Friday, or Friday and Saturday). | Dates are calendar dates. Grace keeps 7 calendar days, which always covers at least 4 working days. | case `weekend-end` |
| S5 | **Renewal paid by InstaPay, Vodafone Cash, Fawry or bank transfer**, confirmed hours later. | The admin records the new period, and every online PC works fully within one sync (SC-002). Offline PCs catch up on connecting. | quickstart Q6 |
| S6 | **Electricity cuts** (load shedding) and an internet outage for days. | The PC keeps working up to 14 days. Running time is counted only while the app runs, and wall-clock days count anyway, so long cuts do not stretch the limit. | quickstart Q8 |
| S7 | **Dead CMOS battery.** The PC boots in 2010 or 2000. | The trusted clock never goes below the latest time seen, so the licence and the offline days are not extended. A "PC date looks wrong" strip shows (new, ui-contract §2). On the next sync, the server time takes over. | quickstart Q9 |
| S8 | **Someone sets the clock back** to stretch an ended licence. | The same guard as S7. The server also judges changes by a clamped time (R8), so a change backdated more than 14 days is judged as made on arrival. | cases `rollback-*`, pgTAP 9–10 |
| S9 | **The PC clock runs ahead** (wrong time zone in Windows, for example UTC instead of Cairo). | The server–PC offset from the last sync is applied, so the licence does not end early. If the clock jumps forward while offline, the PC may turn read-only early. It recovers on the next sync. | quickstart Q10 |
| S10 | **A multi-branch clinic**, one branch's PC offline. | The licence is per clinic. Only the offline PC follows the 14-day rule. The other branches are unaffected. | quickstart Q8 |
| S11 | **The owner travels** (Hajj or Umrah, summer abroad) and the licence ends. | Grace gives 7 days. Staff see no pre-end strip (FR-019), and the owner sees the daily reminder on any PC. Payment by someone else via InstaPay or Vodafone Cash to our listed number works. | quickstart Q3 |
| S12 | **A change of owner** or a sale of the clinic. | The licence belongs to the clinic (org), not to a person. A suspension for a dispute is recorded by us with a private note that is not shown in the clinic. | case `suspended-*` |
| S13 | **Personal data law** (Egypt Law 151/2020; Saudi PDPL; UAE PDPL). | No state deletes or hides patient data. View and export always stay available, so the clinic can meet a data access request even while suspended. | SC-007, quickstart Q4 |
| S14 | **Patients in the queue at the moment of expiry.** | Expiry is at the start of a clinic day, never mid-day. Patients from yesterday's open visits stay readable and finish after renewal. | case `next-day` |
| S15 | **A cash drawer left open** overnight into a read-only day. | It stays open and readable. It is counted and closed after renewal (spec edge case). The server never refuses a cash entry; it flags it. | pgTAP 6 |
| S16 | **Arabic, RTL and plurals.** | Arabic plural forms for days (يوم، يومان، أيام، يومًا). Western digits, as everywhere in the app. Dates use `intl` with the `ar` locale and Gregorian month names. The action sits on the reading end. | widget tests |
| S17 | **A shared PC with many staff.** | The pre-end and grace strips show only to members with `settings.clinic` (FR-017, FR-019). The read-only strip shows to all. | widget tests |
| S18 | **A clinic created before the admin console** (no licence row). | Active, never locked (FR-004). Listed in the console under "No licence". | case `no-row` |

## Project Structure

### Documentation (this feature)

```text
specs/008-licence-states/
├── spec.md
├── plan.md               # this file
├── research.md           # R1–R12
├── data-model.md
├── quickstart.md         # Q1–Q12 manual and automated checks
├── supabase-steps.md     # what the session applies and what the owner deploys
├── contracts/
│   ├── licence-cases.json    # the shared case table (Dart + pgTAP)
│   ├── server-contract.md
│   ├── domain-contract.md
│   ├── ui-contract.md
│   └── admin-contract.md
└── checklists/requirements.md
```

### Source Code (repository root)

```text
supabase/
├── migrations/
│   ├── 20261119100000_licence_state.sql          # licence_state(), _licence_effective_row()
│   ├── 20261119100100_platform_settings.sql      # table, RLS, seed contact row, admin setter
│   ├── 20261119100200_licence_sync.sql           # publication: subscriptions, platform_settings
│   ├── 20261119100300_record_money_licence.sql   # patch: licence_expired uses licence_state
│   ├── 20261119100400_licence_write_guards.sql   # _licence_assert_write in merge_row, merge_contact,
│   │                                             #   price_changes/queue_moves policies, clinic RPCs
│   └── 20261119100500_admin_licence_state.sql    # admin_* return the worked-out state
└── tests/
    └── licence_states.test.sql                   # generated case block + server rules

powersync/sync-config.yaml                         # + subscriptions (no notes), + platform stream

tool/gen_licence_cases.dart                        # writes the pgTAP case block from licence-cases.json

lib/core/licence/
├── domain/
│   ├── licence_state.dart        # enum LicenceState + LicenceView value
│   ├── licence_rules.dart        # pure rule, mirror of SQL
│   └── licence_period.dart       # the synced row as a value
├── data/
│   ├── licence_repository.dart   # watches subscriptions + platform_settings
│   └── trusted_clock.dart        # offset, latest seen, running time (device_settings)
├── presentation/
│   ├── licence_cubit.dart
│   ├── licence_strip.dart        # picks the AppAlertStrip variant
│   ├── read_only_page.dart       # where a closed door leads
│   └── grace_reminder.dart       # once-a-day owner dialog
└── licence_write_guard.dart      # checked in DbTransaction.insert/update

lib/core/widgets/app_alert_strip.dart              # new, per DESIGN_SYSTEM.md
lib/core/strings/licence_strings.dart              # ar + en
lib/core/router/app_router.dart                    # _can folds licence; redirect for write routes
lib/core/sync/data/upload_classifier.dart          # + SyncReasons.licenceEnded
lib/core/sync/data/server_time_service.dart        # feeds TrustedClock at each checkpoint
lib/core/documents/document_printer.dart           # print blocked when Suspended
lib/features/settings/presentation/licence_page.dart
lib/features/shell/...                             # mounts the strip above every page

admin/index.html                                   # state groups, No licence, contact editor

test/core/licence/...                              # rules (case table), clock, cubit, guard
test/core/router/licence_gate_test.dart
```

**Structure decision.** The licence is generic platform behaviour, so it lives in `lib/core/licence` (Principle
IX). Only the licence page sits in `features/settings`, because it is a settings screen.

## Build order

1. **The rule** (US1–US5 foundation):
   - `licence-cases.json`;
   - `LicenceRules` and its test;
   - `licence_state()` with the generated pgTAP block.
   - Both sides must be green before anything else.
2. **Server enforcement** (US5):
   - the `record_money` patch, then the write guards (`merge_row`, `merge_contact`, policies, RPCs);
   - pgTAP for flags, refusals, clamping and exemptions.
3. **Sync** (all):
   - `platform_settings`;
   - the publication;
   - `sync-config.yaml`;
   - a check that a PC receives the row without `notes`.
4. **Trusted clock** (US3): `TrustedClock` fed by `ServerTimeService` checkpoints, with its tests.
5. **Cubit and gate** (US1, US4):
   - `LicenceCubit`;
   - `_can` folding;
   - the write redirect;
   - `LicenceWriteGuard`;
   - print blocked when Suspended;
   - router tests for every write door.
6. **Strips and reminder** (US2, US3, US4):
   - `AppAlertStrip`;
   - the shell mount;
   - the grace reminder;
   - Arabic and English strings.
7. **Licence page** (US6) in Settings.
8. **Admin console** (US6, FR-028):
   - state groups;
   - "No licence";
   - the contact editor.
9. **Docs:**
   - a "Slice 008" section in `docs/SUPABASE.md`;
   - the quickstart run on the dev project `cusbnavrvygblecvqlcj`.

## Complexity Tracking

No constitution violations, so there is nothing to justify.
