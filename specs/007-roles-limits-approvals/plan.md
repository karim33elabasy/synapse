# Implementation Plan: Roles, Limits and Approvals

**Branch**: `main` (spec directory `007-roles-limits-approvals`) | **Date**: 2026-11-16 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/007-roles-limits-approvals/spec.md`. The owner asked:
"plan well for this feature" following the design system, security and roles, architecture and the project
aims, "and plan for supabase implementation for it too".

## Summary

Slice 007 turns the two fixed roles (owner, receptionist) into a real role system:

- four starting roles;
- an owner-facing role editor with permissions in 8 groups and three limits (discount %, branches, days back);
- an "Ask for approval" path that a manager can grant on the same PC with their PIN, or from another PC through
  the bell;
- server checks of every upload against the uploader's role;
- a read-only audit log.

It closes the Master Plan Phase 1 gate: "cannot exceed her discount limit" and "an over-limit row from a modified
app is flagged".

The client gains a single source of truth for what a member may do (`CurrentMember.can(...)` and
`CurrentMember.limits`), which every screen already reads. 007 widens what it holds and makes it live.

The server becomes the authority, in line with the constitution's principle IV:

- `record_money` flags over-limit, wrong-branch and late money rows, unless a valid approval covers them;
- `merge_row` refuses non-money rows the uploader may not write;
- new security-definer RPCs own every role change.

Key choices (research):

- **Role keys** (R1). Roles stay in `public.roles`. `key` becomes nullable: system roles keep a key, custom roles
  have none. Permission keys stay flat strings (`patients.edit`), grouped for display by a catalogue.
- **One catalogue on both sides** (R2). Groups, sentences and dependencies live in a Dart catalogue, mirrored by
  `permission_catalogue()` on the server. A pgTAP check fails if the two drift.
- **No silent widening** (R3). Accountant and Branch manager are added to existing clinics as new roles. No
  existing member changes role, and no existing role changes its permissions (SC-007).
- **Interim screen retired** (R4). The editor replaces slice 005's money settings screen. `set_role_money` stays
  callable for one release and writes through `save_role`.
- **Approvals are a synced, mergeable table** (R5). The approver decides by writing the row: on this PC after a
  PIN check against the local hash, or on their own PC from the bell. No Realtime, no push service.
- **Offline approval is trusted, then re-checked** (R6). The server re-checks the approver's permission, branch
  and limit as of `decided_at`. If the check fails, the money row is kept and flagged `approval_invalid`.
- **Expiry by the working date** (R7). A pending request expires at the clinic's day change: on the client when
  read, and on the server by pg_cron every 15 minutes.
- **Server enforcement inside existing gates** (R8). The checks run in `record_money` and `merge_row`. There is no
  new upload path.
- **Audit log as a read model** (R9). It syncs only to holders of `admin.view_audit_log`. The client never
  writes it directly.
- **Live role changes** (R10). A role change syncs down, `SessionBloc` rebuilds `CurrentMember`, and screens
  re-render. An open action that loses permission ends with a calm banner, not a crash.
- **Bell and toast** (R11). Both come from the local `approvals` watch, reusing `lib/core/alerts` and
  `flutter_local_notifications`.
- **Wrong PINs** (R12). Five wrong approver PINs lock that approver's PIN on this PC, reusing the lock screen's
  counter.

## Technical Context

**Language/Version**: Dart 3.12+, Flutter 3.44+ (Windows desktop first, tablet layout below 900 px); SQL on
Supabase Postgres 17; TypeScript (Deno) for the existing Edge Functions.

**Primary Dependencies**:

- In use already, with no new package: flutter_bloc, get_it, dartz, go_router, easy_localization, powersync
  (SQLCipher), supabase_flutter, flutter_local_notifications, crypto.
- Server: pg_cron, which is already enabled.

**Storage**:

- Local: encrypted SQLite through PowerSync. New synced tables: `approvals`, `audit_log` (download only).
  `roles` widens.
- Server: Supabase Postgres with RLS on every table.

**Testing**:

- `flutter test`: unit tests for the catalogue, dependencies, limit checks, expiry and approval validity;
  bloc_test for the cubits; widget tests for the editor and the approval dialog.
- pgTAP: `supabase/tests/roles_security.test.sql`.

**Target Platform**: Windows 10/11 desktop (1366, 1024 and 800 px widths); tablets later.

**Project Type**: Offline-first desktop client with a Supabase backend.

**Performance Goals**:

- Every switch, limit edit and approval responds in under 100 ms locally (DESIGN_SYSTEM §13).
- PIN approval takes under 20 s end to end (SC-003).
- An approval reaches another PC within one sync cycle, under 1 minute (SC-004).

**Constraints**:

- Works fully offline except staff invitations (FR-037).
- Money is never refused, only flagged (III).
- No medical content in audit entries (FR-035).
- All text in Arabic and English (FR-036).

**Scale/Scope**: Clinics of 1–5 branches and up to about 30 members, around 30 permission keys and up to about
20 roles per clinic. Approvals: tens per day.

**Unknowns**: None open. Every Assumption in the spec has a documented default, and research.md records each
decision.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| # | Principle | Result | How |
|---|-----------|--------|-----|
| I | Runnable vertical slices | pass | Each user story ships end to end: US1 editor, US2 PIN approval, US3 remote approval, US4 server checks, US5 audit screen. Each has its own quickstart row. |
| II | Offline-first | pass | Role edits, requests and PIN approvals are local writes that sync later. Expiry is computed from the working date on the PC. Only staff invitations need the network, as before. |
| III | Money is append-only | pass | No money row is edited. An approval links to the money row by id. Server checks add review_flags and never refuse a money row. |
| IV | The database is the authority | pass | `record_money` and `merge_row` re-check role, branch, days back and approval validity. The Owner row and the last owner are protected in SQL. Every RPC is security definer with `search_path = ''`. |
| V | Nothing is lost | pass | A refused non-money row goes to sync_issues ("Needs attention"). Every role change, request and decision writes audit_log in the same transaction. Deleting a role requires reassignment. |
| VI | Reception UX contract | pass | "Ask for approval" replaces a silent refusal. The PIN dialog is keyboard-first. Switch changes save instantly with Undo. Requests are never lost in a modal chain. |
| VII | Arabic and English | pass | Every sentence, group name and reason chip is in RolesStrings and ApprovalStrings in both languages, RTL and LTR. |
| VIII | Clean architecture | pass | New `roles`, `approvals` and `audit` slices with domain, data and presentation. Repositories return `Either<Failure,T>`. Wiring stays in the composition root. Table names come from `lib/core/db/tables.dart`. |
| IX | Generic core | pass | The permission catalogue, limit checks and approval engine sit in `lib/core/auth` and take no dental terms. Approval kinds are data. |
| X | Tests | pass | Pure rules are unit-tested, cubits are bloc-tested, the editor and dialog are widget-tested, and pgTAP covers 10 server checks including the modified-client case (SC-002). |
| XI | Scope discipline | pass | No per-patient permissions, no time-of-day rules, no approval chains, no Realtime. These are recorded as out of scope in the spec. |
| XII | Phase 2 guard rails | pass | Approval kinds and permission keys are extensible data. Nothing assumes one clinic type. |
| XIII | Premium, consistent design | pass | Only App* components, the five data states, a side sheet for the editor, AppDialog for PIN and reject reason, AppToast with Undo. Checked against the DESIGN_SYSTEM §13 checklist at 1366, 1024 and 800 px, light and dark. |

Gate result: **pass**. Re-checked after design: **pass**.

## Decisions taken for the owner

1. **Default limits.**
   - Receptionist: 5% discount, 0 days back.
   - Branch manager: 20% discount, 7 days back, can approve.
   - Accountant: 0% discount, 7 days back.
   - Owner: unlimited.
   - Existing clinics keep their receptionist's current percentage (it was 10%), so nobody loses an ability
     (SC-007).
2. **Who approves.** Any member with `admin.approve_requests` whose own limit covers the request and whose
   branches include the request's branch. A member can never approve their own request.
3. **Expiry.** A request expires at the clinic's day change (`day_change_hour`, default 04:00), the same
   boundary as the working date in slices 005 and 006.
4. **Audit visibility.** Only the Owner sees the audit log by default. It becomes visible to other roles by
   switching on "See the audit log".
5. **Days back.** Counted in working dates from today. 0 means today only. It covers edits and late entries of
   visits, payments and expenses.
6. **Branches.** "All branches" is stored as `"all"`, so new branches are covered automatically. A list of ids
   covers only those branches.
7. **Deleting a role.** Allowed only after choosing a replacement role for its members, in one step. A system
   role can be renamed and edited but not deleted, except Accountant and Branch manager, which can be deleted
   when unused.
8. **set_role_money.** Kept for one release as a thin wrapper over `save_role`, so an older client in the field
   keeps working. It will be removed in slice 009.

## Project Structure

### Documentation (this feature)

```text
specs/007-roles-limits-approvals/
├── spec.md
├── plan.md               # this file
├── research.md           # R1–R12
├── data-model.md         # roles, catalogue, approvals, audit_log, review_flags
├── quickstart.md         # two-PC validation run
├── supabase-steps.md     # what runs from the session, what the owner runs
├── contracts/
│   ├── ui-contract.md
│   ├── domain-contract.md
│   ├── server-contract.md
│   └── admin-contract.md
└── checklists/
    └── requirements.md
