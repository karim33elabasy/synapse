# Research: Sign-in, Clinic, Device and Sync

**Date**: 2026-11-11 · **Spec**: [spec.md](spec.md) · **Plan**: [plan.md](plan.md)

Each entry is a decision the plan depends on. "Checked" says what the decision rests on; "To prove"
says what the implementation must still demonstrate. Entries marked **(verify)** rest on
documentation or on the installed package source but have not been run yet; the first task that
touches them runs them and removes the mark, as `docs/SUPABASE.md` requires.

## R1. Backend shape: one Supabase project, PowerSync Cloud, one Edge Function

- **Decision**: Supabase (Postgres, Auth, RLS) as the authority, PowerSync for the local database
  and sync, and exactly one Supabase Edge Function, `staff-admin`, for the actions that need the
  Auth admin API (create a staff account, reset a password, disable and enable an account, create a
  clinic). Everything else is SQL: tables, RLS, and `security definer` / `security invoker`
  functions called by RPC.
- **Rationale**: creating users, setting another user's password and banning a user are only
  possible with the service role key, which may never be in the app (constitution IV). An Edge
  Function is the free, in-Supabase place for that key. All other rules stay in Postgres, where the
  constitution wants them.
- **Consequence**: Edge Functions arrive in Phase 1 instead of Phase 2 (Master Plan §3 says "Phase
  2"). This is listed in Complexity Tracking. The function is TypeScript on Deno, the only non-Dart,
  non-SQL code in the repository.
- **Alternatives**: a `security definer` SQL function writing into `auth.users` directly (rejected:
  undocumented, breaks on Auth upgrades, skips password hashing rules); us creating every account
  by hand in the dashboard (rejected by the clarification: the owner manages staff in the app); a
  small custom server (rejected: constitution XI).

## R2. Sign-in names on Supabase Auth

- **Decision**: a sign-in name (`mona.dental`) is mapped to an internal address
  `<sign-in name>@staff.synapse.invalid` that is never shown and never receives mail. Accounts are
  created by `staff-admin` with `email_confirm: true`; public sign-ups are off. The app turns the
  typed name into the address before calling `signInWithPassword`. `members.sign_in_name` keeps the
  name itself, unique across SYNAPSE (`citext`-style: stored lower-case, checked by a unique index).
- **Rules**: 3 to 32 characters, lower-case Latin letters, digits, `.` and `-`, starting with a
  letter; typed upper case is lowered; Arabic letters trigger the "keyboard language" hint.
- **Rationale**: Supabase Auth signs in by email or phone only. A reserved `.invalid` domain
  (RFC 2606) can never be delivered to, so no mail can leak and no real address is needed.
- **(verify)**: that GoTrue accepts a `.invalid` domain when the admin API creates the user. If it
  refuses, use a sub-domain of the product domain with no mail records; the mapping lives in one
  constant (`AuthConstants.staffEmailDomain`), so nothing else changes.
- **Alternatives**: phone sign-in (needs SMS, costs money, refused in clarify); real emails
  (refused in clarify); a custom auth provider issuing JWTs (rejected: more code to own than the
  mapping).

## R3. One Supabase client per signed-in member

- **Decision**: every member signed in on the PC gets their own `SupabaseClient` (from the
  `supabase_flutter` package, but not the `Supabase.instance` singleton), held by a
  `MemberSessionPool` in `core/auth`. Each client persists its session JSON in the secure store
  under `session.<member_id>` and saves it again on every token refresh. On start the pool restores
  each saved session without the network; refresh happens when online.
  `signIn` takes the member id as a parameter, because the session is stored under
  `session.<member_id>` and a member id is not the Auth user id. A saved session whose access token
  has expired cannot be refreshed offline: it is kept as pending and retried (`recoverPending`),
  never dropped; only a session the server refuses is dropped and reported on `sessionLost`.
- **Rationale**: the constitution requires each change to be uploaded with the session of the
  member who made it. The singleton holds one session only. Separate clients keep sessions apart
  and make "who sent this" a property of the client used, not of a field.
- **Risk**: refresh tokens rotate. If the app dies between a rotation and saving the new token, that
  member's saved session stops working and they must sign in again; their waiting changes park in
  "Needs attention" until they do (R7). Save happens in the `onAuthStateChange` handler before
  anything else.
- **(verify)**: restoring a session with `auth.recoverSession(json)` (or `setSession(refresh)`) on a
  non-singleton client in supabase 2.10; that auto-refresh can be switched off while offline
  without throwing.
- **Alternatives**: one session and a trusted `updated_by` (rejected: the constitution forbids
  trusting it); signing every change with a device key (backlog item, before the first paying
  clinic).

## R4. Which member made each queued change: PowerSync metadata

- **Decision**: synced tables written by the app (`contacts`, `events`, `audit_log`) are declared
  with `trackMetadata: true`. `AppDatabase.insert/update` writes `_metadata` as JSON
  `{"m": <member id>, "t": <device time ISO-8601>}` on every write. The connector reads
  `CrudEntry.metadata` to pick the member's client and the device time for conflict decisions.
- **Checked**: `powersync` 2.6.1 source: `Table(trackMetadata: true)` adds a hidden `_metadata`
  column whose value is copied into each `CrudEntry.metadata`; it is not allowed on local-only
  tables (`lib/src/schema.dart` lines 75–118, `lib/src/crud.dart` line 81).
- **Rule**: a PowerSync transaction holds the writes of one `writeTransaction`, and one transaction
  is always made by one member (the unlocked one), so the connector uses the member of the first
  entry and checks that all entries agree; a mismatch is a programming error and parks the change.
- **Alternatives**: reading `updated_by` out of `opData` (rejected: a PATCH may not contain it);
  a local side table keyed by transaction id (rejected: PowerSync does not expose the id at write
  time).

## R5. Field-level "made last wins" on the server

- **Decision**: `contacts` uploads go through `public.merge_contact(p_id, p_op, p_data, p_device_ts)`
  (`security definer`, `set search_path = ''`; because `contacts` has no insert or update policy, the function itself checks org membership, `patients.create`/`patients.edit` and `actor_mismatch`, so RLS cannot be bypassed and direct writes stay impossible; decided 2026-11-12 after analyze). The server keeps `contacts.field_times jsonb` with
  the effective time of the last accepted value of each column. For each column in `p_data`, the
  effective time is `least(p_device_ts, now())`; the value is applied only when that time is equal
  to or later than the stored time for the column. A PUT of an existing id is treated as a PATCH of
  all its columns. The function returns `now()` (used by R10).
- **Rationale**: the clarification chose "made last wins, by the PC's time, a clock ahead of the
  server counts as arrival time". PowerSync PATCH entries carry only the changed columns, which
  gives field level for free; the server needs only the per-column time to refuse an older value
  that arrives late.
- **Losing values stay visible**: each device writes its own `contact_updated` event with
  `from`/`to` in the same transaction as the change (slice 001), and events are insert-only, so the
  history on every PC shows both edits whatever the outcome.
- **Not synced down**: `field_times` stays on the server; the sync stream lists columns explicitly.
- **Tests**: a pgTAP table of cases (newer wins, older loses, equal time, clock ahead clamped,
  different columns both kept, PUT of an existing id) and the same cases as a Dart test that runs
  two local databases against the local stack (R13).
- **Alternatives**: PowerSync default (last upload wins, rejected in clarify); a CRDT per column
  (rejected: complexity with no extra benefit for single-value fields).

## R6. Upload connector: what retries and what parks

- **Decision**: `SynapseConnector.uploadData` takes the next CRUD transaction and:
  1. resolves the member and their client (R3, R4);
  2. sends each entry: `contacts` → `merge_contact`; `events` and `audit_log` → `insert ... on
     conflict (id) do nothing` through PostgREST upsert with `ignoreDuplicates`;
  3. on success, `complete()`.
- **Classification of failures**:

  | Failure | Action |
  | --- | --- |
  | No network, timeout, HTTP 5xx, 429 | throw → PowerSync retries with back-off |
  | Access token expired and refresh succeeds | refresh, retry once in place |
  | Refresh fails (account disabled, session revoked, refresh token reused) | park: `member_session_ended` |
  | No saved session for the member on this PC | park: `member_session_missing` |
  | Postgres `42501` (RLS), `23xxx` (constraint), `P0001` (raised by a function), PostgREST 4xx | park: `refused_by_server` with the code |
  | Any other error, 20th consecutive attempt on the same transaction | park: `could_not_send` |

- **Parking** = in one local write transaction: insert a `sync_issues` row holding the whole
  transaction (table, op, id, data, metadata of every entry) and the reason; then `complete()` the
  PowerSync transaction. The queue moves on, so one member's problem never blocks another's
  (FR-025). "Try again" replays the stored entries through the same path (R7).
- **Checked**: PowerSync's own Supabase guidance (`skills/powersync-sdk/references/supabase-auth.md`,
  "Error handling strategy"): permanent 4xx/RLS errors must `complete()` or the queue stalls
  forever; transient ones must throw.
