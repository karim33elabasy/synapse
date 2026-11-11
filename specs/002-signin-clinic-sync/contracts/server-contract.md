# Server Contract: Supabase, Edge Function and Sync Streams

What the app may call on the server and what the server guarantees. Signatures are binding; SQL
bodies are written in the migrations, following `docs/SUPABASE.md` §4 and §5. Every function that
is `security definer` sets `search_path = ''`, uses qualified names and filters by `org_id`.

## Helpers

| Function | Returns | Notes |
| --- | --- | --- |
| `my_org_ids()` | setof uuid | Active memberships of `auth.uid()` (SUPABASE.md §5.1) |
| `my_member_id(p_org_id uuid)` | uuid | Caller's active member in that org |
| `has_permission(p_org_id uuid, p_key text)` | boolean | **new**. Reads the caller's role `permissions ->> p_key` |
| `is_platform_admin()` | boolean | **new**. `auth.uid()` in `platform_admins` |
| `server_now(p_device_id uuid, p_app_version text)` | timestamptz | **new**. Returns `now()`; updates `devices.last_seen_at` and `app_version` when the caller is a member of that device's org |

## RLS summary

| Table | select | insert | update | delete |
| --- | --- | --- | --- | --- |
| `organizations` | `id in my_org_ids()` | — | — | — |
| `branches`, `roles`, `devices` | `org_id in my_org_ids()` | — | — | — |
| `members` | `org_id in my_org_ids()` | — | — | — |
| `contacts` | `org_id in my_org_ids()` | via `merge_contact` only | via `merge_contact` only | — |
| `events` | `org_id in my_org_ids()` | `org_id in my_org_ids()` and `updated_by = my_member_id(org_id)` and `actor_member_id = updated_by` | — (insert-only trigger) | — |
| `audit_log` | — (not read by PCs in this slice) | as `events`, with `actor_member_id = my_member_id(org_id)`; `action = 'sync_change_discarded'` additionally needs `has_permission(org_id, 'sync.discard')` | — | — |
| `member_devices`, `platform_admins` | — | — | — | — |

