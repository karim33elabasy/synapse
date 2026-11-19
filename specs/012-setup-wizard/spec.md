# Feature Specification: Setup Wizard

**Feature Branch**: `012-setup-wizard`

**Created**: 2026-11-19

**Status**: Draft

**Input**: User description: "012 let's start it according to our docs files and what we have built without docs"

## Sources

- **Master Plan §7.1, Setup wizard.** "A new clinic is ready to take its first patient after one guided session. Each
  step explains itself in plain words and can be changed later in Settings." It lists nine steps:
  1. clinic name, logo, phone, language;
  2. branches and the PCs in each;
  3. specialties, each bringing suggested services and diagnoses;
  4. services and prices;
  5. doctors with working days and hours per branch;
  6. how each doctor takes patients, asked as a simple question with pictures;
  7. payment methods and where the money goes;
  8. staff, roles and PINs;
  9. a practice run with a pretend patient, then "Start for real".
- **Master Plan §12, slice 012.** "Done when: a new clinic is ready for its first patient in one session."
- **Decision log, "بداية العيادة الجديدة".** A wizard inside the system covers specialties, branches, doctors and
  their schedules, services and prices, booking style, payment methods and users. Our team sits with the clinic the
  first week.
- **Release plan.** In Release 1A we set up the pilot ourselves; the wizard is the 1A+ way for a new clinic to start
  without us.

## Baseline: what the app already does

Several parts of this slice were built during the beta rounds without a spec. This spec keeps them and fills the gaps
against the Master Plan.

| Already in the app | Gap against §7.1 |
|---|---|
| A **setup guide** (Settings › "Set up your clinic"). Eight pages, one question each, "Step n of N", why it matters, an info icon, Back and Next. A last page lists what is done and what is missing, with one button per missing item. | It mostly **sends the owner to other screens** and brings them back. Several steps are only partly covered. |
| The guide **opens by itself** after the first sign-in until it is finished. A **bar above every screen** names what is still missing. | — |
| Pages the member cannot change (by permission) are hidden. | — |
| **Country and time** (language by country, Western digits) with a recommended default. | The clinic's **name, phone, address and logo** are spread over other screens (the logo lives under receipts). |
| **Specialties** chosen from a list bring suggested services. | They **do not bring diagnoses**, and they create no department or specialty grouping. |
| **Price entry** for services. | No "one price for all" or bulk percentage. No per-branch or per-doctor price inside the guide. |
| **Doctors** and their working hours. | — |
| **"How the clinic works"** (visit flow) and **booking policies**, set at four levels. | **No simple per-doctor question with pictures.** |
| **Payments and cash** with recommended defaults. | Where each method's money goes (drawer, bank, wallet) is not asked in plain words. |
| **Staff:** adding users with a role. | PINs are chosen by each person on their own PC. Nothing inside the guide checks that reception can actually sign in. |
| The **last page** offers "book the first appointment". | **No practice run with a pretend patient, and no "Start for real".** A separate one-time notice deletes test patients made on a PC before it was registered. |
| **Branches** are created only by our team, in the admin console. | **The owner cannot add a branch or see the PCs per branch.** |

## Clarifications

### Session 2026-11-19 (planning brief)

- Q: How does one guide suit every kind of Egyptian clinic? → A: Page 1 ends with "What kind of clinic is this?":
  one doctor, polyclinic, dental centre, sessions (physio, laser), big centre with a cashier, charity clinic, or
  something else. The answer only pre-selects the recommended answer on later pages (when the patient pays, who
  collects, booking style, who records the visit, follow-ups, arrival slip, staff to add). Every value stays
  changeable (FR-032).
- Q: Which staff flows must work without hand-built roles? → A: Two role presets are added, room assistant (checks in,
  calls, records the visit, no money) and cashier (collects and closes the drawer only) (FR-033).
- Q: Does "Start for real" need the internet? → A: No. Practice runs on a copy of the PC's own data that never syncs,
  so nothing reaches the server or other PCs, and "Start for real" works offline.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - One guided session from sign-in to "ready for the first patient" (Priority: P1)