- **Consequence to show in the UI**: once a parked change is completed, the next checkpoint brings
  the PC back to the server's state, so a refused new patient leaves the patient list. The
  "Needs attention" item shows the patient's name and number from the stored entry and "Try again"
  brings them back. This is written in the item's explanation text.

## R7. "Needs attention" is local to the PC in this slice

- **Decision**: `sync_issues` is a **local-only** table in this slice (not the server table of
  Master Plan §6.1). Columns: id, kind, reason_code, server_code, entries (JSON), member_id,
  made_at, status (`open`/`resolved`), resolution (`sent`/`discarded`), resolved_by, resolved_at,
  reason, attempts.
- **Resolve by discard**: an Owner discards with a reason; the row is marked resolved and an
  `audit_log` row (`action = 'sync_change_discarded'`, the summary of the entries, the reason) is
  inserted through the normal synced path, uploaded under the Owner's own session.
- **Rationale**: a refused change by definition did not reach the server, and its owner may have no
  valid session, so it can only live on the PC that holds it. The spec scopes the list to the PC
  (US6.6). A server copy is useful for support only and joins with the admin console (slice 020,
  backlog).
- **Alternatives**: uploading issue rows to a server table (rejected for now: needs an actor for a
  row about a failed actor, and nothing in this slice reads it).

