# SYNAPSE Constitution

SYNAPSE is a multi-tenant, offline-first management system for medical facilities (Phase 1), with a
marketing journey engine on the same data (Phase 2) and mobile apps after that. First market: Egypt.

Users: receptionist, accountant, branch manager, doctor, owner (custom roles per clinic) and platform admin.
Doctors may sign in for the room screen and their own day only; all other doctor data stays managed by
the owner. Patients are not users.

Source documents: `docs/Master Plan.md` (product, schema, modules), `docs/SYNAPSE — سجل القرارات
والمتطلبات.md` (decision log), `docs/ARCHITECTURE.md` (code conventions) and
`docs/DESIGN_SYSTEM.md` (look, components, interaction) and `docs/SUPABASE.md` (backend runbook).
Where any of them disagrees with this file, this file wins.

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
  console, attachment upload, sending a message to a patient.
- Lists are live queries: a screen updates by itself when local data changes, whether the change
  came from this device or from sync.
- Row ids (UUID) and human numbers (patient code, ticket, invoice, receipt: branch code + device
  letter + serial) are created on the device and never changed afterwards.
- Deletes are soft deletes. Every row stores device time and server arrival time.
- A non-money change the server refuses MUST appear in the "Needs attention" list with a plain
  explanation and the available choices. It is never dropped silently. Money rows follow
  Principle III.
- Staff alerts (approval requests, conflicts, items to review, tasks) are synced rows shown in an
  in-app alerts list, so they work offline. An operating-system toast is an optional extra.
  Supabase Realtime is not required in Phase 1.
- Every feature that writes data MUST have an offline test: write with no connection, reconnect,
  verify the result on a second device or on the server.

### III. Money is append-only

- Invoices, payments, expenses, payouts, earnings, cash days and transfers are insert-only. A
  mistake is corrected by a reversing row with a written reason. Only status columns may change.
- Balances are SQL views or computed queries, never stored columns.
- A doctor's earning is created when money is collected, with a snapshot of the rule used.
- Money is stored and calculated as integer minor units (piastres), never floating point.
- The server MUST NOT refuse or discard a well-formed money row from a member of the clinic for
  breaking a business rule (limit exceeded, missing permission, closed day, disabled account,
  expired licence). It keeps the row and writes a `review_flags` row; the owner accepts it or
  reverses it with a reason, and both are logged. The device prevents what it can beforehand.
- Uploading a money row twice has no effect (the row id is the key).
- A cash day opens and closes offline. A drawer is used from one device; drawer money carries the
  id of the cash day it was taken in (`cash_day_id`), and belongs to that day by the id, never by
  its clock time. Closing inserts a closing row. A row that arrives for an already closed day is
  kept and flagged as a late entry.
- A closed cash day cannot be changed; corrections are entries on a later day.
- The app MUST refuse to open a cash day when the device clock is earlier than the last server
  time it has seen.

### IV. The database is the authority

- Every business table has `org_id uuid not null` and Row Level Security. PowerSync sync rules send
  a device only its own organization's rows. An automated test MUST prove two clinics cannot see
  each other's data.
- Rules that must never break (tenant isolation, permissions and limits, totals, numbering
  uniqueness, consent) live in Postgres constraints, RLS and functions. The Dart copy exists only
  for instant feedback, and both sides share the same test cases.
- Permissions are data (`roles.permissions`, `roles.limits`). The app hides what a user cannot do
  and the server checks the same permission again.
- Every action a person can take belongs to a permission key in the catalogue. A spec that adds a
  screen or an action names its key (new or reused), states for every preset role (owner,
  receptionist, accountant, branch_manager, doctor, room_assistant, cashier) whether it holds the key,
  adds the picker title and hint in every language file (en, ar, ar-EG, ar-EG-male, ar-SA), and checks
  the key on the server (or records why the action never reaches the server).
  `supabase/tests/fixtures/permissions.json` is the single matrix; `permission_matrix_test.dart` and
  `permission_matrix.test.sql` fail when a key lacks a preset decision, a translation, a place in the
  role editor or a server check, and the presets on the server are generated from it
  (`tool/gen_permission_sql.py`). Live clinics receive a new key in the same migration: the owner's
  role always, other roles where the key was split from one they already hold. Code never tests a
  role key to grant access; owner-only powers are permission keys marked owner-only.
