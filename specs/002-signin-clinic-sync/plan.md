# Implementation Plan: Sign-in, Clinic, Device and Sync

**Branch**: `main` (spec directory `002-signin-clinic-sync`) | **Date**: 2026-11-12 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/002-signin-clinic-sync/spec.md`

## Summary

Slice 002 turns the single-PC app from slice 001 into the clinic's shared system: a real clinic on
Supabase, PCs registered to a branch, each staff member signed in once per PC and unlocked by a
personal PIN, every change sent under the session of the person who made it, patients flowing
between PCs through PowerSync with field-level "made last wins", a top-bar sync status, a "Needs
attention" list for refused changes, staff management for the owner, and proof that two clinics
never see each other.

Technical approach: Postgres is the authority (RLS on every table, rules in SQL functions); one
Edge Function holds the Auth admin key for staff actions. On the PC, one Supabase client per
signed-in member uploads that member's changes, identified through PowerSync's per-write metadata;
`contacts` go through `merge_contact`, which applies a column only when it was made later than the
stored value. Refused changes are parked locally so the queue never stalls. A single
auto-subscribed sync stream sends each PC its own clinic's rows. Decisions and evidence are in
[research.md](research.md).

## Technical Context

**Language/Version**: Dart 3.13 on Flutter stable (as slice 001); SQL (Postgres 15+ on Supabase);
TypeScript on Deno for one Edge Function

**Primary Dependencies**: slice 001 packages, plus `supabase_flutter` (Auth, RPC, Functions) and
`crypto` (PIN hash) — research R18. Server: Supabase CLI, pgTAP, PowerSync Cloud (dev) and the
PowerSync service container (local)

**Storage**: Supabase Postgres (`organizations`, `branches`, `roles`, `members`, `devices`,
`member_devices`, `platform_admins`, `audit_log`, `contacts`, `events`); on the PC, the encrypted
PowerSync database with those synced tables read-only except `contacts`, `events` and
`audit_log`, plus local-only `member_sessions`, `device_registration`, `sync_issues`,
`local_counters`, `device_settings`. Sessions in the OS secure store. See
[data-model.md](data-model.md)

**Testing**: `flutter_test`, `mocktail`, `bloc_test`; pgTAP (`supabase test db`); data-source tests
against a real encrypted database; a `sync`-tagged two-device test against the local stack;
goldens; translations test; `tool/check_ui_rules.dart`. Money is not in this slice; sync is, so
sync tests are written before the code (constitution X)

**Target Platform**: Windows 10/11 first, macOS for development, tablet layouts as slice 001

**Project Type**: desktop app with a hosted backend (Flutter at the repository root; `supabase/`
and `powersync/` folders created in this slice)

**Performance Goals**: lock screen to working under 5 s; one PIN check under 0.5 s on a reception
PC; a patient visible on another online PC within 5 s; slice 001's 0.1 s save and 0.3 s search
unchanged with sync running

**Constraints**: daily work fully offline; first sign-in, PC registration, staff and clinic
settings need the internet (allowed exceptions, see Constitution Check II); no secrets in the app;
no patient data, credentials, PINs or sessions in logs; free plans only

**Scale/Scope**: pilot clinics of 1 to 3 branches, up to 10 PCs and 20 staff; up to 20,000 patients
per clinic; 9 new screens or overlays (sign-in, register PC, practice-data confirmation, lock with
PIN, choose PIN / change password, This PC, Staff, Clinic settings, Needs attention) and 8 new
shared components

**Unknowns**: none blocking. Items marked **(verify)** in research (R2 `.invalid` addresses, R3
session restore on non-singleton clients, R13 local PowerSync with local JWKS, the sync-stream CTE
syntax) are proved by the first task that touches them, with the fallback written beside each.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

Checked against `.specify/memory/constitution.md` v1.2.0.

| # | Principle | Result | How this plan meets it |
| --- | --- | --- | --- |
| I | Runnable vertical slices | Pass | Eight user stories, each ending in something to open; the order below builds the server thin with US1 and thickens it per story |
| II | Offline-first | Pass, with listed exceptions | Unlock, lock, switch user, patient work, status and "Needs attention" work offline; lists stay live queries. Online only: the first sign-in on a PC (allowed by the principle), PC registration (part of first sign-in), staff management and the idle-lock setting (owner administration, the same kind as "admin console" the principle allows). The offline test is the two-device script (quickstart US4) |
| III | Money is append-only | Not applicable | No money. `audit_log` and `events` are insert-only by trigger |
| IV | The database is the authority | Pass | RLS in the same migration as each table; actor from the session (one client per member, `updated_by = my_member_id()` in policies, `actor_mismatch` in `merge_contact`); permissions as data checked in SQL and hidden in the app; service key only in the Edge Function; isolation pgTAP for every synced table; `docs/SUPABASE.md` updated with every step |
| V | Nothing is lost | Pass | Refused changes park in `sync_issues` with their full content, never dropped; staff actions, PC registration, idle-lock changes and discards write `audit_log` with who, when and (where required) why; patient history keeps losing values |
| VI | Reception UX contract | Pass | PIN unlock in seconds; plain-language messages for every refusal; Save buttons that say what is missing; Ctrl+L and switch user one action away |
| VII | Arabic and English | Pass | New strings classes and glossary words; directional layout; sign-in names and PINs LTR in both |
| VIII | Feature-first clean architecture | Pass | Identity and sync in `core/auth`, `core/sync` (domain/data/manager, like slice 001's `core/alerts`); screens in features; one use case per action; `SessionBloc` is the Bloc the architecture names for session and lock; two packages with reasons (R18) |
| IX | Generic core | Pass | Only generic tables; "clinic" appears in labels and the seed |
| X | Tests are part of the slice | Pass | pgTAP for RLS, `merge_contact`, device codes, last-Owner; unit tests for classifier, PIN hasher, validators, session transitions; widget tests per flow; two-device test written before the connector |
| XI | Scope discipline | Pass, scope grew by clarification | Staff management and the idle-lock setting were moved into this slice by the clarify session (spec, Clarifications); the role editor stays in 007. New ideas go to `docs/backlog.md` |
| XII | Phase 2 guard rails | Not applicable | |
| XIII | Premium, consistent design | Pass | Eight new `App*` components added to the gallery with goldens in the same task; every new screen passes the checklist |

Gate result: **pass**. One justified departure from the master plan (Edge Function in Phase 1) is
in Complexity Tracking. Re-checked after Phase 1 design: unchanged.

## Project Structure

### Documentation (this feature)

```text
specs/002-signin-clinic-sync/
├── plan.md              # This file
├── research.md          # Phase 0: decisions and evidence
├── data-model.md        # Phase 1: server and local tables, entities, validation, states
├── quickstart.md        # Phase 1: how to run and validate
├── contracts/
│   ├── server-contract.md   # SQL functions, RLS, Edge Function, sync streams
│   ├── domain-contract.md   # repositories, use cases, services, failures
│   └── ui-contract.md       # routes, gates, shortcuts, components
├── checklists/requirements.md
└── tasks.md             # Created by /speckit-tasks
```

### Source Code (repository root)

```text
lib/
├── app_providers.dart              # + SessionBloc, SyncStatusCubit (real)
├── core/
│   ├── auth/
│   │   ├── domain/                 # entities, params, DeviceRepo, SessionRepo, use cases, validators
│   │   ├── data/                   # device + session data sources, repos, MemberSessionPool,
│   │   │                           # PinHasher, SessionIdentity, auth_constants.dart
│   │   └── manager/                # SessionBloc, ActivityMonitor, DraftRegistry
│   ├── sync/
│   │   ├── domain/                 # SyncStatusEntity, SyncIssueEntity, SyncRepo, use cases
│   │   ├── data/                   # SynapseConnector, UploadClassifier, SyncController, repo
│   │   └── manager/                # SyncStatusCubit
│   ├── db/                         # schema.dart (+ tables), cols/ (+ new files), metadata stamps
│   ├── strings/                    # + auth, devices, staff, settings, sync strings
│   └── widgets/                    # + AppPinField, AppPinPad, AppPersonTile, AppSyncStatus,
│                                   #   AppSyncPanel, AppLockScreen, AppPasswordField, AppInfoRow
└── features/
    ├── sign_in/presentation/       # welcome, register PC, practice data, lock overlay, choose PIN
    ├── settings/                   # domain/data/presentation: This PC, Staff, Clinic
    └── sync_issues/presentation/   # Needs attention list and item sheet

