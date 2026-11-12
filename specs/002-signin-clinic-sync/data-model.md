# Data Model: Sign-in, Clinic, Device and Sync

**Date**: 2026-11-12 · **Spec**: [spec.md](spec.md) · **Research**: [research.md](research.md)

Only what this slice shows is created. Names follow `docs/Master Plan.md` §6.1 and §6.3; additions
are marked **new** and are written back into the master plan in this slice. Server conventions are
`docs/SUPABASE.md` §4 (uuid ids made on the device for app-written rows, `org_id` everywhere, the
stamp columns, `server_received_at`, `text` codes with `check` constraints, `timestamptz`, RLS in
the same migration).

"Stamps" below means: `created_at`, `updated_at`, `created_by`, `updated_by`, `device_id`,
`server_received_at`. Server-written tables (written only by functions) carry `created_at`,
`updated_at` and `server_received_at`, and `created_by` / `updated_by` when a member acted.

## Server tables

### `organizations` (synced: own row)

| Column | Type | Rules |
| --- | --- | --- |
| `id` | uuid | pk, made by `create_clinic` |
| `name` | text | 2 to 80 characters |
| `vertical` | text | `clinic` (check allows `clinic`, `academy`, `med_sales`) |
| `timezone` | text | `Africa/Cairo` default |
| `locale` | text | `ar` default |
| `currency` | text | `EGP` default |
| `settings` | jsonb | `{"idle_lock_minutes": 5}` default; **new key** `idle_lock_minutes`, integer 1 to 30, checked by a constraint |
| `created_at`, `updated_at`, `server_received_at` | timestamptz | |

`brand`, `public_slug` and `onboarding_step` from §6.1 are added by the slices that use them.

### `branches` (synced)

| Column | Type | Rules |
| --- | --- | --- |
| `id`, `org_id` | uuid | |
| `name` | text | 2 to 60 characters |
| `code` | text | 2 to 4 upper-case Latin letters; unique per org; never changes (used in numbers) |
| `device_seq` | integer | **new**. Last device sequence issued; only goes up (research R16) |
| `is_active` | boolean | default true |
| server-written stamps | | |

### `roles` (synced)

| Column | Type | Rules |
| --- | --- | --- |
| `id`, `org_id` | uuid | |
| `key` | text | **new**. `owner` or `receptionist` in this slice; unique per org; lets the app and SQL find a system role without trusting a name |
| `name` | text | Display name, from the seed in both languages: stored as the key, shown through translations |
| `is_system` | boolean | true for both roles in this slice |
| `permissions` | jsonb | See "Permissions" below |
| `limits` | jsonb | `{}` in this slice (slice 007) |
| server-written stamps | | |

### `members` (synced, without `user_id`)

| Column | Type | Rules |
| --- | --- | --- |
| `id`, `org_id` | uuid | |
| `user_id` | uuid | → `auth.users`; unique; **not synced** |
| `role_id` | uuid | → `roles`, same org |
| `display_name` | text | 2 to 60 characters |
| `sign_in_name` | text | **new**. Lower-case, `^[a-z][a-z0-9.-]{2,31}$`, unique across all orgs |
| `pin_hash` | text, null | `pbkdf2-sha256$<iterations>$<salt>$<hash>` (research R11); null = no PIN yet |
| `must_change_password` | boolean | **new**. Set by a reset, cleared after the member chooses a password |
| `is_active` | boolean | false = disabled |
| `disabled_reason` | text, null | **new**. Required when `is_active` becomes false |
| `locale`, `phone` | | From §6.1; not used in this slice, nullable |
| server-written stamps | | |

Unique indexes: `user_id`; `sign_in_name`. Only functions write this table (no insert or update
policy for `authenticated`).

### `devices` (synced)

| Column | Type | Rules |
| --- | --- | --- |
| `id`, `org_id` | uuid | Made by `register_device` |
| `branch_id` | uuid | → `branches` |
| `name` | text | 2 to 40 characters ("Reception 1") |
| `code` | text | `A`…`Z`, `AA`…; unique per branch; never reused |
| `last_seen_at` | timestamptz | Updated by `server_now()` calls from the device |
| `app_version` | text | From the device at registration and on each connect |
| `retired_at` | timestamptz, null | **new**. Set by us; not used by screens in this slice |
| server-written stamps | | |

### `member_devices` (server only, not synced)

| Column | Type | Rules |
| --- | --- | --- |
| `id`, `org_id` | uuid | |
| `member_id`, `device_id` | uuid | Unique pair while `revoked_at` is null |
| `enrolled_at` | timestamptz | |
| `revoked_at` | timestamptz, null | Set by sign-out of the PC, or when the member is disabled |

