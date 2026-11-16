# Research and decisions: Roles, Limits and Approvals (slice 007)

Every open point from Technical Context is settled here. Each entry gives the decision, why it was chosen and
what was rejected. Sources: [spec.md](spec.md), `.specify/memory/constitution.md`, docs/ARCHITECTURE.md,
docs/SUPABASE.md, docs/DESIGN_SYSTEM.md, docs/Master Plan.md and the code as it stands after slice 006.

## R1 · Role identity: nullable `key`, flat permission strings

- **Decision**: `public.roles.key` stays, but becomes nullable. System roles carry a key: `owner`, `receptionist`,
  `accountant` or `branch_manager`. Custom roles have `key = null` and are told apart by `id` and a per-org unique
  `name`. Permissions stay a flat jsonb array of dotted strings such as `billing.discount` or
  `admin.approve_requests`.
- **Why**: Code that already checks `key = 'owner'` (last-owner guard, platform admin counts) keeps working.
  Flat strings are what `has_permission()` already reads, so no current check changes (SC-007).
- **Rejected**: A separate `custom_roles` table splits one concept in two. A nested permission tree makes
  `has_permission()` and RLS slower and harder to test.

## R2 · One permission catalogue, mirrored in Dart and SQL

- **Decision**: `lib/core/auth/permission_catalogue.dart` lists every key with its group, its label key in
  RolesStrings and its dependencies (for example `billing.refund` needs `billing.view`). The server holds the
  same list in `public.permission_catalogue()`, an immutable SQL function. A pgTAP test and a Dart unit test
  compare both against one fixture, `supabase/tests/fixtures/permission_keys.txt`, so drift fails CI.
- **Why**: The editor needs labels and grouping offline. The server must reject unknown keys from a modified
  client (FR-010). One shared fixture keeps the two sides honest without code generation.
- **Rejected**: A synced `permissions` table adds a sixth synced object for static data. Code generation adds
  a build step the project does not have.

## R3 · New system roles without changing anyone's access

- **Decision**: `role_templates()` v2 gains Accountant and Branch manager. The migration inserts both into every
  existing org, unassigned. Owner and Receptionist rows keep their current permissions and limits. Only new orgs
  get the new Receptionist default of 5%. Existing receptionists stay at 10%.
- **Why**: FR-021 and SC-007 say no member gains or loses an ability on upgrade.
- **Rejected**: Rewriting existing receptionist rows to the new defaults would silently change live clinics.

## R4 · The role editor replaces Money settings

- **Decision**: The roles screen with its editor sheet becomes the one place to change permissions and limits.
  `set_role_money` stays for one release as a thin wrapper over `save_role`, so an older client that is still
  installed keeps working. It is dropped in slice 009. The money settings route redirects to the roles screen.
- **Why**: Two screens editing the same row invite conflicts and confuse the owner (FR-007).
- **Rejected**: Keeping both screens. Dropping `set_role_money` now would break PCs that have not updated yet.

## R5 · Approvals are a synced table, not Realtime

- **Decision**: `public.approvals` is a normal synced, mergeable table with the five synced-table pieces. The
  requester inserts a `pending` row. The approver updates it to `approved` or `rejected`. Other PCs see it
  through PowerSync.
- **Why**: Offline-first (constitution II). PowerSync already delivers rows within seconds when online, which
  meets SC-004 (another PC within 1 minute). Approvals still work between two PCs on the same LAN when the
  internet is down if the approver is at the same PC (PIN path, R12).
- **Rejected**: Supabase Realtime channels need a live connection and a second delivery path to secure.
  Edge Functions with push add a server dependency for no gain.

## R6 · Offline approvals are re-checked on the server

- **Decision**: When an approval reaches the server, `merge_row` checks it as of `decided_at`: the approver held
  `admin.approve_requests`, their limit covered the request, their branches covered the branch, and they were
  not the requester. If any check fails the row is kept, never refused, and a `review_flags` row is written with
  rule `approval_invalid`. The money row that relied on it is flagged the same way instead of
  `over_discount_limit`.
- **Why**: Money rows are never refused (constitution IV). The owner sees and settles the problem in review.
- **Rejected**: Refusing the approval would lose a real payment. Trusting the client would let a modified app
  approve itself (SC-002).

## R7 · Expiry at day change

- **Decision**: Each request carries `expires_on`, the working date it was made. It expires when the clinic's
  working day ends at `day_change_hour` (default 04:00). The client marks its own pending rows `expired` on the
  next app start or day change. A pg_cron job, `expire_approvals`, runs every 15 minutes on the server and does
  the same for rows no client has closed, writing `approval_expired` to audit.
- **Why**: Spec assumption, end of working day. Two paths mean a PC that stays off still has its requests closed.
- **Rejected**: A fixed number of hours ignores night shifts. Client-only expiry leaves stale rows forever if the
  PC never returns.

## R8 · Limits are checked where the data lands

- **Decision**: Client checks live in pure rules (`limit_rules.dart`) and run before any save. Server checks live
  in `record_money` (discount, branch, days back) and `merge_row` (non-money tables). A non-money row outside
  the member's branches or days back goes to `sync_issues`. A money row is kept and flagged with `no_permission`
  or `late_entry`.
- **Why**: Constitution IV and V: the client is never trusted, money is never refused. These two functions are
  already the only write paths, so no new trust boundary appears.
- **Rejected**: Triggers on each table would repeat logic and run inside PowerSync replication.

## R9 · Audit log visibility and writing

- **Decision**: `audit_log` syncs only to members holding `admin.view_audit_log` (Owner by default), through a
  separate sync bucket. Only server functions write it. The client reads it and never inserts.
- **Why**: FR-030 to FR-033. Staff should not see who changed whose limits. A client that cannot write audit
  cannot forge it.
- **Rejected**: Syncing audit to everyone and hiding it in the UI leaks it to anyone who opens the database.
  An online-only audit screen fails offline-first.

## R10 · A role change applies at once

- **Decision**: `SessionBloc` watches the member's role row. When it changes, `CurrentMember` is rebuilt and
  the shell re-checks the route. An open action whose permission was removed ends with a calm banner
  ("Your role changed. This action is no longer available.") and nothing is saved.
- **Why**: FR-008 and the edge case about a role edited mid-action. No restart is needed.
- **Rejected**: Applying changes on next sign-in leaves a window where removed rights still work.

## R11 · Bell, toast and Windows notification

- **Decision**: The approvals watch drives a bell count in the shell header, an in-app toast for new requests the
  member can approve, and a Windows notification through `flutter_local_notifications` when the app is not in
  focus. All three go through `lib/core/alerts` so the copy and the rules sit in one place.
- **Why**: FR-016 and SC-003. The design system already defines the toast and badge components.
- **Rejected**: Separate notification code in each feature. Sound alerts, which the spec leaves out.

## R12 · Approver PIN at the same PC

- **Decision**: An approver standing at the requester's PC enters their staff PIN in `PinApprovalDialog`. The PIN
  is checked against the local hashed PIN that slice 002 already stores. Five wrong PINs lock that approver's
  PIN approvals on this PC for 15 minutes and write an audit entry on sync.
- **Why**: SC-003, approval in under 20 seconds, and it works offline. The lockout stops guessing.
- **Rejected**: Sending the PIN to the server needs a connection. A shared manager code cannot say who approved.
