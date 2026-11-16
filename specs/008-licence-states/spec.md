# Feature Specification: Licence States

**Feature Branch**: `008-licence-states`

**Created**: 2026-11-16

**Status**: Draft

**Input**: User description: "Let's start on feature 008. manage the git branches and see the docs well and let's start in it".
This is the next slice in the Master Plan's build order, **008 Licence states** (Release 1A+):
"Trial, active, grace, expired, suspended; 14 days offline. Done when: an expired clinic can read, print and export
only."
It also covers what earlier work deferred to 008:
- The admin console plan (`specs/admin-console/plan.md`), under "Later": "The app acting on the licence (read-only
  when expired or suspended, the 14-day offline cache)".
- The decision log: "ولو انتهى السيستم يقفل الإضافة ويفضل يعرض البيانات" (when the licence ends, the system stops
  new entries but keeps showing the data).

## Why this slice

A platform admin can already record a clinic's licence: every new clinic starts on a 30-day trial, and each payment
adds a new period. Nothing acts on it yet:

- **The app ignores the licence.** A clinic whose period ended months ago works exactly like a paying one. A
  suspended clinic keeps booking patients.
- **Nobody is warned.** The owner learns the period ended only when we call them.
- **The server checks only half the rule.** It flags money taken after the end date, but it does not work out
  the 7-day grace on its own. It also does not treat a suspended clinic as ended, and it lets every other change
  through.

This slice makes the licence real without ever holding the clinic's data hostage:
- The owner sees where the licence stands and is reminded before and during grace.
- When the licence ends, every PC stops new entries but keeps showing, printing and exporting the data.
- A PC that cannot reach the server keeps working for 14 days.
- The server applies the same rule, so a modified app or a wrong PC clock gains nothing.

## Clarifications

### Session 2026-11-16

- Q: When a PC would become read-only while a cash day is open, may staff still finish? → A: Yes. The day in
  progress finishes normally, and read-only starts at the start of the next clinic day (FR-003a).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - An expired clinic can read, print and export only (Priority: P1) 🎯 MVP

The paid period of a clinic ended, and the 7 days of grace have passed. The next time any PC in the clinic hears
from the server, it switches to read-only:

- A strip that cannot be covered runs across the top of every screen: "Your licence ended on 3 Nov. You can view,
  print and export your data. To continue working, contact Synapse." It shows the contact phone number.
- Every list, profile, visit, invoice, cash day and report opens as usual.
- Printing a receipt, an invoice or a report works.
- Every action that creates or changes something is hidden or disabled with a short reason, for example:
  - adding a patient;
  - booking or checking in;
  - creating an invoice or taking a payment;
  - opening a cash day;
  - editing services or prices;
  - changing settings.
- Opening such a screen through a shortcut or an old link lands on a "Read-only" screen that explains why and
  offers a way back.

Signing in, locking the PC, switching user, changing one's own PIN and changing the language still work.

The moment a platform admin records a payment and the PC hears from the server again, the strip disappears and
everything works without restarting the app.

**Why this priority**: This is the slice's "done when". It is the one state that changes what staff can do, and
every other story either leads to it (grace, reminders) or reuses it (suspended, offline).

**Independent Test**:
1. In the admin console, record a licence for a test clinic that ended 10 days ago.
2. On the clinic's PC, in Arabic and in English, check each of these:
   - the strip shows;
   - a patient, a past visit and a report open;
   - a receipt prints;
   - "Add patient", "Book" and "Take payment" are not available.
3. Record a new paid period. Within one sync the PC returns to normal.

**Acceptance Scenarios**:

1. **Given** a clinic whose period ended more than 7 days ago, **When** the PC syncs, **Then** the licence strip
   shows on every screen and no create or change action is available.
2. **Given** a read-only PC, **When** a receptionist opens a patient, a visit, an invoice, a cash day or a report,
   **Then** it shows exactly as before.
3. **Given** a read-only PC, **When** a receptionist reprints a receipt or prints a report, **Then** it prints.
4. **Given** a read-only PC, **When** someone opens the booking screen through a keyboard shortcut or a saved link,
   **Then** the "Read-only" screen shows instead, with the reason and a way back.
5. **Given** a read-only PC, **When** a platform admin records a payment and the PC syncs, **Then** the strip goes
   away and all actions return within one sync, with no restart.
6. **Given** a read-only PC, **When** a member signs in, locks the PC, switches user or changes their own PIN,
   **Then** it works as usual.

---

