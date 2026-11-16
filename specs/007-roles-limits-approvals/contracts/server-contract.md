# Server contract: Roles, Limits and Approvals (slice 007)

Dev project `cusbnavrvygblecvqlcj`. Each step: migration file first, the same SQL to dev, advisors, record in
`docs/SUPABASE.md` §8 "Slice 007", pgTAP. Destructive statements (dropping a check or a policy) are written as one
migration per change so the confirmation prompt is short; if the prompt cannot be answered, the owner pastes the
file. Security-definer functions set `search_path = ''`, check `my_org_ids()` and raise `P0001` with a reason key.

## Migrations (in order)

| # | File | What |
|---|---|---|
| 1 | `20261118100000_roles_custom.sql` | `roles.key` nullable; `copied_from`; unique `(org_id, lower(name))`. |
| 2 | `20261118100100_permission_catalogue.sql` | `permission_catalogue()` (key, group_key, requires[], is_sensitive); role_templates v2 with `admin.approve_requests`, `admin.view_audit_log`; backfill of existing roles' `limits` (members keep what they had: SC-007). |
| 3 | `20261118100200_approvals.sql` | `approvals` table, indexes, RLS (org members read; requester inserts `pending`; decisions through `merge_row` checks); `approval_id uuid unique` on payments, invoice_lines, refunds, voids. |
| 4 | `20261118100300_audit_entity_check.sql` | Drop and re-add the `audit_log.entity` check with `roles`, `approvals`. |
| 5 | `20261118100400_audit_action_check.sql` | Drop and re-add the action check with the nine new actions. |
| 6 | `20261118100500_review_flags_rule_check.sql` | Drop and re-add the rule check with `approval_invalid`. |
| 7 | `20261118100600_role_rpcs.sql` | `save_role`, `copy_role`, `delete_role_reassign`; `set_role_money` becomes a wrapper over `save_role`. Each writes its audit row in the same transaction. Owner role and last owner protected. |
| 8 | `20261118100700_record_money_limits.sql` | `record_money` checks branch, days back and the approval link (below). |
| 9 | `20261118100800_merge_row_roles_approvals.sql` | `merge_row` refuses direct `roles` writes (`use_rpc`); validates uploaded approval decisions. |
| 10 | `20261118100900_expire_approvals_cron.sql` | `expire_approvals()` + pg_cron every 15 minutes: `pending` past the working day → `expired`, audited. |
| 11 | `20261118101000_admin_counts_007.sql` | Counts for the platform admin (see admin contract). |

## `record_money` additions

- Branch outside the member's `branch_ids` → row kept, `review_flags(no_permission)`.
- Entry date older than `edit_days_back` → row kept, `review_flags(late_entry)`.
- Discount over the member's limit: needs `approval_id` pointing at an `approved` row of the same org, kind, entity,
  amount/pct, not expired, not used, whose approver could approve it at the time and is not the requester.
  Missing or invalid → row kept, `review_flags(approval_invalid)`. Money is never refused.

## `merge_row` (approvals)

- Insert: only `pending`, `requested_by = auth member`.
- Update: only the transitions in the data model; `approved/rejected` only by a member passing `canApprove`
  re-checked server side; `decided_device_id = 'pin'` accepted from the requester's device when the approver's
  checks pass. Failures go to `sync_issues` with the reason; the requester sees "Approval could not be confirmed".

## Sync

- `approvals`: every member of the org (bucket `org_approvals`).
- `audit_log`: new bucket only for members holding `admin.view_audit_log`.
- `roles` already syncs; `limits` and `permissions` now drive `CurrentMember` live.
- PIN attempt counter: local only, never synced.
- Owner deploys `powersync/sync-config.yaml` after migrations 3 and 9.

## pgTAP (`supabase/tests/roles_security.test.sql`)

1. Discount over limit with no approval → kept and flagged `approval_invalid`.
2. Wrong branch → flagged `no_permission`.
3. Entry older than days back → flagged `late_entry`.
4. Forged approval (other org, wrong amount, used, expired) → flagged.
5. Self-approval rejected.
6. Owner role cannot be edited or deleted.
7. Last owner cannot be reassigned.
8. Unknown keys and missing dependencies rejected by `save_role`.
9. Catalogue drift: `permission_catalogue()` matches the fixture.
10. `expire_approvals()` expires yesterday's pending rows only.
11. Backfill leaves every member's effective permissions unchanged (SC-007).
