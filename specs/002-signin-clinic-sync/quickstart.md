# Quickstart: Sign-in, Clinic, Device and Sync

How to run slice 002 and prove each user story. Commands and server steps are in
`docs/SUPABASE.md` §6 and §8; this file says what to run and what you should see. Contracts:
[server](contracts/server-contract.md), [domain](contracts/domain-contract.md),
[ui](contracts/ui-contract.md). Tables: [data-model.md](data-model.md).

## Prerequisites

- Flutter as in slice 001; Docker Desktop; the Supabase CLI.
- Local stack: `supabase start`, then `docker compose -f powersync/docker-compose.yaml up -d`.
- `env/local.json` with the local URLs and anon key printed by `supabase start` (git-ignored).
- For the two-PC checks: the `synapse-dev` cloud project and PowerSync instance (manual steps in
  `docs/SUPABASE.md` §8, slice 002) and `env/dev.json`.
- A platform admin account in the environment (`docs/SUPABASE.md` §8).

## Automated checks

| Command | Proves |
| --- | --- |
| `supabase db reset && supabase test db` | Migrations apply from empty; RLS isolation for every synced table; `merge_contact` case table; device codes; last-Owner rule; insert-only triggers |
| `flutter analyze` and `dart run tool/check_ui_rules.dart` | Zero issues; no raw colours, styles, left/right insets or literal text |
| `flutter test` | Unit, cubit/bloc, widget, golden and translations tests |
| `flutter test --tags sync` (local stack running) | The two-device script below, in code (research R13) |

## Set up test clinics

```bash
dart run tool/admin.dart --env local create-clinic --name "Test Dental" \
  --branch "Main:MN" --owner-name "Dr Sara" --owner-login sara.test --owner-password <temp>
dart run tool/admin.dart --env local create-clinic --name "Other Clinic" \
  --branch "Center:CT" --owner-name "Dr Omar" --owner-login omar.test --owner-password <temp>
```

Expected: each prints the clinic id; signing in as `sara.test` sees only Test Dental.

## Story checks (run the app with `--dart-define-from-file=env/local.json`)

| Story | Steps | Expected |
| --- | --- | --- |
| US1 Set up a PC | Fresh install with slice 001 practice patients → sign in as `sara.test` → confirm removing practice data → choose branch Main, name "Reception 1" | Patients list empty; top bar "Test Dental · Main"; This PC shows code `A`. A second install gets `B` |
| US1 negative | Sign in as a receptionist on an unregistered PC; try sign-in with the network off | "The clinic owner must set up this PC first"; "The first sign-in needs the internet" |
| US8 Staff | As Sara: Settings → Staff → add `mona.test` (Receptionist); reset her password; disable with a reason; enable | Mona must choose a new password after the reset; disabled Mona cannot sign in and disappears from lock screens once each PC is online |
| US2 PIN | Sign in as Mona, choose PIN; network off; lock (Ctrl+L), unlock; wait for the idle time; five wrong PINs | Unlock works offline; idle lock keeps the open screen; after five wrong tries "Sign in again" is required |
| US3 Shared PC | Mona registers a patient; Switch user → Sara corrects the name; on PC 2 open the patient's history | Registration by Mona, correction by Sara, both with PC 1 |
| US4 Two PCs offline | Both PCs online, one patient each → both offline → PC 1: two patients and phone change on patient X; PC 2: two patients and area change on X → reconnect both | Both show six patients once each; X has the new phone and the new area. Repeat changing the *same* field: the later edit wins on both, whichever PC reconnects first, and the other value is in the history |
| US5 Status | Watch the top bar online, offline, with three waiting, after reconnect | "Up to date" → "Working offline" → "3 changes waiting" → "Up to date"; panel shows the last contact time |
| US6 Needs attention | Offline, Mona edits a patient → Sara disables Mona from PC 2 → PC 1 reconnects | Item "Change by Mona was not accepted: account disabled"; Sara's changes from PC 1 still arrive; Sara discards with a reason |
| US7 Isolation | On a PC signed in as `omar.test`, search for a Test Dental patient's name and number | Nothing found; `supabase test db` isolation tests pass |
| Settings | Sara sets "Lock this PC after" to 2 minutes | Both PCs lock after 2 idle minutes once online; 0 or 31 is refused |

## Measures to record in `notes.md`

- Lock screen to working, online and offline (target under 5 s; SC-004).
- One PIN check on the slowest available PC (target under 0.5 s; research R11).
- Patient from PC 1 visible on PC 2 (target under 5 s; SC-002).
- The 1,000-change test with power-off, app close and network cut mid-send (SC-003).
- Slice 001 search and save targets with sync running (SC-009).