supabase/
├── config.toml
├── migrations/                     # tenancy, members and devices, contacts and events, functions
├── functions/staff-admin/index.ts
├── seed/role_templates.sql
└── tests/                          # pgTAP: isolation per table, merge_contact, devices, staff rules

powersync/
├── sync-config.yaml
├── service.local.yaml
└── docker-compose.yaml

tool/admin.dart                     # create a clinic as a platform admin (research R20)
test/
├── core/auth/  core/sync/          # classifier, hasher, validators, bloc, repos
├── features/sign_in/  settings/  sync_issues/
└── sync/two_devices_test.dart      # tag: sync
env/                                # git-ignored: local.json, dev.json
```

**Structure Decision**: same single project as slice 001. Identity and sync live in `core/` with
their own small domain/data/manager folders because every feature depends on them (the pattern
slice 001 used for alerts and settings); the screens that only exist for them are features. The
`supabase/` and `powersync/` folders are created here, as `docs/SUPABASE.md` planned.

## Implementation order (vertical, one story at a time)

`/speckit-tasks` turns this into tasks grouped by user story. Each step ends with the app running.

| Step | Story | Built through all layers | Tests added first | You can see |
| --- | --- | --- | --- | --- |
| 0 | Setup | `supabase init`; local stack and PowerSync container; `env/` files; `crypto`, `supabase_flutter`; DI sections; manual dashboard steps for dev listed in SUPABASE.md | Stack starts; `supabase test db` runs an empty plan | App still runs exactly as slice 001 |
| 1 | US1 Set up a PC | Migrations: tenancy tables, helpers, roles seed, `create_clinic`, `register_device`, `enroll_member_device`; `staff-admin` `create_clinic`; `tool/admin.dart`; sign-in (name → address), `MemberSessionPool`, `device_registration`, practice-data clearing, `SessionIdentity`, real numbering; welcome, register-PC and practice-data screens; `AppPasswordField`, `AppInfoRow`; This PC | pgTAP: isolation for the tenancy tables, device codes; validators; register-device repo; widget flows | Owner sets up a PC; top bar shows clinic and branch |
| 2 | US2 PIN and lock | `set_my_pin`, `member_sessions`, `PinHasher`, `SessionBloc`, `ActivityMonitor`, lock overlay, choose PIN, change password after reset, Ctrl+L; `AppPinField`, `AppPinPad`, `AppPersonTile`, `AppLockScreen` | Hasher vectors and timing; trivial-PIN table; bloc transitions (five wrong, blocked, idle); widget flow offline | Sign in once, unlock by PIN, idle lock |
| 3 | US4 + US7 Sync | `contacts`, `events` on the server with RLS, triggers, `merge_contact`; publication; sync stream; `trackMetadata` stamps; `SynapseConnector`, `UploadClassifier`, `SyncController`; `server_now` and `lastServerTime` | **Written first**: pgTAP `merge_contact` case table and isolation for contacts/events; classifier table; two-device test (red until the connector works) | Two PCs agree after working offline; another clinic sees nothing |
| 4 | US3 Shared PC | Switch user, `DraftRegistry`, per-member upload routing, sign out of this PC with waiting-changes check, `revoke_member_device` | Connector picks the right member's client; mixed-member queue test; draft guard widget test | Each change recorded as its author on the server |
| 5 | US5 Status | `SyncStatusCubit` from PowerSync status, queue count and issues; `AppSyncStatus`, `AppSyncPanel` | Status mapping table; widget test across the four states | The top bar tells the truth about sync |
| 6 | US6 Needs attention | Parking in `sync_issues`, retry path, discard with reason and `audit_log` (insert-only table), list and item sheet | Parked change does not block others (two-device test case); retry; discard permission; reason required | Refused changes are visible and resolvable |
| 7 | US8 Staff and clinic settings | `staff-admin` member actions and their SQL functions; `set_idle_lock_minutes`; Staff and Clinic screens; offline behaviour | pgTAP last-Owner, permission refusals; repo error-code mapping; widget flows | Owner manages staff and the idle time |
| 8 | Acceptance | Screen checklist on every new screen in four combinations; measures in `notes.md`; glossary; docs | Full suite and `sync` tag green | The slice demo on two PCs |

## Risks specific to this slice

| Risk | Handling |
| --- | --- |
| A refresh-token rotation is lost in a crash, so a member's session dies | Saved before anything else on every refresh (R3); their changes park, not vanish; they sign in again |
| PowerSync upload queue stalls on a permanent error | Classifier parks permanent errors and caps unknown ones at 20 attempts (R6); covered by the two-device test |
| Clock-based conflicts behave oddly on a PC with a wrong clock | Ahead-clocks clamped to arrival (R5); behind-clocks only lose their own edits, which stay in history; case table shared by pgTAP and Dart |
| GoTrue rejects `.invalid` addresses | Constant-only fallback to a no-mail sub-domain (R2) |
| The Edge Function is a second runtime to maintain | One function, thin: it only verifies, calls one SQL function, and maps errors (R19) |
| PIN hash too slow or too fast on real PCs | Iterations stored per hash; measured at step 2 and adjusted (R11) |
| Free PowerSync instance pauses after a week idle during development | Documented in SUPABASE.md §9; the local container is the default for development |
| GitHub Actions still does not run (slice 001, T009) | All checks run locally; the slice does not wait for CI |

## Documentation updated with this plan

- `docs/Master Plan.md` §6.1: `branches.device_seq`, `roles.key`, `members.sign_in_name`,
  `members.must_change_password`, `members.disabled_reason`, `devices.retired_at`,
  `organizations.settings.idle_lock_minutes`; §6.3: `contacts.field_times`; §3: one Edge Function
  in Phase 1 for staff administration.
- `docs/SUPABASE.md`: slice 002 expected migrations and functions, sync streams instead of legacy
  sync rules (§7), local PowerSync container, manual steps for the platform admin, change log.
- `docs/backlog.md`: server copy of "Needs attention" for support; PIN hash only on the member's
  own PCs; idle-lock per branch or per PC.
- `spec.md` FR-008: the PIN hash reaches the clinic's PCs and is offered for unlock only where the
  member signed in (research R11).

## Complexity Tracking

| Departure | Why needed | Simpler alternative rejected because |
| --- | --- | --- |
| Supabase Edge Function in Phase 1 (Master Plan §3 places them in Phase 2) | Creating staff accounts, resetting another person's password and disabling an account need the Auth admin key, which may never be in the app (constitution IV); the clarify session put these actions in this slice | Writing `auth.users` from SQL is undocumented and fragile; doing it by hand for every clinic was refused in clarify |
| `sync_issues` local-only instead of the server table in §6.1 | A refused change never reached the server and may belong to a member with no valid session (R7) | A server table would need an actor for a row about a failed actor; nothing reads it until the admin console (slice 020) |
