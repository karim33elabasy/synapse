---
description: "Task list for slice 002: sign-in, clinic, device and sync"
---

# Tasks: Sign-in, Clinic, Device and Sync

**Input**: Design documents from `specs/002-signin-clinic-sync/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md) (with Clarifications), [research.md](research.md), [data-model.md](data-model.md), [contracts/server-contract.md](contracts/server-contract.md), [contracts/domain-contract.md](contracts/domain-contract.md), [contracts/ui-contract.md](contracts/ui-contract.md), [quickstart.md](quickstart.md)

**Tests**: Included. The constitution (Principle X) makes tests part of every slice, and for sync
the tests are written **before** the code. Inside a story, write the listed tests first, see them
fail, then implement.

**Organization**: grouped by user story; each story is built through server, domain, data and
presentation together and ends with the app running (constitution, Principle I). Story order
follows the plan's "Implementation order": US1 → US2 → US4 → US7 → US3 → US5 → US6 → US8.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: the user story the task belongs to (US1 … US8)
- **(Karim)**: a manual step only the owner can do (dashboard, password, real PC). Write the exact
  steps for him, stop, and continue with tasks that do not depend on it.

## Rules for every task (read before starting)

- **Do not redesign.** The decisions are in `research.md` (R1–R20) and the contracts. If a task
  seems to contradict them, stop and say so instead of choosing a new design.
- Follow `docs/ARCHITECTURE.md`, `docs/DESIGN_SYSTEM.md` and `docs/SUPABASE.md` §4 exactly.
  Absolute `package:synapse/…` imports. No text, colour, size, table or column literal in a screen.
- **Server**: every schema change is a new file made with `supabase migration new <name>` in
  `supabase/migrations/`, committed, then applied (`supabase db reset` locally, or the Supabase
  MCP `apply_migration` on the dev project with the **same SQL as the file**). A migration that
  has reached the cloud is never edited. RLS is enabled in the same migration that creates the
  table. `security definer` functions always `set search_path = ''` and use qualified names.
- **Every Supabase step updates `docs/SUPABASE.md` in the same commit**: §1 Status, §8 slice 002
  (tick checkboxes with the date), §10 Change log. Remove a "(verify)" mark only after running it.
- **Never** put a secret (service role key, database password, passwords, PINs, tokens) in git,
  in a doc or in a log. `env/` is git-ignored.
- Every new user-visible string: a constant in the named `*Strings` class, entries in
  `assets/translations/ar.json` and `en.json`, and the term in `docs/glossary.md`.
- Every new `App*` component supports light/dark, RTL/LTR, desktop/touch density and its states,
  and is added to the gallery and to goldens in the same task.
- A task is done when `dart format .`, `flutter analyze` (zero issues),
  `dart run tool/check_ui_rules.dart` and `flutter test` pass, the app still launches, and (for
  server tasks) `supabase test db` passes. Commit after each task or small group.

## Path Conventions

Single Flutter project at the repository root. New folders: `supabase/`, `powersync/`, `env/`
(git-ignored). Paths are relative to the repository root.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: a backend folder, a local stack, environment config and packages, with the app still
running exactly as slice 001.

- [X] T001 Run `supabase init` at the repository root to create `supabase/config.toml`; in it set `[auth] enable_signup = false`, `[auth.email] enable_confirmations = false`, and leave refresh-token rotation on; create empty folders `supabase/seed/`, `supabase/tests/`, `supabase/functions/`; record the Supabase CLI version in a new `specs/002-signin-clinic-sync/notes.md` (same style as `specs/001-app-shell-patients/notes.md`)
- [X] T002 [P] Create `powersync/docker-compose.yaml` (service `powersync` from image `journeyapps/powersync-service` with a pinned stable tag, port 8080, env `POWERSYNC_CONFIG_B64` and `POWERSYNC_SYNC_CONFIG_B64`), `powersync/service.local.yaml` (replication connection to the local Supabase Postgres with `sslmode: disable` as its **own key**, client auth via the local Supabase JWKS URL, storage in the same Postgres or a second container) and a placeholder `powersync/sync-config.yaml` with `config:\n  edition: 3\nstreams: {}`; add a short "Local PowerSync" subsection under `docs/SUPABASE.md` §6 with the start command
- [X] T003 [P] Add `lib/core/config/app_env.dart`: class `AppEnv` with `static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL')`, `supabaseAnonKey`, `powerSyncUrl`, and `bool get isConfigured`; create `env.example.json` at the repository root (not inside the git-ignored `env/`) with the three keys and empty values, and document `--dart-define-from-file=env/<name>.json` in `README.md`
- [X] T004 Add packages with `flutter pub add supabase_flutter crypto` (reasons: plan research R18); run `flutter pub get`; app still launches with no env file (Supabase is not initialised when `AppEnv.isConfigured` is false)
- [X] T005 [P] Add `delete(String key)` and `readAll(String prefix)` to `SecureStore` in `lib/core/utils/secure_store.dart` and to `test/helpers/in_memory_secure_store.dart`, with a unit test in `test/core/utils/secure_store_test.dart`
- [ ] T006 (Karim; Claude did the MCP parts on 2026-11-12, two dashboard ticks remain in `docs/SUPABASE.md` §8) Write in `docs/SUPABASE.md` §8 the exact steps to: create the Supabase account and the `synapse-dev` project in an EU region on the free plan, enable the Email provider, turn public sign-ups off, keep refresh tokens without time limit, confirm the new asymmetric JWT signing keys, and put the URL and anon key into `env/dev.json`. If the Supabase MCP is attached, do the parts it can do, tick them with the date, and leave only the rest for Karim

