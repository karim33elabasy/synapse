# Feature Specification: Services, Prices and Doctors

**Feature Branch**: `claude/stoic-gates-nedwap` (spec directory `003-services-prices-doctors`)

**Created**: 2026-11-12

**Status**: Draft

**Input**: User description: "Feature 003 — create it using our docs and our plan, according to best practices of system design, UI/UX and coding." The plan defines slice 003 as: "Departments, catalog from a specialty preset, prices, doctor profiles and shifts. Done when the clinic's price list and doctors are entered in one sitting."

**Governing documents**: `.specify/memory/constitution.md` v1.2.0 (Principles I, II, III, IV, V, VI, VII, IX, XIII) · `docs/Master Plan.md` (§5 permissions, §6.2 catalog and prices, §6.3 doctors, §6.4 shifts, §7.1 steps 3–5, §7.4, §12 row 003) · `docs/SYNAPSE — سجل القرارات والمتطلبات.md` (§5.2 doctors, §5.7 services and prices, §5.8 branches) · `docs/DESIGN_SYSTEM.md` · `docs/ARCHITECTURE.md` · `docs/SUPABASE.md` · `specs/002-signin-clinic-sync/` (clinic, branches, staff, roles and sync this slice builds on)

## What matters most in this slice

1. **One sitting.** A new clinic's owner goes from "nothing set up" to "every service priced and
   every doctor's week entered" in one session, mostly by ticking and typing numbers, not by
   building lists from scratch.
2. **The price is never a guess.** For any service, branch and doctor, the app can say exactly
   what the patient will pay and why. Every price change is kept with who made it and when.
3. **Reception knows who is in.** At a glance, the receptionist sees which doctors work today, when
   and where.
4. **Changes reach every PC.** A price or a schedule changed on one PC is the same on every PC of
   the clinic, with or without the internet at the moment of the change.
5. **Simple to use.** The owner and the receptionist understand every screen without training, in
   Arabic and in English.

## User Scenarios & Testing *(mandatory)*

Roles are those of slice 002: the **Owner** sets up and changes services, prices and doctors; the
**Receptionist** can see all of it but change none of it.

### User Story 1 - Start from your specialties (Priority: P1)

The owner of a new clinic opens Services and prices. Instead of an empty list, the screen asks a
single question: "Which specialties does your clinic offer?" with a list of common specialties
(dentistry, dermatology, physiotherapy, internal medicine, paediatrics and others). The owner ticks
dentistry and dermatology. SYNAPSE shows the services usually offered in each, all ticked; the
owner unticks the few the clinic does not do and confirms. The clinic now has its two specialties
and its service list, each service marked "needs a price".

**Why this priority**: Every later step (prices, doctors, booking, billing) needs the services to
exist. Starting from a suggested list is what makes "one sitting" possible.

**Independent Test**: In a new clinic, choose two specialties, untick three suggested services,
confirm, and check that the list shows exactly the chosen services under their specialties, each
waiting for a price, on this PC and on a second PC of the same clinic.

**Acceptance Scenarios**:

1. **Given** a clinic with no specialties, **When** the owner opens Services and prices, **Then**
   the screen invites them to choose specialties, in plain words, instead of showing an empty list.
2. **Given** the list of specialties, **When** the owner ticks one, **Then** its suggested services
   are shown, all ticked, each with its kind (consultation, follow-up, procedure, session) and its
   usual length in minutes.
3. **Given** the suggestions, **When** the owner unticks some and confirms, **Then** only the
   ticked services are added, grouped under their specialty, each marked "needs a price".
4. **Given** a clinic that already has specialties, **When** the owner adds another specialty
   later, **Then** only that specialty's suggestions are offered, and services the clinic already
   has with the same name are not added twice.
5. **Given** a specialty that is not in the list, **When** the owner adds it by name, **Then** it is
   created with no suggested services, ready for the owner's own.
6. **Given** a receptionist, **When** they open Services and prices, **Then** they see the list and
   prices but no way to add, change or remove anything.