Every table that reaches PCs has a pgTAP isolation test (two clinics, one member each; neither can
read nor write the other's rows by any route), plus: a disabled member reads nothing; a member
cannot insert a row whose `updated_by` is another member.

## Functions called by the app

| Function | Kind | Who | Effect | Refuses with (`P0001` + code in `message`) |
| --- | --- | --- | --- | --- |
| `register_device(p_branch_id uuid, p_name text, p_app_version text)` → `(device_id uuid, code text, org_id uuid, branch_code text)` | definer | `devices.register` or platform admin | Locks the branch row, increments `device_seq`, inserts the device, writes `audit_log` `device_registered` | `not_allowed`, `branch_not_found`, `name_invalid` |
| `enroll_member_device(p_device_id uuid)` | definer | Any active member of the device's org | Inserts `member_devices` unless an open row exists | `not_allowed` |
| `revoke_member_device(p_device_id uuid)` | definer | The member themselves | Sets `revoked_at` on their open row | — |
| `set_my_pin(p_pin_hash text)` | definer | Any active member, own row only | Validates the hash format, writes `pin_hash` | `pin_hash_invalid` |
| `clear_must_change_password()` | definer | Own row | Sets `must_change_password = false` (called after the member's own `auth.updateUser(password)` succeeds) | — |
| `set_idle_lock_minutes(p_org_id uuid, p_minutes int)` | definer | `settings.clinic` | Updates `organizations.settings`, writes `audit_log` `idle_lock_changed` | `not_allowed`, `out_of_range` |
| `merge_contact(p_id uuid, p_op text, p_data jsonb, p_device_ts timestamptz)` → `timestamptz` | definer | `patients.create` / `patients.edit` (checked inside, with org membership and actor; no write policy on `contacts`) | Field-level "made last wins" (research R5); insert when the id is new; returns `now()` | `not_allowed`, `actor_mismatch` (data's `updated_by` ≠ caller), `invalid_op` |

`merge_contact` rules, as a case table shared by pgTAP and the Dart two-device test:

| # | Stored time for column | Incoming effective time | Result |
| --- | --- | --- | --- |
| 1 | none (new row) | any | Insert all columns; every column gets the incoming time |
| 2 | 10:00 | 10:05 | Value applied; time 10:05 |
| 3 | 10:05 | 10:00 (arrived later) | Value ignored; stored kept |
| 4 | 10:05 | 10:05 | Value applied (ties: later arrival wins) |
| 5 | 10:00 | device says tomorrow, server now 10:07 | Clamped to 10:07; applied |
| 6 | col A 10:05, col B 10:00 | PATCH of A at 10:00 and B at 10:03 | A ignored, B applied |
| 7 | row exists | PUT (second insert with same id) | Treated as PATCH of all columns under rules 2 to 4 |
| 8 | any | `code` in a PATCH that differs from stored | Ignored: the patient number never changes |

## Edge Function `staff-admin`

`POST /functions/v1/staff-admin` with the caller's own access token. Body `{ "action": …, … }`.
The function verifies the token, resolves the caller, then calls one SQL function with the service
role so the rule and the audit row are in one transaction. Errors return HTTP 4xx with
`{ "code": "<code>" }`; the app maps each code to a translated message.

| Action | Input | Checks | Effect |
| --- | --- | --- | --- |
| `create_member` | org_id, display_name, sign_in_name, password, role_key | `staff.manage`; name free; password rules | Auth user with internal address (research R2), `members` row, `audit_log` |
| `reset_password` | org_id, member_id, temporary_password | `staff.manage`; same org | New password; `must_change_password = true`; `pin_hash = null`; `audit_log` |
| `set_active` | org_id, member_id, is_active, reason? | `staff.manage`; reason when disabling; not the last active Owner | `is_active`, `disabled_reason`; Auth ban or unban; open `member_devices` revoked when disabling; `audit_log` |
| `set_role` | org_id, member_id, role_key | `staff.manage`; not demoting the last active Owner | `role_id`; `audit_log` |
| `create_clinic` | name, branches[{name, code}], owner{display_name, sign_in_name, password} | platform admin | `create_clinic(...)`: organization, branches, two roles from the seed, Owner member |

Error codes: `not_allowed`, `sign_in_name_taken`, `sign_in_name_invalid`, `password_invalid`,
`reason_required`, `last_owner`, `member_not_found`, `role_not_found`.

## Sync streams (`powersync/sync-config.yaml`)

```yaml
config:
  edition: 3

streams:
  clinic:
    auto_subscribe: true
    with:
      my_org: SELECT org_id FROM members WHERE user_id = auth.user_id() AND is_active
    queries:
      - SELECT id, name, settings FROM organizations WHERE id IN my_org
      - SELECT id, org_id, name, code, is_active FROM branches WHERE org_id IN my_org
      - SELECT id, org_id, key, name, is_system, permissions FROM roles WHERE org_id IN my_org
      - SELECT id, org_id, role_id, display_name, sign_in_name, pin_hash, must_change_password, is_active FROM members WHERE org_id IN my_org
      - SELECT id, org_id, branch_id, name, code FROM devices WHERE org_id IN my_org
      - SELECT <slice 001 contact columns>, server_received_at FROM contacts WHERE org_id IN my_org
      - SELECT <slice 001 event columns>, server_received_at FROM events WHERE org_id IN my_org
```

**(verify)** the `with` CTE syntax and `IN <cte>` form against the PowerSync docs when the file is
written; the shape above follows `references/sync-config.md` in the installed SDK.

Publication: `powersync` for exactly the tables in the stream (not `for all tables`, so server-only
tables such as `member_devices` and `audit_log` are never replicated).

## Environments

`env/<name>.json` (git-ignored) holds only `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `POWERSYNC_URL`.
The service role key exists only in the Edge Function's environment.
