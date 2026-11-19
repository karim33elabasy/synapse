# Server contract: Setup Wizard

All functions are `security definer`, `set search_path = ''`, and take the actor from the session (Constitution IV).
Errors use `errcode P0001` with a stable key that the app maps to a plain message.

## `set_clinic_rules(p_org uuid, p_patch jsonb)` (existing, extended)

Accepts a new top-level key `setup`:

```json
{"setup": {"kind": "dental", "accepted": ["money"], "finished": true}}
```

- **Permission:** `settings.clinic`.
- **`kind`:** one of `solo, polyclinic, dental, sessions, with_cashier, charity, other`; else `invalid_input`.
- **`accepted`:** merged as a set union with the stored list. Unknown names give `invalid_input`.
- **`finished: true`:** sets `finished_at = now()` and `finished_by = actor` once. It is ignored when already set.
  `finished: false` is ignored (a finished guide is never reopened).

## `manage_branch(...)` (new)

```sql
manage_branch(
  p_action text,                -- 'add' | 'edit' | 'set_active'
  p_branch uuid default null,   -- null for 'add'
  p_name text default null,
  p_code text default null,
  p_address text default null,
  p_phone text default null,
  p_active boolean default null
) returns uuid                  -- the branch id
```

- **Permission:** `settings.clinic` in the branch's clinic.

| Error key | When |
|---|---|
| `not_permitted` | Missing permission, or the branch is in another clinic |
| `invalid_input` | Name not 2–60 characters, code not `^[A-Z]{2,4}$`, phone not 8–15 digits, address over 200 characters |
| `branch_code_taken` | The code is used by another branch of the clinic (active or not) |
| `branch_code_locked` | The code changes while `code_locked_at` is set |
| `branch_limit` | Add or reactivate would exceed `subscriptions.max_branches` |
| `last_active_branch` | Turning off the only active branch |

**Writes:**
- `audit_log` actions `branch_added`, `branch_changed` (old and new for changed fields) and `branch_turned_off`;
- an `events` row `branch_changed`.

**Trigger `branches_lock_code`:** after insert on `queue_tickets`, `invoices`, `payments` and `contacts`, it sets
`branches.code_locked_at = now()` where it is null, for that branch. It is a cheap `update … where code_locked_at is
null`.

## `staff_readiness()` (new)

Returns `table(member_id uuid, ready boolean, first_device_at timestamptz)` for the caller's clinic.

- **Permission:** `staff.manage`; otherwise it returns an empty set.
- **Ready:** `must_change_password = false and exists(member_devices for that member)`.

## `merge_row` (existing, extended)

- `payment_methods.dest_account_id`:
  - allowed with `settings.clinic`;
  - must reference an active `cash_accounts` row of the same clinic whose kind is not `drawer`;
  - must be null when `kind = 'cash'`;
  - otherwise `invalid_input`, which goes to "Needs attention".
- `payments.account_id`, on the insert path:
  - when it differs from the method's current destination (and from its destination in the last 24 hours, read from
    `audit_log`), the row is **kept** and a `review_flags` row `payment_account_mismatch` is written;
  - never refused (Constitution III).

## Role presets migration

Inserts the `room_assistant` and `cashier` roles for every clinic that lacks that `key`, and adds both to the preset
list used by `create_clinic` and `admin_create_clinic`.

## Admin console

`admin_set_subscription` accepts `max_branches` (null or ≥ 1). The admin console form shows "Branches allowed"
(empty = no limit).

## Sync config (`powersync/sync-config.yaml`), deployed by the owner

- `organizations`: unchanged (`settings` already synced).
- `branches`: add `address`, `phone`, `code_locked_at`.
- `devices`: add `last_seen_at`.
- `payment_methods`: add `dest_account_id`.
- `payments`: add `account_id`.
- `roles`: unchanged (the new presets are rows).