### User Story 2 - Grace and the reminders before it (Priority: P1)

The owner should never be surprised by the end of the licence.

- **Before the end.** From 7 days before the period ends, the owner sees a quiet strip on the home screen: "Your
  licence ends in 5 days (on 3 Nov)."
- **Grace.** For up to 7 days after the end, the clinic keeps working fully, and the strip turns to a warning:
  "Your licence ended on 3 Nov. Everything works until 10 Nov, then the clinic becomes read-only."
- **Daily reminder.** Once a day during grace, the first time the owner unlocks a PC, a reminder asks them to
  renew. They can dismiss it until the next day.

Staff without the clinic settings permission do not see the pre-end or grace strips, so patients at the desk do
not see them either.

**Why this priority**: Grace is one of the five states, and the reminder is what turns an expired clinic into a
renewal instead of a support call. Without it, Story 1 would hit the clinic without warning.

**Independent Test**:
1. Record a licence for a test clinic that ends in 5 days. The owner sees the pre-end strip. A receptionist does not.
2. Change it to one that ended 2 days ago. The owner sees the grace warning and the reminder once on unlocking.
   Unlock again the same day: no second reminder.
3. Everything still works for every role.

**Acceptance Scenarios**:

1. **Given** a period that ends in 7 days or fewer, **When** the owner opens the app, **Then** a strip shows the
   days left and the end date.
2. **Given** a period that ended 1 to 7 days ago, **When** any member works, **Then** every action works as in an
   active licence.
3. **Given** grace, **When** the owner unlocks a PC for the first time that day, **Then** the renewal reminder
   shows once. Later unlocks that day do not show it again.
4. **Given** grace or the last 7 days before the end, **When** a receptionist without the clinic settings permission uses
   the app, **Then** they see no licence strip.
5. **Given** the 7th day of grace has passed, **When** the PC syncs, **Then** the clinic becomes read-only as in
   Story 1. Nobody has to act for that to happen.

---

### User Story 3 - A PC that cannot reach the server for 14 days (Priority: P1)

A PC keeps working without the internet. It remembers the licence and the last time it heard from the server.

- For the first 14 days without reaching the server, it works fully on the licence it remembers. From the 10th day
  it shows a strip to everyone: "This PC has not connected for 10 days. Connect to the internet within 4 days to
  keep working."
- After 14 days it becomes read-only in the same way as Story 1, from the start of the next clinic day, so the
  day in progress always finishes. The strip says why: "This PC has not connected
  since 1 Nov. Connect it to the internet to continue." It does not mention the licence ending.
- Once it reaches the server again, it works fully at once, provided the licence itself is valid.

A PC whose clock was set back cannot gain days. The PC counts from the latest time it has ever seen, from the
server or from its own clock, never from an earlier one.

**Why this priority**: Offline-first is a core principle. The 14 days are what make the licence fair to a clinic
with a weak connection. They must also be bounded, or unplugging the cable would defeat the licence.

**Independent Test**:
1. Take a test PC offline and move its clock forward 11 days. The warning strip shows. Everything still works.
2. Move it forward to day 15. The PC becomes read-only with the "not connected" message.
3. Move the clock back to day 3. The PC stays read-only.
4. Reconnect. Within one sync it works fully again.

**Acceptance Scenarios**:

1. **Given** a PC that last reached the server 9 days ago, **When** staff work offline, **Then** everything works
   and no strip shows.
2. **Given** a PC that last reached the server 10 to 14 days ago, **When** staff work offline, **Then** everything
   works and the "connect within N days" strip shows to everyone.
3. **Given** a PC that last reached the server more than 14 days ago, **When** staff open the app, **Then** it is
   read-only with the "not connected" message.
4. **Given** a read-only PC because of the 14 days, **When** someone sets its clock back, **Then** it stays
   read-only.
5. **Given** a read-only PC because of the 14 days, **When** it reaches the server and the licence is valid,
   **Then** it works fully within one sync.
6. **Given** a PC whose remembered licence ends while it is offline, **When** the grace days also pass offline,
   **Then** it becomes read-only on the same day an online PC would.

---

### User Story 4 - A suspended clinic (Priority: P2)

We suspend a clinic, with a reason, from the admin console: for example after a payment dispute, or at the
owner's request. The suspension starts at the start of the next clinic day, so the day in progress finishes.
Until then, PCs that have synced show everyone a strip: "This clinic's account will be suspended from tomorrow.
Contact Synapse." From then on, every PC of that clinic is read-only exactly as in Story 1, except:

