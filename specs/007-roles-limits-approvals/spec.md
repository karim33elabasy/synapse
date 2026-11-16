# Feature Specification: Roles, Limits and Approvals

**Feature Branch**: `main` (spec directory `007-roles-limits-approvals`)

**Created**: 2026-11-16

**Status**: Draft

**Input**: User description: "007 start in the specify 007 according to our docs plan and supabase implementation and ui ux professional skills we are following and out design pattern".
This is the next slice in the Master Plan's build order, **007 Roles, limits and approvals** (Release 1A+):
"Role editor in plain language, limits, approval requests from another device, audit log screen. Done when: a
receptionist cannot exceed her discount limit, and an over-limit row sent by a modified app is flagged."
It also covers what earlier slices deferred to 007:
- Slice 005: "above the role's limit the PC refuses (approvals come in slice 007)".
- Slice 005 research R15: a money-only role screen standing in for the full editor.
- The backlog line "approvals (007)".

## Why this slice

The clinic now books, takes money and closes the drawer. Two things are still missing:

- **Who may do what is fixed.** The owner can only switch a handful of money settings. A branch manager or an
  accountant cannot be described at all.
- **A limit is a dead end.** When a receptionist needs a larger discount or must void an invoice, the PC simply
  refuses. She has to find the owner, who then does it under their own name, and nothing records that she asked.

This slice makes permissions a sentence-per-switch editor the owner understands without training. It turns
"refused" into "ask for approval", answered either on the same PC with the approver's PIN (works offline) or
from the approver's own device. It shows the owner one audit log of every sensitive action.

The server already re-checks money rows and flags them under "To review". This slice extends that check to
every permission and limit in the editor, so a modified app gains nothing.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - The owner edits roles in plain language (Priority: P1) 🎯 MVP

The owner opens Settings → Roles and sees the clinic's roles:
- the four ready-made ones: Receptionist, Accountant, Branch manager, Owner;
- any role the clinic created.

Opening a role shows its permissions grouped under plain headings: Patients, Appointments and queue, Visits
and billing, Cash, Doctors, Insurance, Reports, Administration. Each permission is one sentence with a switch,
for example "Can cancel an appointment". Some sentences carry a limit inside them, for example "Can give a
discount, up to __ %".

The role also has:
- the branches it covers: all, or a chosen list;
- how many days back its members may change records.

The owner can rename, copy and create roles. The Owner role cannot be deleted, and none of its permissions can
be switched off.

**Why this priority**: Every other story reads the role. The limits that approvals enforce are set here, and
without this editor the clinic is stuck with the two fixed roles of slice 002.

**Independent Test**:
1. In Arabic, copy Receptionist to "Senior receptionist", raise its discount limit to 15 %, allow "Can void an
   invoice", and assign it to a member.
2. That member signs in on another PC. They see the void action and can give 15 % without approval.
3. A plain Receptionist still sees neither.

**Acceptance Scenarios**:

1. **Given** a new clinic, **When** the owner opens Roles, **Then** four roles are listed (Receptionist,
   Accountant, Branch manager, Owner), each with a one-line summary such as "Bookings, payments, discount up to
   5 %".
2. **Given** the owner opens a role, **When** they flip a switch or change a limit, **Then** the change is saved
   at once (no Save button). A toast confirms it with Undo, and an audit row records old and new values.
3. **Given** the Owner role, **When** the owner tries to switch off any permission, lower a limit or delete it,
   **Then** the controls are disabled, with a note that the Owner role always has everything.
4. **Given** a role that members still hold, **When** the owner tries to delete it, **Then** they must first
   pick a role to move those members to.
5. **Given** a permission that depends on another (for example "Can refund" needs "Can collect a payment"),
   **When** the owner switches on the dependent one, **Then** the one it needs is switched on too, and the
   sentence says so.
6. **Given** the owner changes a role while a member of that role is working on another PC, **When** that PC
   next syncs, **Then** the member's screens update to the new permissions without signing out.

---

### User Story 2 - An over-limit action is approved with the approver's PIN on the same PC (Priority: P1)

A receptionist with a 5 % discount limit types 20 %. Instead of a refusal the app offers "Ask for approval".
She writes a short reason. The owner or branch manager, standing at the same PC, picks their name and types
their PIN. The discount is applied with both names on it. Void and refund follow the same path, and so does a
price changed by hand when the role does not allow it. This works with the internet off.

**Why this priority**: This is the Master Plan's gate ("cannot exceed her discount limit") and the everyday
case: most approvals happen at the reception desk with the manager nearby.

