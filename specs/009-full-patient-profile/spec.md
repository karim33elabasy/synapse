# Feature Specification: Full Patient Profile

**Feature Branch**: `009-full-patient-profile`

**Created**: 2026-11-17

**Status**: Draft

**Input**: User description: "Let's start spec 009 depending on our docs folder and our plan".
This is the next slice in the Master Plan's build order, **009 Full patient profile** (Release 1A+):
"Alerts strip, family links, guardian, payer, timeline, flags, consent, merge. Done when: a shared phone number links
a family; two records merge with a preview."

Sources:
- Master Plan §7.3 Patients.
- Master Plan §6.3 People (the `contacts` and `contact_channels` notes).
- Master Plan §6 rules: "phone is not a unique key", "money rows are insert-only", "consent follows the phone number".
- Master Plan §9 cases: duplicate patients and merged contacts.
- Decision log §5.1, patient file: guardian and family, medical alerts, notes and tags, consent per channel.

## Why this slice

Slice 001 gave the clinic a fast way to register and find a patient, plus a basic profile. Several gaps remain at the
front desk:

- **Medical risks are invisible.** A patient allergic to penicillin looks like everyone else in the queue, at
  check-in and on the visit slip.
- **Families are half-linked.** The "same family?" question links patients who share a phone, but staff cannot see
  how they are related or who the child's guardian is. They also cannot link a family member who has a different
  number.
- **History is scattered.** Appointments, visits, diagnoses and payments live on different screens. The profile does
  not show them as one story with the branch where each happened.
- **No place to note things.** There is nowhere to record that a patient is VIP, often late, covered by a company, or
  has said "don't message me".
- **Duplicates stay duplicates.** The same person registered twice, for example under two numbers or by two PCs
  offline, has a split history and a split balance. There is no safe way to join them.

This slice completes the patient file so reception can see who the person is, who they come with, what to be careful
about, and everything that happened to them. It does this without making registration any slower.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A shared phone number links a family (Priority: P1) 🎯 MVP

A mother books for her two children using her own number. When reception registers the second child with the same
number, the app asks "Same person, or a family member?" and reception picks "Family member". The three patients are
now one family:

- Each profile shows a **Family** panel listing the other members with their relation (mother, son, daughter,
  husband, and so on) and their patient numbers.
- From the panel, reception can open a member's file or book for them in one tap.
- Reception can also link a member who has a different phone, for example the father, by searching for his file and
  choosing "Add to family". Reception can remove a member from the family with a short reason.
- For a child, the profile has a **Guardian** field. Reception picks a family member, or types a name, relation and
  phone when the guardian is not a patient. A child is anyone younger than 18; until a guardian is recorded, the
  child's profile gently asks for one.
- The Family panel shows what the whole family owes in total, so the mother can settle everything in one visit.

**Why this priority**: Shared numbers are the everyday case in Egyptian clinics, and it is the slice's acceptance test.
Families that are linked are what makes booking for children, guardians and family balances work.

**Independent Test**:
1. Register a patient with a phone number, then a second patient with the same number and choose "Family member".
2. Both profiles list each other in the Family panel.
3. Link a third patient with a different number through "Add to family". All three show in each panel.
4. Unlink one. Their panel is empty, and the others no longer list them.

**Acceptance Scenarios**:

1. **Given** patient A exists with phone P, **When** reception registers patient B with phone P and chooses "Family
   member", **Then** A and B belong to the same family. Each profile lists the other, and the change is logged.
2. **Given** A and B are a family and C has a different phone, **When** reception adds C to the family from A's
   profile, **Then** A, B and C all list one another.
3. **Given** C belongs to family 1 and reception adds C to family 2, **When** they confirm, **Then** the app warns that
   C will leave family 1, and C ends up in family 2 only.
4. **Given** a 7-year-old patient with no guardian, **When** their profile opens, **Then** the profile asks for a
   guardian. Choosing the mother from the Family panel records her as guardian, and the guardian's name and phone
   show on the child's profile and visit slip.
5. **Given** two PCs that are offline link the same patient into two different families, **When** both reconnect,
   **Then** the change made last wins, both PCs show the same result, and both changes are in the log.

---

### User Story 2 - Medical alerts are seen wherever the patient appears (Priority: P1)

The nurse tells reception that a patient is allergic to penicillin and is diabetic. Reception opens the patient's
profile and records:

- allergies;
- chronic conditions;
- current medicines;
- pregnancy, for women only, with the date it was recorded;
- any other alert.

From then on a **red alerts strip** shows the alerts in short words wherever the patient appears:

