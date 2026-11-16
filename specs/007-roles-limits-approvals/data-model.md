# Data model: Roles, Limits and Approvals (slice 007)

Conventions as in slices 002–006: `id` made on the PC, `org_id`, stamps (`updated_by`, `device_id`, `updated_at`),
`server_received_at`. Mergeable tables add `deleted_at` and the server-only `field_times`. Money tables are
insert-only, written only through `record_money`, and have no update or delete policy. Amounts are `bigint` minor
units. Table names come from `lib/core/db/tables.dart`. Every change listed here writes its `audit_log` entry in the
same transaction (constitution V).

## 1. `roles` (changed, mergeable)

| Column | Type | Rule |
|---|---|---|
| `id` | uuid | Made on the PC for a custom role. Server-made for the template roles. |
| `org_id` | uuid | RLS `org_id in my_org_ids()` |
| `key` | text, **nullable** (was not null) | `owner`, `receptionist`, `accountant`, `branch_manager` or `null` for a custom role (research R1) |
| `name` | text | 1–40 characters after trimming. Unique per org, case-insensitive (`unique (org_id, lower(name))` where `deleted_at is null`). |
| `is_system` | bool | true for the four template roles. Custom roles are always false. |
| `permissions` | jsonb array of text | Flat keys from the catalogue (§2). Unknown keys are rejected. Dependencies must be met. |
| `limits` | jsonb | `RoleLimits` (§3) |
| `copied_from` | uuid null | The role it was copied from. Shown as "Copied from …". |
| stamps, `deleted_at` | | Deleting needs a replacement role (`delete_role_reassign`). |

Rules:

- The Owner row (`key = 'owner'`) cannot be renamed, edited, copied over or deleted. It always holds every key and
  unlimited limits. The server sets this; the client cannot.
- Accountant and Branch manager are system roles and can be edited. They can be deleted only when no member holds them.
- At least one active member must hold the Owner role, always (last-owner protection; FR-010).
- Rows are written **only** through `save_role`, `copy_role` and `delete_role_reassign`. `merge_row` refuses `roles`
  uploads and sends them to `sync_issues` with the reason `use_rpc`.

## 2. Permission catalogue (code + `public.permission_catalogue()`)

One list in Dart (`permission_catalogue.dart`) and the same list in SQL (`permission_catalogue()` returns `key`,
`group_key`, `requires text[]`, `is_sensitive bool`). A pgTAP check compares the SQL list with
`supabase/tests/fixtures/permission_keys.txt`. A Dart unit test compares the Dart list with the same fixture, so the
two lists cannot drift apart (research R2).

| Group | Keys | Requires |
|---|---|---|
| 1. Patients | `patients.view`, `patients.create`, `patients.edit` | create and edit need view |
| 2. Appointments and queue | `appointments.manage`, `queue.manage` | both need `patients.view` |
| 3. Visits | `visits.record` | `patients.view` |
| 4. Billing | `billing.collect`, `billing.void`*, `billing.refund`*, `billing.review`* | void and refund need collect |
| 5. Cash | `cash.manage`, `cash.oversee`* | oversee needs manage |
| 6. Clinic setup | `settings.clinic`*, `catalog.manage`, `doctors.manage` | none |
| 7. Staff and devices | `staff.manage`*, `devices.register`*, `sync.discard`* | none |
| 8. Approvals and audit (**new**) | `admin.approve_requests`*, `admin.view_audit_log`* | approve needs `billing.collect` |

\* sensitive: the editor shows these with a caution mark and the save summary lists them separately.

`staff.manage` also covers managing roles. No separate `roles.manage` key is added (plan, Complexity Tracking).

## 3. `RoleLimits` (`roles.limits`)

```jsonc
{
  "max_discount_pct": 15,       // 0–100, integer. 100 for Owner. Was the only key before 007.
  "edit_days_back": 0,          // 0–365 working dates; 0 = today only; null = no limit (Owner)
  "branch_ids": "all",          // "all" or ["<branch uuid>", ...]; an empty list is rejected
  "can_approve_up_to_pct": 20   // only read when the role holds admin.approve_requests; ≤ max_discount_pct
}
```

Defaults (plan, "Decisions taken for the owner"):