---

### User Story 2 - Set and adjust prices quickly (Priority: P1)

The owner has 35 services waiting for a price. They switch to "price entry": a compact list where
they type a price, press Enter and the cursor moves to the next service, like a spreadsheet. In a
few minutes every service has a price. A month later prices rise: the owner selects the dentistry
services, chooses "raise by 10%", picks "round to the nearest 5 pounds", sees the old and new price
of every service side by side, and applies it in one step.

**Why this priority**: Prices are the core of the clinic's money (invoices in slice 005 read
them). Entering and changing them must be fast and safe.

**Independent Test**: Price 35 services using only the keyboard; then raise one specialty by 10%
with rounding, check the preview matches the result, and check that each service's price history
shows both changes with who made them and when.

**Acceptance Scenarios**:

1. **Given** services without a price, **When** the owner opens price entry, **Then** the cursor is
   in the first unpriced service's price, Enter saves it and moves to the next, and the count of
   services still needing a price goes down as they type.
2. **Given** a price typed as `250`, `250.5`, `٢٥٠` or `250 جنيه`, **When** it is saved, **Then** it
   is understood as the same amount, stored exactly in the currency's smallest unit (piastres
   for Egyptian pounds, fils for Gulf currencies), and shown in the clinic's currency format.
3. **Given** a price of zero, **When** it is saved, **Then** it is accepted and shown as "free"
   (for example a free follow-up), distinct from "needs a price".
4. **Given** a selection (all services, one specialty, or ticked services), **When** the owner
   chooses a percentage change (up or down) and a rounding rule, **Then** a preview lists every
   affected service with its old and new price before anything changes.
5. **Given** the preview, **When** the owner applies it, **Then** all listed prices change
   together, or none do if anything fails, and each service's history records the change as part
   of the same bulk change with an optional note.
6. **Given** a bulk change, **When** some selected services have no price yet, **Then** they are
   left unchanged and the preview says so.
7. **Given** a service, **When** the owner opens its price history, **Then** they see every price it
   has had, newest first, with the amount, who set it, when, and the note of a bulk change.

---

### User Story 3 - Add the clinic's doctors (Priority: P1)

The owner adds each doctor: name, title (for example "Dr." or "Prof."), specialty, phone, the
branches where the doctor works, and the services the doctor offers. By default a doctor offers
every service of their specialty; the owner can untick some or add services from another
specialty. A senior consultant charges more for a consultation, so the owner gives that doctor
their own price for it.

**Why this priority**: Doctors are who patients book with (slice 004) and who appear on every
visit and invoice (slice 005).

**Independent Test**: Add three doctors in two specialties, give one of them a personal price for
one service, and check the doctors list, each doctor's profile and the personal price, on this PC
and on a second PC of the clinic.

**Acceptance Scenarios**:

1. **Given** the Doctors section, **When** the owner adds a doctor with a name and a specialty,
   **Then** the doctor is saved at once, offering every active service of that specialty, working
   in every branch of the clinic until branches are narrowed.
2. **Given** a doctor's profile, **When** the owner unticks or adds services, **Then** the doctor's
   offered services change accordingly, and services from other specialties can be added.
3. **Given** a service the doctor offers, **When** the owner sets a personal price for that doctor,
   **Then** that price is used for that doctor instead of the clinic price, and the doctor's profile
   shows both the personal price and the clinic price.
4. **Given** a name that matches an existing doctor's, **When** the owner saves, **Then** they are
   warned that a doctor with that name exists and can still continue.
5. **Given** a doctor who has left, **When** the owner marks them as no longer working, **Then** the
   doctor disappears from lists for new work but their profile and history remain viewable.
6. **Given** a receptionist, **When** they open a doctor's profile, **Then** they see it in full but
   cannot change it.

---

### User Story 4 - Enter each doctor's working week (Priority: P1)