## R8. Sync streams, not legacy sync rules

- **Decision**: `powersync/sync-config.yaml` with `config: edition: 3` and one auto-subscribed
  stream `clinic` whose `with` block resolves the caller's organization from `members` by
  `auth.user_id()`, and whose `queries:` list returns, with explicit columns:
  `organizations` (own), `branches`, `roles`, `members` (without `user_id`), `devices`, `contacts`
  (without `field_times`), `events`.
- **Checked**: the installed SDK's reference (`references/sync-config.md`): Sync Streams are the
  default for new projects; legacy `bucket_definitions` should not be used; one stream with
  `queries:` keeps the bucket count low; `auto_subscribe: true` is right for always-offline data.
  `docs/SUPABASE.md` §7 still shows the legacy shape and is updated.
- **Same buckets for every member of a clinic**: the stream's parameter is the organization only,
  so switching which member's token feeds the download stream (R9) never removes data from the PC.
- **12-month window**: not needed yet (no visits or money).

## R9. Which session feeds the download stream

- **Decision**: `fetchCredentials()` returns the access token of the unlocked member; when the PC is
  locked, of the last unlocked member; if that session has ended, of any other member signed in on
  the PC with a working session. With none, it returns null and the status reads "Working
  offline" with the panel explaining that someone must sign in.
- **Rationale**: the PC keeps syncing while locked (reception PCs stay on all day), and because all
  members of one clinic see the same buckets (R8), the choice of member never changes what is
  downloaded.

## R10. Server time seen by the PC

- **Decision**: `ClockService` gains `lastServerTime` (persisted in `device_settings`). It is raised
  (never lowered) from the value returned by `merge_contact`, from `server_now()` called once per
  successful connection, and from `server_received_at` of the newest downloaded row.
- **Rationale**: slice 006 refuses to open a cash day on a clock earlier than this (constitution
  III); recording it now costs one column and keeps that slice small.

## R11. PIN: one per person, slow hash, synced to the clinic's PCs

