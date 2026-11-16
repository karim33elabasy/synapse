# Tasks: Roles, Limits and Approvals (slice 007)

**Input**: [spec.md](spec.md), [plan.md](plan.md), [research.md](research.md), [data-model.md](data-model.md),
[contracts/](contracts/) (admin, domain, server, ui), [quickstart.md](quickstart.md),
[supabase-steps.md](supabase-steps.md), [notes.md](notes.md)

**Who implements**: Claude Sonnet 5.5, one phase at a time. Every task names the file to write and an existing
file to copy the pattern from. **(Opus review)** marks money and security logic: when you finish those tasks,
stop and ask the owner to switch to Opus for a review before going on. Do not start the next phase until the
phase's **Checkpoint** passes.

**Owner's requests for this slice (keep them in mind on every task):**

1. High quality: each phase ends with the full gate and its own checks, not only at the end.
2. Clinic policy in Settings: where Egyptian and Gulf clinics work differently, the owner picks the behaviour in
   the settings tab (Phase 8). Nothing in that list is hard-coded elsewhere; read it through `approval_policy()` on
   the server and `ApprovalPolicy` in the app.
3. Supabase work goes through the Supabase MCP on the dev project `cusbnavrvygblecvqlcj`. The owner approves each
   call; ask, do not skip.
4. The admin control page shows the new counts (Phase 9).