- Identity: each staff member signs in online once on each device and afterwards unlocks with a
  personal PIN, which works offline. Every row records the member who wrote it (`updated_by`), and
  each change is uploaded with that member's own session. The server MUST take the actor from the
  session, never from a value the app sends.
- Sessions and the local database key are kept in the operating system's secure store. Five wrong
  PINs require the full sign-in; the app locks after idle time.
- Migrations are append-only SQL files in `supabase/migrations`. A released migration is never
  edited.
- `docs/SUPABASE.md` is the single runbook for the backend. Any task that touches Supabase or the
  PowerSync connection (a table, policy, function, sync rule, dashboard setting, command, key
  location, or a problem and its fix) MUST record it there in the same commit, following the
  conventions in that file. Schema, policies and functions are never changed by hand in the
  dashboard.
- No secrets in the app, in `assets/` or in git. Service keys live only on the server.
- The local database is encrypted. No patient data in logs, URLs or error reports.
- Local encryption and Windows notifications MUST be proven in a Windows build in slice 001,
  before any later slice depends on them.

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
- For the growth engine (specs 016 to 018) tests cover the risky logic only: receiving messages,
  tenant isolation, matching leads and patients, engagement and temperature, tag rules, the flow
  engine and its sending guards. The rules above are unchanged for Phase 1 modules.

### XI. Scope discipline

- Build what the two pilot clinics need. Scope is the current spec only; every other idea goes to
  `docs/backlog.md`, not into the code.
- Simplicity over cleverness: one database, one backend, one Flutter codebase. No microservices,
  message brokers or custom servers.
- Near-zero running cost: free tiers while building and piloting.

### XII. Phase 2 guard rails

- The default is to send. A number with no recorded permission is a warning shown to the person
  who builds the flow, never a block. A person marked "do not message", or who wrote "stop",
  receives no system message; this is checked when a message is queued and again when it is sent.
- Message statuses only move forward.
- The engine runs on the server only. Events recorded offline trigger automation when they arrive;
  a message whose moment has passed is skipped, not sent late.

### XIII. Premium, consistent design

- `docs/DESIGN_SYSTEM.md` is binding for every screen and every printed document.
- Screens are built only from shared `App*` components and design tokens (colour, type, spacing,
  radius, depth, motion). A missing token or component is added to the design system and to the
  component gallery first, then used. An automated check fails the build on raw colours, raw text
  styles, left/right insets and literal text inside `lib/features`.
- Light and dark themes, Arabic and English, desktop and tablet are supported by every shared
  component from the task that creates it.
- The component gallery is a running screen, available in all builds; its sample-data tools (fill a
  test clinic, sample data) are only in debug builds. Core components have golden tests in
  light and dark, Arabic and English.
- Every colour pair meets WCAG AA contrast. Meaning is never carried by colour alone. Everything
  reachable by mouse is reachable by keyboard.
- A local action responds within 100 ms and never shows a spinner.
- A screen is done only when it passes the screen checklist in the design system (§13).

Rationale: the receptionist looks at this product all day and the owner judges it in the first
minute. Consistency is what makes it feel premium, and consistency only survives when it is
enforced by tokens, shared components and checks rather than by taste.

## Technology and Structure

