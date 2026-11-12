# Slice 002 · implementation notes

Running record of what was verified, measured and learned while building the slice.

## Toolchain (T001)

- Flutter 3.47.9 stable (preinstalled in the cloud session at `/opt/flutter`), 170 slice 001 tests green at the start.
- Supabase CLI 3.1.0, installed with `npm i supabase` in a scratch folder (no Docker in the cloud session).
- **The cloud session has no Docker.** Consequences, decided with Karim 2026-11-12:
  - Migrations are written as files in `supabase/migrations`, then applied to the dev project with
    the Supabase MCP `apply_migration` using the same SQL.
  - pgTAP files in `supabase/tests` are run against the dev project through the MCP
    (`execute_sql`, wrapped in a transaction that rolls back). `supabase test db` and the local
    PowerSync container are run on the Mac (steps below).
  - `flutter test --tags sync` (two real databases against a backend) runs against the dev project
    and PowerSync Cloud, or on the Mac against the local stack.
- The dev project is the Supabase project named `synapse` (ref `cusbnavrvygblecvqlcj`, region
  eu-west-3 Paris, free plan), created by Karim before this slice. `docs/SUPABASE.md` calls it
  `synapse-dev`; it was not renamed.

## Decisions made while building

| Decision | Reason |
| --- | --- |
| `merge_contact` is `security definer` (not invoker) | `contacts` has no write policy, so an invoker function would be refused by RLS; the function checks org, permission and actor itself. Analyze finding, approved 2026-11-12 |
| `role_templates()` lives in a migration, `supabase/seed/` only keeps a note | `db reset` seeds run only locally; the cloud project gets schema from migrations only |

## Steps for the Mac (Docker)

To be filled as tasks need them (local stack, `supabase test db`, local PowerSync).

## Windows checks

See `windows-checks.md` in this folder.

## Server foundation (T007–T015, 2026-11-12)

- Applied to dev: six migrations, `staff-admin` Edge Function. Advisors: only the expected
  warnings (see `docs/SUPABASE.md` §9).
- pgTAP results on dev: `tenancy_isolation` 26/26, `create_clinic` 11/11. Run through the MCP with
  the wrapper `/tmp/.../wrap.py` idea: strip `begin`/`rollback`, create pgtap inside the
  transaction, prefix each pgTAP `select` with `insert into tap_out(line)`, and end with a
  `raise exception` that prints `tap_out`. Nothing persisted (checked: 0 orgs, 0 users, no pgtap).
- Deviation from T008: its select policies are in the `create_tenant_functions` migration, because
  a policy cannot be created before the function it calls. RLS is enabled in `create_tenancy`.
- Deviation from T010: `role_templates()` lives in a migration, not `supabase/seed/` (see README there).
- T016 and T018 wait for Karim's platform-admin account (`docs/SUPABASE.md` §8).

## App foundation (T025, T027, T028)

- `MemberSessionPool`: finished from Karim's draft. Added: an expired saved session restored while
  offline is kept as pending (`recoverPending`), not dropped (gotrue's `recoverSession` needs the
  network when the access token is over an hour old); `sessionLost` stream when the server ends a
  session. `signIn(memberId, email, password)` keeps the member id as a parameter.
- T026 (verify R3 on the real dev project) is prepared, not done: needs a signed-in member, so it
  waits for the platform admin and a clinic (T016/T018). Steps: sign in a member, kill the app,
  restart with the network off, check `restoreAll` keeps the session; turn the network on and check
  the first request refreshes it and writes the new token under `session.<member_id>`.
- `SessionIdentity` is mutable (set by the registration watch and by `SessionBloc`), not a reader
  of the database, because the database needs an identity to open. Until the lock screen exists
  (T050) it falls back to the slice 001 practice identity while the PC is unregistered
  (`practiceFallback` in `setupLocator`); remove it in T050.
- Metadata stamps: `Tables.withMetadata` lists the tables whose writes carry `_metadata`
  (`{"m": member, "t": device time}`); verified through `ps_crud` in `test/core/db/metadata_test.dart`.

## US1 build (T030–T039, 2026-11-12)

- Sign-in with an unknown member id: `MemberSessionPool.signInAs(email, password, resolveMemberId)`
  signs in on a fresh client, reads the `members` row with it, then keeps the session under
  `session.<member_id>`. `signIn(memberId, …)` stays for re-sign-in when the id is known.
- Interim until US2: `SessionRepoImpl.signIn` makes the member who just signed in the acting member
  (`SessionIdentity.setMember`); `SessionBloc` (T048) replaces it, and T050 removes the practice
  fallback of `SessionIdentity`.