- **Decision**: PBKDF2-HMAC-SHA256, 210,000 iterations, 16-byte random salt, stored as
  `pbkdf2-sha256$210000$<salt b64>$<hash b64>` in `members.pin_hash`. The PC hashes; the server
  never sees the PIN. The member sets or changes it through `set_my_pin(p_pin_hash)` (`security
  definer`, writes only the caller's own row). A reset password sets `pin_hash = null`.
- **Where the hash is**: on every PC of the clinic, because `members` is in the clinic stream (R8).
  Unlock is offered only for members signed in on this PC (local `member_sessions`, R12). Narrowing
  the download to the member's own PCs needs a per-device stream parameter, which the client can
  forge; the protection gained (hiding a same-clinic hash from same-clinic PCs) does not justify it
  now. Backlog: "PIN hash only on the member's own PCs". The spec's FR-008 is worded to match.
- **Cost check**: 210,000 iterations is OWASP's 2023 figure for PBKDF2-SHA256; on a typical
  reception PC that is roughly 0.1 to 0.3 s per check, well inside the 5-second unlock target and
  slow enough that guessing all 1.1 million 4-to-6-digit PINs from a stolen copy takes days of CPU.
  It runs in an isolate so the screen never freezes.
- **Trivial PINs refused**: all-same digits, ascending or descending runs, and the member's own
  sign-in digits if any; the list is a domain validator with its own test table.
- **Package**: `crypto` (Dart team) for HMAC-SHA256; PBKDF2 is a short loop over it. Reason written
  in the plan (constitution VIII).
- **To prove**: measured time per check on the slowest PC available; adjust iterations (stored in
  the hash string, so old hashes stay valid) if it exceeds 0.5 s.

## R12. Who is signed in on this PC, and the wrong-PIN count

- **Decision**: local-only table `member_sessions` (one row per member signed in on this PC):
  member_id, display_name (cached for the lock screen when offline), signed_in_at,
  failed_pin_attempts, pin_blocked (0/1), needs_password_change (0/1). The session itself is in the
  secure store (R3). Five wrong PINs set `pin_blocked = 1`; only a full sign-in clears it. The
  session is kept, so the member's waiting changes still upload while they are blocked.
- **Server side**: `member_devices` records the sign-in (`enroll_member_device`) and the sign-out
  (`revoke_member_device`) when online; it is not synced to PCs in this slice. It feeds "which PCs
  has this person used" later.

## R13. Local stack and the two-PC test

- **Decision**: development and automated sync tests run against the local Supabase stack
  (`supabase start`) plus a self-hosted PowerSync service container (`journeyapps/powersync-service`,
  pinned stable tag) started by `powersync/docker-compose.yaml`, configured with
  `powersync/service.local.yaml` and the same `sync-config.yaml` as the cloud. Two real PCs use the
  `synapse-dev` cloud project and a PowerSync Cloud instance.
- **Two-PC test in code**: `test/sync/two_devices_test.dart` (tag `sync`, excluded from the default
  run) opens two encrypted PowerSync databases in one process, signs each in as a different member,
  and runs the spec's User Story 4 script, including disconnect, offline writes and reconnect.
- **Checked**: `references/powersync-service.md`: the Docker image takes its config through
  `POWERSYNC_CONFIG_B64` and its sync config through `POWERSYNC_SYNC_CONFIG_B64`; a local Supabase
  Postgres has no SSL, so `sslmode: disable` must be its own YAML key, not part of the URI.
- **(verify)**: the local PowerSync container validating local Supabase JWTs through the local
  JWKS endpoint.
- **CI**: GitHub Actions has not run any job yet (slice 001 notes, T009). These tests are run by
  hand on the Mac until it does; the plan does not depend on CI for this slice.

## R14. Lock, idle time and drafts

- **Decision**: `SessionBloc` (Bloc with events, as `docs/ARCHITECTURE.md` §1 foresees for session
  and lock) owns: no member, locked (with the last member), unlocked (member). The lock screen is
  an overlay above the router's navigator, so the open screen and its typed text stay underneath
  for the same member. An `ActivityMonitor` at the app root resets the idle timer on any pointer or
  key event; the idle minutes come from `organizations.settings.idle_lock_minutes` (default 5).
- **Switch user with typed content**: forms register themselves with a `DraftRegistry` while they
  hold unsaved text. "Switch user" asks once when any draft exists, then closes all sheets and
  routes to the Patients list before the next member unlocks, so nothing typed by one person can be
  saved under another's name (FR-012).

## R15. First registration clears the practice data

- **Decision**: after the Owner confirms, `RegisterDeviceUsecase` calls
  `PowerSyncDatabase.disconnectAndClear(clearLocal: false)` and then empties `local_counters`. That
  removes `contacts`, `events` and their pending uploads (made with the temporary identity) but
  keeps local-only `device_settings` (theme). Only then is the device registered and connected.
- **Checked**: `powersync` 2.6.1 `disconnectAndClear({bool clearLocal = true})`: "To preserve data
  in local-only tables, set clearLocal to false" (`powersync_database.dart` line 392).
- **Why `local_counters` is emptied too**: it is local-only, so it survives; its old `LOC-A`
  counter is harmless but would confuse support.

## R16. Device codes

- **Decision**: `register_device(p_branch_id, p_name, p_app_version)` (`security definer`, Owner or
  platform admin only) takes a row lock on the branch, increments `branches.device_seq`, and turns
  the number into a code: 1 → `A` … 26 → `Z`, 27 → `AA`, … (spreadsheet columns). Codes are never
  reused because the sequence never goes down, even when a device is retired. Unique index
  `(branch_id, code)`.
- **Numbers on the PC**: `NumberingService` reads the real branch code and device code from the new
  `SessionIdentity` (R17); the serial counter key becomes `contact:<branch>-<device>`.

## R17. `CurrentIdentity` becomes real

- **Decision**: slice 001's `CurrentIdentity` interface stays; `TemporaryIdentity` is replaced in
  DI by `SessionIdentity`, which reads the device registration (local-only `device_registration`
  row: org, branch id and code, device id and code) and the unlocked member from `SessionBloc`.
  Writing while no member is unlocked throws `NoActiveMemberException` (a programming error: every
  write screen sits behind the lock).

## R18. Packages

| Package | Reason | Constitution |
| --- | --- | --- |
| `supabase_flutter` | Auth and RPC; already in Master Plan §11 | Listed |
| `crypto` | HMAC-SHA256 for the PIN hash (R11); Dart team package, no native code | New, reason here |

Nothing else. Connectivity is never checked (constitution, settled decisions): online-only actions
simply try with a 10-second timeout and explain a failure.

## R19. Staff management and audit

- **Decision**: `staff-admin` exposes `create_member`, `reset_password`, `set_active`, `set_role`
  and (platform admins only) `create_clinic`. Each one verifies the caller's JWT, loads the caller's
  member row and checks `staff.manage` in their role (or `platform_admins`), refuses to disable or
  demote the last active Owner, and writes `audit_log` in the same database transaction as the
  change (through one SQL function per action, called with the service role, so the rule lives in
  SQL).
- **Disable** = `members.is_active = false` (RLS stops reads and writes at once, because
  `my_org_ids()` checks `is_active`) plus an Auth ban, so refresh fails and every PC's session for
  that person ends (R6 parks their waiting changes).
- **Reset password** = new temporary password, `members.must_change_password = true`,
  `members.pin_hash = null`. At the next sign-in the app requires a new password, then a new PIN.
- **Idle time** = `set_idle_lock_minutes(p_minutes)` SQL function (1 to 30), Owner only, with an
  `audit_log` row; no Edge Function needed.
- **`audit_log` on PCs**: declared `insertOnly` in the PowerSync schema (written by the app for
  discards, never downloaded). Checked: `Table(insertOnly: true)` in `powersync` 2.6.1.

## R20. Creating a clinic (by us)

- **Decision**: a small Dart command-line tool, `tool/admin.dart`, signs in as a platform admin with
  their own account and calls `staff-admin` `create_clinic` (name, branches with codes, first Owner
  with sign-in name and temporary password). The function runs `public.create_clinic(...)`, which
  inserts the organization, the branches, the two fixed roles from `supabase/seed/role_templates`
  and the Owner member, in one transaction.
- **Rationale**: no service key on any laptop, no hand-written SQL in the dashboard, and the same
  path becomes the admin console's button in slice 020. The first platform admin is created once
  per environment by Karim (dashboard "Add user" plus one insert into `platform_admins`), recorded
  in `docs/SUPABASE.md`.