- the top of the profile;
- the queue row and the call-next view;
- the booking and check-in sheets;
- the visit slip, on screen and printed;
- the collect screen;
- search results.

Each place that has room shows the full words; a compact row shows a red marker that opens the full list when tapped.

**Why this priority**: This is a safety feature. A missed allergy can hurt a patient, which matters more than any
other part of the profile.

**Independent Test**: Add an allergy to a patient, then book and check them in. The red strip or marker appears in the
search result, booking sheet, queue row, visit slip and collect screen, in Arabic and English.

**Acceptance Scenarios**:

1. **Given** a patient with an allergy "Penicillin", **When** they are checked in, **Then** their queue row shows the
   red marker, and opening it shows "Allergy: Penicillin".
2. **Given** a staff member whose role cannot see medical alerts, **When** they open the patient, **Then** they see
   a red marker that says the patient has medical alerts, without the details.
3. **Given** a pregnancy alert recorded more than 10 months ago, **When** the profile opens, **Then** the app asks
   reception to confirm or remove it.
4. **Given** a patient with no alerts, **Then** no strip or marker shows anywhere. An empty strip is never shown.
5. **Given** an alert is edited on one PC while offline, **When** it syncs, **Then** every PC shows the new alert, and
   the change is in the log with who made it and when.

---

### User Story 3 - Two records of the same person merge with a preview (Priority: P1)

Reception notices that "Mohamed Ali" exists twice: once registered at the Nasr City branch with his old number, and
once at Maadi with his new one. A manager opens either file, chooses **Merge with another record**, and searches
for the other one. The app suggests likely duplicates: same name with a different phone, or same phone with a similar
name.

A **preview** shows the two records side by side:

- Every field where they differ is listed, with the older record's value selected by default. The manager can pick
  the other value field by field. For phones, the second number can be kept as the second phone.
- Counts are shown for what will be joined: appointments, visits, invoices, payments, diagnoses, alerts and family
  links. The combined balance owed or in credit is shown too.
