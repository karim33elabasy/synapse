# Feature Specification: Sign-in, Clinic, Device and Sync

**Feature Branch**: `main` (spec directory `002-signin-clinic-sync`)

**Created**: 2026-11-11

**Status**: Draft

**Input**: User description: "Slice 002 — Sign-in, clinic, device and sync (Release 1A). Supabase project, organizations, branches, members, device registration, per-member session with PIN unlock, RLS, sync rules, connector, 'Needs attention' list. Done when two PCs edit different patients offline, reconnect, and both show both; two clinics cannot see each other."

**Governing documents**: `.specify/memory/constitution.md` v1.2.0 (Principles II, IV, V, VI, VII, XIII) · `docs/Master Plan.md` (§4 offline and sync rules, signing in and shared PCs; §5 tenancy; §6.1, §6.3; §12 row 002) · `docs/SYNAPSE — سجل القرارات والمتطلبات.md` (§5.6, §8.1, §8.2 weak point 1) · `docs/ARCHITECTURE.md` (§6 redirects, §10 sync and identity) · `docs/DESIGN_SYSTEM.md` (§5.2 top bar and sync status) · `docs/SUPABASE.md` (§4 conventions, §7, §8 slice 002 plan) · `specs/001-app-shell-patients/` (what this slice builds on)

## What matters most in this slice

1. **Nothing is lost.** Every change made offline on any PC reaches every other PC of the clinic, or
   shows in "Needs attention". None is ever dropped without a word.
2. **Each person is the one who acted.** On a shared PC, every change is recorded as the staff
   member who made it, and the clinic's server confirms who did it without trusting the PC.
3. **Clinics are sealed from each other.** No clinic can ever see another clinic's patients.
4. **Unlocking is quick.** After the first sign-in, a staff member is working within seconds by
   typing a short PIN, with or without the internet.
5. **Slice 001 keeps working exactly as it does now**, now with real people, a real clinic and
   more than one PC.

## Clarifications

### Session 2026-11-11

- Q: When a staff member signs in on a PC for the first time, what do they type along with their password? → A: A sign-in name plus a password. The clinic owner creates staff accounts in the app, resets their passwords, locks (disables) accounts and controls their roles.
- Q: Should the owner create and edit roles and their permissions in this slice, or only give each person one of the two fixed roles? → A: Only assign one of the two fixed roles (Owner, Receptionist); the role editor stays in slice 007.
- Q: Should a staff member's PIN be one PIN kept by the clinic and shared to every PC, or set separately on each PC? → A: One PIN per person, kept by the clinic and copied (in protected form) to every PC where they sign in.
- Q: When two PCs changed the same patient detail offline, which change wins? → A: The change made last, by the PC's time; a change stamped later than the server's time when it arrives counts as made at its arrival time.
- Q: How long should a reception PC sit untouched before it locks itself? → A: The Owner chooses per clinic, 1 to 30 minutes, default 5, in this slice.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Set up a reception PC for the clinic (Priority: P1)

We (the SYNAPSE team) have created the clinic, its branch and its staff accounts. On a new
reception PC the clinic owner opens SYNAPSE for the first time with the internet on. The app asks
them to sign in. Because this PC belongs to no clinic yet, after signing in the owner is asked
which branch this PC sits in and what to call it ("Reception 1"). The PC is registered, gets its
own device code, and from then on the app opens straight to the lock screen.

**Why this priority**: Nothing else in the slice can happen on a PC that does not belong to a
clinic. It is also what fixes the branch and device code used in every patient number from now on.

**Independent Test**: On a PC with SYNAPSE installed and the internet on, sign in as the owner,
register the PC to a branch with a name, close and reopen the app, and confirm it shows the
clinic, branch and PC name and goes to the lock screen. Repeat on a second PC and confirm the two
PCs have different device codes.

**Acceptance Scenarios**:

1. **Given** a PC that has never been registered, **When** SYNAPSE opens, **Then** it shows a
   sign-in screen with the clinic-facing product name, a short line saying the internet is needed
   only this first time, and nothing from the patients area.
2. **Given** the sign-in screen and no internet, **When** the owner tries to sign in, **Then** they
   are told in plain words that the first sign-in on a PC needs the internet, and nothing else
   happens.