For each doctor the owner fills a weekly schedule: on which days, from what time to what time, in
which branch, and optionally which room. Dr. Ahmed works Saturday, Monday and Wednesday from 5 pm
to 11 pm in the main branch, and Tuesday mornings in the second branch. During Ramadan his hours
change, so the owner adds a Ramadan schedule valid only between two dates.

**Why this priority**: Booking (slice 004) only offers times inside a doctor's working hours, and
reception needs to know who is in.

**Independent Test**: Enter a doctor's week with two periods on one day, one period that runs past
midnight, and a second schedule valid for one month; check that an overlapping period is refused
with a plain explanation and that the right schedule is shown for a date inside and outside the
month.

**Acceptance Scenarios**:

1. **Given** a doctor, **When** the owner adds a working period (day, start, end, branch), **Then**
   it appears in the doctor's week, labelled morning, afternoon or evening by its start time, unless
   the owner gives it a label.
2. **Given** a working period that would overlap another period of the same doctor, in any branch,
   **When** the owner saves, **Then** it is refused with a sentence that names the period it
   overlaps.
3. **Given** a period from 6 pm to 1 am, **When** it is saved, **Then** it is accepted as one
   period that ends the next day, and shown that way.
4. **Given** a period longer than 16 hours, or one that ends before it starts on the same day
   without crossing midnight on purpose, **When** the owner saves, **Then** it is refused with a
   plain explanation.
5. **Given** the same pattern on several days, **When** the owner chooses "copy to other days" and
   picks the days, **Then** the period is added to each picked day where it does not overlap, and
   the owner is told which days were skipped and why.
6. **Given** a schedule valid between two dates, **When** a date in that range is viewed, **Then**
   that schedule is used for the doctor instead of the regular one; outside the range, the regular
   schedule applies.
