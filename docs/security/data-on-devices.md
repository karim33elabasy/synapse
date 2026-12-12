# What lands on each device (QA round D, F5)

Every PC, phone and browser holds a local copy of the clinic's data (PowerSync, offline first). This page says
which rows reach which person, how that copy is protected, and what happens when someone is removed.
The rules live in `powersync/sync-config.yaml`. They are server-side: a device never receives rows outside its
streams, whatever the app shows. RLS on the database is the second wall (same permission model).

## Streams

| Stream | Who receives it | What |
|---|---|---|
| `clinic` | every active member | Set-up and reference data: clinic, branches, roles, members (no PIN hash), PCs, catalogue and prices, doctors and schedules, booking policies, payers, tags, message templates, flows and rules (definitions), ad settings, licence, staff tasks, guide marks, expense categories. |
| `patients` | members who are neither doctor-scoped nor branch-limited | Patients (full profile), their events, appointments, queue, visits and items, treatment plans, tags, flags, opportunities, phone owners, consent changes, merges, reminder calls, call items, absence decisions, flow tasks, and (with the permission) patient-file records and alerts. |
| `patients_branch` | members whose role lists branches (`roles.limits.branch_ids` is a list, not "all") | The same rows, only for their branches: appointments, queue, visits and plans of those branches; patients with a booking, ticket or visit there, first registered there, or not yet placed in a branch; everything linked to those patients. |
| `patients_doctor` | a doctor, or a room assistant tied to a doctor (`members.doctor_id` / `assists_doctor_id`), who has none of: `appointments.manage`, `billing.collect`, `billing.issue`, `billing.review`, `patients.merge` | Their doctor's appointments, queue, visits and plans, and the patients on them, with what is linked to those patients. |
| `money` | by permission (see the sync file; owned by the money work) | Invoices, payments, cash, expenses, doctor money. A doctor gets only their own pay rows. |
| `files` / `alerts` | folded into the `patients*` streams, same tier rules | Patient-file records need `patients.view` and `patients.files`; alerts need `patients.alerts.view`. The file itself stays in storage. |
| `audit`, `inbox`, `automation`, `web_requests`, `ads`, `growth` | by permission (`admin.view_audit_log`, `inbox.view`, `automation.view`, `appointments.manage`, `reports.money_ads`, `reports.growth`) | Unchanged. |
| `platform` | everyone | Licence contact, global switches, Meta price list, presets. |

The three `patients*` streams exclude each other, so a row arrives from one stream only. The tier is worked out from the
member's own row and role on the server each time they sync; changing a role, a branch list or "assists doctor"
changes what they receive at their next sync (rows they no longer qualify for leave the device).

## Per role in the default clinic

| Role | Patients and bookings | Files | Alerts | Inbox | Money |
|---|---|---|---|---|---|
| Owner | all branches | yes | yes | yes | everything |
| Branch manager | all (limit "all"); a branch list limits it | yes | yes | yes | invoices, payments, cash, doctor pay |
| Receptionist | all (a branch list limits it) | yes | yes | yes | invoices, payments, cash, expenses, doctor pay |
| Cashier | all | no | no | no | invoices, payments, cash, expenses, doctor pay |
| Accountant | all | no | no | no | review, payments, cash, expenses, doctor pay |
| Doctor (tied to a doctor profile) | **own patients, bookings, queue, visits, plans only** | own patients | own patients | no | own pay rows only |
| Room assistant tied to a doctor | **that doctor's patients only** | yes, those patients | yes, those patients | no | none |
| Room assistant not tied to a doctor | all (the app cannot tell which patients they need) | yes | yes | no | none |

To narrow a room assistant: Settings > Users > set the doctor they assist. To narrow a front-desk person to one branch:
give their role a branch list (Settings > Roles).

## Not narrowed (and why)

- `clinic` holds the whole set-up and the member list for everyone: screens need it offline (doctor names, services, prices).
- Contact columns are not stripped per role: a person who may see a patient sees the whole profile (national id, notes, birth date).
  Column-level limits would need a new permission.
- A branch-limited member is not limited on money rows yet (the `money` stream is separate work).
- `inbox` conversations are clinic-wide leads, not branch rows.
- Doctor-scoped members do not see patients they never booked, visited or planned: search finds only their own.
  A doctor who also books for others should hold `appointments.manage` (then they get the full `patients` stream).
- Phone-owner and duplicate checks run on the rows the device has; a branch-limited or doctor-scoped device may not
  know a phone belongs to a patient of another branch. The server settles it when the change is sent.

## Protection of the local copy

- Windows, macOS, Linux, Android: SQLite3MultipleCiphers, a random 256-bit key in the operating system's secret store.
  The file is never recreated without its key.
- Browser: encrypted too (decision below). The key is kept in the browser's secure storage, next to the data, so it stops
  someone copying the browser's files, not someone using the signed-in browser. Therefore: the local copy is erased when the
  last member signs out; patient files and chat media are not kept offline in the browser; the owner can switch web access off
  per clinic (Settings > Devices).
- Paging: the lists page locally (50 at a time, "Show more"); the sync itself has no server paging. Inbox (30 days), flow runs
  (90 days) and ad spend (13 months) are bounded in the stream.

## Web build decision (browser database)

Researched: powersync 2.6.1 + sqlite_async 0.14.8 + sqlite3_web 0.9.6 support encryption in the browser through
SQLite3MultipleCiphers (`PowerSyncDatabase(encryption: ...)`, `useMultipleCiphersVfs`), by replacing `web/sqlite3.wasm` with the
release's `sqlite3mc.wasm` (SQLCipher is not available on the web). Done: `web/sqlite3.wasm` is the encrypted build,
`DatabaseOpener` opens `synapse_web.db` with a key `db_key_web_v1` (256-bit, random, per browser), and deletes the old plain
`synapse.db` found by the first web builds. If the key is lost (site data cleared) the old file is deleted and the clinic's data
downloads again after sign-in. `tool/publish_webapp.sh` now fetches the encrypted wasm.
Not browser-tested here: publish to a preview first and sign in once.

## When a member is removed

`staff_set_active(false)` (Settings > Users > Turn off):
1. their Auth login is banned (edge function `staff-admin`);
2. every session they used on a clinic PC is listed in `revoked_sessions`: RLS, writes and the PC's next heartbeat refuse it
   (`revoked`: the PC erases the clinic's data);
3. a PC that only they ever used is retired like a stolen one (wiped at its next heartbeat);
4. a PC shared with other members stays in service, only their session is cut;
5. their Auth sessions (and so refresh tokens) are deleted, unless the same login is an active member of another clinic.
Limit: the erase is carried out by the device when it next comes online. A PC that never reconnects keeps its (encrypted) copy.
PowerSync downloads stop at the next token renewal (the access token lives 1 hour).
