# UI contract: Roles, Limits and Approvals (slice 007)

Design system only (`docs/DESIGN_SYSTEM.md`); strings in `RolesStrings`, `ApprovalStrings`, `AuditStrings`; Arabic
(Egyptian, feminine) and English, RTL/LTR; keyboard complete; desktop first, tablet below 900 px. Premium details:
generous spacing, one primary action per card or sheet, permissions read as plain sentences (never raw keys),
sensitive permissions carry a caution mark, motion only on state change (tick, request decided), skeletons while
loading, an empty state with a next action everywhere. No screen checks a permission key by name: it reads
`CurrentMember.can()` and the limits; the server re-checks every money row.

## Roles (`/settings/roles`, needs `staff.manage`)

```
┌ Roles ─────────────────────────────────────────────────────── [＋ New role] ┐
│ Owner              1 member   Full access                     🔒 protected   │
│ Branch manager     2 members  Discount up to 20% · 7 days back · approves    │
│ Receptionist       4 members  Discount up to 5% · today only    [Copy] [⋯]   │
│ Accountant         1 member   No discount · 7 days back          [Copy] [⋯]   │
│ Night receptionist 1 member   Custom · copied from Receptionist  [Copy] [⋯]   │
└──────────────────────────────────────────────────────────────────────────────┘
```

- One row per role: name, member count, a one-line limits summary, a "Custom" chip for roles the clinic made.
- Owner: lock icon, opens read-only with "The Owner role always has full access".
- `⋯` menu: Rename, Delete. Delete with members opens "Move 4 members to [role ▾]" before it can confirm.
- The old `/settings/money` route redirects here; the old money limits now live in each role's Limits tab.
- Empty state (only Owner): "Make a role for your front desk" → New role (prefilled from the Receptionist template).

## Role editor (side sheet, 640 px; full screen below 900 px)

```
┌ Receptionist ────────────────────────────────────── [Cancel] [Save role] ┐
│ Name [Receptionist          ]                                            │
│ [Permissions] [Limits] [Branches]                                        │
├──────────────────────────────────────────────────────────────────────────┤
│ ▾ Patients          ☑ See patients  ☑ Add and edit patients               │
│ ▾ Appointments      ☑ Book  ☑ Move and cancel                             │
│ ▾ Billing           ☑ Collect payments  ☐ Give refunds ⚠                  │
│ ▾ Cash              ☑ Open and close the cash day                         │
│ ▸ Clinical · Reports · Staff and settings · Administration                │
├──────────────────────────────────────────────────────────────────────────┤
│ Limits: discount up to [ 5 ]%   ·  edit [today only ▾]  ·  approves: no    │
│ Branches: ◉ All branches  ○ Only: [☑ Maadi ☐ Zayed]                        │
└──────────────────────────────────────────────────────────────────────────┘
```

- Eight groups, collapsible, each with "All" / "None" and a count "3 of 5".
- Dependency auto-tick: ticking "Give refunds" ticks "Collect payments" and shows a 3 s inline note "Also turned on
  Collect payments, which refunds need". Unticking a needed key unticks its dependants with the same kind of note.
- Sensitive keys (refunds, voids, staff, approvals, audit log, settings) show ⚠ with a tooltip on what it allows.
- Limits tab: discount % (0–100, stepper), days back (`today only`, `1`, `3`, `7`, `30`, `unlimited`), "Can approve
  requests up to [ 20 ]%" (only when "Approve requests" is ticked; cannot exceed the role's own discount limit).
- Branches tab: "All branches" or a list; at least one branch.
- Save opens a summary card: "4 members will get: + Give refunds · discount 5% → 10%". Confirm saves.
- Errors inline, in plain words: name taken, no branch picked, approval limit above discount limit.

## Asking for approval (dialog, from any money action over the limit)

```
┌ This needs a manager ─────────────────────────────────────────────┐
│ Discount 15% on Ahmed M.'s invoice · your limit is 5%             │
│ Reason [Regular patient, family of Dr Hala            ]           │
│                                                                    │
│ ┌ Approve here ─────────────┐  ┌ Send to a manager ─────────────┐ │
│ │ Manager [Mona (Manager) ▾]│  │ Mona · Dr Hala (online ●)      │ │
│ │ PIN     [• • • •]         │  │ You can keep working; we'll    │ │
│ │          [Approve]        │  │ tell you when she decides.     │ │
│ └───────────────────────────┘  │                [Send request]  │ │
│                                 └────────────────────────────────┘ │
└────────────────────────────────────────────────────────────────────┘
```

- Reason is required (3+ characters). The manager list holds only members who can approve this amount at this
  branch, and never the person asking.
- PIN: four boxes, works offline; a wrong PIN shakes once and says "Wrong PIN, 4 tries left". Five wrong PINs lock
  that manager's PIN on this PC: "Mona's PIN is locked on this PC. Send the request instead."
- "Send request": the action waits as "Waiting for approval" (a chip on the invoice line or payment); the user can
  close the dialog and keep working. Approved → the action completes in place with a tick; rejected → the chip turns
  red with the manager's reason and an "Edit" action.
- Target: the PIN path takes under 20 seconds end to end (SC-003).

## Approvals panel (bell in the shell top bar)

- A count badge for pending requests this member can decide; the panel lists them newest first: who, what, amount,
  reason, branch, time waiting. "Approve" / "Reject (reason)" on each.
- A Windows notification on new requests (one per request, not repeated).
- Members who asked see their own requests here too, with status chips: Waiting, Approved, Rejected, Expired,
  No longer needed.
- Empty state: "Nothing waiting for you".

## Audit log (`/settings/audit`, needs `admin.view_audit_log`)

```
┌ Audit log ─────────────── [Who ▾] [What ▾] [Branch ▾] [From – To] [Search] ┐
│ 15 Nov 10:42  Mona      Approved discount 15% for Ahmed M. (by PIN)        │
│ 15 Nov 10:40  Sara      Asked to approve discount 15% · Ahmed M.           │
│ 14 Nov 18:02  Owner     Saved role Receptionist: + Give refunds            │
└─────────────────────────────────────────────────────────────────────────────┘
```

- Read only; plain sentences built from the action and its details; a row opens a side sheet with before/after.
- Paged 50 rows; filters stay in the URL; empty state "No activity in this range".

## Role changed (banner)

- When the member's own role changes on another PC, a banner: "Your role was changed. Some actions may now need
  approval." Screens refresh their permissions within one sync. A screen the member can no longer see shows the
  standard "You don't have access" state with a "Back to Today" action.