7. **Given** a period already in use (today or in the past), **When** the owner changes or ends it,
   **Then** they are asked for a reason from a short list (for example "new contract", "season
   change", "doctor's request") or in their own words, and the change is recorded with who, when
   and why. Periods entered for the first time ask no reason.

---

### User Story 5 - See who works when (Priority: P2)

The receptionist opens Doctors and sees "Today": the doctors working today in this branch, each
with their hours, the ones working now first, and those coming later after. A "This week" view
shows every doctor of the branch across the seven days, so she can answer "When is the
dermatologist in?" in seconds.

**Why this priority**: Reception answers this question many times a day. It is the first daily use
of this slice for the receptionist, before booking exists.

**Independent Test**: With four doctors scheduled across the week in two branches, open Today and
This week on a PC of each branch and check that each shows only its branch's doctors, in the right
order, with the right hours, including on a date covered by a seasonal schedule.

**Acceptance Scenarios**:

1. **Given** doctors scheduled today in this PC's branch, **When** the receptionist opens Today,
   **Then** she sees those working now (with "until" times), then those coming later (with "from"
   times), then those who finished, each with their specialty.
2. **Given** the This week view, **When** it opens, **Then** it shows the seven days of the
   current week starting from the clinic's first working day, one row per doctor, with each period
   as a block, and a way to move to the next or previous week.
3. **Given** a branch switch on a PC that serves more than one branch, **When** the receptionist
   picks the other branch, **Then** both views show that branch's doctors.
4. **Given** a doctor marked as no longer working, **When** the views open, **Then** that doctor does
   not appear.
5. **Given** no doctor scheduled today, **When** Today opens, **Then** it says so plainly and offers
   to look at the week.

---

### User Story 6 - Keep the service list right (Priority: P2)

The clinic starts offering teeth whitening, which was not suggested. The owner adds it under
dentistry with its kind, length and price. A service the clinic stopped offering is turned off,
not deleted, so old visits and invoices still show it. The owner finds services by typing part of
their name in Arabic or English.

**Why this priority**: The suggested list is a start; every clinic adjusts it, and slice 005 needs
old services to stay readable.

**Independent Test**: Add a service with an Arabic and an English name, find it by typing part of
either name with spelling variants, turn another service off and back on, and check that a
service with the same name in the same specialty is warned about.

**Acceptance Scenarios**:

1. **Given** the service list, **When** the owner adds a service, **Then** they give its name, its
   specialty, its kind and its usual length; a name in the other language, a short code and a price
   are optional.
2. **Given** a service name already used in the same specialty, **When** the owner saves, **Then**
   they are warned and can change the name or continue.
3. **Given** a service, **When** the owner turns it off, **Then** it disappears from the active list
   and from doctors' offered services for new work, stays visible under "turned off", and can be
   turned back on with its prices and doctors intact.
4. **Given** the search field, **When** the owner types part of a name in either language, with
   common Arabic spelling variants, **Then** matching services appear as they type.
5. **Given** a service shown in Arabic, **When** the app is switched to English, **Then** the
   service shows its English name if it has one, and its Arabic name otherwise (and the reverse).
6. **Given** a specialty with active doctors or active services, **When** the owner tries to turn
   the specialty off, **Then** they are told what still depends on it and the specialty stays on
   until those are moved or turned off.

---

### User Story 7 - Know exactly what the patient will pay (Priority: P3)

The owner (or receptionist) opens "What will the patient pay?", picks a service, and optionally a
branch and a doctor. The app shows the price and the reason: "Dr. Salma's own price", "Price for
the Nasr City branch" or "Clinic price".

**Why this priority**: With clinic, branch and doctor prices, people need to see which one applies.
It is also the rule slice 005 uses when it prices an invoice.

**Independent Test**: Give a service a clinic price, a different price in one branch, and a third
price for one doctor; check the answer and its reason for each combination.

**Acceptance Scenarios**:

1. **Given** a service with only a clinic price, **When** any branch and doctor are picked, **Then**
   the clinic price is shown, with "Clinic price" as the reason.
2. **Given** a service with a branch price, **When** that branch is picked, **Then** the branch
   price is shown with its reason; for other branches, the clinic price.
3. **Given** a service with a doctor's own price, **When** that doctor is picked, **Then** the
   doctor's price is shown, whatever the branch, with its reason.
4. **Given** a service that needs a price, **When** it is picked, **Then** the answer says it has no
   price yet and, for the owner, offers to set one.

---

### Edge Cases

- **Two PCs change the same price offline**: when both reach the clinic, the later change wins and
  the other is kept in the service's price history, so nothing is lost.
- **A price changed offline on one PC while another PC uses the old price**: each PC shows the price
  it knows; once both are online they agree within the normal sync delay.
- **A receptionist's PC was offline when the owner changed a schedule**: the receptionist sees the
  old schedule until her PC is online again; the This week view shows when its data was last
  brought up to date.
- **Overlapping periods entered on two PCs offline**: both are kept when they arrive; the doctor's
  week then shows the overlap marked for the owner to fix, and the owner is told the first time
  they open that doctor.
- **Typing a negative price, letters only, or an amount above the clinic's ceiling** (one million
  pounds): refused with a plain message; what was typed stays in the field.
- **Bulk rounding that would make a price zero or negative** (a large decrease on a cheap service):
  the preview shows the service as unchanged with the reason, and it is not changed.
- **A doctor with no specialty in the list**: the owner adds the specialty first; the doctor form
  offers that directly.
- **A doctor working in a branch that is later turned off**: their periods in that branch stop
  showing in Today and This week; the profile shows them as belonging to a branch that is off.
- **A service turned off while a doctor has a personal price for it**: the personal price is kept
  and comes back if the service is turned back on.
- **Very long names** (services and doctors up to 80 characters): never break the layout; the full
  name shows on hover.
- **Daylight saving or a PC with a wrong clock**: working hours are times of day in the clinic's
  time zone, not moments in time, so they do not shift.
- **The clinic has one branch only**: branch choices are hidden everywhere; branch prices are not
  offered.

## Requirements *(mandatory)*

### Functional Requirements

**Specialties and the suggested list**