3. **Given** the owner signed in on an unregistered PC, **When** the app continues, **Then** it
   asks which branch this PC is in (listing the clinic's branches) and a name for the PC, with a
   hint explaining what the name is for.
4. **Given** the owner chose a branch and a name, **When** they confirm, **Then** the PC is
   registered, receives a device code that no other PC in that branch has, and the app continues
   to choosing a PIN (User Story 2).
5. **Given** a receptionist (not an owner) signs in on an unregistered PC, **When** the app
   continues, **Then** they are told plainly that the clinic owner must set up this PC first, and
   the PC stays unregistered.
6. **Given** patients were registered on this PC before slice 002 (test data with the temporary
   identity), **When** the PC is registered, **Then** the owner is told once, in plain words, that
   that practice data will be removed, is asked to confirm, and after confirming the patient list
   shows only the clinic's real patients.
7. **Given** a registered PC, **When** the app is reopened, **Then** the top bar shows the clinic
   and branch, and the PC name and code are visible in a "This PC" information panel.

---

### User Story 2 - Sign in once, then unlock with a PIN (Priority: P1)

A receptionist signs in on the reception PC the first time with the internet on, and chooses a
short personal PIN. From then on, each time the app opens or locks, they pick their name and type
the PIN, with or without the internet. If they walk away, the PC locks by itself. Five wrong PINs
in a row mean they must sign in fully again.

**Why this priority**: This is how every change gets a real person's name on a shared PC, while
keeping the daily start as fast as typing four digits. It is the identity every later slice
(money, approvals, reports) depends on.

**Independent Test**: With the internet on, sign in as a receptionist on a registered PC and set a
PIN. Turn the internet off. Lock, unlock with the PIN, leave the PC idle until it locks, unlock
again, then type a wrong PIN five times and confirm a full sign-in is required.

**Acceptance Scenarios**:

1. **Given** a registered PC and a staff member who has not signed in on it, **When** they choose
   "Sign in" on the lock screen and enter their sign-in details with the internet on, **Then** they
   are signed in on this PC and asked to choose a PIN if they do not have one yet.
2. **Given** choosing a PIN, **When** they type 4 to 6 digits and the same digits again to
   confirm, **Then** the PIN is set; **When** the two do not match or it is too short, too long or
   trivially simple (such as `0000` or `1234`), **Then** they are told plainly and nothing is set.
3. **Given** a staff member already signed in on this PC, **When** the lock screen shows, **Then**
   they find their name among the people signed in on this PC and unlock by typing their PIN, with
   or without the internet.
4. **Given** the app is unlocked, **When** they choose "Lock" or press Ctrl+L, **Then** the screen
   locks at once; **When** they unlock again, **Then** they return to exactly where they were.
5. **Given** nobody touches the PC for the clinic's idle time (5 minutes unless the owner changed
   it), **When** that time passes, **Then** the app
   locks by itself, keeping the open screen and any typed text for the same person.
6. **Given** a wrong PIN, **When** it is typed, **Then** they are told it is wrong and how many
   tries are left; **When** it is wrong five times in a row, **Then** their PIN stops working on
   this PC until they sign in fully again (which needs the internet).
7. **Given** a staff member has a PIN, **When** they sign in on a second PC of the clinic, **Then**
   the same PIN works there; they are not asked to choose a new one.
8. **Given** the PIN screen, **When** it is used with the keyboard only, **Then** digits, Enter,
   Backspace and Esc all work and focus starts in the PIN field.

---

### User Story 3 - Several staff share one PC (Priority: P1)

Two receptionists work shifts on the same PC. When one leaves, the other chooses "Switch user",
picks their own name and types their PIN. Each patient they register or change from then on is
recorded under their own name, and when the PC goes online the clinic's server records the change
as theirs.