**Independent Test**:
1. With the internet off, a receptionist (limit 5 %) gives 20 % on an invoice. The owner approves it with
   their PIN on the same PC. The invoice shows 20 % "approved by Owner".
2. Back online, the server keeps the row unflagged, and the audit log shows the request and the approval.

**Acceptance Scenarios**:

1. **Given** a member whose role allows up to 5 %, **When** they enter 20 %, **Then** the action is not
   completed and the app offers "Ask for approval", showing their limit and the amount asked.
2. **Given** "Ask for approval" is chosen, **When** the requester submits, **Then** a reason is required, and
   the request waits as "Pending approval" on the invoice.
3. **Given** a pending request on this PC, **When** an approver picks their name and enters the correct PIN,
   **Then** the action completes, recording the requester, the approver, the reason and the time.
4. **Given** the person entering the PIN, **When** their role does not allow approving this kind of request,
   or it allows approving but the amount is above their own limit, **Then** the approval is refused with that
   reason and the request stays pending.
5. **Given** the requester, **When** they try to approve their own request, **Then** it is refused.
6. **Given** five wrong PINs in a row for an approver, **When** the fifth fails, **Then** that approver must do
   a full sign-in before their PIN works again (same rule as unlocking).
7. **Given** the approver declines, **When** they give a reason, **Then** the request is closed as rejected.
   The requester sees why, and the action is not done.
8. **Given** the approval was given offline, **When** the PC syncs, **Then** the server accepts it, because the
   approver's permission and limit were valid at the time of approval. If they were not, the money row is kept
   and flagged.

---

### User Story 3 - Approval from the approver's own device (Priority: P2)

The owner is not at the desk. The receptionist sends the request instead of waiting. Once her PC has synced,
the request appears on the owner's device:
- in the alerts list, under the bell in the top bar;
- as a Windows notification when the app window is in the background.

The owner opens it, sees who asked, for what, how much and why, and approves or rejects. When the receptionist's
PC next syncs, the request shows as approved and she completes the action. If she has already moved on, the
action completes the next time she opens the invoice.

**Why this priority**: It removes the "go find the owner" step for clinics where the owner is often away. It
needs both devices online at some point, so it comes after the offline same-PC path.

**Independent Test**:
1. PC 1 (receptionist) requests a void with a reason.
2. On PC 2 the owner sees the request in the alerts list within one sync cycle and approves it.
3. PC 1 shows "Approved by Owner", and the invoice is voided with both names.

**Acceptance Scenarios**:

1. **Given** a pending request has synced, **When** an approver who may approve it opens the app, **Then** the
   alerts bell shows a count, and the list shows the request with requester, kind, amount, reason and age.
2. **Given** an approver's app is in the background, **When** a new request they may approve arrives, **Then**
   a Windows notification appears. Clicking it opens the request.
3. **Given** two approvers both see the request, **When** one decides it, **Then** the other sees it as already
   decided by that person and cannot decide it again.
4. **Given** a request is approved on another device, **When** the requester's PC syncs, **Then** the request
   shows as approved and the requester can complete the action in one step.
5. **Given** a request is still pending at the end of the working day, **When** the cash day closes or the date
   changes, **Then** it expires, and the requester must ask again.
6. **Given** a member who is not an approver, **When** they look at alerts, **Then** they see only the status of
   their own requests, never other people's.

---

### User Story 4 - The server catches what the app should have refused (Priority: P2)

A PC running a modified or outdated app can still send rows that break the rules. The server checks every row
against the role the uploading person holds:
- **Money rows** (discount above the limit, void or refund without permission, a member already disabled, a
  date further back than the role allows) are kept, because money is never discarded. Each gets a "To review"
  item for the owner.
- **Other changes** without permission (a booking, an edit to a patient, a queue move) are refused and appear in
  "Needs attention" on the PC that sent them.

**Why this priority**: This is the second half of the Master Plan gate. Rules shown only on the screen are not
rules.

**Independent Test**:
1. Using a test tool that uploads as a Receptionist (limit 5 %), send a payment with a 30 % discount and no
   approval.
2. The row is saved, and the owner's "To review" shows "Discount above the role's limit: 30 % (limit 5 %)".
3. Send an appointment cancellation from a role without "Can cancel". It appears in "Needs attention" on that
   PC and is not applied.

**Acceptance Scenarios**:

1. **Given** a money row above the uploader's limit with no matching approval, **When** it uploads, **Then**
   the row is kept and a "To review" item is created naming the rule, the member and the amounts.