- **FR-001**: The system MUST offer a list of common specialties, each with names in Arabic and
  English and a set of suggested services (name in both languages, kind, usual length), with no
  prices.
- **FR-002**: The owner MUST be able to choose one or more specialties and, before confirming,
  untick any suggested service; only ticked services are added.
- **FR-003**: Adding a specialty later MUST offer only that specialty's suggestions and MUST NOT
  add a service whose name already exists in that specialty.
- **FR-004**: The owner MUST be able to add a specialty by name that is not in the list, and to
  give each specialty a colour from the design system's fixed set.
- **FR-005**: A specialty MUST NOT be turned off while it has active doctors or active services;
  the owner MUST be told what still depends on it.

**Services**

- **FR-006**: Each service MUST have a specialty, a name, a kind (consultation, follow-up,
  procedure, session or other), a usual length in minutes (5 to 480, in steps of 5), and MAY have a
  name in the other language, a short code and a price.
- **FR-007**: The owner MUST be able to add, edit, turn off and turn back on services. Services MUST
  NOT be deleted.
- **FR-008**: A name already used by another active service of the same specialty MUST produce a
  warning the owner can override.
- **FR-009**: Services MUST be searchable by any part of either name, ignoring case, diacritics and
  the common Arabic spelling variants, with results as the user types.
- **FR-010**: Services MUST show in the current language, falling back to the other language's name.
- **FR-011**: Services without a price MUST be clearly marked "needs a price", and the list MUST
  offer a filter and a count of them.

**Prices**

- **FR-012**: A service MUST have at most one clinic price, which applies in every branch unless a
  branch has its own price for it.
- **FR-013**: When the clinic has more than one branch, the owner MUST be able to set a price for a
  service in one branch, and to remove it to return to the clinic price.
- **FR-014**: The owner MUST be able to give a doctor their own price for a service the doctor
  offers, and to remove it.
- **FR-015**: The price that applies MUST be, in this order: the doctor's own price, then the
  branch price, then the clinic price. The system MUST be able to state which one applied and why.
- **FR-016**: Prices MUST be stored exactly in the clinic currency's smallest unit (2 decimals for
  EGP, SAR, AED and QAR; 3 for KWD, BHD and OMR), MUST NOT be negative, MUST NOT exceed one million
  in the currency's main unit, and MUST accept Western or Arabic-Indic digits, a decimal point or
  comma, and a trailing currency word or symbol.
- **FR-017**: A price of zero MUST be allowed and shown as "free", distinct from "needs a price".
- **FR-018**: Price entry MUST let the owner type a price and move to the next service with Enter,
  without leaving the keyboard.
- **FR-019**: The owner MUST be able to change prices in bulk for all services, one specialty or a
  selection, by a percentage up or down, with a rounding rule (none, nearest 1, 5, 10 or 50), after
  a preview of every old and new price. The change MUST apply to all previewed services or to none.
- **FR-020**: Every price change (clinic, branch or doctor price; single or bulk) MUST be kept in the
  service's price history with the old amount, the new amount, who changed it, when, and the bulk
  change's note when there is one. Price history MUST NOT be editable.

**Doctors**

- **FR-021**: Each doctor MUST have a name and a specialty, and MAY have a title, a phone, notes,
  the branches where they work (default: all branches), and the services they offer (default: every
  active service of their specialty).
- **FR-022**: A doctor MUST be able to offer services from any specialty.
- **FR-023**: A name matching an existing doctor's MUST produce a warning the owner can override.
- **FR-024**: The owner MUST be able to mark a doctor as no longer working and back; a doctor MUST
  NOT be deleted, and their profile and history MUST stay viewable.
- **FR-025**: Doctors MUST NOT sign in to SYNAPSE in this slice; they are records, not staff
  accounts.

**Working hours**

- **FR-026**: A doctor's schedule MUST be made of working periods, each with a day of the week, a
  start and end time of day, a branch where the doctor works, an optional room and an optional
  label.