**Tests**: small on purpose (owner's request, same as 006). See "Test budget" at the end. No goldens.

---

## Rules for the implementer (read once; every one of these was learned the hard way in slices 005–006)

- **Branch**: work on `007-roles-limits-approvals`, never on `main`. Commit only when the owner asks. Commit
  trailer: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.
- **Do not touch** `lib/features/shell/presentation/app_scaffold_shell.dart`. The owner has local changes there. If a
  task seems to need it, stop and ask.
- **Flutter on PATH**: run `which flutter` first. If it is empty, ask the owner for the path; do not guess.
- **Gate** (run at every Checkpoint, in the background, then wait with `until grep -q EXIT /tmp/gate.log; do sleep
  3; done`):
  `dart format --set-exit-if-changed . && flutter analyze && dart run tool/check_ui_rules.dart && bash
  tool/check_no_stubs.sh && flutter test; echo EXIT $? >> /tmp/gate.log`
- **`dart fix --apply`**: one file per call (`dart fix --apply lib/x.dart`). Run `git diff pubspec.yaml` after it;
  it must be empty.
- **Strings**: add keys only with `python3 tool/add_strings.py` (en + ar). Arabic is Egyptian, in a feminine voice,
  short and calm. Add every new domain word to the glossary rows the script asks for. No string literal in a widget.
- **UI checker bans**: `Text('…${x}')`, `TextStyle(`, `EdgeInsets.only(left:|right:)`, `EdgeInsets.fromLTRB`,
  `Alignment.centerLeft/centerRight`, `Colors.*`, `Color(0x…)`. Use `EdgeInsetsDirectional`,
  `AlignmentDirectional`, theme tokens and the `App*` widgets in `lib/core/widgets`.
- **Five data states** on every screen: loading, empty, error, offline (stale), data. Copy
  `lib/features/settings/presentation/money_settings_screen.dart`.
- **Widget tests**: fake streams use `Stream.value` or `Stream.multi`, never `async*`. Provide the cubit only with
  `BlocProvider(create: …)`. A side sheet needs about 6 × `pump(250 ms)` to settle.
- **Cubit `close()`**: cancel subscriptions with `unawaited(s.cancel())`.
- **get_it**: register new things under a `// slice 007 use cases` marker in
  `lib/core/utils/services_locator.dart` and add the same types to `test/core/utils/services_locator_test.dart`.
- **Table names** come only from `lib/core/db/tables.dart`. No table-name string literal anywhere else.
- **SQL lessons**:
  - use `array_append(a, x)`, not `a || x`, on text arrays;
  - no `declare` block nested inside an `if`;
  - write `\$` for a dollar sign inside Dart SQL strings;
  - every SECURITY DEFINER function has `set search_path = ''`, uses fully qualified names, and checks
    `org_id in (select public.my_org_ids())`;
  - errors are `raise exception using errcode = 'P0001', message = '<reason_key>'`;
  - the audit row is written in the same transaction (constitution V); the client never inserts into `audit_log`;
  - money rows are never refused for a limit problem: they are kept and get a `review_flags` row (constitution IV).
- **Server flow for every migration**:
  1. Write the file in `supabase/migrations/`.
  2. Apply it with Supabase MCP `apply_migration` (project `cusbnavrvygblecvqlcj`, `name` = the file name without
     the version and `.sql`, `query` = the file's text).
  3. Run Supabase MCP `get_advisors` with type `security`, then `performance`. No new ERROR may appear. Write any
     new WARN in `notes.md` with one line on why it is fine or how it was fixed.
  4. If a migration that drops or replaces a check constraint hangs, do **not** retry. Give the file to the owner to
     paste into the SQL editor, then record it with Supabase MCP `execute_sql`:
     `insert into supabase_migrations.schema_migrations (version, name) values ('<version>', '<name>') on conflict do nothing;`
- **pgTAP**: `python3 tool/pgtap_wrap.py supabase/tests/roles_security.test.sql > /tmp/run.sql`, then pass the text
  of `/tmp/run.sql` to Supabase MCP `execute_sql`. The TAP output comes back as an "error"; that is normal. Every
  line must read `ok`. Read ids into variables **before** `set local role authenticated`. Every skipped check needs
  `disabled_reason`.
- **Pattern files** (open them; do not work from memory):

  | Need | Copy from |
  |---|---|
  | Money RPC with flags | `supabase/migrations/20261114100700_create_record_money.sql` (and the latest re-create of `record_money`; `grep -l "function public.record_money" supabase/migrations`) |
  | `merge_row` routing | latest file from `grep -l "function public.merge_row" supabase/migrations` |
  | Clinic rules key | `supabase/migrations/20261115100700_extend_set_clinic_rules_cash.sql` |
  | Check-constraint change | latest file from `grep -l "audit_log_action_check" supabase/migrations` |
  | Local datasource | `lib/features/billing/data/datasources/local_billing_datasource.dart` |
  | Cubit with streams | `lib/features/billing/presentation/cubit/patient_money_cubit.dart` |
  | Side sheet / dialog | `lib/features/visits/presentation/widgets/record_visit_sheet.dart`, `lib/features/billing/presentation/widgets/money_dialogs.dart` |
  | Settings screen | `lib/features/settings/presentation/money_settings_screen.dart` |
  | Router factory | `_billingFactory` in `lib/core/router/app_router.dart` |
  | Hook into another flow | `lib/features/today/…/arrival_hooks.dart`, `lib/features/cash/domain/usecases/open_cash_day.dart` |
  | pgTAP helpers | `_t`, `_t_pay` in `supabase/tests/money_security.test.sql` |
  | Alerts (bell, toast) | `lib/core/alerts/` |

  If a path above is slightly different in the repo, find it with `grep`/`find` and note the real path in
  `notes.md`.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no open dependency).
- **[US#]**: the user story from spec.md. Setup, Foundational, Policy, Admin and Polish tasks have no story label.

---

## Phase 1: Setup

- [X] T001 Create and switch to branch `007-roles-limits-approvals` from `main` (`git switch -c 007-roles-limits-approvals`); confirm `git status` still shows the owner's change to `lib/features/shell/presentation/app_scaffold_shell.dart` and leave it untouched. Run `which flutter` and record the path in `specs/007-roles-limits-approvals/notes.md`.
- [X] T002 [P] Create folders, each with a `.gitkeep` until real files land: `lib/core/approvals/{domain/entities,domain/usecases,data,presentation}`, `lib/features/roles/{domain,data,presentation/widgets}`, `lib/features/audit/{domain,data,presentation}`. Copy the layer layout of `lib/features/cash/`.
- [X] T003 [P] Add all slice strings in one run of `python3 tool/add_strings.py` (en + Egyptian Arabic, feminine voice) under the prefixes `roles.*`, `approvals.*`, `audit.*`, `policy.*`, `permissions.<key>.title|hint` (one pair per catalogue key in data-model §2) and `permission_groups.<group>` (8 groups). Take the exact wording from `contracts/ui-contract.md`. Add glossary rows for: role, permission, limit, approval, request, approver, audit log, days back, working date.
- [X] T004 [P] Add route names `settingsRoles = '/settings/roles'`, `settingsRoleEdit = '/settings/roles/:id'`, `settingsAudit = '/settings/audit'`, `settingsPolicy = '/settings/policy'` and `approvals = '/approvals'` in the app routes file next to `lib/core/router/app_router.dart` (copy how `/settings/money` is declared). Wire them to placeholder `AppEmptyState` pages for now; `/settings/money` stays as it is until T034.
- [X] T005 Add `specs/007-roles-limits-approvals/notes.md` sections `## Applied migrations`, `## Advisors`, `## pgTAP`, `## Gate runs`, `## Quickstart` (append-only log the later tasks write to).

**Checkpoint**: gate green (nothing should change behaviour yet).

---

## Phase 2: Foundational (blocks every story)

### Server (Opus review of T006–T013 before applying any of them)

- [X] T006 Migration `supabase/migrations/20261118100000_roles_custom.sql`: on `public.roles`, `alter column key drop not null`; add `copied_from uuid null references public.roles(id)`; add `create unique index roles_org_name_uq on public.roles (org_id, lower(name)) where deleted_at is null`; add check `char_length(btrim(name)) between 1 and 40` ("1–40 characters after trimming"); add check `key is null or key in ('owner','receptionist','accountant','branch_manager')`; add check `is_system = (key is not null)` so "Custom roles are always false". Before the unique index, rename any existing duplicate names (append ` (2)`) in the same migration and log how many rows changed with `raise notice`. Copy the style of the latest `alter table public.roles` migration (`grep -l "public.roles" supabase/migrations`).
- [X] T007 Migration `supabase/migrations/20261118100100_permission_catalogue.sql`: create `public.permission_catalogue()` returning `table(key text, group_key text, requires text[], is_sensitive bool)`, `immutable`, `security invoker`, `set search_path = ''`, with exactly the rows of data-model §2 (21 keys, 8 groups; sensitive = `billing.void`, `billing.refund`, `billing.review`, `cash.oversee`, `settings.clinic`, `staff.manage`, `devices.register`, `sync.discard`, `admin.approve_requests`, `admin.view_audit_log`; requires: create/edit → `patients.view`; `appointments.manage`, `queue.manage`, `visits.record` → `patients.view`; void/refund → `billing.collect`; `cash.oversee` → `cash.manage`; `admin.approve_requests` → `billing.collect`). Add `public.role_permissions_valid(p text[]) returns text` that returns `null` when valid, else the reason `unknown_permission` or `missing_dependency`. **SC-007 backfill** in the same file: insert the template roles `accountant` and `branch_manager` for every org that lacks them (defaults from data-model §3), give the Owner row every key and limits `{"max_discount_pct":100,"edit_days_back":null,"branch_ids":"all","can_approve_up_to_pct":100}`, and for existing Receptionist rows set missing limit keys without touching `max_discount_pct` ("Receptionist (existing clinics) | **10** (kept from slice 005)"). Also write `supabase/tests/fixtures/permission_keys.txt` (one key per line, sorted).
- [X] T008 Migration `supabase/migrations/20261118100200_approvals.sql`: create `public.approvals` with the columns of data-model §4, verbatim rules as checks: `kind in ('discount','refund','void','late_change')`; `status in ('pending','approved','rejected','expired','no_longer_needed')`; `char_length(btrim(reason)) between 3 and 200` ("required, 3–200 characters"); `reject_reason is null or char_length(reject_reason) <= 200`; `decided_by is null or decided_by <> requested_by` ("must not equal `requested_by`"); `pct is null or pct between 0 and 100` as `numeric(5,2)`; `amount_minor bigint null check (amount_minor is null or amount_minor > 0)`. Mergeable stamps, `deleted_at`, server-only `field_times jsonb`, `server_received_at`. RLS on: select/insert/update where `org_id in (select public.my_org_ids())`; no delete policy. Indexes `(org_id, status, expires_on)` and `(org_id, requested_by)`. Add `approval_id uuid null references public.approvals(id)` to `payments`, `invoice_lines`, `refunds`, `voids` with a partial unique index per table `where approval_id is not null` ("An approval can be used once"). Add `approvals` to the `powersync` publication the same way the last new mergeable table did (`grep -l "alter publication" supabase/migrations`).
- [X] T009 [P] Migration `supabase/migrations/20261118100300_audit_entity_check.sql`: re-create the `audit_log` entity check adding `roles` and `approvals` (copy the latest entity-check migration; keep every existing value).
- [X] T010 [P] Migration `supabase/migrations/20261118100400_audit_action_check.sql`: re-create the `audit_log` action check adding `role_created`, `role_saved`, `role_copied`, `role_deleted`, `member_role_reassigned`, `approval_requested`, `approval_decided`, `approval_expired`, `approval_pin_locked`, `approval_policy_changed` (keep every existing value).
- [X] T011 [P] Migration `supabase/migrations/20261118100500_review_flags_rule_check.sql`: re-create the `review_flags` rule check adding `approval_invalid` (keep `over_discount_limit`, `no_permission`, `late_entry` and every other existing value).
- [X] T012 Helper functions in `supabase/migrations/20261118100550_role_helpers.sql`: `public.my_role_limits(p_org uuid) returns jsonb` (the caller's role limits with missing keys read as "the strictest value: 0, 0, `"all"`, 0"); `public.member_has(p_member uuid, p_key text) returns bool`; `public.approval_policy(p_org uuid) returns jsonb` that reads the `approvals` key of the clinic rules (find the column used by `set_clinic_rules` in `20261115100700_extend_set_clinic_rules_cash.sql`) and fills defaults `{"expiry":"day_change","expiry_hours":null,"mode":"both","audit_visibility":"by_permission","days_back_mode":"working","weekly_off_days":[5],"discount_limit_mode":"percent","new_role_defaults":{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}}`; `public.working_dates_between(p_org uuid, p_from date, p_to date) returns int` honouring `days_back_mode` and `weekly_off_days` (ISO weekday, 1 = Monday). All `security definer`, `set search_path = ''`, `stable`.
- [X] T013 Apply T006–T012 in order with Supabase MCP `apply_migration` on `cusbnavrvygblecvqlcj` (owner approves each call), then `get_advisors` (security, performance). Log each version, the advisor result and any hang workaround in `notes.md`. Verify with `execute_sql`: `select count(*) from public.permission_catalogue();` returns 21 and every org has exactly one row per template key.

### App foundation

- [X] T014 Add `approvals`, `auditLog` and the local-only `approvalPinAttempts` names to `lib/core/db/tables.dart`; add the `approvals` and `audit_log` tables to `lib/core/db/schema.dart` (columns as data-model §4 and the server `audit_log`), and `approval_pin_attempts` as a local-only table (`localOnly: true`; columns `id`, `member_id`, `failed_count int`, `locked_until text`, `updated_at`). Add `copied_from` to the local `roles` table. Extend `test/core/db/schema_test.dart` with the three tables.
- [X] T015 [P] Add the `audit_log` bucket to `powersync/sync-config.yaml`: parameter query returns the org only when the member's role holds `admin.view_audit_log` (copy the shape of the existing role-gated bucket if there is one, else the `org_data` bucket); add `approvals` to `org_data`. Do **not** deploy the sync config yourself; write in `notes.md` that the owner must deploy it from the PowerSync dashboard, and say so at the Checkpoint.
- [X] T016 [P] Route uploads in `lib/core/sync/data/synapse_connector.dart`: `approvals` goes through `merge_row` (like other mergeable tables); `roles` is never uploaded (role writes go through RPCs, so remove `roles` from the CRUD upload list if it is there and make the local repo never write it except from sync); `audit_log` is never uploaded.
- [X] T017 [P] `lib/core/auth/domain/entities/permission_catalogue.dart`: `enum PermissionGroup` (8 values) and `class PermissionDef {key, group, requires, isSensitive}` with the 21 keys of data-model §2; `PermissionCatalogue.all`, `byKey`, `validate(Set<String>) → PermissionProblem?` (`unknownKey`, `missingDependency(key, needs)`). Update `lib/core/auth/domain/entities/permission.dart` so existing checks map to the new keys without renaming the ones already used. Test `test/core/auth/permission_catalogue_test.dart`: reads `supabase/tests/fixtures/permission_keys.txt` and expects the same sorted list; checks one dependency failure.
- [X] T018 [P] `lib/core/auth/domain/entities/role_limits.dart`: immutable `RoleLimits {int maxDiscountPct; int? editDaysBack; BranchScope branches; int canApproveUpToPct; int? maxDiscountMinor}` with `fromJson` that reads "Missing keys … as the strictest value: 0, 0, `"all"`, 0", `toJson`, and `validate()` returning a reason key: `max_discount_pct` "0–100, integer"; `edit_days_back` "0–365 … null = no limit (Owner)"; `branch_ids` "an empty list is rejected"; `can_approve_up_to_pct` "≤ max_discount_pct". `BranchScope` is `all` or a non-empty list of ids. Test `test/core/auth/role_limits_test.dart` (missing keys, each invalid case, round trip).
- [X] T019 [P] `lib/core/approvals/domain/entities/approval_policy.dart`: `ApprovalPolicy` mirroring `approval_policy()` defaults from T012 (`ExpiryMode.dayChange|afterHours`, `ApprovalMode.both|pinOnly|remoteOnly`, `AuditVisibility.byPermission|ownerOnly`, `DaysBackMode.working|calendar`, `weeklyOffDays`, `DiscountLimitMode.percent|amount`, `newRoleDefaults`). `fromJson` falls back to defaults on any missing or unknown value. Read it from the clinic settings stream the same way the cash settings are read (`lib/features/settings/data/clinic_settings_repo_impl.dart`).
- [X] T020 [P] `lib/core/approvals/domain/entities/approval.dart` (fields of data-model §4, `ApprovalKind`, `ApprovalStatus`) and `lib/core/approvals/domain/approval_rules.dart`, pure functions: `canDecide(approver, role, limits, approval, policy)` → reason key or null (holds `admin.approve_requests`, not self, branch covered, `pct ≤ can_approve_up_to_pct` or amount within limit in amount mode); `isExpired(approval, now, dayChangeHour, policy)`; `workingDatesBack(from, to, policy)`. Test `test/core/approvals/approval_rules_test.dart`: self-approve refused, over-limit refused, wrong branch refused, expiry at `day_change_hour`, expiry after N hours, working vs calendar days with Friday off (Egypt) and Friday+Saturday off (Gulf).
- [X] T021 Session rebuild on role change (research R10): in the SessionBloc (`grep -rn "class SessionBloc" lib/core/auth`), watch the member's `roles` row; when `permissions` or `limits` change, emit a new session with the new permission set and limits and set a `roleChanged` flag that shows a calm `AppBanner` (`roles.changed_banner`) once. Copy how the bloc already watches the member row. Test in the existing session bloc test file: one `blocTest` that changes the role row and expects the new permissions.
- [X] T022 `lib/core/currency/minor_units.dart` (or reuse `lib/core/region` if it already has this; check first and note it): `minorUnitsFor(currency)` → 2 for EGP, SAR, AED, QAR; 3 for KWD, BHD, OMR, JOD; and `formatMinor` used by the amount-mode limit field. One unit test in `test/core/currency/minor_units_test.dart` with one 2-digit and one 3-digit currency.

**Checkpoint**: Opus review done for T006–T012; migrations applied, advisors clean; gate green; owner told to deploy the sync config.

---

## Phase 3: User Story 1 — Owner manages roles (P1) 🎯 MVP

**Goal**: the owner sees, creates, copies, edits and deletes roles with grouped permissions and limits; a staff member's role can be changed; `/settings/money` goes to the roles screen.

**Independent test**: quickstart checks 1–7.

- [X] T023 [US1] Migration `supabase/migrations/20261118100600_role_rpcs.sql` (Opus review): `save_role(p_id uuid, p_name text, p_permissions text[], p_limits jsonb)`, `copy_role(p_source uuid, p_new_id uuid, p_name text)`, `delete_role_reassign(p_role uuid, p_replacement uuid)`, `set_member_role(p_member uuid, p_role uuid)`. Each: `security definer`, `set search_path = ''`, caller must hold `staff.manage` in that org. Rules, verbatim from data-model §1: "The Owner row (`key = 'owner'`) cannot be renamed, edited, copied over or deleted" → P0001 `owner_role_locked`; "Accountant and Branch manager … can be deleted only when no member holds them" → `role_in_use`; "At least one active member must hold the Owner role, always" → `last_owner`; name rules → `name_invalid` / `name_taken`; `role_permissions_valid()` → its reason; limits validated as T018 → `limits_invalid`; if `approval_policy().audit_visibility = 'owner_only'` refuse `admin.view_audit_log` on non-owner roles → `policy_owner_only_audit`; if `discount_limit_mode = 'amount'` require `max_discount_minor`. New custom roles start from `approval_policy().new_role_defaults`. Audit in the same transaction: `role_created`, `role_saved` with details `{added: [...], removed: [...], limits_before, limits_after}`, `role_copied`, `role_deleted`, `member_role_reassigned`. Re-create `set_role_money` as a thin wrapper that calls `save_role` (research R4). Apply with MCP `apply_migration`, then `get_advisors`; log in `notes.md`.
- [X] T024 [P] [US1] `lib/features/roles/domain/`: `Role` entity (id, key, name, isSystem, permissions, limits, copiedFrom), `RolesRepo` interface, use cases `WatchRoles`, `SaveRole`, `CopyRole`, `DeleteRoleReassign`, `SetMemberRole` returning `Either<Failure, T>`. Copy `lib/features/cash/domain/` structure.
- [X] T025 [P] [US1] `lib/features/roles/data/roles_local.dart` (watch `roles` and member counts per role from the local DB; copy `local_billing_datasource.dart`) and `lib/features/roles/data/roles_remote.dart` (calls the four RPCs; map P0001 reason keys to `Failure` with the same key; copy `lib/features/settings/data/settings_remote.dart`). `lib/features/roles/data/roles_repo_impl.dart` joins them; writes need a connection and return `Failure.offline` otherwise (role edits are online-only, per plan).
- [X] T026 [US1] `lib/features/roles/presentation/cubit/roles_cubit.dart` (list + member counts) and `role_editor_cubit.dart` (draft permissions and limits; toggling a key also adds its `requires`, removing a key also removes keys that need it, with a short note; computes the save summary: added, removed, sensitive keys listed separately). Copy `patient_money_cubit.dart`. Test `test/features/roles/role_editor_cubit_test.dart`: dependency auto-add, cascade remove, summary lists sensitive keys apart, Owner draft is read-only.
- [X] T027 [US1] `lib/features/roles/presentation/roles_screen.dart`: list of roles (system roles first, then custom A–Z), each with member count, "Copied from …" line and actions Copy / Edit / Delete; five data states; tablet layout below 900 px. Copy `money_settings_screen.dart`.
- [X] T028 [US1] `lib/features/roles/presentation/role_editor_screen.dart` + `widgets/permission_group_section.dart` + `widgets/role_limits_form.dart`: 8 collapsible groups in catalogue order, sensitive keys with a caution mark, limits form (discount as percent or as amount in the clinic currency per `ApprovalPolicy.discountLimitMode`, using T022; days back; branches "All branches" or a pick list; approve-up-to only shown when `admin.approve_requests` is on). Save opens a summary dialog (copy `money_dialogs.dart`) before calling `SaveRole`. Owner role opens read-only with `roles.owner_locked` text.
- [X] T029 [US1] `lib/features/roles/presentation/widgets/delete_role_dialog.dart`: if members hold the role, require a replacement role picker; show the count; call `DeleteRoleReassign`. Show `role_in_use` / `last_owner` failures as inline errors, not toasts.
- [X] T030 [US1] Staff role picker: in the staff screen (`grep -rln "staff" lib/features/settings/presentation`), replace the fixed role choice with a picker over `WatchRoles`; save through `SetMemberRole`; show `last_owner` inline.
- [X] T031 [US1] Router: wire `/settings/roles` and `/settings/roles/:id` with a `_rolesFactory` (copy `_billingFactory`), guarded by `staff.manage`; change `/settings/money` to a redirect to `/settings/roles` (research R4). Add a "Roles and limits" row in `lib/features/settings/presentation/clinic_settings_screen.dart` only by adding a list entry; keep the rest of the screen as it is.
- [X] T032 [US1] Register `RolesRepo`, the five use cases and both cubits under `// slice 007 use cases` in `lib/core/utils/services_locator.dart`; add them to `test/core/utils/services_locator_test.dart`.
- [X] T033 [US1] Widget flow test `test/features/roles/roles_flow_test.dart`: open roles list → copy Receptionist → rename → turn on `billing.refund` (sees `billing.collect` added) → save summary lists it under sensitive → fake repo receives the expected permissions. One test, fakes only.
- [X] T034 [US1] pgTAP part 1 in `supabase/tests/roles_security.test.sql` (copy helpers `_t` from `money_security.test.sql`): (1) Owner row cannot be saved, copied over or deleted; (2) last owner cannot be moved off Owner; (3) unknown key and missing dependency refused; (4) `role_saved` audit row has added/removed details; (5) a member without `staff.manage` cannot call `save_role`. Run with `pgtap_wrap.py` + MCP `execute_sql`; log in `notes.md`.

**Checkpoint**: gate green; pgTAP 1–5 ok; quickstart 1–7 walked on the Windows build (or macOS desktop if Windows is not at hand; note which) at 1366 and 800 px, light and dark; results in `notes.md`.

---

## Phase 4: User Story 4 — The server enforces limits even for a modified app (P2, Opus review)

Done before US2 because US2 and US3 rely on the server's checks.

**Goal**: `record_money` and `merge_row` check every row against the member's role, limits and approval; bad rows are kept and flagged.

**Independent test**: quickstart checks 18–21 and pgTAP 6–11.

- [X] T035 [US4] Migration `supabase/migrations/20261118100700_record_money_limits.sql`: re-create `record_money` from its latest version. Add, in this order, without removing any existing check: (a) branch not in the role's `branch_ids` → flag `no_permission`; (b) row's working date older than `edit_days_back` (counted with `working_dates_between` and the policy's `days_back_mode`) → flag `late_entry` unless a valid `late_change` approval is cited; (c) discount over `max_discount_pct` (or over `max_discount_minor` in amount mode) → flag `over_discount_limit` unless a valid approval is cited; (d) `approval_id` given → re-check it as of `decided_at` (research R6): exists, `status = 'approved'`, same org and `entity_id`, not used by another row, approver holds `admin.approve_requests`, within the approver's `can_approve_up_to_pct` and branches, not self-approved, and in `pin_only`/`remote_only` mode decided the allowed way; any failure → flag `approval_invalid`. **Never refuse the money row** (data-model §5: "kept and flagged; it is never refused"). Copy the flag insert from `20261114100700_create_record_money.sql`. Apply via MCP, advisors, log.
- [X] T036 [US4] Migration `supabase/migrations/20261118100800_merge_row_roles_approvals.sql`: re-create `merge_row` from its latest version: `roles` uploads → `sync_issues` with reason `use_rpc`; `approvals` uploads → allow only the transitions in data-model §4 (`pending → approved|rejected|expired|no_longer_needed`), anything else → `sync_issues` reason `bad_transition`; a decision must satisfy the same approver rules as T035(d) → else `sync_issues` reason `approval_not_allowed`; a `pin` decision when policy mode is `remote_only` (or a remote decision when `pin_only`) → `approval_mode`; on insert write audit `approval_requested`, on decision `approval_decided` with details `{status, by, via: "pin"|"remote"}`. Apply via MCP, advisors, log.
- [X] T037 [P] [US4] Show the new reasons in the sync issues screen: add the strings for `use_rpc`, `bad_transition`, `approval_not_allowed`, `approval_mode` and the review flag `approval_invalid` in `lib/features/sync_issues/` and the review flag list (find where `over_discount_limit` is mapped to text and add next to it).
- [X] T038 [US4] pgTAP part 2 in `supabase/tests/roles_security.test.sql` (use `_t_pay`): (6) over-limit discount without approval is kept and flagged `over_discount_limit`; (7) same with a valid approval is not flagged; (8) a used approval cited twice → second row flagged `approval_invalid`; (9) self-approved approval → `approval_invalid`; (10) wrong branch → `no_permission`; (11) edit older than `edit_days_back` → `late_entry`, and calendar vs working mode gives different results across a Friday. Run via MCP `execute_sql`; all `ok`; log.

**Checkpoint (Opus review)**: stop; ask the owner to switch to Opus to review T035–T038. Then gate green; pgTAP 1–11 ok; quickstart 18–21.

---

## Phase 5: User Story 2 — Approval with a PIN on the same PC (P1)

**Goal**: when a receptionist goes over a limit, a manager on the same PC enters their PIN; the row carries the approval.

**Independent test**: quickstart checks 8–13.

- [X] T039 [US2] `lib/core/approvals/data/approvals_local.dart` + `approvals_repo_impl.dart`: insert a `pending` approval (`expires_on` = today's working date), decide one, mark `no_longer_needed`, watch pending for my branches. Writes are local first and sync (mergeable). Copy `local_billing_datasource.dart`.
- [X] T040 [US2] `lib/core/approvals/data/pin_lock.dart` on `approval_pin_attempts` (local-only): 5 wrong PINs → locked 15 minutes per approver per PC (research R12); on lock, write nothing to `audit_log` locally, but create a sync-safe signal the server turns into `approval_pin_locked` (follow `contracts/server-contract.md`; if it says the server logs it on the next decision, do that). Test in `test/core/approvals/pin_lock_test.dart` (5th failure locks, unlock after 15 min with a fake clock).
- [X] T041 [US2] Use cases in `lib/core/approvals/domain/usecases/`: `RequestApproval`, `ApproveWithPin` (verifies the approver PIN the same way the app verifies a PIN today — `grep -rn "verifyPin\|pin_hash" lib`; never store or log the PIN; uses `canDecide` from T020), `RejectApproval`, `CancelApproval`. Register under `// slice 007 use cases`, update locator test.
- [X] T042 [US2] `lib/core/approvals/presentation/approval_pin_dialog.dart`: shows what is asked (kind, amount or %, reason field 3–200 chars), approver picker limited to members who can cover it, PIN field, lock message with minutes left; hidden "PIN" path when policy is `remoteOnly`. Copy `money_dialogs.dart`. Widget test `test/core/approvals/approval_pin_dialog_test.dart`: correct PIN approves; self as approver is not offered.
- [X] T043 [US2] Call sites (Opus review): when the local limit check fails, offer "Ask for approval" instead of blocking: discount in billing (`patient_money_cubit.dart` and the discount field), refund and void in `money_dialogs.dart`, late change on a visit/payment older than `edit_days_back`. Pass the `approval_id` into the money row. If the bill changes after approval, call `CancelApproval` (`no_longer_needed`). Do not change the money math.

**Checkpoint**: gate green; quickstart 8–13 at 1366/1024/800 px, light and dark.

---

## Phase 6: User Story 3 — Remote approval (P2)

**Goal**: the request shows on the manager's own PC with a bell and toast; they approve there; it expires at the day change (or the owner's chosen time).

**Independent test**: quickstart checks 14–17.

- [X] T044 [US3] `lib/core/approvals/presentation/approvals_inbox.dart` at route `/approvals`: pending list for branches the approver covers; approve / reject (optional reason ≤ 200); five data states; shown only to `admin.approve_requests`. Copy `money_settings_screen.dart` for states.
- [X] T045 [US3] Bell and toast via `lib/core/alerts/` (research R11): a new alert source for pending approvals I can decide; toast once per new request; the requester sees approved/rejected. Do not edit `app_scaffold_shell.dart`; if the bell needs a slot there, stop and ask the owner.
- [X] T046 [US3] Client expiry: at app start and at `day_change_hour` (or `expiry_hours` after creation in `afterHours` mode), mark my own pending requests `expired`. Hook it next to the existing day-change logic (`open_cash_day.dart` / `arrival_hooks.dart` pattern).
- [X] T047 [US3] Migration `supabase/migrations/20261118100900_expire_approvals_cron.sql`: `public.expire_approvals()` (`security definer`, `search_path=''`) sets `expired` on pending rows past their deadline per `approval_policy()`, writing `approval_expired` audit rows; `cron.schedule('expire-approvals', '*/15 * * * *', 'select public.expire_approvals()')` (copy the latest `cron.schedule` migration). Apply via MCP, advisors, log; verify with `execute_sql` on `cron.job`.
- [X] T048 [US3] Widget test `test/core/approvals/approvals_inbox_test.dart`: a pending request appears, approve calls the use case, the row leaves the list.

**Checkpoint**: gate green; quickstart 14–17 with two signed-in PCs (or two desktop instances with different members).

---

## Phase 7: User Story 5 — Audit log screen (P3)

**Goal**: members with `admin.view_audit_log` read who changed roles and who approved what.

**Independent test**: quickstart checks 22–24.

- [X] T049 [P] [US5] `lib/features/audit/data/audit_local.dart` + `domain/audit_entry.dart` + `domain/usecases/watch_audit.dart`: read the synced `audit_log` with filters (date range, member, action group: roles / approvals / money / all); page by 100.
- [X] T050 [US5] `lib/features/audit/presentation/audit_screen.dart` + cubit at `/settings/audit`, guarded by `admin.view_audit_log`: list with time, member, action text, and a details sheet that shows `role_saved` added/removed and limits before/after in words, not JSON. Five data states (empty: "No changes yet"). Copy `money_settings_screen.dart` + `record_visit_sheet.dart`.
- [X] T051 [US5] Register under `// slice 007 use cases` in `lib/core/utils/services_locator.dart`; add the same types to `test/core/utils/services_locator_test.dart`; add a "Change history" row in `lib/features/settings/presentation/clinic_settings_screen.dart` (list entry only; keep the rest of the screen as it is).

**Checkpoint**: gate green; quickstart 22–24.

---

## Phase 8: Clinic policy settings (owner's request: Egypt and Gulf clinics work differently)

**Goal**: the owner chooses, in Settings → Approvals and limits policy, every behaviour that differs between clinics. Defaults keep today's behaviour.

| Setting | Choices (default first) | Who reads it |
|---|---|---|
| When a request expires | at the day change (`day_change_hour`) · after N hours (1–72) | T046, T047 |
| How approvals are given | PIN or remote · PIN only · remote only | T036, T042, T044 |
| Who sees the change history | members whose role allows it · Owner only | T023, T015 |
| "Days back" counts | working days · calendar days | T035, T020 |
| Weekly days off | Friday (Egypt) · Friday + Saturday (Gulf) · custom days | `working_dates_between` |
| Discount limit is | a percent · a fixed amount in the clinic currency (EGP, SAR, AED, KWD, QAR, BHD, OMR, JOD) | T023, T028, T035 |
| Starting limits for new roles | discount, days back, branches, approve-up-to | T023 |

- [X] T052 Migration `supabase/migrations/20261118101100_extend_set_clinic_rules_roles.sql`: re-create `set_clinic_rules` from `20261115100700_extend_set_clinic_rules_cash.sql`; accept key `approvals`; validate: `expiry in ('day_change','after_hours')`, `expiry_hours` 1–72 and required only for `after_hours`; `mode in ('both','pin_only','remote_only')`; `audit_visibility in ('by_permission','owner_only')`; `days_back_mode in ('working','calendar')`; `weekly_off_days` int array of 0–6 distinct values (1–7 ISO; at most 6 entries); `discount_limit_mode in ('percent','amount')`; `new_role_defaults` valid per RoleLimits. Merge one level like `money` and `cash`. Audit action `approval_policy_changed` with before/after. When `audit_visibility` changes to `owner_only`, remove `admin.view_audit_log` from non-owner roles in the same transaction and audit each as `role_saved`. When `discount_limit_mode` changes to `amount`, refuse with `amount_limits_missing` unless every role that has a non-zero `max_discount_pct` has `max_discount_minor` (the UI collects them first). Apply via MCP, advisors, log.
- [X] T053 Settings data: add `approvals` read/write to `lib/features/settings/data/settings_remote.dart`, `clinic_settings_repo_impl.dart` and `domain/usecases/settings_usecases.dart` (`SaveApprovalPolicy`), copying how `cash` was added in slice 006.
- [X] T054 `lib/features/settings/presentation/approval_policy_screen.dart` at `/settings/policy`, guarded by `settings.clinic`: one card per row of the table above, each with a one-line plain explanation of what changes; currency shown from the clinic setting (T022 for decimals); weekly days off as chips with presets "Egypt" and "Gulf"; switching discount mode to amount opens a step that asks for the amount per role before saving. Copy `money_settings_screen.dart`. Add a "Approvals and limits policy" row to the settings list (list entry only).
- [X] T055 Wire the policy into the app: `ApprovalPolicy` (T019) is read in the role editor `lib/features/roles/presentation/role_editor_screen.dart` and `widgets/role_limits_form.dart` (amount vs percent), the PIN dialog `lib/core/approvals/presentation/approval_pin_dialog.dart` (hide when `remoteOnly`), the inbox `lib/core/approvals/presentation/approvals_inbox.dart` (hide when `pinOnly`), client expiry (T046) and `workingDatesBack` (T020). No other place may read the raw JSON.
- [X] T056 Tests: `test/features/settings/approval_policy_test.dart` (`ApprovalPolicy.fromJson` defaults and one Gulf preset round trip) and pgTAP (12) in `roles_security.test.sql`: `set_clinic_rules` refuses `expiry_hours = 0`, and `owner_only` strips `admin.view_audit_log` from Branch manager. Run via MCP.

**Checkpoint**: gate green; pgTAP 1–12 ok; policy screen checked at 1366/1024/800 px, light and dark, in Arabic (RTL) and English.

---

## Phase 9: Admin console

**Goal**: the platform admin page shows role and approval counts per org (contracts/admin-contract.md).

- [X] T057 Migration `supabase/migrations/20261118101000_admin_counts_007.sql`: re-create the admin counts function from its latest version (`grep -l "admin_counts" supabase/migrations`), adding per org `roles: {custom, total}`, `approvals: {pending, approved_7d, rejected_7d, expired_7d}`, `review_flags_7d: {approval_invalid, no_permission, late_entry}`, and `policy: {mode, days_back_mode, discount_limit_mode}` (no personal data). Keep the same access check as before. Apply via MCP, advisors, log.
- [X] T058 (N/A: the edge function only creates and deletes clinics, nothing to pass through) `supabase/functions/platform-admin/index.ts`: pass the new fields through (copy how the 006 cash counts were added). Deploy with Supabase MCP `deploy_edge_function` (project `cusbnavrvygblecvqlcj`, name `platform-admin`, keep `verify_jwt` as it is now — check with `get_edge_function` first). Smoke test by calling it the same way notes.md records for slice 006; log.
- [X] T059 [P] (N/A: tool/admin.dart only has create-clinic) `tool/admin.dart`: print the new counts in the org table (columns Roles, Pending, Flags 7d) and a detail block per org.
- [X] T060 [P] `tool/build_admin_site.py`: add the same columns and a small "Approvals (7 days)" section to the generated page; rebuild and open it in the browser pane to check it; log.

**Checkpoint**: admin page shows the counts for the test clinic (quickstart 27).

---

## Phase 10: Polish

- [X] T061 Run `bash tool/check_no_stubs.sh` and remove every `.gitkeep` and placeholder page from T002/T004.
- [ ] T062 Full gate; pgTAP 1–12 via MCP; `get_advisors` security + performance with no new ERROR; record all three in `notes.md`.
- [ ] T063 DESIGN_SYSTEM §13 pass on roles list, role editor, PIN dialog, inbox, audit screen, policy screen: 1366, 1024, 800 px × light, dark × English, Arabic. Fix anything off; note results in `notes.md`.
- [X] T064 [P] Update `docs/SUPABASE.md` with the new tables, functions, cron job, sync bucket and policy key.
- [ ] T065 Walk `quickstart.md` checks 1–27 on the test clinic; tick each in `notes.md` with the date. SC-007 (25): existing clinics keep Receptionist 10%. SC-008 (26): a modified app's over-limit row is flagged.
- [ ] T066 Final report to the owner: what was applied on Supabase (versions), what the owner still has to do (deploy `powersync/sync-config.yaml`), open WARNs, and ask whether to commit.

---

## Dependencies and execution order

- Phase 1 → Phase 2 (server T006–T013 needs Opus review before T013 applies anything) → Phase 3 (US1).
- Phase 4 (US4) needs T023 (roles exist with limits) and is done before US2/US3, because their flows rely on the
  server checks.
- Phase 5 (US2) needs Phase 4. Phase 6 (US3) needs Phase 5 (shares the approvals repo and use cases).
- Phase 7 (US5) needs only Phase 2 and T023 (audit rows exist); it can run after Phase 3 in parallel with 4–6.
- Phase 8 (policy) needs T012, T023, T035, T036; its UI wiring T055 needs T042, T044, T046.
- Phase 9 needs T008 and T023; it can run any time after Phase 4.
- Phase 10 last.
- Migrations must be applied in version order. Note that `…101000` (admin counts, T057) is applied after
  `…101100` would be if Phase 8 runs first; that is fine because they touch different functions, but apply in the
  order the phases run and log the real order in `notes.md`.

## Parallel opportunities

- Phase 1: T002, T003, T004 together.
- Phase 2: T009, T010, T011 (different check constraints); T015–T020, T022 (different files).
- Phase 3: T024 and T025 together; then T026–T029 in order.
- Phase 7 (T049) can start while Phase 5 is being reviewed.
- Phase 9: T059 and T060 together.

## Implementation strategy

1. **MVP** = Phase 1 + Phase 2 + Phase 3 (US1) + Phase 4 (US4): the owner manages roles and the server enforces
   them. This meets the Master Plan gate "cannot exceed her discount limit" (SC-001) and "over-limit row from a
   modified app is flagged" (SC-002). Stop here and show the owner.
2. Then US2 (PIN approval), US3 (remote), US5 (audit log), each a complete increment with its own checkpoint.
3. Then the policy settings, the admin console and the polish.

## Test budget

| Kind | Files | Count |
|---|---|---|
| Unit | permission_catalogue, role_limits, approval_rules, pin_lock, minor_units, approval_policy | 6 files |
| Bloc | role_editor_cubit, session bloc (one case) | 2 |
| Widget | roles_flow, approval_pin_dialog, approvals_inbox | 3 |
| Structure | schema_test, services_locator_test (extended) | 2 |
| pgTAP | `supabase/tests/roles_security.test.sql` | 12 checks |
| Manual | quickstart.md | 27 checks |
