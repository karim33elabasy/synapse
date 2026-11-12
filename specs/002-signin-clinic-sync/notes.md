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