| Role | `max_discount_pct` | `edit_days_back` | `branch_ids` | approves |
|---|---|---|---|---|
| Owner | 100 | null | all | yes, everything |
| Branch manager | 20 | 7 | all | yes, up to 20% |
| Receptionist (new clinics) | 5 | 0 | all | no |
| Receptionist (existing clinics) | **10** (kept from slice 005) | 0 | all | no |
| Accountant | 0 | 7 | all | no |

Missing keys are read as the strictest value: 0, 0, `"all"`, 0. `"all"` means the same branches the clinic has now
and later.

## 4. `approvals` (new, mergeable)

| Column | Type | Rule |
|---|---|---|
| `id` | uuid | Made on the requesting PC |
| `org_id`, `branch_id` | uuid | branch of the request |
| `kind` | text | `discount`, `refund`, `void`, `late_change` |
| `entity`, `entity_id` | text, uuid | what it is for, e.g. `invoices`/id. A late change points at the row being changed. |
| `requested_by` | uuid → members | |
| `amount_minor` | bigint null | refund and void amounts |
| `pct` | numeric(5,2) null | discount percent asked for |
| `reason` | text | required, 3–200 characters |
| `status` | text | `pending`, `approved`, `rejected`, `expired`, `no_longer_needed` |
| `decided_by` | uuid null | must not equal `requested_by` |
| `decided_at` | timestamptz null | |
| `decided_device_id` | text null | `pin` when approved on the same PC with a PIN |
| `reject_reason` | text null | optional, ≤ 200 characters |
| `expires_on` | date | the working date. The request expires when the next working date starts at `day_change_hour`. |
| stamps, `deleted_at` | | |

State transitions (anything else is refused by `merge_row` and goes to `sync_issues`):

```
pending ──approve──▶ approved          (approver: admin.approve_requests, limit and branch cover it, not self)
pending ──reject───▶ rejected
pending ──expire───▶ expired           (client at the day change, or pg_cron every 15 minutes)
pending ──cancel───▶ no_longer_needed  (requester edits or cancels the bill)
approved ──used────▶ (stays approved; the money row links it through approval_id)
```

An approval can be used once. The money row's `approval_id` is unique where it is not null.

## 5. Money rows (changed): `approval_id`

`payments` and `invoice_lines` (discounts), `refunds` and `voids` gain `approval_id uuid null`. `record_money`
checks the row against the approval (§ server-contract). A row that is over its limit and has no valid approval is
**kept and flagged**; it is never refused (constitution IV).

## 6. `audit_log` (changed check constraints)

- Entities added: `roles`, `approvals`.
- Actions added: `role_created`, `role_saved`, `role_copied`, `role_deleted`, `member_role_reassigned`,
  `approval_requested`, `approval_decided`, `approval_expired`, `approval_pin_locked`.
- `details` jsonb: `role_saved` keeps `{added: [...], removed: [...], limits_before, limits_after}`;
  `approval_decided` keeps `{status, by, via: "pin"|"remote"}`.
- Only the server writes it (security-definer functions and triggers). The client never inserts into it.

## 7. `review_flags` (changed check constraint)

New rule `approval_invalid`: the row cites an approval that is missing, not approved, already used, for another
row, from a member without the permission, over the approver's limit, outside the approver's branches, or
self-approved. The rules `over_discount_limit`, `no_permission` and `late_entry` already exist; slice 007 starts
raising `no_permission` for a wrong branch and `late_entry` for edits beyond `edit_days_back`.

## 8. Local schema and sync

| Table | Local | Sync bucket | Who gets it |
|---|---|---|---|
| `roles` | yes (already) | `org_data` | every member |
| `approvals` | yes (new) | `org_data` | every member of the org |
| `audit_log` | yes (new locally) | `audit_log` (new bucket) | only members whose role holds `admin.view_audit_log` |
| `members` | yes (already) | `org_data` | every member |

The local session watches the member's `roles` row. When the role changes, the app updates what the member can do
within one sync and shows a calm banner (research R10).

Local-only: the PIN attempt counter (`approval_pin_attempts`, kept per PC) used for the 5-tries, 15-minute lock
(research R12).