### `platform_admins` (server only, no `org_id`)

| Column | Type | Rules |
| --- | --- | --- |
| `user_id` | uuid | pk, → `auth.users` |
| `created_at` | timestamptz | |

### `audit_log` (insert-only; uploaded from PCs, never downloaded)

| Column | Type | Rules |
| --- | --- | --- |
| `id`, `org_id` | uuid | |
| `actor_member_id` | uuid | Must equal the caller's member (checked by policy) |
| `entity` | text | `members`, `devices`, `organizations`, `sync_issues` in this slice |
| `entity_id` | uuid | |
| `action` | text | `member_created`, `password_reset`, `member_disabled`, `member_enabled`, `role_changed`, `device_registered`, `idle_lock_changed`, `sync_change_discarded` |
| `reason` | text, null | Required for `member_disabled` and `sync_change_discarded` |
| `diff` | jsonb | What changed, without secrets (never a password, PIN or hash) |
| `at` | timestamptz | Device time for app-written rows, `now()` for function-written rows |
| stamps | | |

Insert-only trigger (`docs/SUPABASE.md` §5.4).

### `contacts` (synced; slice 001 columns plus)

All slice 001 columns (`specs/001-app-shell-patients/data-model.md`) with real ids, plus:

| Column | Type | Rules |
| --- | --- | --- |
| `server_received_at` | timestamptz | Set by trigger on every accepted write |
| `field_times` | jsonb | **new**, server only, not synced. Effective time of the last accepted value per column (research R5) |

`code` unique per org. Written only through `merge_contact` (no direct insert or update policy).

### `events` (synced; slice 001 columns plus)

| Column | Type | Rules |
| --- | --- | --- |
| `server_received_at` | timestamptz | Set by trigger |

Insert-only trigger. Written by PostgREST insert with `on conflict (id) do nothing` under RLS
(`updated_by = my_member_id(org_id)` and `actor_member_id = updated_by`).

## Permissions (data in `roles.permissions`)

Only the keys this slice checks. Both the app (to hide) and SQL (to refuse) read them.

| Key | Owner | Receptionist | Checked by |
| --- | --- | --- | --- |
| `patients.view`, `patients.create`, `patients.edit` | true | true | RLS on `contacts`, `events` |
| `devices.register` | true | false | `register_device` |
| `staff.manage` | true | false | `staff-admin`, `staff_*` SQL functions |
| `settings.clinic` | true | false | `set_idle_lock_minutes` |
| `sync.discard` | true | false | App only (the discard is local; its `audit_log` row is checked by policy against the same key) |

Seed: `supabase/seed/role_templates.sql`, copied into each new clinic by `create_clinic`.

## Local tables on the PC

Declared in `lib/core/db/schema.dart`; names in `lib/core/db/tables.dart` and `cols/`.

| Table | Kind | Purpose |
| --- | --- | --- |
| `organizations`, `branches`, `roles`, `members`, `devices` | Synced, read-only on the PC | Downloaded by the clinic stream; the app never writes them (writes go through RPCs online) |
| `contacts`, `events` | Synced, `trackMetadata: true` | As slice 001; `_metadata` = `{"m": member id, "t": device time}` on every write (research R4) |
| `audit_log` | `insertOnly`, `trackMetadata: true` | Discards of "Needs attention" items (research R7, R19) |
| `member_sessions` | Local-only | **new**. Members signed in on this PC: `member_id`, `display_name`, `signed_in_at`, `failed_pin_attempts`, `pin_blocked`, `needs_password_change` (research R12) and, added while building US2, `sign_in_name`, `role_key`, `permissions` (JSON) and `pin_hash`, so unlock works offline and before the first sync; the synced `members` and `roles` rows override them when present |
| `device_registration` | Local-only | **new**. One row: `org_id`, `branch_id`, `branch_code`, `device_id`, `device_code`, `device_name`, `registered_at`, and (added while building US1) `org_name`, `branch_name`: a copy of the clinic and branch names taken at registration so the top bar can show them before the first sync; the synced `organizations` and `branches` rows are the source afterwards |
| `sync_issues` | Local-only | **new**. Parked changes (research R6, R7): `kind`, `reason_code`, `server_code`, `entries` (JSON), `member_id`, `made_at`, `status`, `resolution`, `resolved_by`, `resolved_at`, `reason`, `attempts` |
| `local_counters` | Local-only | As slice 001; key becomes `contact:<branch code>-<device code>`; emptied at registration |
| `device_settings` | Local-only | As slice 001, plus `last_server_time` (research R10) |