- **FR-027**: A period MAY end after midnight (ending the next day); a period MUST NOT be longer
  than 16 hours or shorter than 15 minutes.
- **FR-028**: Two periods of the same doctor MUST NOT overlap in time, in any branch, within the same
  schedule; an overlapping period MUST be refused with a sentence naming the period it overlaps.
- **FR-029**: A doctor MUST have one regular schedule and MAY have additional schedules valid between
  two dates; on a given date, a dated schedule that covers it MUST be used instead of the regular one.
  Dated schedules of the same doctor MUST NOT cover the same date.
- **FR-030**: The owner MUST be able to copy a period to other days of the same schedule; days where
  the copy would overlap MUST be skipped and reported.
- **FR-031**: Changing or ending a period that is already in use MUST require a reason (from a short
  list or free text) and MUST be recorded with who, when and why. Adding new periods or editing
  periods that start in the future MUST NOT ask for a reason.
- **FR-032**: Working hours MUST be times of day in the clinic's time zone.

**Seeing the schedule**

- **FR-033**: Doctors MUST offer a Today view for this PC's branch listing doctors working now, coming
  later, and finished, with their hours and specialty.
- **FR-034**: Doctors MUST offer a This week view for this PC's branch, one row per active doctor,
  with each period shown on its day, and navigation to other weeks.
- **FR-035**: Both views MUST use the schedule in force on each date (regular or dated) and MUST hide
  doctors no longer working and branches that are off.

**What the patient will pay**

- **FR-036**: The system MUST answer, for a service and optionally a branch and a doctor, the price
  that applies and the reason, following FR-015.

**Who can do what, sync and history**

- **FR-037**: Only members with permission to manage the catalog MUST be able to change specialties,
  services and prices, and only members with permission to manage doctors MUST be able to change
  doctors and their schedules. The Owner role MUST have both; the Receptionist role MUST have neither
  but MUST be able to view everything in this slice. The server MUST refuse a change from a member
  without the permission, even if the app was modified; a refused change MUST appear in "Needs
  attention" as in slice 002.
- **FR-038**: Every change in this slice MUST be made on the PC first, work without the internet, and
  reach every other PC of the clinic when online, following the conflict rule of slice 002 (the
  latest change to each field wins; nothing is silently dropped).
- **FR-039**: Changes to doctors, schedules, specialties and services MUST be recorded with who made
  them, when and on which PC.
- **FR-040**: Specialties, services, prices, doctors and schedules MUST belong to one clinic and MUST
  never be visible to another clinic.

**Design**

- **FR-041**: Every screen in this slice MUST be built from the shared building blocks and design
  values of `docs/DESIGN_SYSTEM.md`, MUST work fully with the keyboard, MUST work in Arabic and
  English, light and dark, at desktop and tablet widths, and MUST pass the design system's screen
  checklist (§13).
- **FR-042**: Amounts MUST be shown through one shared money display: the clinic's currency, aligned
  digits, always left-to-right inside right-to-left text.
- **FR-043**: Specialties and services from the suggested list MUST be worded in plain everyday
  language in both languages, and the approved words MUST be added to `docs/glossary.md`.

### Key Entities *(include if feature involves data)*

