# Feature Specification: Messages Inbox, Leads, Tags and Engagement

**Feature Branch**: `016-inbox-leads-tags` (work on `claude/magical-bohr-1puzrr`)

**Created**: 2026-11-23

**Status**: Draft

**Input**: User description: "016 Messages inbox, leads, tags and engagement (Growth engine, part 1 of 3). Source of
truth: docs/growth-engine-plan.md. A new milestone; few, large specs; few tests; usable by every medical specialty,
dental first, any clinic in Egypt and the Gulf."

## Sources

- **`docs/growth-engine-plan.md`** (Arabic, agreed with the owner on 23 Nov 2026). Every decision marked [كريم] or
  [شريف] there is binding here. This spec covers stations 1 and 2 of its section 17.
- **The growth engine is three specs**, as the owner asked for few, large specs:
  - **016 (this one):** agency mode, WhatsApp connection, inbox, leads and matching, tags, engagement and
    temperature, manual send, tasks for reception, notifications, remote switch.
  - **017:** rules, flows, templates, the coach, existing-patient upselling, AI evaluation.
  - **018:** from the ad to the cash drawer (spend, real ROAS, sending results back to Meta), reports, forms, then
    Meta lead forms, Messenger and Instagram.
- **Master Plan §8–§14** drew Phase 2 earlier. Where it differs from the growth-engine plan, the plan wins.
- **Research:**
  - **Meta's webhook.** A message that starts from a click-to-WhatsApp ad carries a `referral` object with the ad's
    id, headline and a click id (`ctwa_clid`); the click id is missing for ads placed in WhatsApp Status. Delivered
    and read arrive as separate status notices; errors for a message we sent arrive inside its status
    ([messages reference](https://developers.facebook.com/documentation/business-messaging/whatsapp/webhooks/reference/messages),
    [status reference](https://developers.facebook.com/documentation/business-messaging/whatsapp/webhooks/reference/messages/status)).
  - **Windows and cost.** Meta charges per message. A reply inside the 24-hour window is charged at the utility rate
    since 1 Oct 2026; after a click-to-WhatsApp ad, every message is free for 72 hours when the clinic answers
    within 24 hours ([pricing](https://developers.facebook.com/documentation/business-messaging/whatsapp/pricing)).
  - **Coexistence.** One number can work on the WhatsApp Business app and on the API together; messages from the app
    stay free. The number must start on the app, and the set-up goes through a route that may need a technology
    provider. Whether it works with a clinic-owned connection, and in Egypt, is not confirmed
    ([360dialog](https://docs.360dialog.com/docs/hub/embedded-signup/whatsapp-coexistence),
    [Infobip](https://www.infobip.com/docs/whatsapp/manage-integration/coexistence)).
  - **What clinics lose today.** A vendor study of dental practices reports a third of calls unanswered in working
    hours, most of them booking requests; the often-quoted benchmark is that a lead answered within 5 minutes is far
    more likely to convert than one answered after 30
    ([SleekFlow](https://sleekflow.io/blog/ai-agents-for-dental-aesthetic-clinics)). These are vendor figures, not
    independent ones; no independent study for Egypt or the Gulf was found. Shared inbox products sold to clinics in
    the region ([respond.io](https://respond.io/ar/industry/dental-clinic)) offer the inbox but not the clinic's
    patients, visits and payments, which is the gap this product fills.
  - **Rules on messaging patients.** Saudi Arabia's data law asks for opt-in consent before direct marketing and
    treats health data as sensitive ([Bird & Bird](https://twobirds.com/en/insights/2025/saudi-arabia-health-data-under-the-personal-data-protection-law),
    [PwC](https://www.pwc.com/m1/en/services/consulting/technology/cyber-security/documents/ksa-data-privacy-and-responsible-ai-handbook-ws.pdf)).
    Egypt's Law 151 of 2020 also asks for consent. These are law-firm summaries, not legal advice. See Assumptions.

## Baseline: what the app already has

| Already in the app | Gap this spec closes |
|---|---|
| Contacts with `lifecycle` (lead, active, inactive) and `source`; patient flags; consent per channel (slice 009). | No conversations, no channel identities, no link between a person who wrote and a patient. |
| Events recorded for bookings, visits, diagnoses and payments. | Nothing tags a person from these events. |
| Reception's "Do now" list, tasks with outcomes, the alerts bell and Windows toasts. | Nothing feeds them from messages. |
| Platform admins and the admin console. | A Synapse team member cannot work inside a clinic. |
| Roles and permissions per member. | No permission for the inbox or for tags. |

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Reception answers WhatsApp from the app (Priority: P1)

A patient writes to the clinic's WhatsApp number at any hour. The message is kept even when every PC in the clinic
is off. When reception opens Synapse, the conversation is in the Inbox with the person's name and number, who is
waiting and for how long, and how much of the free reply window is left. She answers from the same screen; the
answer goes out from the clinic's number and its state (sent, delivered, read, failed) shows under it.

**Why this priority**: every other part of the growth engine is fed by these conversations, and the inbox is useful
on its own from the first day.

**Independent Test**: connect a test number, write to it from a phone with all PCs off, open the app, see the
conversation, reply, and see the reply arrive on the phone with its state changing in the app.

**Acceptance Scenarios**:

1. **Given** a connected clinic and no PC running, **When** a person writes to the clinic's number, **Then** the
   message is stored for that clinic only, and appears in the Inbox the next time a permitted member opens the app.
2. **Given** an open conversation and an internet connection, **When** a member with the reply permission sends a
   text, **Then** it is delivered from the clinic's number and its state moves forward only (sent, delivered, read).
3. **Given** no internet, **When** she opens the Inbox, **Then** she can read synced conversations, and the reply
   box says plainly that sending needs the internet.
4. **Given** the same notice from Meta arrives twice, **When** it is stored, **Then** there is still one message.
5. **Given** a person sends a photo or a voice note, **When** she opens it, **Then** it is shown from Meta on
   request and nothing of it is kept on Synapse's servers; an expired file shows "no longer available".
6. **Given** the last message from the person was 23 hours ago, **When** she looks at the conversation, **Then** she
   sees the time left before a free-form reply is no longer allowed; after a click-to-WhatsApp ad she also sees the
   time left of the free 72 hours.
7. **Given** a member without the inbox permission, **When** they use the app, **Then** they see no Inbox and no
   message is synced to their device.

---

### User Story 2 - Anyone who writes becomes a lead, and a lead becomes a patient (Priority: P1)

The first message from an unknown number creates a lead with that number as its WhatsApp identity and, when the
message came from an ad, the ad it came from. When that person books or arrives, the lead becomes a patient and
keeps the ad for life. When a patient is registered at the desk, the system looks for the lead they were.

**Why this priority**: without the link between "who wrote" and "who paid", nothing later can be measured, and the
data of the first months would be lost.

**Independent Test**: write from a new number, see the lead; register a patient at the desk with that number and see
them linked; register another with a different number but the same name and see the suggestion.

**Acceptance Scenarios**:

1. **Given** a message from a number that belongs to no one, **When** it is stored, **Then** a lead exists with the
   WhatsApp name, the number, source "wrote on WhatsApp" and, if present, the ad's id and click id.
2. **Given** a message from a number that belongs to exactly one patient, **When** it is stored, **Then** the
   conversation is that patient's, with no question asked.
3. **Given** a number shared by several people (a family), **When** it writes, **Then** the conversation asks
   reception to pick who is writing, and offers "someone new".
4. **Given** a person types a phone number inside the chat, **When** the message is stored, **Then** the nurse gets
   a question she cannot dismiss without answering: "Is this their number? Yes / No".
5. **Given** a patient is registered at the desk, **When** their phone matches a lead exactly, **Then** the lead and
   the patient become one file. **When** no phone matches, **Then** people who wrote in the last 30 days with a
   similar name are offered as "Is this the same person?", and the nurse confirms or declines.
6. **Given** a lead books or arrives, **When** the booking or arrival is saved, **Then** the person is a patient,
   and the first ad that brought them stays on their file.
7. **Given** a person interested in two things (an implant for himself, braces for his son), **When** reception
   records it, **Then** each is a separate journey with its own stage.

---

### User Story 3 - Sherif tags people, and the system tags them from normal work (Priority: P2)

Sherif opens the tag catalogue of a clinic and adds his tags: a name in English, optionally in Arabic, a description
in both, a colour, a specialty and sub-specialty. He can give a tag a life span. The system has its own tags and
adds them by itself from the clinic's normal work, so staff never tag by hand unless they want to. He filters people
by tags.

**Why this priority**: tags are what the rules and flows of spec 017 act on; the catalogue and the automatic tags
must exist and be tried first.

**Independent Test**: create a tag with a 1-day life, put it on a person, see it gone the next day and still in the
person's history; write to the clinic from a new number and see the system tag appear by itself; filter "has A and
B, not C".

**Acceptance Scenarios**:

1. **Given** the catalogue, **When** Sherif adds or renames a tag, **Then** people keep it, because it is known by a
   fixed id, not by its name.
2. **Given** a temporary tag, **When** its time ends, **Then** it leaves the person by itself and the history shows
   "ended".
3. **Given** a stage-bound tag for leads, **When** the lead becomes a patient, **Then** the tag leaves by itself.
4. **Given** a person who wrote on WhatsApp from an ad, **When** the message is stored, **Then** system tags such as
   "wrote on WhatsApp" and "came from an ad" are on them with no one adding them.
5. **Given** a computed tag (for example "last visit more than 6 months ago"), **When** Sherif filters by it,
   **Then** the right people are listed, and nothing was stored per person for it.
6. **Given** a person with one of Sherif's tags and a system tag, **When** they are shown, **Then** Sherif's come
   first.
7. **Given** a person with 100 active tags, **When** one more is added, **Then** it is refused with a plain reason
   and Sherif is warned which source is adding too many.
8. **Given** a tag no longer wanted, **When** Sherif archives it, **Then** it cannot be chosen any more, and history
   still shows it.

---

### User Story 4 - Everyone sees who is hot, warm or cold (Priority: P2)

Next to every lead and patient, in lists, in the Inbox and on the profile, there is one temperature with a colour
and a word. It comes from what the person does with the clinic's messages: delivered or not, read or not and how
soon, answered or not and how soon. No AI is used. Ready lists show "hot today", "reads but does not answer" and
"cannot be reached", and reception's list starts with the hottest.

**Why this priority**: it tells reception whom to call first and stops spending on people who never read, from the
first day and at no cost. The AI score of spec 017 joins the same temperature later.

**Independent Test**: with three test numbers, answer quickly from one, only read from the second, and switch the
third off; see hot, warm and "cannot be reached"; change a threshold and see the lists follow.

**Acceptance Scenarios**:

1. **Given** a person who answered within minutes and asked for a time, **When** the list is shown, **Then** they
   are hot and at the top.
2. **Given** a person who read three messages and answered none, **When** the level is worked out, **Then** it is
   "reads but does not answer" and the temperature is warm.
3. **Given** messages delivered but never read, **When** the level is worked out, **Then** it is "does not read",
   unless the person has read receipts off, in which case reading is "unknown" and never counted against them.
4. **Given** two failures that Meta reports as "this number cannot receive", **When** the second arrives, **Then**
   the number is "no WhatsApp", the temperature is "cannot be reached", and a task asks reception to update the
   number.
5. **Given** a person who wrote "stop" or pressed "not interested", **When** it is stored, **Then** the temperature
   is "not interested".
6. **Given** a conversation with a single message (ours unanswered, or theirs not yet answered), **When** it is
   shown, **Then** the rating is the lowest, marked "automatic", and their unanswered message still stands first in
   "waiting for a reply".
7. **Given** Sherif changes a threshold for a clinic, **When** he saves, **Then** temperatures follow the new
   threshold; a clinic he never touched uses the shipped defaults.

---

### User Story 5 - The system tells reception what to do (Priority: P2)

Reception does not hunt through the Inbox. Her "Do now" list tells her: "Hot lead: call within the hour", "Confirm
this is his number", "A conversation has waited 40 minutes", "The free window closes in 5 hours", "Update this
number". Each task has outcomes to pick (booked, no answer, not interested, wrong number), and the outcome is
recorded as an event.

**Why this priority**: the owner's rule is that the system runs reception, not the reverse.

**Independent Test**: leave a new message unanswered past the limit and see the task; pick an outcome and see it on
the person's timeline.

**Acceptance Scenarios**:

1. **Given** an inbound message unanswered past the clinic's limit, **When** the limit passes, **Then** one task
   appears for the members who may reply, and it closes by itself when someone answers.
2. **Given** a task with outcomes, **When** she picks one, **Then** the task closes and the outcome is on the
   person's timeline for later rules.
3. **Given** the same reason is still true, **When** the list refreshes, **Then** there is one task for it, not a
   new one each time.

---

### User Story 6 - Sending by hand through WhatsApp on the PC (Priority: P3)

Before a clinic's number is connected, or to save cost, reception sends a prepared message by hand. A task shows the
person and the text; "Open in WhatsApp" opens WhatsApp on the PC with the text filled in; she presses send there,
then "Sent" or "This number has no WhatsApp" in Synapse.

**Why this priority**: it lets a clinic start before Meta's set-up is finished, and is the fallback of spec 017's
flows.

**Independent Test**: create a manual message for a person, open it in WhatsApp, mark it sent, and see it on the
timeline marked "sent by hand".

**Acceptance Scenarios**:

1. **Given** a manual message task, **When** she presses "Open in WhatsApp", **Then** WhatsApp opens on that
   person's number with the text ready.
2. **Given** she marks "This number has no WhatsApp", **When** saved, **Then** the number's state becomes "no
   WhatsApp".
3. **Given** the clinic's daily limit of manual messages is reached, **When** another is due, **Then** it waits for
   the next day and the reason is shown.

---

### User Story 7 - The Synapse team works inside any clinic (Priority: P1)

Karim marks a Synapse account as a system admin in the admin dashboard. That person opens Synapse on any PC, enters
a clinic with the Synapse passcode, with no need for the clinic admin's password, and can set up that clinic's
connection, tags and thresholds. The account is never kept in the PC's quick sign-in list. From the dashboard, Karim
can switch a feature off for every clinic within seconds, and set the lowest app version allowed.

**Why this priority**: setting up each clinic is done by the Synapse team by hand, and Sherif must be able to try
each part as it is built.

**Independent Test**: mark an account, enter a test clinic with the passcode, change a tag, leave, and confirm the
account is not offered on the lock screen; switch the Inbox off remotely and see it disappear on a running PC.

**Acceptance Scenarios**:

1. **Given** an account marked as system admin, **When** it enters a clinic with the passcode, **Then** it works
   there with full rights; an account not marked is refused.
2. **Given** a system admin has used a PC, **When** the lock screen is shown later, **Then** that account is not in
   the quick sign-in list.
3. **Given** a change made by a system admin, **When** the clinic's change history is read, **Then** the change is
   there like any member's, named "Synapse team".
4. **Given** a feature switched off from the dashboard, **When** a running app next syncs, **Then** the feature is
   hidden with a plain note, and nothing else stops.
5. **Given** a lowest allowed version, **When** an older app starts, **Then** it asks for the update before working
   online; offline daily work is not blocked.

---

### Edge Cases

- **A clinic's connection breaks** (the key expired or was withdrawn): inbound messages stop arriving. The Inbox
  shows a clear banner to members and to the Synapse team; unsent replies are kept as "not sent" and can be sent
  again.
- **A message arrives for a number that belongs to no clinic**: it is dropped and counted, never stored under
  another clinic.
- **Statuses arrive out of order** (read before delivered): the later state fills the earlier ones, and a state
  never moves backwards.
- **A person's number changes**: the old identity stays on the file as "previous"; the new number is asked about
  like any typed number.
- **Two people are merged** (the existing merge): conversations, identities, tags and journeys move to the kept
  file.
- **A person writes while their conversation is open on two PCs**: both see it; two replies sent at once are both
  sent and shown in order.
- **A very long conversation**: devices hold the last 30 days; older pages are fetched from the server while
  online, 50 messages at a time, and the screen says so when offline.
- **A member loses the inbox permission**: their device stops receiving messages and drops the ones it holds.
- **The same notice from Meta is retried many times** (Meta retries for days when it gets no answer): the answer is
  immediate and the notice is stored once.
- **A clinic receives a flood of messages**: the Inbox stays usable (lists load in pages), and the clinic's daily
  counter is visible to the Synapse team.
- **Raw notices from Meta**: kept 7 days for fault-finding, then removed.
- **A deleted or "stop" person**: no manual or automatic message is offered for them; their history stays.

## Requirements *(mandatory)*

### Functional Requirements

**Agency mode and remote control**

- **FR-001**: The owner of the platform MUST be able to mark and unmark Synapse accounts as system admins from the
  admin dashboard.
- **FR-002**: A system admin MUST be able to enter any clinic with the Synapse passcode, without that clinic's
  admin password, and work with full rights there.
- **FR-003**: A system admin account MUST never be kept in a PC's quick sign-in list. No second sign-in step, no
  login log shown to the clinic's owner and no forced end of session are required.
- **FR-004**: Changes made by a system admin MUST be recorded in the clinic's change history like any member's.
- **FR-005**: The dashboard MUST let the platform owner switch a named feature off, and on again, for all clinics or
  for one, taking effect on running apps without an update; and set the lowest app version allowed.

**Connecting a clinic's WhatsApp**

- **FR-006**: Each clinic connects its own Meta business and its own number; the Synapse team enters the clinic's
  connection details once. The details MUST be kept encrypted on the server only and MUST never reach any PC or
  phone.
- **FR-007**: The app MUST show the connection's state per clinic (not connected, connected, broken with the
  reason), the number's quality and daily limit as Meta reports them, and a "send a test message" action.
- **FR-008**: A written step-by-step guide for connecting a clinic MUST exist for the Synapse team, including the
  early trial of one number on the WhatsApp Business app and the API together.

**Receiving**

- **FR-009**: Messages and status notices MUST be received and stored at any hour, whether or not any device of the
  clinic is running.
- **FR-010**: A notice MUST be accepted only when it is proven to come from Meta, stored for the clinic that owns
  the receiving number and for no other, answered at once, and stored once however many times it is repeated.
- **FR-011**: Receiving MUST do no heavy work: no AI, no report, no calculation beyond matching the sender and
  updating counters.
- **FR-012**: With every first message, the ad's id, its headline and the click id MUST be kept when Meta sends
  them; a message with none is marked "direct message".
- **FR-013**: The members allowed to reply MUST be notified of a new message: in the app's bell, and by a Windows
  notice when the app is running. Each member can turn their notices off. The design MUST allow phone notices to be
  added later without changing how notices are produced.

**Inbox**

- **FR-014**: The Inbox MUST list conversations with the person's name, temperature, last message, "waiting for a
  reply since", and the time left of the reply window and of the free 72 hours.
- **FR-015**: A member with the reply permission MUST be able to send a text reply from the Inbox and from the
  person's file. Sending needs the internet; reading does not.
- **FR-016**: Each sent message MUST show its state, which only moves forward, and a failed message MUST show a
  plain reason and "send again".
- **FR-017**: Photos, voice notes and files MUST be shown on request from Meta and MUST NOT be stored on Synapse's
  servers or in its database.
- **FR-018**: Devices MUST receive only the last 30 days of messages, and only for members with the inbox
  permission; older messages are fetched in pages while online.
- **FR-019**: A message that cannot be sent because the reply window is closed MUST say so and offer the manual
  send (FR-037); template messages come with spec 017.
- **FR-020**: Two new permissions MUST exist: see the Inbox, and reply. The owner has both; reception has both by
  default; the owner can change them per role.

**Leads, identities and matching**

- **FR-021**: The first message from an unknown number MUST create a lead with the number as its WhatsApp identity.
  Identities for Messenger and Instagram MUST be part of the model now, so that spec 018 adds the channels without
  changing people's files.
- **FR-022**: A number that belongs to exactly one person attaches the conversation to that person; a number shared
  by several asks reception to choose or to add someone new.
- **FR-023**: A phone number typed in a chat MUST be detected and raise a question the nurse must answer (yes, no).
- **FR-024**: Registering a patient at the desk MUST look for a lead with the same phone and join them; with no
  phone match it MUST offer people with a similar name who wrote in the last 30 days, for the nurse to confirm.
- **FR-025**: A lead MUST become a patient when they book or arrive, and MUST keep the first ad that brought them;
  later ads are kept on the file as later touches.
- **FR-026**: A person MUST be able to have several journeys at once, each with a subject (a service or specialty),
  a stage (lead, booked, attended, plan, completed, returned) and its own history.
- **FR-027**: Each number MUST have a WhatsApp state: unknown, confirmed, none. It becomes confirmed by an inbound
  message or a delivered notice, none after two failures Meta reports as undeliverable, and can be set by hand from
  the profile. The state is visible on the profile and in lists.
- **FR-028**: An inbound message from a number MUST be recorded as that number's permission to be messaged, with
  the time; "stop" or "not interested" MUST withdraw it for every person sharing the number.

**Tags**

- **FR-029**: A clinic MUST have a tag catalogue: fixed id, English name, optional Arabic name, description in
  Arabic and English, colour, specialty and sub-specialty, kind, and an archived state.
- **FR-030**: Kinds MUST be: normal, system, temporary (with a life span), stage-bound, and computed.
- **FR-031**: System tags MUST be added and removed by the app's own functions from normal work (a message, a
  booking, an arrival, a visit, a diagnosis, a payment). A list of the shipped system tags and what adds each MUST
  be visible to Sherif.
- **FR-032**: Computed tags MUST be worked out from the clinic's data when needed and MUST NOT be stored per person.
- **FR-033**: For each active tag on a person, who added it (a named member, "Synapse team", a named function),
  when, and when it ends MUST be known. A removed or ended tag leaves the active list and stays in history.
- **FR-034**: Tag history MUST keep full detail for 12 months, then monthly totals; older detail is archived and
  can be restored.
- **FR-035**: Sherif's and the clinic's tags MUST be shown before system tags, and win where they disagree.
- **FR-036**: People MUST be filterable by "has all of", "has any of" and "has none of", by name search in Arabic
  and English, with results in under one second for a clinic of 50,000 people; a person holds at most 100 active
  tags.

**Manual send and tasks**

- **FR-037**: A prepared message MUST be sendable by hand: a task with the person and the text, "Open in WhatsApp"
  with the text filled in, then "Sent" or "This number has no WhatsApp". It is marked "sent by hand", has no
  delivered or read state, and follows a daily limit per clinic.
- **FR-038**: The system MUST raise tasks in reception's "Do now" list for: a message waiting past the clinic's
  limit, a hot lead to call, a number to confirm, a free window about to close, and a number to update. One task
  per reason; it closes by itself when the reason ends.
- **FR-039**: Each such task MUST offer outcomes (booked, reached, no answer, not interested, wrong number), and the
  outcome MUST be recorded as an event on the person.

**Engagement and temperature**

- **FR-040**: For each number the system MUST keep small counters from message states: last delivered, last read,
  last reply, and the numbers sent, read and answered in the last 90 days, with the time taken to read and to
  answer.
- **FR-041**: Engagement levels MUST be offered as computed tags: engaged, reads but does not answer, does not
  read, cannot be reached, said no. A person with read receipts off is "unknown" for reading.
- **FR-042**: One temperature MUST be shown for every lead and patient wherever they appear: hot, warm, cold, not
  interested, cannot be reached, not yet. It MUST carry a word and a colour, never colour alone.
- **FR-043**: The temperature MUST follow shipped defaults, and its thresholds MUST be changeable per clinic by
  Sherif. It MUST be built so the AI score of spec 017 can be added as one more input.
- **FR-044**: Ready lists MUST exist: hot today, reads but does not answer, cannot be reached; reception's lists
  are ordered hottest first.

**Resources and safety**

- **FR-045**: Every table that grows without limit MUST have a written life rule from the first day (messages:
  detail on devices 30 days, on the server 12 months, then archive; raw notices 7 days; tag history as FR-034).
- **FR-046**: A member of one clinic MUST never see another clinic's conversations, leads, tags or connection.
- **FR-047**: Every screen and message of this spec MUST be in Arabic (Egyptian and Gulf wording) and English, and
  MUST contain nothing that assumes dentistry: specialties and services come from the clinic's own lists.

### Key Entities

- **Channel connection**: a clinic's link to its WhatsApp number: state, quality, limits. Its secret is on the
  server only.
- **Channel identity**: how a person is known on a channel (a WhatsApp number now; Messenger and Instagram later),
  with the WhatsApp state and the permission to be messaged.
- **Conversation**: the thread between a clinic and an identity: last message, who is waiting, window end times,
  the ad that started it.
- **Message**: one inbound or outbound message with its state times, its failure reason, how it was sent (API or by
  hand), and Meta's id.
- **Lead / patient**: the existing contact, with its life stage and the first ad that brought it.
- **Journey (opportunity)**: one need of one person, with a subject and a stage.
- **Tag**, **active tag on a person**, **tag history**.
- **Engagement counters** per number, and the **temperature thresholds** per clinic.
- **System admin**, **remote switch** and **lowest allowed version**.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A message sent to a connected clinic with every PC off is in the Inbox within 10 seconds of opening
  the app online.
- **SC-002**: A reply typed in the Inbox reaches the person's phone within 5 seconds on a normal connection.
- **SC-003**: In a test of 1,000 notices with 200 repeats and a second clinic, no message is stored twice and none
  appears under the wrong clinic.
- **SC-004**: Of patients registered at the desk who wrote before from the same number, 100% are joined to their
  lead with no action by the nurse.
- **SC-005**: Reception can tell who to call first in under 5 seconds from opening the list (hottest first, with a
  word and a colour).
- **SC-006**: Filtering 50,000 people by three tags returns in under 1 second.
- **SC-007**: A clinic of 20,000 people with 15 tags each adds less than 60 MB of tag data on the server after one
  year, because computed tags are not stored and history is summarised.
- **SC-008**: Sherif connects a test number and holds a full conversation from the app without help, following the
  written guide.
- **SC-009**: A feature switched off from the dashboard disappears from a running, online app within 1 minute.
- **SC-010**: An unanswered message past the limit always has exactly one open task, and none after it is answered.

## Assumptions

- **Tests are few, by the owner's instruction.** This narrows constitution principle X for the growth engine. Tests
  are written only for: receiving (proof of origin, one clinic only, stored once), joining leads and patients,
  engagement level and temperature, tag expiry and the 100-tag limit, one isolation test over the new tables, and
  one offline test (read the Inbox offline; a reply is refused with the reason).
- **Consent.** The owner decided that no consent step is asked of patients. To keep the product usable in the Gulf,
  where opt-in consent before marketing is required, the first inbound message is recorded as permission (FR-028)
  and "stop" withdraws it. Whether marketing may go to a number with no recorded permission is a per-clinic
  setting decided in spec 017, on for Egypt by the owner's decision; constitution principle XII will be amended
  there.
- **No company registration yet.** Each clinic owns its Meta connection; set-up is manual, done by the Synapse team
  with the guide. A "connect in one click" route waits for registration.
- **Coexistence is tried, not relied on.** If it works for a clinic-owned connection in Egypt, manual sends come
  from the clinic's own number and their answers reach the Inbox. If not, manual sends leave from another number,
  their answers do not reach the Inbox, and the app says so.
- **Free plans.** Supabase and PowerSync free plans are used until the product is proven; backups are manual. The
  resource rules of the plan (§4.9, §16) apply.
- **Sending needs the internet**; this is the one daily screen that does. Constitution principle II lists it as an
  allowed exception from this spec on.
- **Windows first.** The same screens must work on a tablet width; phone notices come later.
- **Only text replies** in this spec. Templates, buttons, media sending and flows come with spec 017.
- **Messenger and Instagram** are modelled but not connected until spec 018.
- **The Synapse passcode** is one secret held by the Synapse team and can be changed from the dashboard.
- **Dental mode and treatment plans** come last, after the engine; nothing here depends on them.