```

### Source Code (repository root)

```text
lib/
├── core/
│   ├── auth/
│   │   ├── domain/
│   │   │   ├── entities/permission.dart          # + new keys, PermissionGroup
│   │   │   ├── entities/permission_catalogue.dart # NEW groups, sentences, dependencies
│   │   │   ├── entities/role_limits.dart          # NEW discount %, branches, days back
│   │   │   ├── entities/current_member.dart       # + limits, branchIds, can()
│   │   │   └── rules/limit_rules.dart             # NEW pure checks
│   │   ├── data/member_model.dart                 # + parse limits
│   │   └── manager/session_bloc.dart              # rebuild on role change (watch)
│   ├── approvals/                                  # NEW generic engine
│   │   ├── domain/{entities,rules,repositories,usecases}/
│   │   ├── data/{approval_model.dart,approvals_repository_impl.dart}
│   │   └── presentation/{approval_dialog.dart,pin_approval_dialog.dart,approvals_cubit.dart}
│   ├── alerts/                                     # + approvals source for the bell, toast
│   ├── db/tables.dart, schema.dart                 # + approvals, audit_log
│   └── sync/data/synapse_connector.dart            # + approvals upload, refusal → sync_issues
├── features/
│   ├── roles/                                      # NEW role editor
│   │   ├── domain/{entities,repositories,usecases}/
│   │   ├── data/roles_repository_impl.dart
│   │   └── presentation/{roles_screen.dart,role_editor_sheet.dart,widgets/,manager/role_editor_cubit.dart}
│   ├── audit/                                      # NEW read-only audit log
│   │   └── presentation/{audit_log_screen.dart,manager/audit_log_cubit.dart}
│   ├── staff/                                      # role picker lists all roles
│   ├── billing/, cash/, visits/                    # "Ask for approval" call sites
│   └── settings/money_settings_screen.dart         # removed; route redirects to roles
└── l10n strings: RolesStrings, ApprovalStrings, AuditStrings (ar, en)