**Checkpoint**: `supabase start` works locally (or the dev project exists); the app runs unchanged.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: the tenancy tables, helpers, roles and the identity seams every story needs.

**⚠️ CRITICAL**: no user story work starts until this phase is complete.

### Server foundation

- [X] T007 Migration `create_shared_helpers`: functions `public.stamp_server_received_at()` and `public.forbid_change()` exactly as `docs/SUPABASE.md` §5.3 and §5.4
- [X] T008 Migration `create_tenancy`: tables `organizations`, `branches`, `roles`, `members`, `devices`, `member_devices`, `platform_admins` with the columns, types and rules in `data-model.md` "Server tables", quoting these constraints: `organizations.name` 2–80 chars; `settings` default `{"idle_lock_minutes": 5}` with a check that `idle_lock_minutes` is an integer 1–30; `branches.code` "2 to 4 upper-case Latin letters; unique per org"; `branches.device_seq integer not null default 0`; `roles.key` in (`owner`,`receptionist`) unique per org; `members.sign_in_name` matching `^[a-z][a-z0-9.-]{2,31}$` with a unique index across all orgs; `members.user_id` unique; `devices.code` unique per `branch_id`; `member_devices` unique open pair `(member_id, device_id) where revoked_at is null`; index `org_id` on every table; `server_received_at` trigger on each; RLS enabled on every table **in this migration** with only the select policies in `contracts/server-contract.md` "RLS summary" (no insert/update/delete policies: these tables are written by functions only)
- [X] T009 Migration `create_tenant_functions`: `my_org_ids()`, `my_member_id(uuid)` (as `docs/SUPABASE.md` §5.1), `has_permission(p_org_id uuid, p_key text) returns boolean` (reads the caller's active member's role `permissions ->> p_key = 'true'`), `is_platform_admin() returns boolean`; all `stable security definer set search_path = ''`
- [X] T010 [P] Seed `supabase/seed/role_templates.sql`: a function `public.role_templates()` returning the two rows `owner` and `receptionist` with `permissions` exactly as `data-model.md` "Permissions" (owner: all true; receptionist: only `patients.view`, `patients.create`, `patients.edit` true)
- [X] T011 Migration `create_audit_log`: table `audit_log` as `data-model.md` (`action` check list, `reason` required for `member_disabled` and `sync_change_discarded` by a check constraint), insert-only trigger `forbid_change`, RLS: no select for `authenticated`; insert policy from `contracts/server-contract.md` (`actor_member_id = my_member_id(org_id)`, `updated_by = my_member_id(org_id)`, and `has_permission(org_id,'sync.discard')` when `action = 'sync_change_discarded'`)
- [X] T012 Migration `create_clinic_function`: `public.create_clinic(p_name text, p_branches jsonb, p_owner_user_id uuid, p_owner_display_name text, p_owner_sign_in_name text) returns uuid` (`security definer`, callable only when `is_platform_admin()` or by `service_role`): inserts the organization, the branches, the two roles from `role_templates()`, and the Owner member, in one transaction; raises `P0001` with message `not_allowed` otherwise
- [X] T013 pgTAP `supabase/tests/tenancy_isolation.test.sql` (pattern `docs/SUPABASE.md` §5.6): two clinics with one member each; clinic A's member sees only its own `organizations`, `branches`, `roles`, `members`, `devices` rows; cannot insert or update any of them; a disabled member (`is_active = false`) sees nothing; `member_devices`, `platform_admins`, `audit_log` return nothing to `authenticated`
- [X] T014 [P] pgTAP `supabase/tests/create_clinic.test.sql`: platform admin creates a clinic with two branches; roles exist with the seeded permissions; a non-admin call raises `not_allowed`
- [X] T015 Edge Function `supabase/functions/staff-admin/index.ts` with only the action `create_clinic` for now (contract: `contracts/server-contract.md` "Edge Function"): verify the caller's JWT, require `is_platform_admin()`, create the Auth user for the first Owner with the internal address `<sign_in_name>@staff.synapse.invalid` (research R2) and `email_confirm: true`, then call `public.create_clinic` with the service-role client; on any failure after the user was created, delete that user; return `{ "code": … }` errors only, never stack traces
- [ ] T016 (verify) Prove research R2 against the real Auth: run `create_clinic` once (needs a platform admin, so run it after T018 on the dev project, or with the service role on the local stack); if GoTrue refuses the `.invalid` domain, switch the constant to the fallback sub-domain in both `index.ts` and `lib/core/auth/data/auth_constants.dart` (T024), and record the result in `research.md` R2 and `docs/SUPABASE.md` §9
- [X] T017 [P] `tool/admin.dart`: `dart run tool/admin.dart --env <local|dev> create-clinic --name … --branch "Name:CODE" (repeatable) --owner-name … --owner-login … --owner-password …`; reads URL and anon key from `env/<env>.json`; asks for the platform admin's sign-in name and password on stdin (never as arguments); signs in, calls `staff-admin` `create_clinic`, prints the clinic id
- [ ] T018 (Karim) Document and do once per environment: create your own platform-admin Auth user (dashboard "Add user" with the internal address of your sign-in name) and insert its `user_id` into `platform_admins`; tick in `docs/SUPABASE.md` §8 with the date; also write the clinic-creation procedure (FR-036c: the `tool/admin.dart` command, what to hand the owner, how to check it worked) in `docs/SUPABASE.md` §8

