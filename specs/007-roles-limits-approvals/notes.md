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
- `roles_security` full file (T034 + T038), run via MCP on 2026-11-16: 17/17 ok, rolled back. The `bad_row` was the test, not `record_money`: the `inv3` invoice that the approval fixtures pointed at was never inserted (foreign key), and two fixtures had the wrong `kind` after the hardening. Also, `pgtap` is now created inside the transaction, and the result check uses a temp `res` table plus a DO block that raises on any failure (instead of reading `__tresults__`).

## Gate runs

- Phase 1 (2026-11-16): analyze clean; ui_rules and no_stubs passed. `flutter test`: +617 ~5 -71 failures, in goldens and in screens that use the visit-flow diagnoses (e.g. `WatchPatientDiagnosesUsecase` not registered in test GetIt). They come from the earlier visit-flow slice, not from slice 007's strings or routes. Not yet confirmed against a clean `main` run. `dart format --set-exit-if-changed .` fails on 3 files outside this slice (billing datasource, 2 patients tests).

- Final (2026-11-16): analyze clean; ui_rules, no_stubs and format clean. `flutter test`: +661 ~5 -72. The 71 known visit-flow and golden failures plus one load-sensitive timing test (`search_speed_test`, 20,000 patients); it passes alone (worst search 32 ms). Not caused by slice 007.
- pgTAP: `roles_security` 17/17 pass (see pgTAP). Advisors (2026-11-16): only the expected security-definer WARNs, 4 INFO tables without policies (member_devices, platform_*; by design), leaked-password protection off (owner setting in Supabase Auth).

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
- Pre-existing 71 visit-flow and golden test failures, and `dart format` on 3 files (see Gate runs).

## Review fixes (Opus, 2026-11-16)
Server, applied to `cusbnavrvygblecvqlcj` via MCP:
- `roles_escalation_guard` (file `20261118101300`): a non-owner cannot grant permissions they lack or limits above their own (`save_role`, `copy_role`); owner roles and owner members are protected in `set_member_role`, `copy_role`, `delete_role_reassign`; `role_limits_valid` checks `max_discount_minor`.
- `approvals_hardening` (file `20261118101400`): `_clinic_date` (clinic timezone + day-change hour, default 4); `approval_valid` requires the citing author to be the requester; `record_money` checks the approval kind against the table (or `late_change`), keeps a refund within the approved amount, counts days back in clinic-local dates, and clears the invoice `over_discount_limit` flag only when the line approval's pct covers the invoice's overall pct; trigger `approvals_not_expired` refuses a remote approve once the request's day is over.
- `expire_approvals_tz` (file `20261118101500`): the cron sweep uses clinic-local dates; one bad row logs a warning and no longer stops the sweep.
- `revoke_internal_helpers` (file `20261118101600`): `_caller_is_owner`, `_check_no_escalation`, `_clinic_date` no longer callable over RPC.
Decisions: approvals inserted already decided stay allowed (offline PIN approvals; the insert path runs `approver_ok`). The expiry trigger skips PIN decisions (made offline, uploaded later). `record_money` does not check expiry when consuming an approval, for the same reason.

Client: audit screen date-range guard and inclusive end date; audit cubit keeps the status filter when paging and handles stream errors; inbox cubit guards `isClosed` and handles errors; inbox pct formatting; decide use case checks the PIN before `canDecide` and requires a 3-200 character reason; the alerts bridge is disposed when replaced, ignores own requests and branches the approver does not cover, and expires in clinic-local time; the PIN dialog resets when the approver changes; the role editor shows an error state with retry. `approval_id` was added to the client schema, `billing_cols` and the sync config to match the server; written since T043.

## PowerSync deploy (owner action)
`powersync/sync-config.yaml` gained the `approvals` query, `copied_from`/`deleted_at` on roles and a new `audit` stream
(role-gated on `admin.view_audit_log`). The owner must deploy the sync config from the PowerSync dashboard. Not deployed by the agent.
Deviation: the connector still uploads local `audit_log` rows (insert-only) as before; removing that would break audit rows written by slices 002-006.

## T043 call sites (2026-11-16)
- `ApprovalAsker` (`lib/core/approvals/presentation/ask_approval.dart`, in GetIt): reuses an approved or pending request on the row, otherwise asks for a reason and either sends the request or takes a manager's PIN on this PC (when the clinic allows it). `drop` cancels with `no_longer_needed`.
- Billing discount: when the discount is over the limit, the record sheet shows "Ask for approval" instead of only blocking. The invoice id is made up front so the request can point at it. Once approved, Save works and the `approval_id` goes on the line with the largest discount share. Any change to the bill after approval drops the approval (CancelApproval) and starts a new invoice id, so an old approval never covers a new bill. The use case and the local datasource skip the local limit check only when an approval is passed; the server checks it again (`approval_for`, single use, else `approval_invalid`). Money math unchanged.
- Refund and void (`patient_money_section.dart`): a member without the refund or void permission still sees the action; it asks for approval first and then records the row with the `approval_id`.
- Deviations:
  - Late change has no client call site. The client has no local `edit_days_back` block to replace; the server keeps late rows and flags them `late_entry`, which the inbox and audit show.
  - `ask` reuses an existing pending or approved request on the row even if the refund amount has since changed; the server flags it when the amount is over what was approved.
  - The task named `patient_money_cubit.dart`; the discount actually lives in `record_visit_cubit.dart` / `record_visit_sheet.dart`.
- Tests: cubit (approval enables save, a bill change drops it and rotates the invoice id, save sends both ids; within the limit no approval is sent), datasource (over the limit throws without an approval, with one it saves and writes `approval_id` on the line).

## T030 and T060 (2026-11-16)
- T030: the staff list reads `role_id` and the role name (custom roles show their name; Owner and Receptionist stay translated). The member sheet on `/settings/staff` shows a select over the clinic's roles (`RolesCubit`, custom roles included) and saves through `SetMemberRoleUsecase`; `last_owner` and other refusals show inline in the sheet (`FormNotice`). The sheet falls back to the old Owner / Receptionist picker when no roles are loaded yet. Deviation: the add-member sheet still offers only Owner / Receptionist (`create_staff_member` takes a role key); move the new member afterwards.
- T060: the counts went into `admin/index.html` (the page `tool/build_admin_site.py` packages), in the clinic panel's Billing tab: "Roles and approvals" (Roles, Pending, Flags 7d) and "Approvals (7 days)" plus the approval policy. Deviation: not list columns, because `admin_list_clinics` does not return them and `admin_roles_health` logs one admin-log row per call. The build ran and the inline script parses; not opened in a browser.
- No tests written or run for these two (owner asked for implementation only). Still open: T062, T063, T065.