supabase/
├── migrations/20261118100000_… → 20261118101000_…   # see contracts/server-contract.md
├── functions/platform-admin/                        # + approvals and flag counts
└── tests/roles_security.test.sql                    # NEW pgTAP

powersync/sync-config.yaml                            # + approvals, audit_log buckets
docs/SUPABASE.md                                      # + §8 "Slice 007"

test/
├── core/auth/permission_catalogue_test.dart, limit_rules_test.dart
├── core/approvals/approval_validity_test.dart, expiry_test.dart, approvals_cubit_test.dart
├── features/roles/role_editor_cubit_test.dart, role_editor_sheet_test.dart
└── features/audit/audit_log_cubit_test.dart
```

**Structure Decision**:

- The approval engine and limit rules are generic, so they live in `lib/core` (principle IX).
- The role editor and the audit screen are owner-facing features, so they live in `lib/features`.
- Billing, cash and visits only call `RequestApproval` and read the result. They never check limits themselves.

## Build order

1. **Foundation**:
   - the server migrations for roles, the catalogue, approvals, audit actions and review rules, with RLS;
   - pgTAP;
   - schema.dart and tables.dart;
   - the sync rules;
   - `PermissionCatalogue`, `RoleLimits` and `limit_rules` with unit tests.
2. **US1, the role editor**:
   - the roles screen and editor sheet;
   - `save_role`, `copy_role` and `delete_role_reassign`;
   - Undo and audit;
   - the staff role picker;
   - retire money settings.
3. **US4, server enforcement**:
   - the `record_money` checks for branch, days back and approval link;
   - the `merge_row` refusals;
   - flags and sync_issues;
   - the pgTAP modified-client case.
4. **US2, same-PC approval**:
   - the "Ask for approval" call sites;
   - the PIN dialog, with five wrong PINs locking that approver;
   - offline validity.
5. **US3, remote approval**:
   - the bell count;
   - the Windows toast;
   - the decide sheet with reject reasons;
   - expiry by pg_cron and on the client.
6. **US5, the audit log screen**: filters, search, and the visibility switch.
7. **Polish**:
   - the admin console counts;
   - the docs/SUPABASE.md §8 entry;
   - the DESIGN_SYSTEM §13 pass at three widths in both languages and themes;
   - the quickstart on two PCs.

## Complexity Tracking

| Item | Why needed | Simpler alternative rejected because |
|------|------------|--------------------------------------|
| Catalogue mirrored in Dart and SQL | The server must refuse unknown keys and enforce dependencies; the client needs sentences offline. | Server-only catalogue fetched online breaks offline role editing (II). A pgTAP drift check keeps them equal. |
| Offline approver PIN check | Same-PC approval must work with no internet (FR-028). | Online-only approval would block the front desk whenever the line drops. |
| Server re-check of offline approvals | A modified client could forge `decided_by` (SC-002). | Trusting the client violates IV. Refusing the money row violates III, so it is flagged instead. |
| pg_cron expiry job | Requests on a PC that stays offline must still read as expired elsewhere. | Client-only expiry leaves stale "pending" rows on other PCs and in the admin counts. |
