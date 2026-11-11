# SYNAPSE Constitution

SYNAPSE is a multi-tenant, offline-first management system for medical facilities (Phase 1), with a
marketing journey engine on the same data (Phase 2) and mobile apps after that. First market: Egypt.

Users: receptionist, accountant, branch manager, owner (custom roles per clinic) and platform admin.
Doctors have profiles, schedules and accounts but do not sign in. Patients are not users.

Source documents: `docs/Master Plan.md` (product, schema, modules), `docs/SYNAPSE — سجل القرارات
والمتطلبات.md` (decision log) and `docs/ARCHITECTURE.md` (code conventions). Where they disagree
with each other or with this file, this file wins (see "Decisions that override the docs").

## Core Principles

### I. Runnable vertical slices (NON-NEGOTIABLE)

- Every spec MUST deliver a screen a person can open and use in the running Windows app. A spec
  that produces only tables, only domain classes or only infrastructure is not allowed.
- Inside a spec, domain, data and presentation are built together, one user story at a time. Tasks
  are grouped by user story, never by layer ("all entities", then "all repositories", then "all
  screens" is forbidden).
- Each user story ends with the app running and the story demonstrable in Arabic and in English.
- Infrastructure is added only when the slice in hand needs it, in the thinnest form that works,
  and thickened by later slices (for example: one seeded Owner role first, the role editor later).
- `main` MUST always build and launch on Windows.

Rationale: one developer, two pilot clinics. Seeing the app early is how wrong assumptions about
reception work are caught while they are cheap to fix.

### II. Offline-first

- Screens read and write the local SQLite database (PowerSync) only. No Phase 1 daily-work screen
  may need the internet. Allowed exceptions: first sign-in on a device, heavy reports, the admin
  console, attachment upload.
- Lists are live queries: a screen updates by itself when local data changes, whether the change
  came from this device or from sync.
- Row ids (UUID) and human numbers (patient code, ticket, invoice, receipt: branch code + device
  letter + serial) are created on the device and never changed afterwards.
- Deletes are soft deletes. Every row stores device time and server arrival time.
- A change the server refuses MUST appear in the "Needs attention" list with a plain explanation
  and the available choices. It is never dropped silently.
- Every feature that writes data MUST have an offline test: write with no connection, reconnect,
  verify the result on a second device or on the server.

### III. Money is append-only

- Invoices, payments, expenses, payouts, earnings, cash days and transfers are insert-only. A
  mistake is corrected by a reversing row with a written reason. Only status columns may change.
- Balances are SQL views or computed queries, never stored columns.
- A doctor's earning is created when money is collected, with a snapshot of the rule used.
- Money is stored and calculated as integer minor units (piastres), never floating point.
- A closed cash day cannot be changed; corrections are entries on a later day.

### IV. The database is the authority

- Every business table has `org_id uuid not null` and Row Level Security. PowerSync sync rules send
  a device only its own organization's rows. An automated test MUST prove two clinics cannot see
  each other's data.
- Rules that must never break (tenant isolation, permissions and limits, totals, numbering
  uniqueness, consent) live in Postgres constraints, RLS and functions. The Dart copy exists only
  for instant feedback, and both sides share the same test cases.
- Permissions are data (`roles.permissions`, `roles.limits`). The app hides what a user cannot do
  and the server checks the same permission again.
- Migrations are append-only SQL files in `supabase/migrations`. A released migration is never
  edited.
- No secrets in the app, in `assets/` or in git. Service keys live only on the server.
- The local database is encrypted. No patient data in logs, URLs or error reports.

### V. Nothing is lost

- Sensitive actions (discount, void, refund, queue move, price override, schedule change, patient
  merge, platform-admin entry into a clinic) require a reason and write one `audit_log` row with
  who, when and why.
- Every booking, visit, diagnosis and payment writes an append-only row in `events`, from the first
  slice that creates them, so Phase 2 starts with real history.
- Risky actions start as a draft, need a reason, or need approval.

### VI. The reception UX contract

- A receptionist with basic education MUST be able to use any screen without training. Acceptance
  test for each release: a new person registers, books, checks in and collects from one patient
  without help.
- Plain everyday words from one approved glossary per language. Any field that can confuse has a
  short hint beside it.
- The most frequent actions (new patient, book, check in, collect, queue) are the largest and first
  on screen, each with a keyboard shortcut. Rare actions sit in menus.
- The system says the next step (guided steps). A Save button that cannot save says what is
  missing, in plain words.
- Desktop first: designed for a PC with keyboard and mouse above 900 px; adapts to tablet below it
  with touch targets of at least 48 dp. A screen gets separate desktop and tablet widgets only when
  the layout truly differs; the logic underneath is shared. Phone layouts come later in the same
  code, so no screen may assume a minimum width in its logic.

### VII. Arabic and English from the first screen

- No user-visible text inside widgets, cubits or failures. Every string is a semantic dotted key
  (`patients.quick_register.title`) declared in `core/strings/<feature>_strings.dart` and stored in
  `assets/translations/ar.json` and `en.json`, rendered with `easy_localization`.
- A test MUST fail the build when the two JSON files do not have identical keys, or when a
  `<Feature>Strings` constant has no entry.
- Layout uses directional APIs only (`EdgeInsetsDirectional`, `AlignmentDirectional`, start/end).
  Every screen is checked in RTL and LTR.
- Numbers, dates and money are formatted through one helper that respects the language.
- Adding a language is adding one JSON file.

### VIII. Feature-first clean architecture

- `lib/core/` for shared code and `lib/features/<feature>/` with exactly three layers: `domain/`,
  `data/`, `presentation/`. Dependency direction: presentation → domain ← data.
- Domain is pure Dart: no Flutter, Supabase, PowerSync or SQLite imports. Presentation never
  imports `data/`. A feature may use another feature's domain, never its data or presentation.
- Entities are immutable `Equatable` classes with `copyWith`. Models extend entities and own all
  row and JSON conversion. Table and column names are constants, never raw strings.
- Data sources throw. Repositories return `Either<Failure, T>` (dartz) for one-shot actions and
  `Stream<Either<Failure, T>>` for live queries, through one shared executor. The executor MUST
  NOT check connectivity before a local read or write.
- One use case class per action (`<Verb><Name>Usecase`), including pass-through ones. Cubits call
  use cases only.
- State is `flutter_bloc`: Cubits by default, Bloc with events only for flows with many overlapping
  events. A list cubit subscribes to a watch use case and cancels the subscription in `close()`.
  Cubits never touch `BuildContext`, navigation or snack bars.
- Dependencies are registered in `get_it` by abstract type. `getIt` is read only in the composition
  root (app providers and route builders). Only app-wide cubits are provided globally; the rest are
  provided at the route.
- Screens are built from shared `App*` widgets and design tokens (`AppColors`, `AppSizes`). No raw
  colors, magic numbers or asset paths in screens. Screen files stay under 300 lines and data
  sources under 400.
- A new package needs a reason written in the spec's plan. No second state manager, DI container,
  router or HTTP client.

### IX. Generic core, vertical presets

- Core tables speak of contacts, departments, catalog items, visits and events. A clinic is a
  preset: labels, specialties, services, role templates, and later starter tags and journeys.
- No vertical-specific or specialty-specific column or branch in core code. Dental, dermatology and
  physiotherapy differences are seed data and settings.

### X. Tests are part of the slice

- pgTAP tests for RLS isolation and money rules.
- Unit tests for every use case with real logic (pricing, doctor share, queue order, numbering),
  for repositories (success and each failure) and for cubits (state sequence).
- One widget test per main flow, and the offline test from Principle II.
- For money (visits, invoices, payments, cash day) and for sync, tests are written before the code.
- `dart format`, `flutter analyze` with zero issues and `flutter test` pass before a task is marked
  done.

### XI. Scope discipline

- Build what the two pilot clinics need. Scope is the current spec only; every other idea goes to
  `docs/backlog.md`, not into the code.
- Simplicity over cleverness: one database, one backend, one Flutter codebase. No microservices,
  message brokers or custom servers.
- Near-zero running cost: free tiers while building and piloting.

### XII. Phase 2 guard rails

- Consent and opt-out are checked when a message is queued and again when it is sent. Marketing
  templates are never sent to a channel whose consent is `unknown`.
- Message statuses only move forward.
- The engine runs on the server only. Events recorded offline trigger automation when they arrive;
  a message whose moment has passed is skipped, not sent late.

## Technology and Structure

| Concern | Choice |
| --- | --- |
| App | Flutter, one codebase: Windows desktop first, tablet-adaptive, phones later |
| Local data and sync | PowerSync (SQLite on each device) |
| Backend | Supabase: Postgres, Auth, RLS, Storage, Realtime, `pg_cron`; Edge Functions in Phase 2 |
| State | `flutter_bloc` |
| Dependency injection | `get_it` |
| Errors | `dartz` `Either<Failure, T>` |
| Value equality | `equatable` |
| Routing | `go_router` |
| Translations | `easy_localization`, JSON per language |
| Printing | `pdf` + `printing`, generated on the device |
| Staff notifications | Supabase Realtime + local notifications (no Firebase Messaging on Windows) |
| Tests | `flutter_test`, `mocktail`, `bloc_test`, pgTAP |

Repository layout: the Flutter project stays at the repository root.

```text
lib/core/            sync, auth, strings, theme, router, widgets, failure, usecases, printing, utils
lib/features/<f>/    domain/  data/  presentation/
assets/translations/ ar.json, en.json
supabase/migrations/ all SQL: tables, RLS, functions, views, cron jobs
supabase/seed/       presets: specialties, role templates
supabase/tests/      pgTAP
powersync/           sync rules
specs/               Spec Kit output, one folder per spec
docs/                master plan, decision log, architecture guide, backlog.md
```

### Decisions that override the docs

| Topic | Decision | Replaces |
| --- | --- | --- |
| State, DI, errors | `flutter_bloc`, `get_it`, `dartz` | Riverpod and `freezed` in Master Plan §11 |
| Translations | `easy_localization` JSON with `<Feature>Strings` | ARB files in Master Plan §2, §11, §12 |
| Use cases | One class per action, always | "Only where the logic is real" in Master Plan §11 |
| Routing | `go_router` | Named routes with `onGenerateRoute` in ARCHITECTURE.md §6.2 |
| Backend names | Supabase, PowerSync, RLS, Postgres failure mapper | Firebase, Firestore rules in ARCHITECTURE.md |
| Connectivity check | None before local reads and writes | `RepoExecutor` network check in ARCHITECTURE.md §4.2 |
| List cubits | Subscribe to live queries | Fetch-and-cache cubits in ARCHITECTURE.md §4.4 |
| Project location | Flutter at repository root | `app/` folder in Master Plan §11 |
| Spec order | Vertical slices below | Foundation-first order in Master Plan §12 |

## Delivery Workflow

One Spec Kit cycle per slice: specify, clarify, plan, tasks, analyze, implement. Each slice ends
with a demo in the running app before the next one starts.

**Slice order to a full reception day (Release 1A)**

| # | Slice | You can see |
| --- | --- | --- |
| 001 | App shell and patients on the local database | Launch the app in Arabic or English, quick-register a patient, search instantly |
| 002 | Sign-in, clinic, device and sync | Two PCs edit different patients offline, reconnect, and both show both; two clinics cannot see each other |
| 003 | Services, prices and doctors | The clinic's price list and its doctors with working hours |
| 004 | Booking and queue | Book a patient, check in, call next, reorder with a reason |
| 005 | Visit, invoice and collection | Record a visit, collect a part payment, print a PDF receipt, all offline |
| 006 | Cash day and Today screen | Open and close the day; the five large actions on one home screen |

After 006 the remaining 1A work is thickening, each still a runnable slice: full patient profile,
alerts, family and merge; roles editor, limits and approvals; licence states and PIN unlock;
remaining booking policies and conflicts; doctor absence; setup wizard; guided steps. Then Release
1B, 2A and 2B follow the module list in the Master Plan, re-cut the same way.

**Rules for every slice**

- The plan's Constitution Check lists each principle above as pass or as a justified exception.
- Tables, RLS policies, sync rules and seed data are added only for what the slice shows.
- Thin versions of cross-cutting parts are allowed early (`org_id` on every table and the audit and
  event writes are required from the slice that first needs them; their management screens are not).
- A release ends at a gate tested in a real clinic. The next release does not start until it passes.

## Governance

- This constitution overrides every other document and habit in the repository. A spec, plan or
  task that conflicts with it is wrong until the constitution is amended.
- Amendment: change this file in its own commit with the reason, bump the version, and update the
  affected docs in `docs/` in the same change.
- Versioning: MAJOR when a principle is removed or redefined, MINOR when a principle or section is
  added or materially expanded, PATCH for wording.
- Compliance: `/speckit-analyze` runs before `/speckit-implement` on every slice, and every review
  checks the principles. An exception is written in the plan's Complexity Tracking with its reason.
- `docs/ARCHITECTURE.md` is the day-to-day coding guide where it does not conflict with the table
  "Decisions that override the docs".

**Version**: 1.0.0 | **Ratified**: 2026-11-11 | **Last Amended**: 2026-11-11