### App foundation

- [X] T019 [P] Add table names to `lib/core/db/tables.dart` (`organizations`, `branches`, `roles`, `members`, `devices`, `auditLog`, `memberSessions`, `deviceRegistration`, `syncIssues`) and one cols file per table in `lib/core/db/cols/` with exactly the columns in `data-model.md` "Local tables on the PC"
- [X] T020 Extend `lib/core/db/schema.dart`: synced read-only tables `organizations`, `branches`, `roles`, `members`, `devices` (only the columns the sync stream sends, `contracts/server-contract.md`); `contacts` and `events` gain `Column.text('server_received_at')` and `trackMetadata: true`; `audit_log` with `insertOnly: true, trackMetadata: true`; local-only `member_sessions`, `device_registration`, `sync_issues`; update `test/core/db/` schema test
- [X] T021 [P] Domain enums with `value` / `fromValue` and a safe default in `lib/core/auth/domain/entities/`: `RoleKey` (`owner`, `receptionist`; unknown → `receptionist`), `Permission` (the keys in `data-model.md` "Permissions"; unknown → null); entities `ClinicEntity`, `BranchEntity`, `DeviceRegistrationEntity`, `MemberEntity`, `SignedInMemberEntity`, `CurrentMember` (with `bool can(Permission p)`) exactly as `data-model.md` "Domain entities"; unit tests for the enums
- [X] T022 [P] New failures in `lib/core/failure/failure.dart` and exceptions, exactly the table in `contracts/domain-contract.md` "Failures (new)"; extend `FailureMapper` for Supabase `AuthException`, `PostgrestException`, `FunctionException` and `TimeoutException`/`SocketException` → `NeedsInternetFailure`; tests in `test/core/failure/` (one per mapping; no server message ever reaches `messageKey`)
- [X] T023 [P] Strings classes `lib/core/strings/auth_strings.dart`, `devices_strings.dart`, `staff_strings.dart`, `settings_strings.dart`, `sync_strings.dart` with the keys named in `data-model.md` "Validation rules" and `contracts/domain-contract.md` "Failures"; Arabic and English entries; glossary terms in `docs/glossary.md` (sign in, sign-in name, password, PIN, lock, switch user, this PC, staff, needs attention, up to date, working offline, changes waiting)
- [X] T024 `lib/core/auth/data/auth_constants.dart`: `staffEmailDomain`, `String emailForSignInName(String name)`, session key prefix `session.`; `lib/core/auth/domain/validators/auth_validators.dart`: sign-in name, password, PIN, PC name, display name, idle minutes, reason, with the exact rules in `data-model.md` "Validation rules"; test table `test/core/auth/auth_validators_test.dart` (include Arabic letters → keyboard hint; `0000`, `1234`, `9876`, `111111` refused; `2580` accepted)
- [X] T025 `MemberSessionPool` in `lib/core/auth/data/member_session_pool.dart` (research R3): `Future<void> restoreAll()`, `SupabaseClient? clientFor(String memberId)`, `Future<SupabaseClient> signIn(String memberId, String email, String password)` (the member id is a parameter because the session is stored under `session.<member_id>` and a member id is not the Auth user id), `Future<void> remove(String memberId)`, `List<String> get memberIds`, `Stream<String> get sessionLost`, `Future<bool> recoverPending(String memberId)`; one non-singleton `SupabaseClient` per member; session JSON saved to `SecureStore` under `session.<member_id>` **inside** the `onAuthStateChange` handler on every `tokenRefreshed`/`signedIn` before anything else; no network needed to restore; unit tests with a fake client factory in `test/core/auth/member_session_pool_test.dart`
- [ ] T026 (verify) Prove research R3 on a real dev project: restore a saved session on a non-singleton client after an app restart with the network off, then refresh when online; write the result in `research.md` R3 and remove the mark
- [X] T027 `SessionIdentity implements CurrentIdentity` in `lib/core/auth/data/session_identity.dart` (research R17): reads `device_registration` and the unlocked member; throws `NoActiveMemberException` when no member is unlocked; register it in `lib/core/utils/services_locator.dart` in place of `TemporaryIdentity` (keep `TemporaryIdentity` for tests and the gallery); reorder DI sections to: Core → Secure storage → Database and sync → Auth → data sources → repositories → use cases
- [X] T028 `PowerSyncAppDatabase.insert/update` write `_metadata` as JSON `{"m": memberId, "t": device time ISO-8601}` on tables with metadata (research R4); `NumberingService` counter key `contact:<branchCode>-<deviceCode>`; extend `test/core/db/` tests: metadata present on every write; numbering with real codes