- Added to the data model: `org_name` and `branch_name` on `device_registration` (see data-model.md).
- `main.dart` shows the "not configured" screen when `AppEnv.isConfigured` is false, so a build
  without `--dart-define-from-file=env/dev.json` no longer opens the old slice 001 app.
- Not done: **T040** (manual check of quickstart US1 against the dev project). It needs a platform
  admin account and a clinic first (T016/T018, `docs/SUPABASE.md` §8), then:
  1. `dart run tool/admin.dart --env dev create-clinic --name "Test Clinic A" --branch "Main:MN" --owner-name "Owner A" --owner-login owner.a --owner-password "<first password>"`
  2. `flutter run -d macos --dart-define-from-file=env/dev.json` (or windows).
  3. Sign in as `owner.a`, choose Main, name the PC `Reception 1`; confirm the top bar shows the
     clinic and branch and Settings > This PC shows code `MN-A`.
  4. Quit, delete the app's data folder, run again on the same machine, register as `Reception 2`:
     code must be `B`. Check in the dashboard that `devices` has two rows and `audit_log` two
     `device_registered` rows.
  5. Negative: sign in as a receptionist on an unregistered PC: the owner-must-set-up message.

## US2 build (T041–T053, 2026-11-12)

Decisions made while building (all inside the existing spec; the docs below are updated):

- **Unlock does not wait for the first sync.** `member_sessions` also keeps `sign_in_name`,
  `role_key`, `permissions` and `pin_hash` (copied at sign-in and when the PIN is set). The synced
  `members` and `roles` rows override them when they exist (PIN changed on another PC, role
  changed, account disabled), through one SQL join in `LocalSessionDatasource`. A synced
  `pin_hash` of NULL means "reset by the Owner".
- `SessionBloc` has an extra initial state `SessionStarting` (the window shows nothing from the app
  until the first answer), and `SessionLocked` carries the people list so the lock screen updates
  when a member's PIN is reset while locked.
- The unlock itself is not a bloc event: `LockCubit` (feature) calls `UnlockUsecase` and sends
  `Unlocked` to the bloc. The wrong-PIN count lives in `member_sessions`, per member and per PC.
- The lock screen keeps the app alive underneath (typed text and open sheets survive an idle lock)
  and hides it with an opaque screen, a focus scope and `ExcludeSemantics`.
- **PIN cost.** PBKDF2-HMAC-SHA256 at 210,000 rounds with a small SHA-256 core (two compressions per
  round). Both paths are checked against vectors computed with Python hashlib (1,000 and 210,000
  rounds, odd salt, six-digit PIN, one round). Measured: **295 ms** in the debug test VM and
  **about 250 ms** in an AOT build on a 4-core Linux x64 cloud machine, always off the UI isolate.
  Target was under 0.5 s on a reception PC: to be confirmed on the real Windows PC.
- Lock-to-working (target under 5 s): the PIN check is about 0.25 s; no other step waits on the
  network or the disk, so the whole path is well inside the target. Not timed on a real PC yet.