Dr. Hossam owns a new polyclinic. Our team created the clinic and his owner account. He signs in on the reception PC,
and the setup guide opens. He walks the steps in order, answering one plain question per page:

1. name, phone, address, logo and language;
2. his two branches;
3. dermatology and dentistry;
4. prices;
5. six doctors and their days;
6. how each doctor takes patients;
7. cash and InstaPay;
8. two receptionists.

Each page is done on the page itself, or on a screen that opens and brings him straight back. At the end the guide
says "Your clinic is ready for its first patient" and offers the practice run.

**Why this priority**: this is the slice's "done when". Without one connected flow, a new clinic needs our team to sit
with it.

**Independent Test**: create an empty clinic, sign in as its owner, and walk the guide from the first page to "ready"
without opening any screen the guide did not open. Confirm every item is saved, can be changed later in Settings, and
that the guide does not open again.

**Acceptance Scenarios**:

1. **Given** a clinic with nothing set up, **When** the owner signs in for the first time on a PC, **Then** the guide
   opens on its first unfinished page and shows "Step 1 of N" with the time it usually takes ("about 20 minutes").
2. **Given** any page, **When** the owner reads it, **Then** it asks one question in plain words, says why it matters
   in one line, shows the recommended choice already selected where one exists, and has an info icon with a longer
   explanation.
3. **Given** a page that needs another screen (for example the price list), **When** the owner opens it and comes
   back, **Then** the guide returns to the same page, now marked done if the screen finished it. Leaving that screen
   another way still leaves the bar above every screen pointing back to the guide.
4. **Given** the owner stops halfway (closes the app, or another day), **When** they sign in again on any PC, **Then**
   the guide resumes at the first unfinished page. Progress is the clinic's, not the PC's.
5. **Given** every required page is done, **When** the last page opens, **Then** it says "Your clinic is ready for
   its first patient", lists what was set up with a link to change each, and offers "Practice with a pretend patient"
   and "Start for real".
6. **Given** the guide was finished, **When** the owner later opens Settings › Set up your clinic, **Then** it opens
   in review mode: each page shows what is saved and can be changed. It never asks to start over.
7. **Given** a member without permission for a page (for example a branch manager without catalog rights), **When**
   they open the guide, **Then** that page is hidden and the summary shows it as "Owner to finish".

---

### User Story 2 - Clinic identity in one page (Priority: P1)

On the first page Dr. Hossam types the clinic's name as patients know it, the phone number patients call, the address,
the WhatsApp number for patient messages, and picks the logo from his PC. He confirms the country (Egypt), the
language staff will see (Egyptian Arabic) and the currency.

**Why this priority**: the name, phone and logo appear on every receipt and every message from day one, and today they
are scattered over three screens.

**Independent Test**: fill the identity page and confirm the receipt preview, the WhatsApp message preview and the top
bar show the new name, phone and logo at once, on a second PC after sync too.

**Acceptance Scenarios**:

1. **Given** the identity page, **Then** it asks for:
   - **Required:** clinic name (Arabic, plus English if the clinic wants it), patient phone, country, staff language;
   - **Optional:** address, WhatsApp number for patient messages, logo.
2. **Given** a logo is chosen, **When** it is too large or not an image, **Then** the page says so in plain words and
   keeps the old one. A good logo shows at once in a small receipt preview on the same page.
3. **Given** the country is chosen, **Then** the currency, time zone, phone format and default language follow it,
   and the owner can still change each one.
4. **Given** the identity is saved, **Then** the same values appear in Settings, under the same names, wherever they
   were before (the logo stays usable on receipts).

---

### User Story 3 - Branches and the PCs in each (Priority: P1)

Dr. Hossam's polyclinic has two branches, Nasr City and Heliopolis. On the branches page he renames the first branch,
our team's default, adds the second, and gives each a short code and its own address and phone. The page lists the PCs
already registered in each branch with their letters (A, B…). For a branch with no PC yet, it explains in one line how
to add one: sign in on that PC and choose the branch.