**Checkpoint**: `supabase test db` green for tenancy; the app builds with the new seams and still
works offline on the temporary identity in tests.

---

## Phase 3: User Story 1 — Set up a reception PC for the clinic (Priority: P1) 🎯 MVP

**Goal**: the Owner signs in on a new PC, registers it to a branch with a name, and gets a unique
device code; practice data from slice 001 is removed after confirmation.

**Independent Test**: quickstart "US1 Set up a PC" and "US1 negative".

### Tests for User Story 1 (write first)

- [ ] T029 [P] [US1] pgTAP `supabase/tests/register_device.test.sql`: codes `A`, `B`, … in order per branch; 27th device gets `AA`; a retired device's code is never reused; a receptionist call raises `not_allowed`; `audit_log` row `device_registered` written
- [ ] T030 [P] [US1] Repo tests `test/core/auth/device_repo_test.dart` with a fake RPC client: `registerDevice` clears practice data **before** calling `register_device`, stores `device_registration`, empties `local_counters`; `NotAllowedFailure` for `not_allowed`; `NeedsInternetFailure` on timeout
- [ ] T031 [P] [US1] Widget tests `test/features/sign_in/welcome_flow_test.dart`: sign-in screen only when unregistered; offline sign-in shows "needs the internet"; receptionist sees "owner must set up this PC"; owner sees the branch list then the practice-data confirmation (only when practice data exists) then This PC; both languages

### Implementation for User Story 1

- [ ] T032 [US1] Migration `create_device_functions`: `register_device(p_branch_id uuid, p_name text, p_app_version text) returns table(device_id uuid, code text, org_id uuid, branch_code text)` (locks the branch row, increments `device_seq`, converts to spreadsheet letters: 1 → `A` … 26 → `Z`, 27 → `AA`; requires `has_permission(org,'devices.register')` or `is_platform_admin()`; name 2–40 chars else `name_invalid`; writes `audit_log`), `enroll_member_device(p_device_id uuid)`, `server_now(p_device_id uuid, p_app_version text) returns timestamptz` — per `contracts/server-contract.md`
- [ ] T033 [P] [US1] Use cases in `lib/core/auth/domain/usecases/` (one class each): `WatchRegistrationUsecase`, `FetchBranchesUsecase`, `RegisterDeviceUsecase`, `HasPracticeDataUsecase`, `SignInUsecase`; repo interfaces `DeviceRepo` and the `signIn` part of `SessionRepo` exactly as `contracts/domain-contract.md`
- [ ] T034 [US1] Data: `lib/core/auth/data/device_datasource.dart` and `device_repo_impl.dart` (practice-data clearing with `disconnectAndClear(clearLocal: false)` then empty `local_counters`, research R15); `session_datasource.dart` / `session_repo_impl.dart` `signIn` (lower-case the name, map to the internal address, sign in through `MemberSessionPool`, read the member row online, call `enroll_member_device` when the PC is registered, upsert `member_sessions`, 10-second timeout)
- [ ] T035 [P] [US1] Components `AppPasswordField` (on `AppTextField`, show/hide, never logged) and `AppInfoRow` in `lib/core/widgets/`, with gallery entries in `lib/features/dev_gallery/presentation/sections/input_sections.dart` / `surface_sections.dart` and goldens
- [ ] T036 [US1] Screens in `lib/features/sign_in/presentation/`: `welcome_screen.dart` (sign-in name LTR field with keyboard-language hint, `AppPasswordField`, "first sign-in needs the internet" line, Save says what is missing), `register_pc_screen.dart` (branch list with name and code, PC name with hint, one primary action), `practice_data_screen.dart` (one-time confirmation); cubits in `presentation/manager/` calling use cases only
- [ ] T037 [US1] Routes `/welcome`, `/welcome/register-pc`, `/welcome/practice-data` in `lib/core/router/app_routes.dart` / `app_router.dart`; redirect: no `device_registration` → `/welcome` (ARCHITECTURE §6 order)
- [ ] T038 [US1] Top bar shows clinic and branch (`lib/features/shell/presentation/widgets/app_top_bar.dart`); Settings home `/settings` and `/settings/this-pc` (`lib/features/settings/presentation/this_pc_screen.dart`: clinic, branch, PC name and code, app version) — Settings leaves "coming soon" in `AppRoutes.soonSections`
- [ ] T039 [US1] Initialise Supabase-related services in `lib/main.dart` only when `AppEnv.isConfigured`; otherwise show the existing `StartupFailedScreen` with a new message key `errors.not_configured` (development builds only)
- [ ] T040 [US1] Manual check of quickstart US1 against the local stack or dev project; record results in `specs/002-signin-clinic-sync/notes.md`; update `docs/SUPABASE.md` §1, §8, §10

