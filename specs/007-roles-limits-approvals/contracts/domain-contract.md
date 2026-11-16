# Domain contract: Roles, Limits and Approvals (slice 007)

Features: `lib/core/auth/domain` (permission catalogue, role limits, current member), `lib/core/approvals`
(approval requests), `lib/features/roles` (role editor), `lib/features/audit` (audit log reader). Pure domain;
use cases return `Either<Failure, T>`, are registered in the locator and its test.

## Rules (pure, unit-tested)

| Rule | Contract |
|---|---|
| `PermissionCatalogue.requiresFor(key)` | Returns the keys `key` needs (transitively). A fixture test checks the Dart catalogue equals `permission_catalogue()` in SQL. |
| `PermissionCatalogue.closeOver(keys)` | Adds every needed key; idempotent. Used by the editor's auto-tick and by save. |
| `PermissionCatalogue.dropDependants(keys, removed)` | Removes keys that need a removed key. |
| `RoleLimits.fromJson` | Missing or malformed keys read as the strictest value (0%, today only, no branches, cannot approve). |
| `limit_rules.discountAllowed(limits, pct)` | `pct <= max_discount_pct`. |
| `limit_rules.branchAllowed(limits, branchId)` | `branch_ids == all` or contains `branchId`. |
| `limit_rules.dateAllowed(limits, entryDate, today)` | `edit_days_back == null` or `today - entryDate <= edit_days_back` (working-day dates). |
| `limit_rules.canApprove(approver, request)` | Has `admin.approve_requests`, `can_approve_up_to_pct >= request.pct`, branch allowed, `approver != requester`. |
| `ApprovalRequest.transition(to)` | Only `pending → approved | rejected | expired | no_longer_needed`; everything else is a `ValidationFailure`. |
| `ApprovalRequest.isExpired(now, dayChangeHour)` | True after the end of the working day it was asked on. |
| `RoleDraft.validate()` | Name 1–40 chars, unique in org (case-insensitive), ≥1 branch, approval limit ≤ discount limit, known keys only. |
| `RoleDraft.diff(saved)` | Added/removed permissions and changed limits, for the save summary and the audit details. |

## Use cases

| Use case | Does | Failures |
|---|---|---|
| `WatchRoles` | Streams roles with member counts. | — |
| `SaveRole` | Validates, closes over dependencies, calls `save_role` RPC (online). | `ValidationFailure`, `PermissionFailure`, `OfflineFailure`, `ServerFailure` |
| `CopyRole` | `copy_role` RPC with a new name. | same |
| `DeleteRole` | `delete_role_reassign` RPC; refuses Owner and the last owner. | `ValidationFailure`, `PermissionFailure`, `OfflineFailure` |
| `CheckLimit` | Returns `allowed` or `needsApproval(reason)` for a money action. Billing, cash and visits call only this. | — |
| `RequestApproval` | Writes a `pending` approval row (offline-safe, synced). | `ValidationFailure` |
| `ApproveByPin` | Verifies the approver's PIN locally, checks `canApprove`, writes `approved` with `decided_device_id='pin'`; counts wrong PINs. | `WrongPinFailure(triesLeft)`, `PinLockedFailure`, `PermissionFailure` |
| `DecideApproval` | Approver approves or rejects (with reason) a remote request. | `PermissionFailure`, `ValidationFailure` (not pending) |
| `WatchMyApprovals` / `WatchApprovalsToDecide` | Streams for the bell panel and status chips. | — |
| `ConsumeApproval` | Links an approved request to the money row (`approval_id`), once. | `ValidationFailure` (used, expired, wrong amount) |
| `MarkApprovalNoLongerNeeded` | When the user cancels the action. | — |
| `WatchAuditLog(filter)` | Paged audit rows for the log screen. | `PermissionFailure` |
| `WatchCurrentMember` | Re-emits when the member's role or limits sync, driving the role-changed banner. | — |