- printing is not available, only viewing and exporting;
- the strip reads: "Your clinic's account is suspended. Contact Synapse." It does not show our internal reason.

Lifting the suspension (recording a new trial or paid period) restores the clinic within one sync.

**Why this priority**: Suspension is rare and is always set by us, but it must exist before the first paying
clinic.

**Independent Test**:
1. Suspend a test clinic with a reason. Its PC still works today and shows the "from tomorrow" strip.
2. Move to the next day. On its PC, check each of these:
   - the suspended strip shows, without the reason;
   - data opens;
   - the print buttons are not available;
   - nothing can be created.
3. Record a paid period. The PC returns to normal.

**Acceptance Scenarios**:

1. **Given** a clinic suspended in the admin console during the day, **When** its PCs sync that day, **Then**
   everything still works and the "suspended from tomorrow" strip shows.
2. **Given** that suspension, **When** the next clinic day starts, **Then** every PC is read-only, shows the
   suspended strip, and does not offer printing.
3. **Given** a suspended clinic, **When** a member reads the strip, **Then** they do not see the reason we
   recorded.
4. **Given** a suspended clinic whose period has not ended, **When** a platform admin records an active period,
   **Then** the clinic works fully again within one sync.

---

### User Story 5 - The server applies the same rule (Priority: P2)

The PC prevents what it can. The server decides. Every change that reaches the server is judged against the
clinic's licence state at the time the change was made on the PC, using the same rule as the app:

- **Money** (payments, refunds, invoice changes, cash entries) is never refused. Money made after the licence
  ended is kept and flagged "Taken after the licence ended" under "To review". This is the rule the server already
  has, made complete.
- **Every other change** made after the licence ended (a new patient, a booking, a price change) is refused. It
  appears on that PC under "Needs attention" with the reason "The licence had ended".
- **Changes made offline while the licence was valid** are accepted even when they arrive after it ended, provided
  they arrive within the PC's 14 offline days. A change claiming an earlier time that arrives later than that is
  judged as made when it arrived.

**Why this priority**: Without it, a modified app or a PC clock set back past the end date could keep working. It
is P2 because the honest app (Stories 1 to 4) already stops new entries.

**Independent Test**:
1. With a test tool that skips the app's check, send a new patient and a payment for an expired clinic.
2. The patient is refused into "Needs attention". The payment is kept and flagged under "To review".
3. Send a booking made offline 3 days before the end, arriving 2 days after it. It is accepted.

**Acceptance Scenarios**:

1. **Given** an expired or suspended clinic, **When** a payment arrives that was taken after the end, **Then**
   it is kept and flagged "Taken after the licence ended".
2. **Given** an expired or suspended clinic, **When** a new patient, booking or settings change arrives that was
   made after the end, **Then** it is refused and shows under "Needs attention" on the PC that made it.
3. **Given** a clinic in grace, **When** any change arrives, **Then** it is accepted with no flag.
4. **Given** a change made offline before the end, **When** it arrives within the PC's 14 offline days, **Then**
   it is accepted with no flag.
5. **Given** a change whose PC time claims it was made before the end, **When** it arrives more than 14 days
   after that time, **Then** it is judged as made when it arrived.

---

### User Story 6 - The owner's licence page (Priority: P3)

Settings → Licence shows the owner, in plain language:
- the current state, with the days left in the period, the grace or the offline window;
- the plan and the period (monthly or yearly);
- the start and end dates;
- the past periods, each with its dates and amount;
- how to renew: our phone number and the payment methods we accept (transfer or InstaPay).

It is read-only for the owner. Only a platform admin records payments.

The admin console shows each clinic's state worked out by the same rule (for example "Grace, 3 days left"), not
only the status stored on the latest row.

**Why this priority**: Useful and expected, but the strips of Stories 1 to 3 already tell the owner what they need
to act.

**Independent Test**:
1. Record two paid periods for a test clinic.
2. The owner's licence page lists both, with the current one on top, and shows the same days left as the strip.
3. A receptionist cannot open the page.
4. The admin console shows the same state.

**Acceptance Scenarios**:

1. **Given** a clinic with several periods, **When** the owner opens Settings → Licence, **Then** the current state
   and all periods show, newest first.
2. **Given** a member without the clinic settings permission, **When** they look for the licence page, **Then** it is not
   offered.
3. **Given** a clinic in grace, **When** a platform admin opens it in the admin console, **Then** it shows "Grace"
   with the days left, even though the stored row says "Active".