**Checkpoint**: an Owner sets up a PC; the top bar shows clinic and branch; a second PC gets `B`.

---

## Phase 4: User Story 2 — Sign in once, then unlock with a PIN (Priority: P1)

**Goal**: one online sign-in per PC, then PIN unlock offline; lock, idle lock, five wrong PINs.

**Independent Test**: quickstart "US2 PIN".

### Tests for User Story 2 (write first)

- [ ] T041 [P] [US2] `test/core/auth/pin_hasher_test.dart`: format `pbkdf2-sha256$210000$<salt b64>$<hash b64>`; verify true/false; a hash with different iterations still verifies; runs off the UI isolate; one known vector computed independently
- [ ] T042 [P] [US2] `test/core/auth/session_bloc_test.dart` (bloc_test): `Started` → `SessionNoMember` or `SessionLocked`; unlock → `SessionUnlocked`; `LockRequested`/`IdleElapsed` → `SessionLocked(lastMemberId)`; member turns inactive or loses PIN while unlocked → locked at once; five wrong PINs → blocked
- [ ] T043 [P] [US2] Repo tests `test/core/auth/session_repo_test.dart`: `unlock` counts failures per member in `member_sessions`, returns `WrongPinFailure(triesLeft)` then `PinBlockedFailure` at five, keeps the session; `setPin` refuses trivial PINs; `changeOwnPassword` clears `needs_password_change`
- [ ] T044 [P] [US2] pgTAP `supabase/tests/pin.test.sql`: `set_my_pin` writes only the caller's row; rejects a malformed hash with `pin_hash_invalid`; `clear_must_change_password` affects only the caller

### Implementation for User Story 2

- [ ] T045 [US2] Migration `create_pin_functions`: `set_my_pin(p_pin_hash text)` (format check by regex `^pbkdf2-sha256\$[0-9]+\$[A-Za-z0-9+/=]+\$[A-Za-z0-9+/=]+$`), `clear_must_change_password()` — `security definer`, own row only
- [ ] T046 [P] [US2] `lib/core/auth/data/pin_hasher.dart` (research R11): PBKDF2-HMAC-SHA256 with `package:crypto`, 210,000 iterations, 16-byte random salt, computed with `Isolate.run`
- [ ] T047 [US2] Use cases `SetPinUsecase`, `UnlockUsecase`, `ChangeOwnPasswordUsecase`, `WatchSignedInMembersUsecase`; finish `SessionRepo` (`setPin` online via `set_my_pin`; `unlock` offline against the synced `members.pin_hash`; `changeOwnPassword` via `auth.updateUser` then `clear_must_change_password`)
- [ ] T048 [US2] `SessionBloc` in `lib/core/auth/manager/session_bloc.dart` with the events and states in `contracts/domain-contract.md`; `ActivityMonitor` (`lib/core/auth/manager/activity_monitor.dart`) reading `organizations.settings.idle_lock_minutes` (default 5) and resetting on any pointer or key event via a `Listener` + `HardwareKeyboard` handler at the app root; provide `SessionBloc` in `lib/app_providers.dart`
- [ ] T049 [P] [US2] Components `AppPinField`, `AppPinPad`, `AppPersonTile`, `AppLockScreen` in `lib/core/widgets/` with the states in `contracts/ui-contract.md` "Components"; PIN digits always LTR and never shown; gallery entries and goldens (light/dark × ar/en)
- [ ] T050 [US2] Lock overlay `lib/features/sign_in/presentation/lock_overlay.dart` above the router's navigator (open screen and typed text stay underneath, content hidden): people list sorted by last unlock, PIN entry, "Sign in" for someone new, "Forgot PIN?" explanation, blocked person shows "Sign in again"; choose-PIN and change-password steps after a sign-in that needs them
- [ ] T051 [US2] Ctrl+L lock shortcut and the current-user menu in the top bar (Lock, Switch user placeholder for US3, Change my PIN, This PC), shortcuts shown beside actions
- [ ] T052 [US2] Widget test `test/features/sign_in/lock_flow_test.dart`: offline unlock; idle lock keeps the open sheet and its text; keyboard-only PIN entry (digits, Backspace, Enter, Esc)
- [ ] T053 [US2] Measure one PIN check and lock-to-working time; record in `notes.md` (targets: under 0.5 s and under 5 s)

**Checkpoint**: sign in once, unlock by PIN offline, idle lock works.

---

## Phase 5: User Story 4 — Two PCs work offline and agree afterwards (Priority: P1)

**Goal**: patients and history sync between PCs with field-level "made last wins".

**Independent Test**: quickstart "US4 Two PCs offline" and `flutter test --tags sync`.

### Tests for User Story 4 (write FIRST — constitution X, sync)