- The preview names which patient number survives (the older record's) and which one will point to it.

The manager confirms with a reason. After that:

- One record shows the full joined history and balance.
- The other record's number still finds the patient. Opening it goes to the surviving record and says it was merged.
- Old receipts keep the name and number printed on them.
- The merge is logged with both numbers, the chosen values, the reason, who did it and when.

**Why this priority**: The plan's acceptance test. Without a merge, duplicates made by offline PCs, typos or a changed
phone split a patient's money and medical history.

**Independent Test**:
1. Create two records of one person, each with a visit and a payment.
2. Merge them, choosing the newer phone.
3. The preview's counts match what the surviving profile shows.
4. Searching the old patient number opens the surviving record.
5. The combined balance equals the sum of the two.

**Acceptance Scenarios**:

1. **Given** records X (older) and Y with different phones, **When** the manager merges them, choosing Y's phone,
   **Then** X survives with Y's phone as the main phone and X's phone as the second phone. All of Y's appointments,
   visits, invoices, payments and diagnoses appear under X.
2. **Given** a merge preview, **When** the manager cancels, **Then** nothing changes.
3. **Given** X and Y each have alerts, **When** they merge, **Then** the surviving record keeps every alert from both
   and never drops one silently.
4. **Given** Y was merged into X, **When** another PC that was offline later records a visit for Y, **Then** after
   sync the visit appears under X.
5. **Given** two PCs that are offline merge X and Y, one choosing each direction, **When** both sync, **Then** the
   older record survives on every PC and no history is lost.
6. **Given** a staff member without the merge permission, **Then** the merge action is not offered, and a merge sent
   by a modified app is refused by the server.
7. **Given** the licence is read-only (slice 008), **Then** merging is not offered.

---

### User Story 4 - One timeline of everything that happened (Priority: P2)

On the profile, reception opens the **Timeline** and sees, newest first, every:

- appointment, with its status;
- visit, with its doctor and services;
- diagnosis;
- invoice, payment, refund and deposit;
- profile change, family change, alert change and merge.

Each entry shows its date, its branch and who recorded it. Filters narrow the list by type (visits, money,
appointments, changes) and by branch. The profile header shows the branch where the patient was first registered.

**Why this priority**: It turns separate records into one story. It builds on screens that already exist, so it comes
after the safety and family stories.

**Independent Test**: For a patient with two visits at two branches, one cancelled appointment, a payment and a
refund, the timeline lists all of them in order, each with the right branch. The money filter shows only the payment
and the refund.

**Acceptance Scenarios**:

1. **Given** a patient with history at two branches, **Then** every entry shows its branch, and the branch filter
   narrows to one.
2. **Given** a patient with 500 entries, **Then** the timeline opens instantly and loads older entries as staff
   scroll.
3. **Given** a voided invoice, **Then** the timeline shows the invoice and its void, linked, never a silently missing
   row.

---

### User Story 5 - Complete profile: details, payer, flags and consent (Priority: P2)

Reception fills in the rest of the file when there is time:

- **Details**: national ID (optional), how they heard of us, and an emergency contact.
- **Payer**: the insurance company or employer that covers the patient, with the member number. If the company is not
  in the list, reception adds it by name.
- **Flags**: short tags shown as chips on the profile, in search results and in the queue. The clinic starts with VIP
  and "Often late", and managers can add their own. Flags are for staff only and never print on patient documents.
- **Consent**: for each channel (WhatsApp, SMS, calls, email), whether the patient agreed to messages, refused, or was
  never asked. Each record has the date and how it was given (at the desk, by form, or by the patient's own message).
  A refusal applies to the phone number, so every family member who shares that number is covered.
- **Notes**: free text, as today.

**Why this priority**: These details let later slices work: payers and coverage in slice 016, consent and messages in
slice 021. They do not block today's reception work.

**Independent Test**: Record a payer with a member number, add the VIP flag, and record "refused" for WhatsApp. The
payer shows on the profile and the visit slip, and the flag shows in search and the queue. A family member who shares
the phone shows WhatsApp as refused.

**Acceptance Scenarios**:

1. **Given** a patient whose payer is "Misr Insurance" with member number 12345, **Then** the profile and visit slip
   show both.
2. **Given** a payer that is turned off by a manager, **Then** patients keep it on their file, but it cannot be chosen
   for new patients.
3. **Given** patients A and B share phone P and A records "refused" for WhatsApp, **Then** B's profile also shows
   WhatsApp refused for P, and says it came from A's file.
4. **Given** consent was changed three times, **Then** the profile shows the current value and its full history with
   date, source and staff member.
5. **Given** a national ID that is already on another patient in the same clinic, **When** saving, **Then** the app
   warns and offers to open that patient or start a merge, but does not block the save.

---

### Edge Cases

- **Phone change across families:** a patient changes their main phone to a number used by another family. The app
  asks whether to join that family, keep the current family, or leave both. It never moves the patient silently.
- **Last member leaves a family:** if a family is left with one member, the family is dissolved and that member's
  panel shows no family.
- **Guardian becomes invalid:** if the guardian is unlinked or merged away, the child's guardian follows the merge, or
  the guardian field is cleared and the "add a guardian" prompt returns.
- **Child becomes an adult:** at 18 the guardian is kept on record but no longer requested or printed.
- **Merging into a merged record:** if Y was merged into X, and Y is later picked for another merge, the app works
  with X instead.
- **Merge chains:** if A is merged into B and B later into C, A's number still opens C.
- **Merging family members:** when two merged records belong to different families, the preview asks which family the
  survivor keeps.
- **Merging a guardian with their child:** merging a record into one of its own family members is allowed only after
  an explicit warning that the two look like different people.
- **Open items during a merge:** an open queue ticket, or a visit in progress, on either record blocks the merge until
  it is finished, so the queue never shows a ghost.
- **Balances across branches:** the joined balance includes invoices from every branch. Cash days are not touched,
  because no money row is changed.
- **Alerts in Arabic and English:** alerts are free text in the language typed. The labels (Allergy, Chronic, and so
  on) follow the screen language.
- **Long alert text:** the strip shortens long text with "…" and the full text is one tap away. Nothing is cut
  without a way to read it.
- **Deleted patient in a family:** a deleted member is hidden from the Family panel but kept in the log.

## Requirements *(mandatory)*

### Functional Requirements

**Family and guardian**

- **FR-001**: When a new or edited patient's phone matches existing patients and staff choose "Family member", the
  system MUST link them as one family. This keeps the slice 001 behaviour.
- **FR-002**: The profile MUST show a Family panel. It lists each member with a relation label, the patient number,
  the age, a red marker if they have medical alerts, and quick actions to open the file or book for that member.
- **FR-003**: Staff with permission to edit patients MUST be able to add any patient to a family regardless of phone,
  and remove a member with a reason. A patient belongs to at most one family.
- **FR-004**: Relation labels MUST come from a fixed list (mother, father, son, daughter, husband, wife, brother,
  sister, grandparent, grandchild, other), shown in the screen language. Each label is stored as relative to the
  family, so it reads correctly on every profile.
- **FR-005**: A patient younger than 18 MUST have a guardian field. The guardian is either a linked family member or a
  free name, relation and phone. The profile, booking sheet and visit slip show the guardian. A missing guardian
  produces a gentle prompt, never a block.
- **FR-006**: The Family panel MUST show the family's total owed and total credit. These amounts are worked out from
  each member's account and never stored.

**Medical alerts**

- **FR-010**: Staff MUST be able to record, edit and remove alerts in five kinds: allergy, chronic condition, current
  medicine, pregnancy (women only) and other. Each alert has free text. Each kind may hold several entries.
- **FR-011**: A patient with alerts MUST show a red alerts strip on the profile and the visit slip, on screen and
  printed. A compact red marker that opens the full list MUST show in search results, the queue and call-next, the
  booking and check-in sheets, the collect screen and the Family panel.
- **FR-012**: A new permission, "See medical alerts", MUST control whether a person sees alert details. Without it, a
  person sees only that alerts exist. Owner, doctor and receptionist roles get it by default.
- **FR-013**: A pregnancy alert older than 10 months MUST ask staff to confirm or remove it when the profile opens.

**Payer, details, flags and consent**

- **FR-020**: The profile MUST hold:
  - national ID (optional);
  - how they heard of us (walk-in, referral, ad, website, other);
  - an emergency contact name and phone;
  - a payer with a member number.
- **FR-021**: The clinic MUST have a simple payer list: name, kind (insurance or company), and on or off. Staff with
  patient-edit permission can add a payer by name from the profile, and managers can rename it or turn it off.
  Coverage, prices and claims are out of scope (slice 016).
- **FR-022**: The profile MUST hold flags chosen from a clinic list that starts with "VIP" and "Often late". Managers
  can add, rename or turn off flags. Flags show as chips on the profile, in search results and in the queue, and never
  on patient-facing printouts.
- **FR-023**: The profile MUST record consent per channel (WhatsApp, SMS, call, email). The value is unknown, agreed or
  refused, with the date, the source and the staff member. Consent applies to the phone number or address, so a
  refusal covers every patient sharing it. The full history of changes MUST be kept.
- **FR-024**: A national ID matching another patient in the clinic MUST produce a warning offering to open that
  patient or merge. It never blocks the save.

**Timeline**

- **FR-030**: The profile MUST show one timeline, newest first, of:
  - appointments;
  - visits with doctor and services;
  - diagnoses;
  - invoices, payments, refunds, voids and deposits;
  - profile, family, alert, consent and merge changes.
  Each entry shows its date, branch and staff member.
- **FR-031**: The timeline MUST filter by type group and by branch, MUST load older entries as staff scroll, and MUST
  work offline from the data on the PC.
- **FR-032**: The profile header MUST show the branch that first registered the patient.

**Merge**

- **FR-040**: Staff with a new "Merge patients" permission (owner and manager by default) MUST be able to start a
  merge from either record. Search MUST suggest likely duplicates: the same phone, the same national ID, or a similar
  name with an overlapping phone.
- **FR-041**: Before anything changes, the system MUST show a preview:
  - the two records side by side;
  - every differing field, with the older record's value chosen by default and the other selectable;
  - counts of the appointments, visits, invoices, payments, diagnoses, alerts and family links to be joined;
  - the combined balance;
  - which patient number survives.
  A reason MUST be entered to confirm.
- **FR-042**: The older record (earlier registration) MUST always survive, so that two offline PCs merging in
  opposite directions reach the same result. The values chosen in the preview are applied to the survivor.
- **FR-043**: After a merge, every appointment, visit, invoice, payment, diagnosis, event and attachment of the
  merged record MUST appear under the survivor. Money records MUST NOT be edited or deleted; their totals simply count
  toward the survivor. Printed documents keep their original name and number.
- **FR-044**: Alerts, flags and consent refusals from both records MUST all be kept on the survivor. If the two
  records disagree on consent for a channel, refused wins.
- **FR-045**: The merged record's patient number MUST still be found by search, and opening it MUST go to the
  survivor with a note that says it was merged. Records added later to the merged record, for example by a PC that
  was offline, MUST appear under the survivor.
- **FR-046**: A merge MUST be blocked while either record has an open queue ticket or an unfinished visit, with a
  plain message saying what to finish first.
- **FR-047**: The server MUST re-check the merge permission and refuse a merge from a person without it, keeping the
  data unchanged and showing the refusal in "Needs attention".
- **FR-048**: Undoing a merge is out of scope. The preview MUST say plainly that the merge cannot be undone.

**Across the slice**

- **FR-050**: Every change to family links, guardian, alerts, payer, flags, consent and merges MUST be written to the
  audit log with the staff member, the time and the device.
- **FR-051**: Everything in this slice MUST work offline and sync between PCs. Different fields changed on two PCs
  both survive; the same field changed on two PCs follows the existing "made last wins" rule.
- **FR-052**: While the licence is read-only (slice 008), every action in this slice that makes a change MUST be
  disabled, and viewing and printing MUST keep working.
- **FR-053**: Every new label, message and printout MUST exist in Arabic (Egypt, Saudi Arabia, generic) and English,
  and read correctly right-to-left.
- **FR-054**: Registration MUST stay as fast as today: name and phone only. Every new field is optional and filled
  in later.

### Key Entities

- **Patient**: the existing record, extended with:
  - national ID;
  - how they heard of us;
  - emergency contact;
  - guardian (a linked patient, or a name, relation and phone);
  - payer and member number;
  - flags;
  - a "merged into" pointer.
- **Family**: a group of patients. Each member has a relation label. A patient is in at most one family.
- **Medical alert**: a kind (allergy, chronic, medicine, pregnancy, other), its text, and when and by whom it was
  recorded.
- **Payer**: a clinic's insurance company or employer: name, kind, on or off. Slice 016 extends it with coverage and
  claims.
- **Flag**: a clinic-defined label (VIP, Often late, …), on or off.
- **Channel consent**: a channel and an address (phone or email), with a value (unknown, agreed, refused), date,
  source and staff member, and the history of its changes. It is shared by every patient using that address.
- **Merge record**: the surviving and merged patients, the chosen field values, the reason, the staff member, the
  time and the device.
- **Timeline entry**: a read-only view over existing appointments, visits, diagnoses, money rows and audited changes.
  Nothing new is stored for it.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Registering a second patient on a known phone and linking them as family takes under 20 seconds, the
  same budget as slice 001.
- **SC-002**: In a walk of the reception flow (search, book, check in, queue, slip, collect), a patient's medical
  alert is visible at every step, in both languages: 6 of 6 places.
- **SC-003**: A merge of two records, each with at least one visit, invoice and payment, completes from preview to
  confirmation in under 1 minute. Afterwards the survivor's combined balance equals the sum of the two records'
  balances before the merge, to the smallest money unit.
- **SC-004**: After a merge, 100% of the merged record's appointments, visits, invoices, payments and diagnoses are
  reachable from the survivor, and the old patient number opens the survivor.
- **SC-005**: Two PCs that merge the same pair in opposite directions while offline end with the same survivor and
  identical history after sync, in 100% of test runs.
- **SC-006**: The timeline of a patient with 500 entries opens in under 1 second on the pilot clinic's PC.
- **SC-007**: A WhatsApp refusal recorded on one patient shows on every patient sharing that phone after sync, with
  no exception.
- **SC-008**: A new receptionist can find a child's guardian and the family's total owed from the child's profile
  without help, in a moderated test.

## Assumptions

- **Building on earlier slices:**
  - slice 001: registration, phone matching, the family link and the basic profile;
  - slice 002: sync and field-level "made last wins";
  - slices 004–006: appointments, visits, invoices, payments and cash;
  - slice 007: roles, permissions and the audit log;
  - slice 008: the read-only licence.
  The existing history and diagnoses sections on the profile are folded into the timeline.
- **Merge direction:** the older record always survives. This matches the Master Plan ("merge keeps the older
  contact") and makes offline merges agree. The manager still picks which values the survivor keeps.
- **No money row is rewritten by a merge:** the merged record points to the survivor, and totals and history are read
  through that pointer. This keeps the "money rows are insert-only" rule.
- **Child age:** under 18 means a child for guardian purposes. This follows Egyptian and Saudi practice for patient
  consent.
- **Payer in this slice is a name list only:** coverage percent, own prices, patient and payer split, and claims come
  in slice 016.
- **Consent is recorded by hand here:** the QR-code and first-message capture, and any use of consent for sending,
  come in slice 021. Opt-out by phone follows the Master Plan rule that consent follows the phone number.
- **Flags are staff-only:** they are never printed for the patient. Tags made by marketing rules (slice 021) are a
  separate concept.
- **Attachments are counted and moved by a merge but not built here:** they come in slice 018.
- **Pregnancy re-check after 10 months** is a sensible default and can become a clinic setting later.
- **Unmerge** is out of scope. A wrong merge is fixed by hand and is visible in the audit log.

## Out of Scope

- Payer coverage, prices, patient and payer split, and claims (slice 016).
- Treatment plans and instalments on the profile (slice 017).
- Attachments upload and viewer (slice 018).
- Consent capture by QR code or WhatsApp message, tags and rules (slice 021).
- Patient export and erase under the data protection law (a later compliance slice).
- Undoing a merge.