---

### Edge Cases

- **A read-only state would start in the middle of a day.** Suspension, a status set by hand or the end of the 14
  offline days can come mid-day, with money in the drawer and patients waiting. Read-only never starts mid-day: the
  day in progress finishes normally (bookings, payments, closing the cash day), and read-only starts at the start
  of the next clinic day. The strip warns everyone in the meantime.
- **A cash day is still open when read-only starts** (it was not closed the night before). It stays open and
  readable. It can be counted and closed once the clinic is back to a working state.
- **The licence ends while patients wait in the queue.** Read-only means they cannot be checked out or charged on
  the system. The strip on the home screen makes the reason clear. Their visits stay open and finish once the
  licence returns.
- **A PC hears different states from two syncs in a row** (for example a payment recorded then corrected). The PC
  always follows the latest licence it heard from the server.
- **The admin records a period that starts in the future** while the current one has ended. The clinic is in
  grace or expired until the new period's start date, then active.
- **The admin stores the status "Expired" or "Grace" by hand.** Expired applies from the start of the next
  clinic day. Grace lasts until that
  row's end date, then expired, with no extra 7 days.
- **No licence row at all** (a clinic created before the admin console). The clinic works as active, and the admin
  console lists it under "No licence" so we can fix it. It is never locked out by a missing row.
- **The PC clock is ahead of the server.** The server's date decides the state. A clock that runs ahead does not
  end the licence early, and the PC corrects itself on the next sync.
- **The clinic's date and the server's date differ near midnight.** The licence ends at the end of its last day in
  the clinic's own time zone.
- **A brand new PC that has never synced** cannot be set up offline, as today, so it always starts with a fresh
  licence.
- **A member is signed in on a PC that turns read-only mid-form.** The form cannot be saved. It shows the
  read-only reason. Whatever they typed stays on screen to copy, and nothing is lost silently.

## Requirements *(mandatory)*

### Functional Requirements

**The state**

- **FR-001**: The system MUST work out a clinic's licence state from its latest licence record and today's date in
  the clinic's time zone, as one of five states:
  - Suspended if the latest record is suspended and was recorded before today;
  - Expired if the latest record is expired and was recorded before today;
  - Trial, Active or Grace (as recorded) while today is on or before the end date;
  - Grace for the 7 days after the end date of a trial or active period;
  - Expired after that.
- **FR-002**: The app, the server and the admin console MUST use the same rule from FR-001, so they never disagree
  on a clinic's state for the same date.
- **FR-003**: The state MUST change at the right date on its own, with no action from us or the clinic.
- **FR-003a**: A read-only state MUST never start in the middle of a clinic day. A suspension or expiry recorded
  during a day, and the end of a PC's 14 offline days, MUST take effect at the start of the next clinic day. Until
  then everything works and a strip tells everyone it becomes read-only tomorrow.
- **FR-004**: A clinic with no licence record MUST be treated as active, and the admin console MUST list it as
  having no licence.

**What each state allows**

- **FR-005**: Trial, Active and Grace MUST allow everything the member's role allows.
- **FR-006**: Expired MUST allow viewing, printing and exporting only.
- **FR-007**: Suspended MUST allow viewing and exporting only.
- **FR-008**: In a read-only state, every action that creates, changes or deletes clinic data MUST be hidden or
  disabled with a short reason. Opening such a screen directly MUST show a "Read-only" screen with the reason and a
  way back.
- **FR-009**: In a read-only state, signing in, locking, switching user, changing one's own PIN and changing the
  language MUST still work.
- **FR-010**: Leaving a read-only state MUST restore every action within one sync, without restarting the app.

**Offline**

- **FR-011**: Each PC MUST remember the clinic's licence and the latest time it has seen, from the server or from
  its own clock, whichever is later.
- **FR-012**: A PC that has not reached the server for more than 14 days MUST become read-only (view, print and
  export), from the start of the next clinic day (FR-003a), until it reaches the server again.
- **FR-013**: From the 10th day without reaching the server, a PC MUST show everyone how many days remain before it
  becomes read-only.
- **FR-014**: Setting a PC's clock back MUST NOT extend the licence, the grace or the 14 offline days.
- **FR-015**: While offline, a PC MUST apply FR-001 to the licence it remembers, so its period and grace end on the
  same dates as online.

**Telling people**

- **FR-016**: A licence strip that cannot be covered MUST show on every screen in Expired, Suspended and offline
  read-only. It MUST state the reason, what still works and how to contact us.