- [ ] T054 [P] [US4] pgTAP `supabase/tests/merge_contact.test.sql`: the 8 cases of the case table in `contracts/server-contract.md` "merge_contact rules", one assertion each, plus `actor_mismatch` when `p_data.updated_by` is not the caller
- [ ] T055 [P] [US4] `test/core/sync/upload_classifier_test.dart`: every row of the failure table in `research.md` R6 (retry vs park and the reason code)
- [ ] T056 [US4] `test/sync/two_devices_test.dart` tagged `sync` (add `tags: sync` to `dart_test.yaml`, excluded by default): two encrypted databases in one process, two members, the full quickstart US4 script including the same-field case and a reconnect order swap; it is red until T061

### Implementation for User Story 4

- [ ] T057 [US4] Migration `create_contacts_events`: `contacts` with every slice 001 column (`specs/001-app-shell-patients/data-model.md`) plus `server_received_at` and `field_times jsonb not null default '{}'`; `code` unique per org; `events` as slice 001 plus `server_received_at`, insert-only trigger; RLS: select by `my_org_ids()`; `events` insert policy from `contracts/server-contract.md`; no direct insert/update policy on `contacts`
- [ ] T058 [US4] Migration `create_merge_contact`: `merge_contact(p_id uuid, p_op text, p_data jsonb, p_device_ts timestamptz) returns timestamptz`, `security definer` with `set search_path = ''` and the org, permission and actor checks inside (analyze decision 2026-11-12), implementing research R5 and the case table exactly (effective time `least(p_device_ts, now())`; ties applied; `code` never changes; PUT of an existing id = PATCH of all columns; requires `has_permission(org,'patients.create'|'patients.edit')`)
- [ ] T059 [US4] Publication migration `create_powersync_publication`: `create publication powersync for table organizations, branches, roles, members, devices, contacts, events` (not `for all tables`); the PowerSync replication role as `docs/SUPABASE.md` §7 step 1 with the password in the password manager only
- [ ] T060 [US4] `powersync/sync-config.yaml`: the `clinic` stream exactly as `contracts/server-contract.md` "Sync streams" with explicit columns (no `field_times`, no `user_id`); (verify) the CTE syntax against the PowerSync docs and fix the contract if it differs
- [ ] T061 [US4] `lib/core/sync/data/synapse_connector.dart`: `fetchCredentials` per research R9; `uploadData` per research R6 (resolve member from `CrudEntry.metadata`, check all entries agree, `contacts` → `merge_contact`, `events`/`audit_log` → upsert with `ignoreDuplicates`, `complete()` on success); `lib/core/sync/data/upload_classifier.dart` (pure); parking writes a `sync_issues` row then `complete()`
- [ ] T062 [US4] `lib/core/sync/data/sync_controller.dart`: connect after registration and a first sign-in, stay connected while locked, disconnect when the last member signs out; call `server_now` once per connection and raise `ClockService.lastServerTime` (persisted in `device_settings`, research R10)
- [ ] T063 [US4] Make T056 green; run quickstart US4 on two app instances (or two PCs on `synapse-dev`); record timings (SC-001, SC-002) in `notes.md`
- [ ] T064 (Karim) PowerSync Cloud: write the exact steps to create the account and instance (EU region), connect it to `synapse-dev` with the replication role, enable Supabase Auth, deploy `powersync/sync-config.yaml`, and put the instance URL into `env/dev.json`; tick in `docs/SUPABASE.md` §8 when Karim confirms
- [ ] T065 [US4] Update `docs/SUPABASE.md`: §1 Status, §7 (remove "(verify)" from what was proven; Sync Streams shape as built), §8, §9 (any problem met), §10

**Checkpoint**: two PCs agree after working offline.

---

## Phase 6: User Story 7 — Two clinics never see each other (Priority: P1)

**Goal**: proof, on the server and on a PC, that clinics are sealed.

**Independent Test**: quickstart "US7 Isolation"; `supabase test db`.

- [ ] T066 [P] [US7] pgTAP `supabase/tests/contacts_events_isolation.test.sql`: two clinics; A's member cannot read, insert through `merge_contact`, or insert `events` for B; a row claiming another member in `updated_by` is refused; a disabled member reads nothing
- [ ] T067 [P] [US7] pgTAP `supabase/tests/every_synced_table_has_rls.test.sql`: for each table in the `powersync` publication, assert RLS is enabled and at least one isolation test file mentions it (fails when a new synced table lacks a test)
- [ ] T068 [US7] Manual: on a PC signed in to clinic B, search a clinic A patient's name and number; nothing found; record in `notes.md`

**Checkpoint**: isolation proven for every synced table.

---

## Phase 7: User Story 3 — Several staff share one PC (Priority: P1)

**Goal**: switch user; each change uploads under its author's own session; sign out of this PC.

**Independent Test**: quickstart "US3 Shared PC".

### Tests for User Story 3 (write first)