- `SessionIdentity.practiceFallback` is gone from the real app (kept only for tests and the
  gallery's sample data). `NumberingService.reconcile` now skips itself while nobody can act and
  runs again when a member unlocks.
- macOS keychain cannot list items by prefix, so `FlutterSecureStore` keeps its own key index.
- Added to `windows-checks.md`: the US2 checks.

## US4 sync (T054–T062, 2026-11-12)

- **Server** (applied to dev, same SQL as the files): `contacts` and `events`, `merge_contact`
  (33 pgTAP checks), the publication and the replication role (no password in git; Karim sets it,
  `docs/SUPABASE.md` §8 T064).
- **Search text is computed on the server** (`search_normalize`, `contact_search_text`, mirrors
  `SearchNormalizer`), from the merged row. Without it two PCs editing the name and the phone
  separately would each upload a search column that lacks the other's change. The app's own value
  is ignored by the server and replaced on download.
- **Connector** (`SynapseConnector`): uploads one local transaction at a time under the author's
  own session (member read from `_metadata`), parks refusals in `sync_issues` and completes, so one
  member's problem never blocks the queue. Verified hermetically against a real local database with
  a fake server: 10 connector tests plus the 28-row classifier table (`test/core/sync`). A `DELETE`
  entry (never produced by the app) is parked as `delete_not_allowed`.
- `SyncController` connects when registered with at least one member signed in, stays connected
  while locked, disconnects when the last member signs out, and records the server time once per
  connection (`ServerTimeService`, raised never lowered). It is built in `startSync()` and only when
  the build has `POWERSYNC_URL`.
- **Not verifiable here (no PowerSync instance, no Docker):**
  - T056 is written (`test/sync/two_devices_test.dart`, tag `sync`, skips itself without env) but
    has not run; T063 (make it green, record SC-001 and SC-002 timings) and T060's "(verify)" wait
    for the PowerSync instance (Karim, T064).
  - That test uses one member on two simulated PCs. The two-member attribution on a real server
    (SC-006) is covered by the connector tests and is repeated on real PCs in T096 once US8 can
    create a second member.

## US3 shared PC (T069–T075, 2026-11-12)

- **Switch user** (menu and Ctrl+Shift+L) and **Lock** (Ctrl+L) are global shortcuts in the lock
  layer, so they work with a sheet open too. A modal sheet blocks the top bar, so the draft question
  is reached through the shortcut; the menu path (no sheet open) never has drafts to ask about.
  Open patient forms register with a `DraftRegistry`; on "Switch user" the person is asked once,
  yes closes the forms without saving, then Patients is shown and the screen locks. Tested: nothing
  typed by the first person is saved or shown to the next.
- **Sign out of this PC** (Settings > This PC): refused with the number of waiting changes while
  queued uploads naming the member (read from `_metadata`) or open parked issues exist; otherwise
  the session, the lock-screen entry and the server enrolment (`revoke_member_device`, best effort
  offline) go.
- T075 (per-member routing in the connector) was built in T061 and is covered by the connector
  tests. **T069** (real server, one PC, two members, SC-006) is written in
  `test/sync/two_devices_test.dart` (needs `SYNC_TEST_LOGIN2` and `SYNC_TEST_PASSWORD2`, a second
  member created in Settings > Staff after US8) and has not run: it stays open.

## US5, US6, US8 and polish (2026-11-12)

- **US5 sync status**: `SyncRepo.watchStatus` joins the PowerSync connection, the `ps_crud` queue
  length and open `sync_issues` rows. Priority is needs attention > offline > waiting > up to date.
  The top bar chip (`AppSyncStatus`) shows a word and an icon; the panel (`AppSyncPanel`) says what
  the state means and when the PC was last in touch. A new PC that is connected but has not finished
  its first download shows "Updating from the clinic…" above an empty patient list. Without a sync
  status provider (plain widget tests, gallery) the bar keeps the old "saved on this device" chip.
- **US6 Needs attention** at `/sync/attention`: list, sheet (what, who, when, why), Try again
  (`SynapseConnector.replay`, same rules as the queue) and, with `sync.discard`, Set aside with a
  required reason (audit row `sync_change_discarded` without patient names, queued like any
  write). **T080** is written (a member whose session ended has the change parked while another
  member's change still arrives) and needs the real servers: it stays open.
- **US8 staff**: migration `create_staff_functions`, pgTAP `staff_rules` (24/24 on dev),
  `staff-admin` v2 with `create_member`, `reset_password`, `set_active`, `set_role`. Screens at
  `/settings/staff` and `/settings/clinic`, behind `staff.manage` and `settings.clinic`; the list is
  readable offline, actions are disabled offline with one hint.
- **Logging (T093)**: a static test scans every `AppLogger` call for sign-in names, passwords, PINs,
  tokens, patient fields and raw messages. It found one leak path: a `P0001` server message was
  stored as the "server code" and could be logged; `safeServerCode` now reduces anything that is not
  a short code to `other`.

### T097 consistency check (FR to tasks)

Every FR maps to done tasks except the items below. Nothing else is missing.

| FR | Gap | Why |
| --- | --- | --- |
| FR-031 | An item leaves the list when **Try again** is accepted or it is set aside; there is no automatic retry that clears it by itself when the clinic later accepts a newer change | Retrying automatically after a refusal risks resending a change the clinic deliberately refused. Decision for Karim: if wanted, add a periodic retry for `could_not_send` items only |
| FR-007, FR-017, FR-021, FR-022, FR-023, FR-025, SC-002, SC-003, SC-006, SC-009 | Written and tested hermetically; the real-server runs (T056, T063, T069, T080, T094, T096) are open | No PowerSync instance yet (T064) and no second PC |
| FR-033 | Proven on dev with pgTAP; `supabase test db` on a Mac with Docker is still to be run (T026) | No Docker in the cloud session |

Open Karim-only tasks are listed in the final report and in `docs/SUPABASE.md` section 8.