- **Specialty (department)**: a field of medicine the clinic offers. Has names in both languages, a
  colour from a fixed set, and an on/off state. Belongs to one clinic. Stored generically so other
  kinds of organisation (an academy's "track") can reuse it.
- **Service (catalog item)**: something the clinic sells. Belongs to a specialty; has names in both
  languages, a kind, a usual length, an optional short code, an optional clinic price, and an on/off
  state. Stored generically as a catalog item, so diagnoses (slice 005) and products later use the
  same record.
- **Branch price**: a service's price in one branch, replacing the clinic price there.
- **Doctor price**: a doctor's own price for a service, replacing the branch and clinic prices.
- **Price history entry**: an unchangeable record of one price change: which price (clinic, branch
  or doctor), old amount, new amount, who, when, and the bulk-change note.
- **Doctor**: a person who treats patients. Has a name, title, specialty, phone, notes, the branches
  where they work, the services they offer, and a working / no-longer-working state. Not a staff
  account.
- **Schedule**: a doctor's regular week, or a week valid between two dates.
- **Working period**: one day of the week, start time, end time (possibly the next day), branch,
  optional room and label, inside one schedule.
- **Suggested specialty list**: the starting content offered to every new clinic; maintained by the
  SYNAPSE team, not by clinics.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The owner of a new dental clinic, without help, chooses its specialty, prices 30
  services and enters 3 doctors with their weekly hours in under 20 minutes.
- **SC-002**: Pricing 35 unpriced services with the keyboard takes under 4 minutes.
- **SC-003**: A 10% bulk change on 60 services, with preview, takes under 1 minute, and the result
  matches the preview for 100% of services.
- **SC-004**: For any service, branch and doctor, the price that applies and its reason are found in
  under 10 seconds.
- **SC-005**: A receptionist answers "which doctors work today, and until when?" in under 5 seconds,
  and "when is a given specialty in this week?" in under 15 seconds.
- **SC-006**: 0 overlapping periods of one doctor are accepted on a single PC, in any test.
- **SC-007**: 100% of price changes and schedule changes can be traced to who made them, when, and
  for schedule changes in use, why.
- **SC-008**: A change made on one PC appears on another PC of the clinic within 1 minute when both
  are online, and after reconnection when one was offline; 0 changes are lost in the two-PC offline
  test.
- **SC-009**: A receptionist cannot change any service, price, doctor or schedule, both in the app
  and when the change is attempted directly against the server.
- **SC-010**: Every screen of the slice passes the design checklist in both languages and both
  appearances, and every action can be done without a mouse.

## Assumptions

- **Built on slice 002**: the clinic, its branches, its staff, the Owner and Receptionist roles,
  sign-in with PIN, and sync between PCs exist and are used as they are. This slice adds two
  permissions, "manage the catalog" and "manage doctors", given to the Owner role template and to
  existing Owner roles.
- **Owner only**: only the Owner changes services, prices and doctors in this slice. Custom roles and
  limits come in slice 007.
- **Suggested list content**: the first version covers about ten common specialties (dentistry,
  dermatology, physiotherapy, internal medicine, paediatrics, obstetrics and gynaecology,
  ophthalmology, ear nose and throat, orthopaedics, general practice), with 10 to 40 services each.
  The dental list is reviewed by the dental pilot clinic before it ships; the others by the
  multi-specialty pilot. Prices are never suggested.
- **Diagnoses come later**: the plan's suggested diagnoses per specialty are added in slice 005
  (visit recording), where they are first used.
- **Booking policy and doctor shares come later**: how a doctor takes patients is slice 004; doctor
  shares and accounts are slice 015. The doctor profile leaves room for them but does not ask.
- **Doctor absence comes later**: absence, substitutes and "late or leaving early" are slice 011.
- **Insurance prices come later**: prices for insurance and contracted companies (the first step of
  the price order in the plan) are slice 016; FR-015's order gains that step then.
- **Branch plus doctor prices**: a price for one doctor in one branch only is not offered in this
  slice; a doctor's own price applies in every branch. Added to the backlog.
- **Clinic currency and region**: amounts use the clinic's currency from slice 002 (EGP by
  default). Egypt launches first, then the Gulf, then other countries, so currencies with three
  decimals (KWD, BHD, OMR) and other week starts must work without changes to this slice.
- **Week start**: the This week view starts on the clinic's first working day, which defaults from
  its country (Saturday in Egypt, Sunday in Saudi Arabia, Kuwait, Qatar, Bahrain and Oman, Monday in
  the United Arab Emirates and most other countries).
- **Reason list**: the preset reasons for schedule changes are "new contract", "season change",
  "doctor's request" and "correction", plus free text.
- **Setup wizard**: this slice gives the specialties step its own guided first screen; the full
  clinic setup wizard that strings all steps together is slice 012.