| Concern | Choice |
| --- | --- |
| App | Flutter, one codebase: Windows desktop first, tablet-adaptive, phones later |
| Local data and sync | PowerSync (SQLite on each device) |
| Backend | Supabase: Postgres, Auth, RLS, Storage, `pg_cron`; Edge Functions in Phase 2 |
| State | `flutter_bloc` |
| Dependency injection | `get_it` |
| Errors | `dartz` `Either<Failure, T>` |
| Value equality | `equatable` |
| Routing | `go_router` |
| Translations | `easy_localization`, JSON per language |
| Printing | `pdf` + `printing`, generated on the device |
| Staff alerts | In-app list fed by synced rows; `flutter_local_notifications` for the Windows toast |
| Secure storage | `flutter_secure_storage` (sessions, database key) |
| Icons and fonts | `lucide_icons_flutter`; interface fonts Space Grotesk, Inter, Noto Kufi Arabic and JetBrains Mono; IBM Plex Sans and IBM Plex Sans Arabic for printed documents; all bundled (works offline, no runtime download) |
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
docs/                master plan, decision log, architecture guide, design system, Supabase
                     runbook, backlog.md
```

### Settled decisions

These were open or contradictory in earlier drafts. The docs were aligned with them on 2026-11-11.

| Topic | Decision |
| --- | --- |
| State, DI, errors | `flutter_bloc`, `get_it`, `dartz` (not Riverpod) |
| Translations | `easy_localization` JSON with `<Feature>Strings` keys (not ARB) |
| Use cases | One class per action, always |
| Routing | `go_router` |
| Lists | Cubits subscribe to live queries; no fetch-and-cache |
| Connectivity | Never checked before local reads and writes |
| Project location | Flutter at the repository root |
| Who acted | Taken from the uploading member's session |
| Money that breaks a rule | Kept and flagged, never refused |
| Cash day | Opens and closes offline; membership by `cash_day_id` |
| Staff alerts | Synced rows in an in-app list |

## Delivery Workflow

One Spec Kit cycle per slice: specify, clarify, plan, tasks, analyze, implement. Each slice ends
with a demo in the running app before the next one starts.

**Release 1A · Reception day** (dental pilot). Two booking policies (fixed time, walk-in and their
mix), two fixed roles (Owner, Receptionist), and the clinic is set up by us.

| # | Slice | You can see |
| --- | --- | --- |
| 001 | App shell and patients on the local database | The designed shell and component gallery; launch in Arabic or English; quick-register a patient and search instantly. Encryption and notifications proven on Windows |
| 002 | Sign-in, clinic, device and sync | Sign in, unlock by PIN, switch user; two PCs edit different patients offline, reconnect, and both show both; two clinics cannot see each other |
| 003 | Services, prices and doctors | The clinic's price list and its doctors with working hours |
| 004 | Booking and queue | Book a patient, check in, call next, reorder with a reason |
| 005 | Visit, invoice and collection | Record a visit, collect a part payment, print a PDF receipt, all offline; a rule-breaking row appears under "To review" |
| 006 | Cash day and Today screen | Open and close the day offline; the five large actions on one home screen |

**Release 1A+ · Reception complete** (multi-specialty pilot)

| # | Slice |
| --- | --- |
| 007 | Roles, limits and approvals |
| 008 | Licence states |
| 009 | Full patient profile: alerts, family, timeline, merge |
| 010 | All booking policies and conflicts |
| 011 | Doctor absence |
| 012 | Setup wizard |
| 013 | Guided steps engine |

Releases 1B, 2A and 2B follow the slice list in Master Plan §12, cut the same way.

**Rules for every slice**

- The plan's Constitution Check lists each principle above as pass or as a justified exception.
- Tables, RLS policies, sync rules and seed data are added only for what the slice shows.
- A plan that touches the backend lists its Supabase steps, including the manual dashboard steps
  for the owner, and `docs/SUPABASE.md` is updated before the slice is called done.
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
- `docs/ARCHITECTURE.md` is the day-to-day coding guide and `docs/DESIGN_SYSTEM.md` the day-to-day
  design guide. Both are subordinate to this file.

**Version**: 1.6.0 | **Ratified**: 2026-11-11 | **Last Amended**: 2026-11-27
