# Slice 007 notes

Pre-implementation notes, written with the plan. Rewrite each section after `/speckit-implement`.

## Server (dev project, to apply via MCP)
- Migrations `20261118100000`–`20261118101000` planned (custom roles, permission catalogue with backfill,
  approvals and approval links, three check widenings, role RPCs, record_money limits, merge_row rules,
  expiry cron, admin counts). See [server contract](contracts/server-contract.md).
- pgTAP `roles_security`: 11 checks planned.
- Every new security-definer function sets `search_path = ''` and raises P0001 with a stable code.
- Owner step: deploy `powersync/sync-config.yaml` after migrations 3 and 9.

## Built
- Nothing yet. Next: `/speckit-tasks`.

## Deviations and deferrals
- Catalogue has 20 keys (spec table), not 21 as the task text said. `roles.permissions` is a jsonb object, not an array.
- No `refunds`/`voids` tables: refunds are `payments` rows, voids are `invoice_voids`; `approval_id` added to
  `payments`, `invoice_lines`, `invoice_voids`. Audit details go in the `diff` column.
- Planned, from the spec's assumptions (open to `/speckit-clarify`): a request expires at the end of the
  working day; default limits per role; the audit log is visible to Owner and Manager by default; "days back"
  covers the entry date of money rows and visit edits.
- `/settings/money` becomes a redirect to `/settings/roles`; `set_role_money` stays as a wrapper so older PCs
  keep working during rollout.
- Approval by PIN is per PC (`decided_device_id = 'pin'`); the PIN lock after five wrong tries is local to that PC.

## Owner manual checks
1. Deploy `powersync/sync-config.yaml` (approvals query, audit log bucket rule) in the PowerSync dashboard.
2. Quickstart 1–27 on two real PCs (role editor, PIN approval offline, remote approval, modified-client rows,
   audit log).
3. Check the Windows notification for a remote approval request with the app in the background.
4. Run the Arabic role editor end to end (SC-005).

## Tooling
- Flutter binary: `/Users/karimelabasy/src/flutter/bin/flutter` (not on PATH in the agent shell).
- Gate: `dart format --set-exit-if-changed . && flutter analyze && dart run tool/check_ui_rules.dart && bash tool/check_no_stubs.sh && flutter test`.

## Applied migrations
Applied to dev project `cusbnavrvygblecvqlcj` via MCP (server versions differ from file names):
20261116170349 roles_custom, 20261116170410 permission_catalogue, 20261116170412 approvals,
20261116170429 audit_entity_check, 20261116170431 audit_action_check, 20261116170433 review_flags_rule_check,
20261116170435 role_helpers. Verified: keys=20, orgs=1, template_roles=4, dupes=0.
20261116170560 audit_log_publication, then role_rpcs (T023: save_role, copy_role, delete_role_reassign, set_member_role, set_role_money). Advisors after T023: only the expected SECURITY DEFINER notices.
approval_helpers (approver_ok, approval_valid, approval_for), record_money_limits (T035), then merge_row_roles_approvals (an empty placeholder by mistake) and merge_row_roles_approvals_body (T036: `use_rpc` refusal for roles, approvals state machine, approver and mode checks, audit rows). The file `20261118100800_merge_row_roles_approvals.sql` holds the same SQL as the body migration.
Migration `roles_fill_limits_merge` (file `20261118101100`): the `roles_fill_limits` trigger now merges the template limits under any given limits, so new clinics' receptionist roles get `edit_days_back` and the other keys.
Migration `extend_set_clinic_rules_roles` (file `20261118101200`, T052): `set_clinic_rules` accepts an `approvals` patch (merged into `settings.approval`, audit `approval_policy_changed`); `audit_visibility: owner_only` strips `admin.view_audit_log` from non-owner roles and audits each as `role_saved`. Also `expire_approvals_cron` (file `20261118100900`, pg_cron every 15 min). Deviation: the `amount_limits_missing` refusal was not built; the pgTAP check for check 15 does not separate calendar from working Fridays.
A PIN decision (`decided_device_id = 'pin'`) trusts the PC's own PIN check; the server checks the approver's role, limit, branch and the policy mode.

Migration `admin_counts_007` (file `20261118101000`, T057): new function `admin_roles_health(p_org)` (admin-only, logs `roles_health_viewed`). Deviation: a new function instead of re-creating the admin counts function, so `admin_list_clinics` and `admin_money_health` stay untouched. T058/T059 are N/A (edge function and `tool/admin.dart` do not read counts). Advisors after T035-T057: only the expected security-definer notices.

T040: the server contract keeps the PIN attempt counter local only, so no lock signal is sent; no `approval_pin_locked` audit row is written.

## Advisors
After T006-T012: security shows only the existing pattern (security-definer functions executable by authenticated,
now also approval_policy, member_has, my_role_limits, working_dates_between; all check membership inside) plus
pre-existing items. No new RLS or table warnings. Performance: only pre-existing unindexed-FK infos.

## pgTAP

- `roles_security` part 1 (T034), run via MCP on 2026-11-16: 1..9, all ok (create, name_taken, dependency, limit range, owner locked, copy, last_owner, not_allowed, clinic isolation).

## Gate runs