**Why this priority**: multi-branch polyclinics are a core target. Today only our team can add a branch, which stops a
clinic from starting by itself.

**Independent Test**: as the owner, add a second branch in the guide, register a new PC in it, and confirm the PC gets
the next letter for that branch. Confirm that doctors, prices and booking can then be set per branch.

**Acceptance Scenarios**:

1. **Given** the branches page, **Then** it lists every branch with its name, code, address, phone and its PCs (letter,
   name, last seen), and has "Add branch".
2. **Given** "Add branch", **When** the owner enters a name and a code, **Then** the code must be 2–4 letters and
   unique in the clinic. The code is used in receipt and ticket numbers, so it cannot change once a receipt or ticket
   has been issued in that branch.
3. **Given** a clinic licensed for a number of branches, **When** adding one would go over it, **Then** the page says
   so in plain words and points to contacting us. Nothing is half-created.
4. **Given** a branch with no PC, **Then** the page shows "No PC yet. Sign in on the branch PC and choose this branch."
5. **Given** a branch is turned off, **When** it is the last active branch, **Then** it is refused. Otherwise its
   bookings and doctors stay as they are, and the guide warns "Dr. X still works here".
6. **Given** branches are added or changed, **Then** each change writes an audit row with who and when.

---

### User Story 4 - Specialties bring services, diagnoses and a department (Priority: P1)

Dr. Hossam ticks Dermatology and Dentistry. Each brings its own list of common services (with suggested prices left
empty) and common diagnoses, and becomes a department, so doctors, prices and booking styles can be grouped by it. He
unticks two services he does not offer and adds one of his own.

**Why this priority**: a polyclinic's setup is mostly per specialty. Bringing services and diagnoses from a ready list
is what makes setup take minutes, not days.

**Independent Test**: tick two specialties and confirm both lists appear grouped by specialty, both diagnosis lists are
available in the visit screen, and a department exists for each.

**Acceptance Scenarios**:

1. **Given** the specialties page, **Then** it shows the specialties our presets cover. Each shows how many services
   and diagnoses it brings.
2. **Given** a specialty is ticked, **When** the owner continues, **Then** its suggested services and diagnoses are
   added once (ticking it again never duplicates them), and a department with that specialty's name is created if none
   exists.
3. **Given** the review list, **Then** the owner can untick suggested services or diagnoses, rename them, and add their
   own, without leaving the page.
4. **Given** a specialty is later unticked, **When** its services are already used in bookings or visits, **Then** they
   are kept and turned off, never deleted, and the owner is told why.

---

### User Story 5 - Prices in one go, then exceptions (Priority: P2)

On the prices page Dr. Hossam sets the dermatology prices one by one. He then raises all dentistry prices by 10% in one
step, gives the Heliopolis branch its own price for "Consultation", and gives the senior doctor a higher consultation
price.

**Why this priority**: prices are required before the first collection. Bulk changes and exceptions are what clinics
ask for first, but one-by-one entry already exists.

**Independent Test**: set prices by hand, apply a percentage change to one specialty, add a branch price and a doctor
price, then book one patient per case and confirm each visit shows the right price.

**Acceptance Scenarios**:

1. **Given** the prices page, **Then** services are grouped by specialty with an empty or current price each, and
   unpriced ones are highlighted.
2. **Given** a group, **When** the owner applies "Set all to…" or "Raise / lower by %", **Then** the preview shows old
   and new prices before saving, and rounding follows the clinic's money rule.
3. **Given** a service, **When** the owner adds an exception for a branch or a doctor, **Then** it is saved with the
   existing price rules (doctor over branch over clinic), and the list shows "2 exceptions" on that service.
4. **Given** any price change, **Then** it is recorded like any other price change (who, when, old and new).

---

### User Story 6 - "How does Dr. X take patients?" as a picture question (Priority: P2)