**Why this priority**: Reception PCs in both pilot clinics are shared. Without this, the history of
who did what is meaningless, and every later money rule (limits, approvals, the owner's "To
review") cannot work.

**Independent Test**: On one PC, receptionist A registers a patient, switches to receptionist B,
B corrects that patient's name; with the internet on, open the patient's history on a second PC
and confirm the registration shows A and the correction shows B.

**Acceptance Scenarios**:

1. **Given** someone is unlocked, **When** "Switch user" is chosen from the top bar, **Then** the
   lock screen opens listing the people signed in on this PC, and the next person unlocks with
   their own PIN.
2. **Given** the switch happens while a form has typed content, **When** "Switch user" is chosen,
   **Then** the first person is asked once whether to discard what they typed; nothing they typed
   is ever saved under the next person's name.
3. **Given** a staff member is unlocked, **When** they look at the top bar, **Then** it shows their
   name, so they always know who the system thinks is working.
4. **Given** changes made by two different people on the same PC while offline, **When** the PC
   goes online, **Then** each change reaches the server recorded as the person who made it, and the
   server confirms that person itself rather than trusting the PC's word.
5. **Given** a change waiting to be sent by a person whose session on this PC has ended (for
   example they were signed out on the server), **When** the PC goes online, **Then** that change is
   kept, shown in "Needs attention" (User Story 6), and does not stop other people's changes from
   being sent.
6. **Given** a staff member wants to stop using this PC, **When** they choose "Sign out of this PC"
   and all their changes have been sent, **Then** they are removed from this PC's list of people;
   **When** some of their changes are still waiting, **Then** they are told how many are waiting
   and that they can sign out once the PC has been online.

---

### User Story 4 - Two PCs work offline and agree afterwards (Priority: P1)

The clinic has two reception PCs. The internet goes down for the afternoon. Each PC keeps
registering and correcting patients. When the internet returns, without anyone doing anything,
each PC shows the patients the other one registered and the corrections it made, with their own
patient numbers, and nothing is duplicated or lost.

**Why this priority**: This is the slice's done-when and the promise the whole product rests on:
"work never stops when the internet does".

**Independent Test**: With two registered PCs online, register one patient on each. Disconnect
both. On PC 1 register two patients and correct the phone of an existing patient; on PC 2
register two patients and correct the area of the same existing patient. Reconnect both and
confirm that each shows all six patients and that the shared patient has both corrections.

**Acceptance Scenarios**:

1. **Given** two PCs of the same clinic online, **When** a patient is registered on one, **Then**
   it appears on the other by itself within seconds, without refreshing, with the same patient
   number.
2. **Given** both PCs offline, **When** each registers patients, **Then** every patient gets a
   patient number that includes its PC's device code, so no two patients ever share a number.
3. **Given** both PCs come back online, **When** sync finishes, **Then** both show every patient
   from both PCs, each exactly once.
4. **Given** the two PCs changed different details of the same patient while offline, **When**
   both reconnect, **Then** the patient keeps both changes.
5. **Given** the two PCs changed the same detail of the same patient while offline, **When** both
   reconnect, **Then** the change made last is kept on both PCs, whichever PC reconnects first,
   and the other value stays visible in the patient's history with who made it and when.
6. **Given** a PC was offline for several days, **When** it reconnects, **Then** it sends
   everything it recorded in that time and receives everything the other PCs recorded, with no
   action from the receptionist.
7. **Given** the app is closed or the PC loses power while changes are waiting to be sent,
   **When** the app is reopened and the PC is online, **Then** the waiting changes are sent; none
   is lost or sent twice.
8. **Given** two people on different PCs register the same new patient while offline, **When**
   both reconnect, **Then** both records exist and both PCs show them as people sharing the same
   phone number; nothing is merged or deleted automatically.

---

### User Story 5 - Know whether the work has reached the clinic (Priority: P2)

The receptionist glances at the top bar and sees one plain word with a coloured dot: "Up to date",
"Working offline", "3 changes waiting" or "Needs attention". Clicking it opens a short panel that
says when the PC last talked to the clinic and what is waiting.

**Why this priority**: People trust offline work only when they can see that it caught up.
Without this, staff call us every time the internet blinks.

**Independent Test**: Watch the status while online and idle, after unplugging the network, after
registering three patients offline, after reconnecting, and with a refused change in place.

**Acceptance Scenarios**:

1. **Given** the PC is online and nothing is waiting, **When** the top bar is shown, **Then** the
   status says "Up to date".
2. **Given** the PC has no connection, **When** the top bar is shown, **Then** the status says
   "Working offline" in a calm tone, never as an error, and every screen keeps working.
3. **Given** changes are waiting to be sent, **When** the top bar is shown, **Then** the status
   shows how many are waiting, and the number goes down as they are sent.
4. **Given** at least one item in "Needs attention", **When** the top bar is shown, **Then** the
   status says "Needs attention", takes priority over the other states, and opens that list when
   clicked.
5. **Given** the status is clicked, **When** the panel opens, **Then** it shows the last time this
   PC was in touch with the clinic, the number of waiting changes, and a link to "Needs attention".
6. **Given** the status changes, **When** it does, **Then** the meaning is carried by the word as
   well as by the colour, in both languages.

---

### User Story 6 - Changes the clinic could not accept (Priority: P2)

Occasionally the clinic's server cannot accept a change, for example because the person who made
it no longer has an active account. The change is not thrown away. It appears in a "Needs
attention" list with a plain sentence saying what happened, whose change it was, and what can be
done.

**Why this priority**: The constitution forbids silently dropping data. This list is where every
refused change goes, in this slice and in every later one.

**Independent Test**: Make a patient change on a PC as a receptionist while offline, disable that
receptionist's account on the server, reconnect, and confirm the change appears in "Needs
attention" with an explanation and choices, while other people's changes from the same PC arrive
normally.

**Acceptance Scenarios**:

1. **Given** the server refused a change, **When** the PC receives the answer, **Then** an item
   appears in "Needs attention" describing, in plain words, what the change was (for example "New
   patient: patient number MN-A-000123"), who made it, when, and why it was not accepted.
2. **Given** an item in the list, **When** it is opened, **Then** it shows the choices available
   for its kind of problem, at least "Try again" and, for the owner, "Discard this change" with a
   required reason.
3. **Given** the owner discards a change with a reason, **When** they confirm, **Then** the item is
   marked resolved with who, when and why, and the history keeps a record that it was discarded.
4. **Given** "Try again" succeeds, **When** the change is accepted, **Then** the item leaves the
   list by itself.
5. **Given** the list has no items, **When** it is opened, **Then** it shows a calm empty state
   saying everything has reached the clinic.
6. **Given** the list on one PC, **When** it is viewed, **Then** it shows the problems of that PC's
   changes; patient names inside it are visible only to people unlocked on the PC, never in logs.

---

### User Story 7 - Two clinics never see each other (Priority: P1)

SYNAPSE serves many clinics from one system. A PC registered to one clinic only ever receives,
shows and searches that clinic's patients. Even someone who changed the app could not read or
change another clinic's data.

**Why this priority**: It is the slice's second done-when, the data is medical, and a single leak
would end the product's credibility.

**Independent Test**: With two test clinics each holding patients, sign in on one PC as clinic A
and on another as clinic B; search both for the other's patient names and numbers; run the
automated isolation checks against the server.

**Acceptance Scenarios**:

1. **Given** clinics A and B each have patients, **When** a PC registered to clinic A syncs,
   **Then** it holds and shows only clinic A's patients and history.
2. **Given** a PC of clinic A, **When** someone searches for a name or number that exists only in
   clinic B, **Then** nothing is found.
3. **Given** a staff member of clinic A, **When** a request is made to the server for clinic B's
   rows with their session, by any route, **Then** nothing is returned and nothing can be written.
4. **Given** a staff member of clinic A, **When** a change is sent that claims to belong to clinic B
   or to another person, **Then** the server refuses it.
5. **Given** any change to the server's rules, **When** the automated checks run, **Then** a check
   fails if one clinic can read or write another's rows.

---

### User Story 8 - The owner manages the clinic's staff accounts (Priority: P2)

A new receptionist starts on Sunday. The owner opens "Staff" in Settings, adds the person with a
display name, a sign-in name and a first password, and picks their role. When a receptionist
forgets their password, the owner resets it. When someone leaves, the owner disables their
account with a reason, and it stops working on every PC.

**Why this priority**: Staff join, forget passwords and leave every month. If each change needs a
call to us, the pilot clinics depend on us for something they should control themselves.

**Independent Test**: With the internet on, sign in as the owner, create a receptionist, sign in
as them on a second PC, have the owner reset their password and confirm they must choose a new one,
then disable the account and confirm the receptionist can no longer unlock either PC once it is
online.

**Acceptance Scenarios**:

1. **Given** the owner is unlocked and online, **When** they open "Staff", **Then** they see every
   staff member of the clinic with name, sign-in name, role and whether the account is active.
2. **Given** the "Add staff member" form, **When** the owner enters a display name, a sign-in name
   that nobody uses, a first password and a role, and saves, **Then** the account exists and the
   person can sign in on any registered PC of the clinic.
3. **Given** a sign-in name that is already taken, **When** the owner tries to save, **Then** they
   are told plainly and nothing is created.
4. **Given** a member who forgot their password, **When** the owner resets it to a temporary
   password, **Then** the member must choose a new password at their next sign-in and their old PIN
   no longer unlocks any PC until they do.
5. **Given** a member who has left, **When** the owner disables the account with a reason, **Then**
   the member cannot sign in anywhere, and each PC removes them from its lock screen the next time
   it is online; their past work stays in the history under their name.
6. **Given** a disabled account, **When** the owner enables it again, **Then** the member can sign
   in again.
7. **Given** the owner is the clinic's only active Owner, **When** they try to disable themselves or
   change their own role, **Then** they are told this would leave the clinic without an owner and
   nothing changes.
8. **Given** the PC is offline, **When** the owner opens "Staff", **Then** the list shows the last
   known staff and explains that changes need the internet; nothing can be changed.
9. **Given** a receptionist is unlocked, **When** they look for "Staff", **Then** it is not shown.
10. **Given** the owner is online, **When** they set "Lock this PC after" to a number of minutes
    between 1 and 30 and save, **Then** every PC of the clinic uses that idle time once it is next
    online; a value outside that range is refused with a plain message.

---

### Edge Cases

- **First sign-in with a weak or no connection**: the sign-in waits a limited time, then says
  plainly that the connection is too weak and keeps what was typed; no half-registered PC is left.
- **The PC clock is wrong** (days ahead or behind): patients still sync. A clock running ahead
  cannot win conflicts, because such changes count as made at arrival time; a clock running behind
  can lose a conflict it should have won, and the losing value stays in the history. The PC
  remembers the latest server time it has seen, for later
  slices that refuse to open a cash day on a clock that went backwards.
- **A staff member forgets their PIN**: they choose "Forgot PIN?", which explains that a full
  sign-in (with the internet) lets them choose a new PIN.
- **A staff member's account is disabled while their PC is offline**: their PIN still unlocks the
  PC until it next goes online; at that point their session ends, their unsent changes go to
  "Needs attention", and their name is removed from the PC's lock screen.
- **The same person signed in on two PCs at once**: allowed; each PC sends their changes under
  their own session.
- **A device code is used by a PC that was reinstalled**: reinstalling and registering again gives
  the PC a new device code; old patient numbers from the former code never repeat.
- **Very long offline period**: a PC offline for 14 days keeps working and keeps every change; its
  waiting count may be large and is shown honestly.
- **Many patients arriving at once** (first sync of a clinic with thousands of patients): the PC
  stays usable during the download; the patient list shows "updating" and never freezes.
- **The local data was cleared by mistake** (or a new PC): signing in and syncing restores every
  patient of the clinic that had reached the server.
- **Waiting changes when the data key is lost**: the locked-storage screen from slice 001 still
  applies; the app never makes a new empty database over unsent work.
- **Idle lock while the "Needs attention" discard dialog is open**: the reason typed is kept for
  the same person after unlocking.
- **PIN changed while one of the member's PCs is offline**: that PC keeps accepting the old PIN
  until it is next online, then accepts only the new one.
- **Sign-in details typed in Arabic keyboard layout**: the sign-in field warns that the keyboard
  language may be wrong instead of failing silently.

## Requirements *(mandatory)*

### Functional Requirements

**Clinic, branches and PCs**

- **FR-001**: The system MUST hold each clinic as one organization with one or more branches, its
  staff members, and its registered PCs, all kept on the clinic's server.
- **FR-002**: An unregistered PC MUST show only the sign-in screen. After an Owner signs in, the PC
  MUST be registered to one branch with a name, and MUST receive a device code that is unique
  within that branch and never reused.
- **FR-003**: Only a member with the Owner role (or a SYNAPSE platform admin) MAY register a PC; any
  other member MUST be told plainly that the owner must set up the PC first.
- **FR-004**: Patient numbers made after registration MUST use the PC's real branch code and device
  code. Practice data made before registration (slice 001 temporary identity) MUST be removed at
  registration after the owner confirms, and MUST never reach the server.
- **FR-005**: The app MUST show the clinic and branch in the top bar and the PC's name and code in a
  "This PC" information panel.

**Signing in and the PIN**

- **FR-006**: A member MUST sign in with a sign-in name and a password. A sign-in name MUST be
  unique across SYNAPSE, short, made of Latin letters, digits, dots or hyphens, and not depend on
  upper or lower case. No email address or phone number is needed to sign in.
- **FR-007**: A member MUST sign in online once on each PC they use. Their session MUST be kept in
  the operating system's secure store so that it survives restarts and offline days.
- **FR-008**: A member without a PIN MUST choose one at their first sign-in: 4 to 6 digits, typed
  twice, refusing trivially simple PINs. The PIN belongs to the person: it is kept by the clinic in
  a protected form that is deliberately slow to check and copied to the clinic's PCs, and it is
  offered for unlock only on the PCs where that member has signed in.
- **FR-008a**: A member MUST be able to change their own PIN while online; the new PIN MUST replace
  the old one on every PC where they are signed in the next time each PC is online. A password reset
  by the Owner (FR-036a) MUST clear the PIN, so the member chooses a new one at their next sign-in.
- **FR-008b**: The wrong-PIN count (FR-010) is kept per member on each PC.
- **FR-009**: A member signed in on this PC MUST be able to unlock it by choosing their name and
  typing their PIN, with or without the internet.
- **FR-010**: Five wrong PINs in a row MUST disable PIN unlock for that member on that PC until
  they sign in fully again. Each wrong attempt MUST say how many tries are left.
- **FR-011**: The app MUST lock on "Lock" (Ctrl+L), and by itself after the clinic's idle time
  without use; unlocking as the same member MUST return to the same screen with typed content kept.
- **FR-011a**: The Owner MUST be able to set the clinic's idle time, in whole minutes from 1 to 30,
  default 5. The setting needs the internet to change, applies to every PC of the clinic the next
  time each is online, and each PC keeps using the last value it received while offline. The change
  is recorded in the history with who and when.
- **FR-012**: "Switch user" MUST be one action from the top bar. Content typed by one member MUST
  never be saved under another member's name.
- **FR-013**: The top bar MUST always show the name of the member who is unlocked.
- **FR-014**: A member MUST be able to sign out of this PC, which removes them from its lock screen;
  it MUST be refused, with the number of waiting changes, while any of their changes are unsent.
- **FR-015**: Sign-in details, PINs and sessions MUST never appear in logs, error reports or on
  screen after entry. PINs MUST be stored only in a form that cannot be turned back into the PIN.

**Who did it**

- **FR-016**: Every change MUST be stamped with the unlocked member, the PC and the time on the PC.
- **FR-017**: Each change MUST be sent to the server under the session of the member who made it,
  and the server MUST take the actor from that session, refusing a change whose stated author is
  not the sender.
- **FR-018**: Every row MUST also store the time it reached the server.
- **FR-019**: The PC MUST remember the latest server time it has seen.

**Sync between PCs**

- **FR-020**: All work in slices 001 and 002 MUST keep working with no internet, reading and
  writing only the data on the PC, with no waiting indicator.
- **FR-021**: Patients and their history MUST be sent to the clinic's server whenever the PC is
  online, without any action from the user, and MUST appear on every other PC of the clinic by
  themselves, in every list and search, without refreshing.
- **FR-022**: Sending a change twice (after a crash, a retry or a lost answer) MUST have no
  additional effect.
- **FR-023**: When two PCs changed different details of the same patient, both changes MUST be
  kept. When they changed the same detail, the change made last MUST win on every PC, judged by
  the time on the PC that made it; a change whose PC time is later than the server's time when it
  arrives MUST count as made at its arrival time. The losing value MUST remain in the patient's
  history with its author and time. A change that arrives late but was made earlier than the
  current value MUST NOT replace it.
- **FR-024**: Patients MUST never be deleted by sync; a removal is only ever a mark (and none is
  offered in this slice).
- **FR-025**: One member's change that cannot be sent MUST NOT prevent other members' changes from
  being sent.
- **FR-026**: A PC MUST receive only its own clinic's data.

**Sync status and "Needs attention"**

- **FR-027**: The top bar MUST show one sync status as a word and a dot: "Up to date", "Working
  offline", "N changes waiting", or "Needs attention" (which takes priority).
- **FR-028**: Clicking the status MUST open a panel with the last time the PC was in touch with the
  clinic, the number of waiting changes, and a way to "Needs attention".
- **FR-029**: A change the server refuses MUST become an item in "Needs attention" with a plain
  description, who made it, when, why it was refused and the choices available. It MUST NOT be
  dropped.
- **FR-030**: Each item MUST offer "Try again"; an Owner MUST also be able to discard it with a
  required reason, which is recorded with who and when.
- **FR-031**: An item MUST leave the list by itself when its change is accepted.

**Clinics are sealed**

- **FR-032**: The server MUST refuse every read and write of a clinic's rows by anyone who is not an
  active member of that clinic, whatever the request.
- **FR-033**: An automated check MUST prove, for every table that reaches PCs, that one clinic
  cannot read or write another clinic's rows, and MUST run with every change to the server's rules.
- **FR-034**: No secret that grants access beyond one member's own rights MAY be present in the app,
  its files or the repository.

**Roles in this slice**

- **FR-035**: Each clinic MUST start with two fixed roles, Owner and Receptionist, stored as data
  with their permissions. The Owner chooses one of these two for each member; roles and their
  permissions cannot be created or edited in this slice (that is slice 007). Only Owners may
  register PCs, manage staff accounts (FR-036), set the idle lock time (FR-011a) and discard "Needs attention" items; both roles can
  do everything from slice 001. The server MUST check the role again for each of these Owner-only
  actions.
- **FR-036**: An Owner MUST be able, inside the app, to create a staff account (display name,
  sign-in name, first password, role), reset a member's password, disable a member's account and
  enable it again, and change a member's role. Each of these actions needs the internet, MUST
  explain that plainly when offline, and MUST write a history record with who, when and, for
  disabling, a required reason.
- **FR-036a**: A reset password MUST be temporary: the member MUST choose a new password at their
  next sign-in. A reset also MUST end the member's PIN unlock on every PC until they sign in again.
- **FR-036b**: Disabling an account MUST stop that member from signing in anywhere and MUST end
  their PIN unlock on each PC the next time that PC is online. The last active Owner of a clinic
  MUST NOT be disabled or moved to another role.
- **FR-036c**: The clinic itself, its branches and its first Owner account are created by us (the
  SYNAPSE team) with a written procedure; there is no clinic sign-up in the app.

**Language, design and keyboard**

- **FR-037**: Every new screen (sign-in, PC registration, choose PIN, lock and unlock, switch user,
  sync panel, "Needs attention", "This PC", "Staff" and the idle-lock setting) MUST be in Arabic and English, mirrored correctly, in
  light and dark, built only from the shared design building blocks, and MUST pass the screen
  checklist in `docs/DESIGN_SYSTEM.md` §13.
- **FR-038**: Every action in this slice MUST be possible with the keyboard alone, with shortcuts
  shown beside the actions (Ctrl+L Lock).
- **FR-039**: Every new message, including every reason in "Needs attention", MUST use words from
  the approved glossary, added to `docs/glossary.md` in this slice.

### Key Entities *(include if feature involves data)*

- **Clinic (organization)**: the customer. Has a name, language, time zone, currency and settings
  (in this slice: the idle lock time). Every other record belongs to exactly one clinic.
- **Branch**: a physical location of a clinic with a short code used in patient numbers. Patients
  are shared across a clinic's branches and remember the branch that first registered them.
- **Staff member**: a person who signs in, belongs to one clinic, has one role, a display name, a
  PIN (kept only in unreadable form) and an active or disabled state.
- **Role**: a named set of permissions stored as data. In this slice only Owner and Receptionist
  exist; the Owner assigns them to members but cannot edit them.
- **PC (device)**: a registered computer or tablet belonging to one branch, with a name, a device
  code unique in its branch, the last time it was seen and its app version.
- **Member on a PC**: the record that a staff member signed in on a PC, which allows PIN unlock
  there; it ends when they sign out of the PC or their account is disabled.
- **Saved session**: the proof of a member's sign-in kept in the PC's secure store, used to send
  their changes as them.
- **Needs-attention item (sync issue)**: a change the server refused, with what it was, who made it,
  why it was refused, its status (open or resolved) and who resolved it, when and why.
- **Patient and history (from slice 001)**: unchanged in meaning; now shared across all PCs of the
  clinic and stamped with real people and PCs.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Two PCs each register 10 patients and correct 5 existing ones while offline for at
  least one hour; after reconnecting, both show the same patients, each exactly once, with every
  correction, within 1 minute (10 of 10 test runs).
- **SC-002**: A patient registered on one online PC appears on another online PC of the clinic
  within 5 seconds on a normal clinic connection.
- **SC-003**: Zero changes are lost or duplicated in a test of 1,000 changes across two PCs that
  includes forced power-off, closing the app mid-send and cutting the network mid-send.
- **SC-004**: A staff member already signed in on a PC goes from the lock screen to working in under
  5 seconds, with or without the internet.
- **SC-005**: A first-time owner registers a new PC and a receptionist signs in and sets a PIN, with
  no help, in under 3 minutes in total.
- **SC-006**: 100% of changes uploaded in the test runs are recorded on the server under the person
  who made them, including after "Switch user"; 0% are accepted when the stated author differs from
  the sender.
- **SC-007**: The automated isolation checks find zero rows of one clinic readable or writable by
  another clinic's member, for every table that reaches PCs.
- **SC-008**: Every refused change in the test runs (100%) appears in "Needs attention"; none
  disappears.
- **SC-009**: Every slice 001 action still works with the network unplugged, and every slice 001
  speed target (search under 0.3 seconds over 20,000 patients, save under 0.1 seconds) still holds
  with sync running.
- **SC-010**: Every new screen appears fully in Arabic and English, in light and dark, with zero
  untranslated or cut-off text, and passes the design checklist.
- **SC-011**: The running cost of the slice's server side stays within the free plans of the chosen
  services.

## Assumptions

- **Release 1A rules apply**: two fixed roles only (Owner, Receptionist); the role editor, limits
  and approvals are slice 007. Licence states and the 14-day offline licence rule are slice 008;
  this slice does not lock anything for licence reasons.
- **Patients sync, nothing else new**: the only clinic data that moves between PCs in this slice is
  patients and their history, because they are the only data that exists. Later tables join sync
  in the slice that creates them.
- **The practice data is disposable**: as decided in slice 001, everything made before a PC is
  registered is test data and is removed at registration, not converted.
- **The idle lock time** is a clinic setting from this slice (FR-011a), default 5 minutes.
- **The PIN belongs to the person**, not to the PC, so one PIN works on every PC of the clinic
  where they signed in. Accepted trade-off: its protected copy sits on those PCs, so a person with
  full control of a PC and its unlocked data could try to guess it; the encrypted local data, the
  slow check and the five-try limit make this acceptable for the pilots.
- **Sign-up is closed**: nobody can create their own account. Staff accounts are created by the
  clinic's Owner in the app (FR-036); the clinic and its first Owner are created by us (FR-036c).
- **Forgotten passwords** are reset by the Owner; an Owner who forgets their own password asks us.
- **Managing staff needs the internet**: it is an occasional owner task, not daily reception work,
  so it is an allowed exception to offline-first (constitution Principle II).
- **A disabled account** stops working on each PC the next time that PC is online; until then its
  PIN still unlocks that PC (the accepted offline trade-off in Master Plan §4).
- **Families made by two PCs at once**: two people registering the same patient on two offline PCs
  produce two records sharing a phone number; merging them is slice 009.
- **Branch switching**: a PC belongs to one branch; there is no branch switcher in this slice, only
  the branch name in the top bar.
- **Device codes** are given by the server at registration, which is always online.
- **Accepted limit**: someone with full control of the Windows account on the PC could reach the
  saved sessions (Master Plan §4). The member-device signing key that would close this is in the
  backlog.
- **Backend steps**: creating the projects and the dashboard settings are manual steps for Karim,
  listed in `docs/SUPABASE.md` §8, and that file is updated in the same commit as every server
  change.
- **Platforms**: the reception PC runs Windows 10 or 11; the same flows work on macOS during
  development and on a tablet.