- Phase 1 (2026-11-16): analyze clean; ui_rules and no_stubs passed. `flutter test`: +617 ~5 -71 failures, in goldens and in screens that use the visit-flow diagnoses (e.g. `WatchPatientDiagnosesUsecase` not registered in test GetIt). They come from the earlier visit-flow slice, not from slice 007's strings or routes. Not yet confirmed against a clean `main` run. `dart format --set-exit-if-changed .` fails on 3 files outside this slice (billing datasource, 2 patients tests).

- Final (2026-11-16): analyze clean; ui_rules, no_stubs and format clean. `flutter test`: +661 ~5 -72. The 71 known visit-flow and golden failures plus one load-sensitive timing test (`search_speed_test`, 20,000 patients); it passes alone (worst search 32 ms). Not caused by slice 007.
- pgTAP: `roles_security` 1-9 pass; 10-15 in the Opus queue. Advisors (2026-11-16): only the expected security-definer WARNs, 4 INFO tables without policies (member_devices, platform_*; by design), leaked-password protection off (owner setting in Supabase Auth).

## Quickstart
Not run by the agent (needs two real PCs). See Owner manual checks.

## Known gaps (T049-T051 audit, T054-T056)
- Audit: `approval_decided` text uses the raw `decision` from the diff; role names depend on the diff `name` key. `audit.empty` reads "No activity in this range". No screen widget test for the five states (cubit, parse and use case are tested).
- T054: no per-role amount step, no new-role-defaults editor, `both` mode not selectable in the UI.
- T056: pgTAP check 12 not run. `dayChangeHour` defaults to 4 on the client (RequestApprovalUsecase, ApprovalAlertsBridge); the server now uses the same default through `_clinic_date` (reads `settings.cash.day_change_hour` when set).
- `merge_row` approvals-transition test gap.
- T042: dialog takes a caller-supplied summary; approvers are not filtered by `Approver.limits`.
- T044: no requester name, money shown as minor/100, late-change text is a placeholder.
- T045: toast is delivered as a bell alert; client expiry is best-effort, the server cron is authoritative.

## Opus review queue
Items that failed twice or need a closer look (per the owner: skip and log here).
- T030 deferred.
- T043 not built: the billing, refund/void and late-change call sites ('Ask for approval' when a local limit check fails) touch the money screens and need a closer look. The server side, use cases, PIN dialog and inbox are ready for it.
- T038 `roles_security` part 2 (checks 10-15): `record_money` raises `bad_row` (the insert's exception handler, line 121 of the function) in the full test file, twice. Part 1 (1-9) passes. A debug run of the same calls succeeded, so the cause is unconfirmed. Suspects: fixture ordering (ap1-ap3 inserted as superuser, ap3 decided by the receptionist), or an insert constraint hit by `_t_inv` / `_t_pay` rows. Next step: wrap the insert in the test to print `PG_EXCEPTION_DETAIL`. The flag logic itself (over_discount_limit, approval_invalid, approved discount, late_entry after the `roles_fill_limits_merge` fix) was confirmed in the debug run. Check 14 (`no_permission`, branch outside `branch_ids`) is not yet verified.
- Pre-existing 71 visit-flow and golden test failures, and `dart format` on 3 files (see Gate runs).

## Review fixes (Opus, 2026-11-16)
Server, applied to `cusbnavrvygblecvqlcj` via MCP:
- `roles_escalation_guard` (file `20261118101300`): a non-owner cannot grant permissions they lack or limits above their own (`save_role`, `copy_role`); owner roles and owner members are protected in `set_member_role`, `copy_role`, `delete_role_reassign`; `role_limits_valid` checks `max_discount_minor`.
- `approvals_hardening` (file `20261118101400`): `_clinic_date` (clinic timezone + day-change hour, default 4); `approval_valid` requires the citing author to be the requester; `record_money` checks the approval kind against the table (or `late_change`), keeps a refund within the approved amount, counts days back in clinic-local dates, and clears the invoice `over_discount_limit` flag only when the line approval's pct covers the invoice's overall pct; trigger `approvals_not_expired` refuses a remote approve once the request's day is over.
- `expire_approvals_tz` (file `20261118101500`): the cron sweep uses clinic-local dates; one bad row logs a warning and no longer stops the sweep.
- `revoke_internal_helpers` (file `20261118101600`): `_caller_is_owner`, `_check_no_escalation`, `_clinic_date` no longer callable over RPC.
Decisions: approvals inserted already decided stay allowed (offline PIN approvals; the insert path runs `approver_ok`). The expiry trigger skips PIN decisions (made offline, uploaded later). `record_money` does not check expiry when consuming an approval, for the same reason.

Client: audit screen date-range guard and inclusive end date; audit cubit keeps the status filter when paging and handles stream errors; inbox cubit guards `isClosed` and handles errors; inbox pct formatting; decide use case checks the PIN before `canDecide` and requires a 3-200 character reason; the alerts bridge is disposed when replaced, ignores own requests and branches the approver does not cover, and expires in clinic-local time; the PIN dialog resets when the approver changes; the role editor shows an error state with retry. `approval_id` was added to the client schema, `billing_cols` and the sync config to match the server; writes still wait on T043.

## PowerSync deploy (owner action)
`powersync/sync-config.yaml` gained the `approvals` query, `copied_from`/`deleted_at` on roles and a new `audit` stream
(role-gated on `admin.view_audit_log`). The owner must deploy the sync config from the PowerSync dashboard. Not deployed by the agent.
Deviation: the connector still uploads local `audit_log` rows (insert-only) as before; removing that would break audit rows written by slices 002-006.