Sessions themselves are in the operating system's secure store under `session.<member_id>`, never
in a table.

## Domain entities (new in this slice)

| Entity | Fields | Notes |
| --- | --- | --- |
| `ClinicEntity` | id, name, idleLockMinutes | From `organizations` |
| `BranchEntity` | id, name, code | |
| `DeviceRegistrationEntity` | orgId, branchId, branchCode, deviceId, deviceCode, deviceName, registeredAt, orgName, branchName | `isRegistered` getter on the repo result |
| `MemberEntity` | id, displayName, signInName, roleKey, isActive, hasPin, mustChangePassword | `RoleKey` enum `owner` / `receptionist` with `value` / `fromValue` |
| `CurrentMember` | memberId, displayName, roleKey, permissions | Read from `SessionBloc`; `can(Permission p)` |
| `Permission` | enum of the keys above | `value` / `fromValue`, unknown → no permission |
| `SignedInMemberEntity` | memberId, displayName, pinBlocked, failedPinAttempts, needsPasswordChange | One row of `member_sessions` joined with `members` |
| `SyncStatusEntity` | state (`upToDate`, `offline`, `waiting`, `needsAttention`), waitingCount, lastContactAt, issueCount | Built from PowerSync status, the upload queue and `sync_issues` |
| `SyncIssueEntity` | id, kind, reasonCode, summary (entity, code or name), memberDisplayName, madeAt, status, attempts | Never exposes raw JSON to presentation |
| `StaffMemberEntity` | id, displayName, signInName, roleKey, isActive | For the Staff screen |
| Params | `SignInParams(signInName, password)`, `RegisterDeviceParams(branchId, name)`, `SetPinParams(pin, confirm)`, `UnlockParams(memberId, pin)`, `CreateStaffParams(displayName, signInName, password, roleKey)`, `ResetPasswordParams(memberId, temporaryPassword)`, `SetActiveParams(memberId, isActive, reason?)`, `SetRoleParams(memberId, roleKey)`, `SetIdleLockParams(minutes)`, `DiscardIssueParams(issueId, reason)`, `ChangePasswordParams(newPassword, confirm)` | |

## Validation rules (domain validators, mirrored by SQL checks)

| Field | Rule | Message key |
| --- | --- | --- |
| Sign-in name | 3 to 32; starts with a letter; `a-z`, `0-9`, `.`, `-`; typed upper case is lowered | `auth.validation.sign_in_name_invalid` |
| Sign-in name, Arabic letters typed | Warn: keyboard language | `auth.validation.keyboard_language` |
| Password (new, by owner or member) | 8 to 72 characters; not equal to the sign-in name | `auth.validation.password_too_short`, `…password_too_long`, `…password_same_as_name` |
| PIN | 4 to 6 digits; confirm matches; not trivial (all same, ascending, descending) | `auth.validation.pin_length`, `…pin_mismatch`, `…pin_too_simple` |
| PC name | 2 to 40 characters | `devices.validation.name_length` |
| Display name | 2 to 60 characters | `staff.validation.name_length` |
| Idle minutes | Whole number 1 to 30 | `settings.validation.idle_minutes_range` |
| Disable reason, discard reason | Not empty after trimming; up to 200 | `common.validation.reason_required` |

## State and transitions

**Device**: unregistered → registered (by `register_device`) → retired (by us; not in screens).

**Member on this PC** (`member_sessions` + session in the secure store):

```text
not signed in ──sign in (online)──▶ signed in, no PIN ──choose PIN──▶ ready
ready ──unlock with PIN──▶ unlocked ──lock / idle / switch user──▶ ready
ready ──5 wrong PINs──▶ PIN blocked ──sign in (online)──▶ ready
ready ──password reset by owner (synced: pin_hash null, must_change_password)──▶ must sign in
any ──account disabled (synced is_active=false, or refresh refused)──▶ removed from lock screen
ready ──sign out of this PC (no waiting changes)──▶ not signed in
```

**App session** (`SessionBloc`): `noMember` (registered PC, nobody signed in) → `locked(lastMember?)`
→ `unlocked(member)` → `locked`.

**Sync issue**: `open` → `resolved/sent` (try again succeeded) or `resolved/discarded` (owner, with
reason).

**Sync status** (priority order): `needsAttention` (open issues > 0) → `offline` (not connected)
→ `waiting` (upload queue > 0) → `upToDate`.