For each doctor, the guide asks one question with five picture cards:
- "At a fixed time" (a clock);
- "Both: times and walk-ins";
- "In periods" (morning / evening blocks);
- "By booking number";
- "Walk-ins only" (a queue).

The clinic's most common choice is pre-selected. Dr. Hossam picks "By booking number" for the dentists and "In periods"
for the dermatologists, choosing per department in one tap and then changing one doctor.

**Why this priority**: the five booking policies exist but are set in an advanced settings tree. Owners need the
simple version during setup. The advanced tree stays.

**Independent Test**: answer the question per department and for one doctor, then confirm booking for each doctor
behaves by the chosen policy, and that the advanced booking policies screen shows the same values.

**Acceptance Scenarios**:

1. **Given** the booking-style page, **Then** it lists departments, and doctors under each, with the current style as
   a picture card and "Change".
2. **Given** a card is picked for a department, **Then** every doctor in it follows that style unless that doctor was
   given their own. The page shows which doctors differ.
3. **Given** "In periods" or "By booking number", **Then** the page asks the one follow-up needed: the periods' names
   and hours, or the number of bookings per period, with recommended defaults.
4. **Given** the choice is saved, **Then** it is the same setting the booking policies screen shows. Nothing is
   duplicated.

---

### User Story 7 - Payment methods and where the money goes (Priority: P2)

The money page asks: "How do patients pay you?" Dr. Hossam ticks Cash, InstaPay, Vodafone Cash and Card. For each, the
page asks one plain question: "Where does this money go?". Cash goes to the drawer of the PC that took it; InstaPay
goes to the clinic's bank account; Vodafone Cash goes to the owner's wallet.

**Why this priority**: the methods exist with defaults. The "where it goes" question decides how the end-of-day count
and transfers read, and owners get it wrong without help.

**Independent Test**: tick four methods with three destinations, collect one payment of each, and confirm the cash day
counts only drawer money while the others show under their account.

**Acceptance Scenarios**:

1. **Given** the money page, **Then** it lists the common Egyptian payment methods (Cash, Card, InstaPay, Vodafone
   Cash, other wallets, bank transfer) with Cash ticked, plus "Add another".
2. **Given** a method other than cash, **Then** the page asks where its money goes, from the clinic's money accounts.
   "Add account" is offered inline, with a recommended account per method.
3. **Given** the cash drawer, **Then** the page explains in one line that each PC has its own drawer and its own day.
4. **Given** the answers are saved, **Then** they are the same settings as Settings › Money.

---

### User Story 8 - Staff who can actually sign in (Priority: P2)

On the staff page Dr. Hossam adds two receptionists and a branch manager. For each he enters a name and username,
picks a role in plain words ("Reception: books, checks in, collects") and the branches they work in, and sees a
temporary password to give them. The page shows "Not signed in yet" until each one signs in on a PC and chooses their
own PIN.

**Why this priority**: the clinic cannot run its first day until reception can sign in. Adding staff exists; the guide
needs to show who is ready.

**Independent Test**: add a receptionist in the guide, sign in as them on a second PC, choose a PIN, and confirm the
staff page shows them as ready.

**Acceptance Scenarios**:

1. **Given** the staff page, **Then** each role is described in one line of what it can do, and the receptionist role
   is recommended.
2. **Given** a new member, **Then** they get a temporary password shown once, with a "Copy" and a "Print slip" option,
   and must choose a new password and a PIN at their first sign-in (existing rules).
3. **Given** the list, **Then** each member shows "Ready" (has signed in and set a PIN) or "Not signed in yet".
4. **Given** the clinic has no reception member yet, **Then** the summary warns "Nobody but you can work the desk",
   without blocking "Start for real".

---

### User Story 9 - Practice run with a pretend patient, then "Start for real" (Priority: P2)

On the last page Dr. Hossam taps "Practice with a pretend patient". The app walks him through one full patient, with a
short hint on each screen:
1. register "Practice patient";
2. book them with Dr. Mona;
3. check them in;
4. call them;
5. record the visit;
6. collect.