- **FR-017**: The owner, and members with the clinic settings permission ("Can change clinic settings"), MUST see a strip with the days left during
  the last 7 days before the end, and during grace.
- **FR-018**: During grace, the owner MUST get a renewal reminder once a day, the first time they unlock a PC that
  day.
- **FR-019**: Members without the clinic settings permission MUST NOT see the pre-end or grace strips.
- **FR-020**: The suspended strip MUST NOT show the reason we recorded for the suspension.
- **FR-021**: Every message of this slice MUST exist in Arabic and English, with dates and numbers in the clinic's
  format.

**The server**

- **FR-022**: The server MUST judge each change it receives against the licence state at the time the change was
  made, under FR-001.
- **FR-023**: A change claiming a time more than 14 days before its arrival MUST be judged as made at its arrival.
- **FR-024**: A money row made in Expired or Suspended MUST be kept and flagged "Taken after the licence ended"
  under "To review".
- **FR-025**: Any other change made in Expired or Suspended MUST be refused with the reason "The licence had ended"
  and appear under "Needs attention" on the PC that made it.
- **FR-026**: The server MUST NOT flag or refuse a change made in Trial, Active or Grace.

**The licence page**

- **FR-027**: The owner MUST be able to see the current state, the days left, the plan, the period, the dates, the
  past periods with their amounts and how to renew. It MUST be read-only.
- **FR-028**: The admin console MUST show each clinic's state worked out by FR-001, with the days left where it
  applies.

### Key Entities *(include if feature involves data)*

- **Licence period** (exists): one record per period or state set by us: status, plan, period length, start and
  end dates, amount, notes. The latest record is the current one. This slice adds no new fields that the clinic can
  change.
- **Licence state** (new, worked out, not stored by the clinic): one of Trial, Active, Grace, Expired, Suspended,
  plus the days left and whether the clinic may write, print and export.
- **Remembered licence** (new, per PC): the latest licence the PC heard, the latest time it has seen, and when it
  last reached the server.
- **Daily reminder mark** (new, per PC and owner): the date the owner last saw the grace reminder.
- **Review flag** (exists): "Taken after the licence ended", already used under "To review".
- **Needs attention reason** (new reason): "The licence had ended".

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: An expired clinic can view, print and export all its data, and cannot create or change anything, on
  100 % of its screens.
- **SC-002**: After a platform admin records a payment, every online PC of the clinic works fully again within one
  sync, with no restart.
- **SC-003**: A PC offline for up to 14 days loses no function. A PC offline for longer becomes read-only, and
  setting its clock back never gives it a single extra day.
- **SC-004**: The app, the server and the admin console show the same state for every clinic and date in the test
  set (all five states, the day before and the day after each boundary).
- **SC-005**: Changes sent by a modified app for an expired clinic are 100 % caught: money is flagged, everything
  else is refused.
- **SC-006**: An owner can tell from the strip alone, in under 10 seconds, the state of their licence, how many days
  are left and what to do, in Arabic and in English.
- **SC-007**: No patient, visit, invoice, payment or report becomes unreadable in any licence state.

## Assumptions

- **Built on what exists.** The slice extends what earlier work built rather than duplicating it:
  - the licence records and the admin console of `specs/admin-console`, including the 30-day trial for new clinics
    and the rule that a suspension needs a reason;
  - the server time the PC already keeps for cash days;
  - the "Taken after the licence ended" flag and the "To review" screen of slice 005;
  - "Needs attention";
  - the role and permission rules of slice 007, including who holds the clinic settings permission.
- **Trial length** stays set by us per clinic in the admin console (30 days by default), as the Master Plan says.
- **Grace** is always 7 days after the end of a trial or active period, the same for every clinic.
- **Pre-end reminder** starts 7 days before the end. This is our choice; the Master Plan does not fix it.
- **Offline warning** starts on the 10th day, leaving 4 days to connect.
- **Day boundary**: a period ends at the end of its last day in the clinic's time zone.
- **Export**: the app has no export screen yet. Whatever exports exist or arrive later stay allowed in Expired and
  Suspended. This slice adds no new export.
- **Contact details** for renewing (phone and payment methods) are ours and the same for every clinic. They can be
  changed without an app update.
- **Out of scope**:
  - a payment gateway or online renewal;
  - per-branch or per-PC licences, and limits on the number of PCs or staff;
  - plans with different features;
  - emails or text messages about the licence;
  - deleting or archiving a clinic's data after a long expiry.