2. **Given** a money row with a valid approval, **When** it uploads, **Then** no "To review" item is created.
3. **Given** a non-money change the uploader's role does not allow, **When** it uploads, **Then** it is refused
   and shown in "Needs attention" on the sending PC in plain words ("Your role does not allow cancelling
   appointments").
4. **Given** a member was disabled while offline work was still on their PC, **When** that work uploads,
   **Then** their money rows are kept and flagged "Member was disabled". Their other changes wait in "Needs
   attention" for an approver to accept or discard.
5. **Given** a change dated further back than the role's "days back" allows, **When** it uploads, **Then** a
   money row is kept and flagged as a late entry, and a non-money change is refused.
6. **Given** a "To review" item, **When** the owner accepts it or reverses it, **Then** a reason is required,
   and the decision is recorded in the audit log.
7. **Given** a row for a branch the role does not cover, **When** it uploads, **Then** it is treated as
   "without permission" by the same money and non-money rules.

---

### User Story 5 - The audit log screen (Priority: P3)

The owner opens Settings → Audit log and sees, newest first, one line per sensitive action: who did it, when,
on which PC, what changed (from → to) and the reason. Actions covered include discount, void, refund, queue
move, price override, schedule change, patient merge, role change, staff change, approval decision, "To review"
decision and platform-admin entry. Filters: date range, person, kind of action, branch. Opening a line shows the
full before and after, and links to the record it is about.

**Why this priority**: The data has been written since slice 002. This screen makes it visible. The approval
flow is valuable without it, so it comes last.

**Independent Test**:
1. After the stories above, filter the audit log to "this week" and "Approvals".
2. The 20 % approval appears with requester, approver and reason. Opening it goes to the invoice.

**Acceptance Scenarios**:

1. **Given** a member with "Can see the audit log", **When** they open it, **Then** they see entries for the
   branches their role covers, newest first.
2. **Given** a member without that permission, **When** they look for the screen, **Then** it is not in their
   navigation, and a direct link shows "Not allowed".
3. **Given** filters are set, **When** the list updates, **Then** it shows only matching entries, with a count.
4. **Given** an entry, **When** it is opened, **Then** the before and after are shown as readable field names
   and values, not raw data. Medical content is never shown, only that it changed.
5. **Given** any member, **When** they try to change or delete an audit entry, **Then** no such action exists.
   Entries cannot be edited or removed by anyone.

### Edge Cases

- **Last owner**: a member cannot be moved off the Owner role if they are the clinic's only active Owner. This
  was already enforced in slice 002 and is kept.
- **Owner changes their own role**: not possible. Another Owner must do it.
- **Role edited while a request is pending**: the request is judged against the approver's permissions at the
  moment they decide, not when it was made.
- **Approver's limit lower than the request**: a branch manager with a 20 % limit cannot approve 30 %. Only
  someone whose limit covers the amount can approve it, and the Owner always can.
- **PIN approval on a PC where the approver has never signed in**: the PIN cannot be checked offline there. The
  app says so and offers sending the request to the approver's device instead.
- **Two PCs request approval for the same invoice**: each request stands alone. Approving one does not approve
  the other, and the second action is checked against the invoice as it is then.
- **Approval arrives after the requester voided the invoice by another route** (for example the owner did it
  directly): the request closes as "no longer needed".
- **Discount limit set to 0 %**: every discount needs approval.
- **Limit left empty**: no discount allowed without approval. Empty never means unlimited, except for the Owner.
- **Queue reorder**: if the role does not allow reordering, moving a patient ahead offers "Ask for approval" in
  the same way.
- **Clock skew**: approval and decision times use the trusted time already used for the cash day and visits. An
  approval timed in the future is flagged.
- **Arabic and English**: every permission sentence, limit, alert, request and audit line reads naturally in
  both languages and mirrors right to left.

## Requirements *(mandatory)*

### Functional Requirements

**Roles and the editor**

- **FR-001**: Each clinic MUST start with four roles (Receptionist, Accountant, Branch manager, Owner), with
  sensible default permissions and limits. Existing clinics MUST get the two new ones (Accountant, Branch
  manager) without their current roles changing.
- **FR-002**: The owner, or anyone with "Can manage users and roles", MUST be able to create, rename, copy and
  delete roles. Deleting a role that is in use MUST require moving its members to another role first.
- **FR-003**: Permissions MUST be shown as one plain sentence per switch, grouped under Patients; Appointments
  and queue; Visits and billing; Cash; Doctors; Insurance; Reports; Administration. Each sentence MUST be in
  Arabic and English.
- **FR-004**: The editor MUST include every permission already used by earlier slices (patients, devices,
  staff, settings, booking, queue, visits, collect, void, refund, review, cash). Each MUST keep its current
  meaning, so no existing member gains or loses an ability through this slice.
- **FR-005**: Each role MUST have these limits: maximum discount percentage, branches covered ("all" or a
  list), and how many days back its members may change records. Limits MUST be validated (discount 0–100 %,
  days back 0–365).
- **FR-006**: The Owner role MUST always have every permission and no limits. It MUST NOT be deletable or
  reducible, and the server MUST refuse any attempt.
- **FR-007**: When a permission requires another, switching it on MUST switch on what it needs, and switching
  off the needed one MUST switch off the dependants. The sentence MUST say why.
- **FR-008**: Each role change MUST save immediately, offer Undo for a few seconds, and write an audit entry
  with the old and new values.
- **FR-009**: The staff screen MUST let the owner pick any of the clinic's roles for a member. This replaces
  the two fixed choices.
- **FR-010**: The interim money-only role settings from slice 005 MUST be replaced by the full editor. Nothing
  already set there may be lost.

**Enforcement on the device**

- **FR-011**: The app MUST hide or disable every action the current member's role does not allow, including
  navigation entries, buttons and menu items.
- **FR-012**: A role change MUST reach every PC through normal sync. Open screens MUST reflect it without a
  restart.
- **FR-013**: Actions above a limit or needing approval MUST NOT be silently refused. The app MUST offer "Ask
  for approval". Covered actions: discount above the limit, void, refund, price change by hand, queue reorder
  where the role requires it, and change older than the role's days back.

**Approvals**

- **FR-014**: An approval request MUST record: kind, the record it is about, requester, amount or percentage
  (where relevant), required reason, status (pending, approved, rejected, expired, no longer needed), the
  decider and the decision time.
- **FR-015**: An approver MUST be able to approve on the requester's PC by choosing their name and entering
  their PIN. This MUST work with no internet when the approver has signed in on that PC before.
- **FR-016**: A request MUST also be answerable from the approver's own device, through the alerts list.
- **FR-017**: An approval MUST be valid only if the approver holds "Can approve requests", their role covers the
  branch, and their own limit covers the amount. Members MUST NOT approve their own requests.
- **FR-018**: The same five-wrong-PINs rule as unlocking MUST apply to approval PINs.
- **FR-019**: Approving or rejecting MUST write an audit entry. A rejection MUST require a reason, which the
  requester sees.
- **FR-020**: Pending requests MUST expire at the end of the working day they were made in.
- **FR-021**: Once a request is decided on one device, it MUST show as decided everywhere after sync, and MUST
  NOT be decidable twice.

**Alerts**

- **FR-022**: The top bar's alerts bell MUST show a count of items waiting for the current member:
  - approval requests they may decide;
  - "To review" items, if they may review;
  - "Needs attention" items on this PC;
  - decisions on their own requests.
- **FR-023**: When the app window is in the background, a new alert MUST raise a Windows notification. Clicking
  it MUST open the item. Notification text MUST NOT contain patient medical details.
- **FR-024**: Alerts MUST be built from synced data, so they appear within one sync cycle and need no
  always-on connection.

**Server checks**

- **FR-025**: The server MUST check every uploaded change against the role of the member who uploaded it, at
  upload time, never trusting the actor or permission claimed by the device.
- **FR-026**: For money rows (payments, discounts, voids, refunds), a broken rule MUST NOT cause rejection. The
  row MUST be kept and a "To review" item created. The rules are: no permission, over the discount limit with
  no valid approval, member disabled, branch not covered, or older than days back.
- **FR-027**: For non-money changes, a broken rule MUST cause refusal, shown on the sending PC in "Needs
  attention" in plain words.
- **FR-028**: A change made offline and approved offline MUST be accepted when the approval was valid at its
  recorded time (FR-017). Otherwise it MUST be flagged, as in FR-026.
- **FR-029**: Work by a member disabled before it uploaded MUST follow FR-026 for money. Their non-money changes
  MUST wait in "Needs attention" for an approver to accept or discard.
- **FR-030**: Accepting or reversing a "To review" item MUST require a reason and write an audit entry. This
  rule from slice 005 is kept for the new rules.

**Audit log**

- **FR-031**: Every sensitive action MUST write one audit entry with actor, time, device, record, action, reason
  and change. The sensitive actions are: discount, void, refund, queue move, price override, schedule change,
  patient merge, role change, staff change, approval decision, "To review" decision and platform-admin entry.
- **FR-032**: Audit entries MUST be add-only. No user, owner or administrator may edit or delete them from the
  app.
- **FR-033**: An audit log screen MUST list entries newest first. It MUST filter by date range, person, kind of
  action and branch, and open each entry to show the before and after in readable form with a link to the
  record.
- **FR-034**: The audit log MUST be visible only to roles with "Can see the audit log" (Owner by default), and
  only for the branches their role covers.
- **FR-035**: The audit screen and all alerts MUST never display medical content (alerts, notes, diagnoses
  text). They show only that such a field changed.

**Cross-cutting**

- **FR-036**: Every screen and message in this slice MUST be complete in Arabic and English and mirror for right
  to left. It MUST use the clinic's design system components, and nothing may be built ad hoc.
- **FR-037**: Every write in this slice MUST work offline: role edits are made by the owner on any PC, PIN
  approval works offline, and audit entries are written locally. Each MUST be covered by an offline test.

### Key Entities *(include if feature involves data)*

- **Role**: a named set of permissions and limits belonging to one clinic. It is ready-made (protected from
  deletion only if it is Owner) or clinic-made. Its limits are: maximum discount %, branches covered and days
  back.
- **Permission**: one ability, described by one sentence in Arabic and English, belonging to a group and
  possibly requiring another permission.
- **Member**: a person in the clinic, holding exactly one role, with an active or disabled status. Disabling
  requires a reason.
- **Approval request**: a request by one member for an action beyond their role. It has a kind (discount, void,
  refund, price override, queue override, late change), a record, an amount, a reason, a status and a decider.
- **Review item ("To review")**: a kept money row that broke a rule, with the rule, details and status (open,
  accepted, reversed), plus the decider and reason.
- **Needs attention item**: a refused non-money change waiting on the sending PC.
- **Audit entry**: an add-only record of a sensitive action: actor, time, device, record, action, reason, before
  and after.
- **Alert**: what the bell counts, drawn from approval requests, review items, needs-attention items and
  decisions on one's own requests. It is not stored separately.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In a test of 50 attempts across all covered actions, a member never completes an action above
  their discount limit or outside their permissions without an approval: 0 of 50 succeed.
- **SC-002**: 100 % of over-limit or unpermitted money rows sent by a modified client are kept and appear in
  "To review". 100 % of unpermitted non-money changes are refused and appear in "Needs attention". None is
  silently lost or silently accepted.
- **SC-003**: A same-PC PIN approval takes under 20 seconds from "Ask for approval" to completed action, with
  the internet off.
- **SC-004**: A request sent to another device reaches the approver within one sync cycle (under 1 minute when
  both are online). The approved result reaches the requester within one further cycle.
- **SC-005**: A clinic owner who has never seen the editor can create a "Senior receptionist" role with a 15 %
  discount limit and void permission in under 3 minutes, in Arabic, without help.
- **SC-006**: 100 % of the sensitive actions in FR-031 produce an audit entry. The audit screen finds any entry
  from the last 90 days within 5 seconds using its filters.
- **SC-007**: After the slice ships, no existing member in an existing clinic gains or loses an ability they had
  before (checked against a before and after list of every member's abilities).
- **SC-008**: Every story demonstrates fully in both Arabic and English, with no untranslated text.

## Assumptions

- **Built on what exists.** The slice extends what earlier slices built rather than duplicating it:
  - the permission catalogue and the two fixed roles of slice 002;
  - the staff screen and PIN unlock;
  - the money-only role settings, the server's money flagging and the "To review" screen of slice 005;
  - the cash rules of slice 006;
  - "Needs attention".
- **Default approvers**: Owner and Branch manager have "Can approve requests". Branch manager has a 20 % discount
  limit, Receptionist 5 % and Accountant 0 %. The owner can change all of these.
- **Default audit visibility**: only the Owner sees the audit log by default. The owner can grant it to Branch
  manager or Accountant.
- **Default days back**: 0 for Receptionist (today only), 7 for Accountant and Branch manager, unlimited for
  Owner.
- **Days back** applies to changes to visits, invoices, payments, appointments and cash entries dated before the
  limit. Viewing is never limited by it.
- **Request expiry**: at the end of the working day (cash day close or date change), as the simplest rule
  reception will understand.
- **Same-PC PIN approval** relies on the approver having signed in on that PC before. That is the same condition
  PIN unlock already has.
- **Alerts** are a list over synced data plus a Windows notification. There is no live push connection in Phase
  1, as the Master Plan states.
- **Out of scope**:
  - the Marketing permission group (Phase 2);
  - per-service or per-doctor limits;
  - time-of-day restrictions;
  - approval chains with more than one approver;
  - exporting the audit log;
  - approvals by email or text message.
- **Insurance and Doctors payouts** permissions appear in the editor now so roles are complete. Their screens
  arrive in later slices, and until then the switches have no visible effect, which the editor notes.