Everything shows a "Practice" tag. At the end he taps "Start for real". All practice records disappear and the clinic
starts clean, with nothing from the practice in the cash day, the reports or patient numbers.

**Why this priority**: owners and receptionists learn by doing. A practice run that never pollutes real data removes
the fear of "breaking something" on day one.

**Independent Test**: run the practice from start to finish, tap "Start for real", and confirm no practice patient,
booking, ticket, visit, invoice, payment or cash entry remains, and no human number was used up.

**Acceptance Scenarios**:

1. **Given** the practice run, **Then** each step opens the real screen with a one-line hint ("Now book the patient
   with any doctor") and a "Next" when it is done. Practice can be stopped at any step.
2. **Given** practice records, **Then** they are clearly marked "Practice" everywhere they appear, and are never
   counted in money totals, reports or the patient count.
3. **Given** "Start for real", **When** it is confirmed, **Then** every practice record is removed on every PC and on
   the server. Real records are never touched. The guide is then marked finished and the desk opens.
4. **Given** practice money, **Then** it is never written to a real cash day or as a real payment. The practice
   collection shows how collecting looks, and the receipt is printed with a "Practice — not a receipt" mark.
5. **Given** practice numbering, **Then** patient, ticket and receipt numbers used in practice do not consume real
   numbers.
6. **Given** the practice run is skipped, **Then** "Start for real" still finishes the guide.

---

### Edge Cases

- **Two people set up at once** on two PCs (for example the owner on prices and the manager on staff): pages are
  independent and both are saved. Progress shows the union after sync.
- **Setup done offline:** every page that only writes clinic data works offline and syncs later.
  - These steps need the internet: adding staff (it creates accounts), branch changes (the licence and code checks),
    and the logo upload. "Start for real" works offline.
  - When they are offline the page says "Needs the internet" and keeps the input.
- **A clinic migrated from another system** with data already imported: setup checks show those pages as done. The
  practice run is offered but not required.
- **The clinic has one doctor and one branch:** the branches page shows the single branch as done, with a "Add another
  branch" link. The booking-style page shows one doctor.
- **A specialty not in our presets:** the owner picks "Other" and types services and diagnoses by hand. The department
  is created with the typed name.
- **Licence expired or trial ended during setup:** the guide still lets the owner finish setup pages. Booking and
  collecting follow the licence rules (slice 008).
- **A member opens the guide on a PC whose branch is turned off:** the guide shows only clinic-wide pages and explains
  why.
- **Practice data on a PC that goes offline** before "Start for real": practice never leaves the PC, so there is
  nothing to clean elsewhere. A PC that closes during practice opens on the real data next time and drops the copy.
- **The old pre-registration test patients** (the one-time notice that existed before this slice) are handled by the
  same practice cleanup, so there is one way to clear test data.

## Requirements *(mandatory)*

### Functional Requirements

#### The guide

- **FR-001**: The system MUST offer one setup guide with these pages, in this order, each finishing one item of Master
  Plan §7.1:
  1. Clinic identity
  2. Branches and PCs
  3. Specialties
  4. Services and prices
  5. Doctors and hours
  6. Booking style
  7. Payments and money
  8. Staff
  9. Ready and practice
- **FR-002**: The guide MUST open by itself after sign-in for a member allowed to set up while required pages are
  unfinished, and resume at the first unfinished page. Progress belongs to the clinic and syncs across PCs.
- **FR-003**: Each page MUST show its step number, one plain question, a one-line reason, a recommended choice where one
  exists, and an info icon. It MUST be finishable on the page or through one screen that returns to it.
- **FR-004**: The system MUST mark a page done from the data itself, not from a click, except for pages whose
  recommended default is accepted with Next.
- **FR-005**: Pages the member is not permitted to change MUST be hidden, and the summary MUST name them as left for
  someone with permission.
- **FR-006**: After the guide is finished it MUST open in review mode from Settings and never ask to start over.
- **FR-007**: The bar above every screen that names what is missing (existing) MUST stay until the guide is finished,
  and MUST link to the exact page.

#### Identity and branches

- **FR-008**: The identity page MUST capture and save:
  - **required:** clinic name, patient phone, country, staff language;
  - **optional:** English name, address, WhatsApp number for patient messages, logo.
  They are saved to the same settings used by receipts, messages and the top bar.
- **FR-009**: The logo MUST be validated for type and size with a plain message, and previewed on a sample receipt on
  the same page.
- **FR-010**: The branches page MUST let the owner add, rename and turn off branches, with a 2–4 letter code unique in
  the clinic. A code MUST be locked once a numbered document was issued in that branch.
- **FR-011**: Adding a branch MUST respect the clinic's licensed branch count and the "one branch always active" rule,
  and MUST write an audit row.
- **FR-012**: The branches page MUST list each branch's registered PCs with letter, name and last seen. It MUST say how
  to add a PC where none exists.

#### Catalog

- **FR-013**: Ticking a specialty MUST add its preset services and diagnoses once (never duplicated on re-ticking) and
  create a department of that specialty when none exists.
- **FR-014**: The owner MUST be able to untick, rename and add services and diagnoses on the same page. Unticking a
  specialty whose services are in use MUST turn them off, not delete them.
- **FR-015**: The prices page MUST group services by specialty, highlight unpriced ones, and offer "Set all to…" and
  "Raise / lower by %" per group, with an old → new preview before saving.
- **FR-016**: The prices page MUST let the owner add a branch or doctor price exception, following the existing price
  rules (doctor over branch over clinic), and record every change with who, when, old and new.

#### Doctors and booking style

- **FR-017**: The doctors page MUST capture each doctor's name, specialty or department, branches and working days and
  hours per branch, using the existing doctor screens or an inline form that writes the same data.
- **FR-018**: The booking-style page MUST ask "How does Dr. X take patients?" with five picture cards matching the five
  booking policies. It is settable per department and overridable per doctor, and is the same setting as the booking
  policies screen.
- **FR-019**: Choosing periods or booking numbers MUST ask only the needed follow-up (period names and hours, or
  bookings per period) with recommended defaults.

#### Money and staff

- **FR-020**: The money page MUST list common Egyptian payment methods with Cash ticked. For each non-cash method it
  MUST ask where the money goes (a money account, which can be added inline). It saves to the same settings as Settings
  › Money.
- **FR-021**: The staff page MUST add members with a role described in plain words and their branches, show a one-time
  temporary password with Copy and Print, and show each member as "Ready" or "Not signed in yet".
- **FR-022**: The summary MUST warn, without blocking, when no member other than the owner can work the desk.

#### Practice and start

- **FR-023**: The last page MUST say "Your clinic is ready for its first patient" when every required page is done, list
  what was set up with change links, and offer "Practice with a pretend patient" and "Start for real".
- **FR-024**: The practice run MUST walk one pretend patient through register, book, check in, call, visit and collect
  on the real screens, with a one-line hint per step and "Stop practice" at any time.
- **FR-025**: Practice records MUST be marked "Practice" wherever shown, and MUST NOT count in money totals, cash days,
  reports, patient counts or real numbering.
- **FR-026**: "Start for real" MUST remove every practice record on all PCs and the server, never touch real records,
  mark the guide finished, and open the desk. It MUST work whether or not the practice was done.
- **FR-027**: The one-time "practice data before registration" clean-up that exists today MUST be folded into the same
  practice mechanism, so there is one way to clear test data.

#### General

- **FR-028**: Every page MUST work in Arabic (Egyptian male and female address, Saudi, standard) and English, in RTL
  and LTR, on desktop and tablet. All text MUST come from the approved glossary.
- **FR-029**: Pages that write clinic data MUST work offline and sync. Steps that need the server must say "Needs the
  internet" and keep the input: creating staff accounts, branch changes, and the logo upload.
- **FR-030**: Every setting chosen in the guide MUST be the same setting shown in Settings. The guide MUST NOT create a
  second copy of any setting.
- **FR-031**: Every page MUST be findable by the Settings search (existing) under its plain name.
- **FR-032**: The identity page MUST ask "What kind of clinic is this?" with seven picture choices. The answer MUST
  pre-select the recommended answer on later pages when the clinic has not saved its own, MUST NOT overwrite a saved
  value, and MUST be changeable later.
- **FR-033**: The system MUST offer two more role presets, room assistant (no money permissions) and cashier (money
  only), described in one line each on the staff page, and the staff page MUST suggest which roles to add for the
  chosen kind of clinic.

### Key Entities

- **Setup progress**: per clinic, which pages are done (derived from data), which defaults were accepted, whether the
  guide is finished, and when.
- **Clinic identity**: the clinic's names, patient phone, address, WhatsApp number, logo, country, language,
  currency and time zone. These are existing settings, gathered on one page.
- **Branch**: name, code (locked after the first numbered document), address, phone, active state, and its PCs (letter,
  name, last seen). The table exists; the owner can now manage it.
- **Specialty preset**: a specialty with its suggested services and diagnoses. Ticking it creates catalog items, a
  diagnosis list and a department.
- **Booking style answer**: the per-department or per-doctor booking policy. It is the same data as the booking
  policies.
- **Payment method destination**: which money account receives each payment method.
- **Practice mark**: a flag on every record created during the practice run, used to hide it from totals and remove it
  on "Start for real".

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A clinic owner with no help sets up a one-branch clinic with one specialty, three doctors, two payment
  methods and one receptionist, and reaches "ready for its first patient", in under 30 minutes.
- **SC-002**: A two-branch polyclinic with two specialties and six doctors reaches "ready" in one session of under
  60 minutes, with our team only watching.
- **SC-003**: 100% of the nine Master Plan steps can be completed from inside the guide (on the page or via a screen it
  opens and returns from).
- **SC-004**: After "Start for real", tests find 0 practice records and 0 consumed real numbers on every PC and on the
  server.
- **SC-005**: Every value chosen in the guide is found under the same name in Settings, with 0 duplicated settings.
- **SC-006**: In the pilot, a newly set-up clinic registers, books, checks in and collects from its first real patient
  on the same day, without calling us.
- **SC-007**: A receptionist who did the practice run completes the Release acceptance test (register, book, check in,
  collect one patient) without help, first time.

## Assumptions

- **Who creates the clinic:**
  - Our team still creates the clinic and its owner account (admin console). The guide starts after that.
  - Self-signup from a website is out of scope.
- **Branch limits** come from the clinic's licence (slice 008). If the licence names no limit, the owner can add
  branches freely.
- **Presets:**
  - Specialty presets ship for the specialties our pilots and the Egyptian market need first: general practice,
    dentistry, dermatology, paediatrics, gynaecology and obstetrics, ophthalmology, ENT, orthopaedics and
    physiotherapy, internal medicine, cardiology.
  - Diagnosis lists are short common lists (around 20–40 per specialty), not a full coding system. A coding system
    such as ICD is out of scope.
- **Suggested prices are left empty.** Prices vary too much between Egyptian clinics for a default price to help; the
  page highlights empty prices instead.
- **PINs are chosen by each person** at their own first sign-in on their own PC (existing rule). The owner never sees
  or sets another person's PIN.
- **Practice run:**
  - Practice uses the real screens with a practice mark on the records, not a separate copy of the app.
  - The practice receipt is printed with a clear "Practice" watermark.
- **Data import** from another system (Excel price lists, old patients) is a separate slice (Master Plan 7.14) and
  out of scope here.
- **Guided steps engine:**
  - The engine is slice 013.
  - The practice run's hints are fixed steps in this slice and move onto the engine in 013.
- **Out of scope:**
  - payment of the licence inside the guide;
  - inviting staff by SMS or email;
  - setting up message templates and journeys (Phase 2);
  - per-branch clinic names.
