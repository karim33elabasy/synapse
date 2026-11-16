# Quickstart: validating slice 007

Prerequisites: slices 001–006 on dev; the eleven slice 007 migrations applied
([server contract](contracts/server-contract.md)); the PowerSync config with the `approvals` and `audit_log`
changes deployed; two PCs of Test Clinic A; four members: Owner, Manager (may approve), Receptionist (5 %
discount limit) and Doctor, each with a PIN set.

Gate before every commit: format, analyze, UI rules, no-stubs, `flutter test`; pgTAP `roles_security.test.sql`
(11 checks).

| # | Steps | Expected |
| --- | --- | --- |
| 1 (US1) | Owner opens Settings → Roles in a new clinic | Four roles listed with member counts; Owner marked as locked |
| 2 (US1) | Open Receptionist, raise the discount limit to 10 %, save | Save summary lists the change; audit entry "role changed" with before and after |
| 3 (US1) | Try to switch off a permission on Owner, or delete it | Not possible; the reason is shown |
| 4 (US1) | Delete Receptionist while two members hold it | Asked to move both members to another role first |
| 5 (US1) | Switch on "Can refund" alone; then switch off "Can collect a payment" | "Can collect" is switched on with it; switching it off also switches off "Can refund", named in the summary |
| 6 (US1) | Copy Receptionist as "Senior receptionist", 15 %, void on, in Arabic | Done in under 3 minutes (SC-005) |
| 7 (US1) | Change Receptionist while that member works on PC 2 | PC 2 shows the role-changed banner after sync; new limit applies to the next action |
| 8 (US2) | Internet off. Receptionist gives a 20 % discount | Refused, with "Ask for approval" |
| 9 (US2) | Ask for approval without a reason; then with one; Manager enters the PIN | Reason required; approved; the discount completes in under 20 s (SC-003) |
| 10 (US2) | Doctor (cannot approve) enters a PIN; requester tries to approve own request | Both refused |
| 11 (US2) | Five wrong PINs for Manager | Manager's PIN locked on this PC; decline from another device still works |
| 12 (US2) | Manager declines with a reason | Request rejected; action not done |
| 13 (US2) | Reconnect after test 9 | Server accepts the approved discount; no "To review" item |
| 14 (US3) | Receptionist on PC 1 chooses "Send to a manager"; Manager on PC 2 | Bell and Windows notification on PC 2 within 1 minute (SC-004) |
| 15 (US3) | Owner and Manager both see it; Manager approves | Owner sees "already decided"; PC 1 shows approved and completes the action |
| 16 (US3) | Leave a request pending past the working day | Expired (pg_cron within 15 minutes); audit entry |
| 17 (US3) | Requester cancels the action after sending | Request marked "no longer needed" |
| 18 (US4) | Modified client uploads a 30 % discount with no approval | Row kept; "To review" item `approval_invalid` (SC-002) |
| 19 (US4) | Modified client edits `roles` directly; a disabled member's offline edit uploads | Refused; both in "Needs attention" |
| 20 (US4) | Payment dated beyond "days back"; payment for a branch the role does not cover | Kept; `late_entry` and `no_permission` items |
| 21 (US4) | Owner accepts one item and reverses another | Reason required for each; audit entries |
| 22 (US5) | Manager with "Can see the audit log" opens Settings → Audit log, filters by member and action | Matching entries with a count, within 5 s (SC-006) |
| 23 (US5) | Receptionist looks for the audit log | Not in the menu; `/settings/audit` redirects |
| 24 (US5) | Open an entry | Before and after as readable field names; no edit or delete |
| 25 (SC-007) | Compare every member's abilities before and after the migrations | No change |
| 26 (SC-008) | Repeat 1, 8–9, 14 and 22 in English and Arabic | No untranslated text; RTL correct |
| 27 (admin) | Admin console after tests 8–21 | Custom roles, pending and 7-day approval counts, review flag counts; counts only |