- [ ] T069 [P] [US3] Add to `test/sync/two_devices_test.dart`: one PC, two members, interleaved writes offline; after reconnect the server's `updated_by` matches each author (SC-006)
- [ ] T070 [P] [US3] `test/core/auth/draft_registry_test.dart` and widget test `test/features/sign_in/switch_user_test.dart`: switching with typed text asks once; confirming closes sheets, routes to Patients, and nothing typed is saved under the next member
- [ ] T071 [P] [US3] Repo test: `signOutOfThisPc` returns `WaitingChangesFailure(count)` while the member has queued (`ps_crud` entries whose metadata names them) or parked changes; otherwise removes the session, the `member_sessions` row and calls `revoke_member_device` when online

### Implementation for User Story 3

- [ ] T072 [US3] Migration `create_revoke_member_device`: `revoke_member_device(p_device_id uuid)` per contract
- [ ] T073 [US3] `DraftRegistry` in `lib/core/auth/manager/draft_registry.dart`; register the patient register sheet and edit sheet (`lib/features/patients/presentation/widgets/register_patient_sheet.dart`, `edit_patient_sheet.dart`) while they hold unsaved text
- [ ] T074 [US3] `SwitchUserRequested` in `SessionBloc`; "Switch user" in the top-bar menu and Ctrl+Shift+L; `SignOutOfThisPcUsecase` and the "Sign out of this PC" button on `this_pc_screen.dart`
- [ ] T075 [US3] Connector: route each transaction to the author's client from `MemberSessionPool`; park with `member_session_missing` when there is none (verify with T069)

**Checkpoint**: each change is recorded as its author on the server.

---

## Phase 8: User Story 5 — Know whether the work has reached the clinic (Priority: P2)

**Goal**: one honest sync status in the top bar, with a panel.

**Independent Test**: quickstart "US5 Status".

- [ ] T076 [P] [US5] `test/core/sync/sync_status_test.dart`: the priority order in `data-model.md` "Sync status" (needsAttention > offline > waiting > upToDate) from PowerSync status, queue count and open issues
- [ ] T077 [US5] `SyncRepo.watchStatus`, `WatchSyncStatusUsecase`, real `SyncStatusCubit` in `lib/core/sync/manager/sync_status_cubit.dart` provided in `lib/app_providers.dart` (replaces the fixed "saved on this device" status from slice 001)
- [ ] T078 [P] [US5] Components `AppSyncStatus` (dot + word, never colour alone) and `AppSyncPanel` (last contact, waiting count, link to the list) in `lib/core/widgets/`; gallery and goldens
- [ ] T079 [US5] Put `AppSyncStatus` in the top bar; widget test across the four states in both languages; the patient list shows an "updating" line while the first download of a clinic is running (spec edge case "Many patients arriving at once"), from the sync status's downloading flag

**Checkpoint**: the top bar tells the truth about sync.

---

## Phase 9: User Story 6 — Changes the clinic could not accept (Priority: P2)

**Goal**: refused changes are visible, retryable, and discardable by an Owner with a reason.

**Independent Test**: quickstart "US6 Needs attention".

### Tests for User Story 6 (write first)

- [ ] T080 [P] [US6] Add to `test/sync/two_devices_test.dart`: a disabled member's offline change parks; another member's changes from the same PC still arrive (FR-025)
- [ ] T081 [P] [US6] `test/core/sync/sync_repo_test.dart`: `retryIssue` replays through the connector path and resolves on success; `discardIssue` needs `sync.discard`, requires a reason, marks resolved with who/when/why and inserts an `audit_log` row `sync_change_discarded`

### Implementation for User Story 6

- [ ] T082 [US6] `SyncRepo.watchIssues/retryIssue/discardIssue` and use cases `WatchSyncIssuesUsecase`, `RetrySyncIssueUsecase`, `DiscardSyncIssueUsecase` in `lib/core/sync/`
- [ ] T083 [US6] Screens `lib/features/sync_issues/presentation/needs_attention_screen.dart` (list, calm empty state) and `issue_sheet.dart` (what, who, when, why, choices; the refused-new-patient case explains the patient is not in the list until sent; discard with required reason for Owners); route `/sync/attention`; one key per `reason_code` in `SyncStrings`
- [ ] T084 [US6] Widget test `test/features/sync_issues/needs_attention_test.dart`; patient names never logged (assert with a log capture)

**Checkpoint**: refused changes are visible and resolvable.

---

## Phase 10: User Story 8 — The owner manages the clinic's staff accounts (Priority: P2)

**Goal**: add staff, reset passwords, disable/enable, change role, set the idle lock time.

**Independent Test**: quickstart "US8 Staff" and "Settings".

### Tests for User Story 8 (write first)

- [ ] T085 [P] [US8] pgTAP `supabase/tests/staff_rules.test.sql`: the `staff_*` SQL functions refuse without `staff.manage`; refuse disabling or demoting the last active Owner (`last_owner`); disabling requires a reason and revokes open `member_devices`; reset sets `must_change_password` and clears `pin_hash`; every action writes `audit_log`; `set_idle_lock_minutes` refuses 0 and 31
- [ ] T086 [P] [US8] Repo tests `test/features/settings/staff_repo_test.dart`: each `staff-admin` error code maps to its failure

### Implementation for User Story 8

- [ ] T087 [US8] Migration `create_staff_functions`: `staff_create_member`, `staff_reset_password_flags`, `staff_set_active`, `staff_set_role` (called by the Edge Function with the service role after it has verified the caller; each checks `has_permission(org,'staff.manage')` for the calling member id passed by the function, enforces the last-Owner rule, writes `audit_log` in the same transaction) and `set_idle_lock_minutes(p_org_id uuid, p_minutes int)` (Owner, `settings.clinic`, 1–30, `audit_log`)
- [ ] T088 [US8] Extend `supabase/functions/staff-admin/index.ts` with `create_member`, `reset_password`, `set_active` (Auth ban/unban), `set_role`, per the contract table and error codes; deploy to dev and record in `docs/SUPABASE.md`
- [ ] T089 [US8] `features/settings/domain` (`StaffRepo`, `ClinicSettingsRepo`, the seven use cases in `contracts/domain-contract.md`), `data` (calls `functions.invoke('staff-admin')` and `set_idle_lock_minutes` with the unlocked member's client, 10-second timeout), `presentation` (`staff_screen.dart`, add/reset/disable sheets, `clinic_settings_screen.dart` "Lock this PC after N minutes"); routes `/settings/staff`, `/settings/clinic` behind `staff.manage` / `settings.clinic`; offline: list visible, actions disabled, one "needs the internet" hint at the top
- [ ] T090 [US8] Widget tests `test/features/settings/staff_flow_test.dart` (add, name taken, reset, disable with reason, last Owner refused, hidden for receptionists) and `clinic_settings_test.dart`

**Checkpoint**: the Owner manages staff and the idle time.

---

## Phase 11: Polish & Cross-Cutting Concerns

- [ ] T091 Screen checklist (`docs/DESIGN_SYSTEM.md` §13) for every new screen and overlay in light/dark × ar/en at 1366 and 800 wide; screen goldens in `test/goldens/screens_test.dart`; fix what fails
- [ ] T092 [P] Translations test green; every new term in `docs/glossary.md`
- [ ] T093 [P] Log audit: grep that no sign-in name, password, PIN, token or patient field is passed to `AppLogger`; add a test that runs the sign-in and sync flows with a log capture and asserts none appear
- [ ] T094 The 1,000-change test with power-off, app close and network cut mid-send (SC-003) and the slice 001 speed targets with sync running (SC-009); record in `notes.md`
- [ ] T095 [P] Docs: `docs/SUPABASE.md` final pass (every slice 002 checkbox ticked or removed with a reason, no "(verify)" left for slice 002 items, change log complete; SC-011: note that every service used is on its free plan); `docs/ARCHITECTURE.md` gains short notes on `MemberSessionPool`, metadata stamps and parking; `README.md` run instructions with env files
- [ ] T096 (Karim) Quickstart on two real PCs against `synapse-dev`, including a day with the internet cut for an hour; record in `notes.md` (includes SC-005: a first-time owner registers a PC and a receptionist sets a PIN in under 3 minutes)
- [ ] T097 Run `/speckit-analyze`-style consistency check: every FR in `spec.md` maps to a done task; list any gap in `notes.md`

---

## Dependencies & Execution Order

- **Setup (Phase 1)** → **Foundational (Phase 2)** → stories.
- **US1** first (no PC can do anything before it is registered).
- **US2** needs US1 (sign-in, `member_sessions`).
- **US4** needs US1 and US2 (an unlocked member stamps writes). Its tests T054–T056 come before
  T057–T062.
- **US7** needs US4's tables.
- **US3** needs US2 (switch user) and US4 (per-member upload).
- **US5** needs US4 (PowerSync status); **US6** needs US4's parking and US5's status.
- **US8** needs US1 (Edge Function, tenancy) and US2 (PIN cleared on reset); it can run in
  parallel with US4–US6 once US2 is done.
- **Polish** after all stories.

## Parallel Opportunities

- Phase 2: T010, T014, T017, T019, T021, T022, T023 in parallel after T008–T009.
- US1: T029, T030, T031 together; T033 and T035 together.
- US2: T041–T044 together; T046 and T049 together.
- US4: T054 and T055 together, then T056.
- US7: T066 and T067 together.
- US8 can start on another branch of work once US2 is done.

## Implementation Strategy

1. **MVP = Setup + Foundational + US1 + US2**: a real clinic, a registered PC and PIN unlock.
   Demo it before going further.
2. **Then US4 + US7**: the slice's done-when (two PCs agree; clinics sealed). Demo on two app
   instances, then two PCs.
3. **Then US3, US5, US6**: shared PCs, honest status, nothing lost.
4. **Then US8**: the owner runs staff without us.
5. **Polish** and the two-PC field test.

Stop at each checkpoint, run the app, and update `notes.md` and `docs/SUPABASE.md`.
