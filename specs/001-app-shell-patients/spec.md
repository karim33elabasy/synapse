# Feature Specification: App Shell and Patients on This Device

**Feature Branch**: `claude/stoic-gates-nedwap` (spec directory `001-app-shell-patients`)

**Created**: 2026-11-11

**Status**: Draft

**Input**: User description: "Slice 001 — App shell and patients on the local database (Release 1A, first runnable slice of SYNAPSE). The receptionist opens the SYNAPSE Windows app (also usable on a tablet) and sees a polished, premium frame in Arabic (default) or English. She can quick-register a patient with a name and a phone number in under 20 seconds, is warned when the phone already belongs to registered people, gets a permanent patient number, finds any patient instantly, and opens and edits a basic profile. Everything works with no internet and data is encrypted on the device. Also: the design system foundation and component gallery, keyboard use, the five data states, events and stamps on every change, proof of encryption and a Windows notification, and an automated Windows build. Out of scope: sign-in, sync and anything on the server (slice 002), and all later modules."

**Governing documents**: `.specify/memory/constitution.md` v1.2.0 · `docs/Master Plan.md` (§2, §4, §6.3, §7.3, §11, §12) · `docs/DESIGN_SYSTEM.md` · `docs/ARCHITECTURE.md` · `docs/SUPABASE.md` (slice 001 note)

## What matters most in this slice

1. **A running app, early.** Each user story below ends with something the owner can open and use.
2. **A premium first impression.** This slice sets the look every later screen inherits.
3. **No training needed.** A receptionist with basic education registers and finds a patient unaided.
4. **Arabic and English from the first screen.**
5. **Works with no internet, and nothing is lost.**

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Open SYNAPSE and feel at home (Priority: P1)

The receptionist starts SYNAPSE on the reception PC. Within a couple of seconds she sees a calm,
well-designed frame in Arabic: a navigation area on the right with the sections of the product, a
top bar with a search field, a small status that says the app is working on this device, and her
choice of language and of light or dark appearance. The Patients section is open. Sections that are
not built yet are visible but clearly marked as coming soon, so she understands the shape of the
product without hitting dead ends.

**Why this priority**: Nothing else can be shown without the frame, and it is the first thing the
owner and the pilot clinic will judge. It also proves the app launches on Windows.

**Independent Test**: Install the build on a Windows PC with no internet, start it, switch language
and appearance, resize the window to tablet width, close and reopen it. Delivers a launchable,
bilingual, designed application.

**Acceptance Scenarios**:

1. **Given** a first launch on a PC with no internet, **When** the app opens, **Then** the frame
   appears in Arabic, laid out right-to-left, with Patients selected and no error or loading wall.
2. **Given** the app is open in Arabic, **When** she switches to English, **Then** every visible
   word changes at once, the layout mirrors to left-to-right, and no text is cut off or left
   untranslated.
3. **Given** she chose English and dark appearance, **When** she closes and reopens the app,
   **Then** it opens in English and dark.
4. **Given** the window is wide, **When** it is narrowed to tablet width, **Then** the navigation
   collapses to icons, controls become comfortable for touch, and nothing overlaps or scrolls
   sideways.
5. **Given** a section that is not built yet, **When** she selects it, **Then** she sees a friendly
   "coming soon" page with a way back, not an empty or broken screen.
6. **Given** the app is running, **When** she looks at the status in the top bar, **Then** it tells
   her in plain words that her work is being saved on this device.

---

### User Story 2 - Register a new patient in seconds (Priority: P1)

A new patient is standing at the desk. The receptionist presses the large "New patient" button (or
F2), types the name and the phone number, and presses Enter. The patient is saved at once, gets a
patient number, appears at the top of the list, and a short confirmation shows the name and number.

**Why this priority**: Registering a patient is the first act of every clinic day and the first
real data in the system. Every later slice depends on patients existing.

**Independent Test**: With the internet off, register five patients using only the keyboard, close
the app, reopen it and confirm all five are there with their numbers.

**Acceptance Scenarios**:

1. **Given** the Patients screen, **When** she presses "New patient" or F2, **Then** a short form
   opens with the cursor already in the name field and only two fields: name and phone.
2. **Given** a name and a valid phone number are typed, **When** she presses Enter or "Save",
   **Then** the patient is saved immediately, the form closes, the new patient is highlighted at
   the top of the list, and a confirmation shows the name and the new patient number.
3. **Given** the name is empty or the phone number is not a valid number, **When** she tries to
   save, **Then** nothing is saved, the cursor moves to the field with the problem, and a short
   sentence in plain words says what is missing or wrong.
4. **Given** she typed the phone with Arabic-Indic digits, spaces or a leading country code,
   **When** she saves, **Then** the number is accepted and stored in one consistent form.
5. **Given** a patient was just saved, **When** the app is closed normally or the PC loses power
   and the app is reopened, **Then** the patient is still there with the same number.
6. **Given** she started typing and presses Esc, **When** something was typed, **Then** she is
   asked once whether to discard it; **When** nothing was typed, **Then** the form simply closes.
7. **Given** several patients were registered, **When** their numbers are compared, **Then** no two
   are the same and each number never changes afterwards.

---

### User Story 3 - Find a patient instantly (Priority: P1)

A returning patient gives a name, or a phone number, or shows an old receipt with a patient number.
The receptionist starts typing in the search field (or presses Ctrl+K from anywhere) and the
matching patients appear as she types. She opens the right one with Enter or a click.

**Why this priority**: Reception looks patients up far more often than it registers them. Search
that is slow or strict about spelling makes the whole product feel untrustworthy.

**Independent Test**: With several thousand sample patients loaded and no internet, search by part
of a name in Arabic, part of a name in English, the last digits of a phone, and a patient number,
and time how long results take to appear.

**Acceptance Scenarios**:

1. **Given** patients exist, **When** she types part of a name, **Then** matching patients appear
   as she types, each showing name, patient number and phone, with the best matches first.
2. **Given** a patient named with hamza, taa marbuta or alef maqsura variations (for example
   "أحمد", "فاطمة", "مصطفى"), **When** she types the common everyday spelling without them
   ("احمد", "فاطمه", "مصطفي"), **Then** the patient is still found.
3. **Given** she types digits, **When** they match any part of a phone number or a patient number,
   **Then** those patients appear, whether she typed Western or Arabic-Indic digits.
4. **Given** results are showing, **When** she uses the arrow keys and Enter, **Then** she moves
   through the results and opens the selected patient without touching the mouse.
5. **Given** nothing matches, **When** the search finishes, **Then** she sees a clear "no patient
   found" message with a button to register a new patient using what she typed.
6. **Given** the Patients list with no search text, **When** it is shown, **Then** it lists the
   most recently registered or changed patients first.
7. **Given** no patient has ever been registered, **When** the Patients screen opens, **Then** it
   shows a welcoming empty state that explains what will appear here and offers "New patient".

---

### User Story 4 - A phone number that is already registered (Priority: P2)

A mother registers her second child with her own phone number. When the receptionist types that
number, SYNAPSE shows the people already registered on it and asks a simple question: is this the
same person, or a family member? "Same person" opens the existing record instead of creating a
duplicate. "Family member" registers the new person and links the two as one family.

**Why this priority**: Families sharing one number are the norm in Egypt. Without this, the clinic
gets duplicate patients from the first day, which is expensive to clean up later.

**Independent Test**: Register a patient, then register a second with the same phone and choose
"family member"; register a third attempt with the same phone and choose "same person". Confirm two
linked patients exist, not three.

**Acceptance Scenarios**:

1. **Given** a phone number that belongs to one or more registered patients, **When** she finishes
   typing it in the new-patient form, **Then** the form shows those people (name and patient
   number) and asks "Same person, or a family member?" before saving.
2. **Given** that question, **When** she chooses "Same person" on one of the listed people,
   **Then** no new patient is created and that person's profile opens.
3. **Given** that question, **When** she chooses "Family member", **Then** the new patient is
   saved with their own patient number and is linked to the same family as the others on that
   number.
4. **Given** the same phone and exactly the same name as an existing patient, **When** she chooses
   "Family member", **Then** she is asked to confirm once more that this is a different person.
5. **Given** two patients linked as a family, **When** either profile is opened, **Then** it shows
   the other family members by name with a way to open them.

---

### User Story 5 - Open and correct a patient's basic details (Priority: P2)

The receptionist opens a patient to check or complete their details: patient number, name, phone,
second phone, gender, birth date or age, area and notes. She corrects a misspelled name or adds the
missing details and saves. The change shows everywhere at once.

**Why this priority**: Quick registration deliberately captures very little; this is where the rest
is filled in, and where mistakes are fixed. It completes the patient loop for this slice.

**Independent Test**: Open a quick-registered patient, add second phone, gender, age and area,
correct the name, save, search by the new name and reopen to confirm.

**Acceptance Scenarios**:

1. **Given** a patient in the list or in search results, **When** she opens it, **Then** the
   profile shows the patient number, name, phone and the other basic details, read-only at first,
   with a clear "Edit" action.
2. **Given** the profile in edit mode, **When** she changes details and saves, **Then** the changes
   are saved at once and appear in the profile, the list and search results without refreshing.
3. **Given** she does not know the birth date, **When** she enters an age in years instead,
   **Then** the profile keeps showing the correct age as time passes and marks the birth date as
   approximate.
4. **Given** she changes the phone to a number that belongs to other patients, **When** she saves,
   **Then** she gets the same "same person or family member?" guidance as in registration.
5. **Given** the patient number, **When** she tries to edit the profile, **Then** the number cannot
   be changed.
6. **Given** any profile change is saved, **When** the record's history is inspected, **Then** it
   shows what changed, when, and on which device.

---

### User Story 6 - See every building block of the design (Priority: P3)

The owner (and whoever builds later screens) opens a gallery inside the app that shows every shared
building block — buttons, fields, tables, dialogs, messages, empty and loading states — in each of
its states, and can flip the whole gallery between Arabic and English and between light and dark.

**Why this priority**: It is how the owner reviews and approves the premium look once, instead of
screen by screen, and how consistency is kept in every later slice. It is not used by reception.

**Independent Test**: Open the gallery in a test build, flip language and appearance, and compare
each building block with `docs/DESIGN_SYSTEM.md`.

**Acceptance Scenarios**:

1. **Given** a test build, **When** the gallery is opened, **Then** every shared building block
   used in this slice is shown in each of its states (normal, hover, focused, pressed, disabled,
   loading, error where they apply).
2. **Given** the gallery, **When** language or appearance is switched, **Then** all building blocks
   update together and remain legible, aligned and correctly mirrored.
3. **Given** the build given to a clinic, **When** a receptionist uses the app, **Then** the gallery
   is not reachable.

---

### User Story 7 - Proof that the foundations hold on Windows (Priority: P3)

Before anything else is built on top, the owner gets evidence that three risky foundations really
work on a Windows PC: patient data on disk cannot be read outside the app, the app can raise a
Windows notification, and an installable Windows build is produced automatically for every change.

**Why this priority**: These were the open risks in the plan. Proving them now is cheap; finding out
in slice 005 would be expensive. Reception does not see this story directly.

**Independent Test**: Download the automatically produced Windows build, run it on a clean PC,
register a patient, try to open the data file with an ordinary database viewer, and trigger the
test notification.

**Acceptance Scenarios**:

1. **Given** patients were registered, **When** the data file on disk is opened with a standard
   database viewer or text editor, **Then** no patient name or phone number can be read.
2. **Given** the app is reopened by the same Windows user, **When** it starts, **Then** it opens
   the protected data without asking for anything.
3. **Given** the test build, **When** the "test alert" action in the gallery is used with the app
   in the background, **Then** a Windows notification appears and the same alert is listed inside
   the app.
4. **Given** a change is pushed to the repository, **When** the automatic build finishes, **Then**
   a Windows build can be downloaded and it launches on a PC that has never had SYNAPSE.

---

### Edge Cases

- **Very long or unusual names**: names of 80+ characters, names mixing Arabic and Latin, or names
  with extra spaces are stored tidily (trimmed, single spaces) and never break the layout; a
  shortened name shows in full on hover or tap.
- **Phone formats**: a number typed as `01012345678`, `+20 101 234 5678`, `0020…` or in
  Arabic-Indic digits is recognised as the same number. Landlines and foreign mobile numbers are
  accepted. A number that is clearly too short or contains letters is refused with a plain message.
- **Patient without a phone of their own**: the receptionist uses the guardian's or relative's
  number; the family question (User Story 4) handles the sharing.
- **Double press on Save, or Enter held down**: exactly one patient is created.
- **App closed or power lost mid-save**: on reopening, the patient is either fully saved or not
  saved at all; never half-saved, and no patient number is skipped into a duplicate.
- **Age entered as 0 or for a baby**: accepted; ages above 120 or negative are refused.
- **Birth date in the future**: refused with a plain message.
- **Searching with one character**: results still appear; the list never freezes with thousands of
  patients.
- **Something goes wrong reading the data**: the screen shows a plain-language error with "Try
  again" and never a technical message or patient data.
- **Window at its smallest allowed size**: the primary action stays visible.
- **System text size increased**: layouts still hold up to 130% text size.
- **Data registered before sign-in exists**: patients created in this slice carry a temporary
  clinic and staff identity (see Assumptions).

## Requirements *(mandatory)*

### Functional Requirements

**Application frame**

- **FR-001**: The app MUST open directly to a usable frame with no account and no internet, showing
  navigation for the product's sections with Patients selected.
- **FR-002**: Sections not yet built MUST be visible in the navigation, marked as coming soon, and
  lead to a friendly placeholder page.
- **FR-003**: Users MUST be able to switch between Arabic and English at any time; Arabic MUST be
  the default. The whole interface, including messages and errors, MUST change immediately and the
  layout MUST mirror for right-to-left.
- **FR-004**: Users MUST be able to switch between light and dark appearance; light MUST be the
  default.
- **FR-005**: The chosen language and appearance MUST be remembered on the device between sessions.
- **FR-006**: The frame MUST adapt between desktop and tablet widths as defined in the design
  system, with touch-sized controls on tablet, and MUST NOT allow the window to shrink below the
  minimum size defined there.
- **FR-007**: The top bar MUST show a status that tells the user, in plain words, that work is
  saved on this device.
- **FR-008**: No user-visible text may be hard-coded; adding a language MUST require only adding a
  translation file.

**Registering patients**

- **FR-009**: Users MUST be able to start registering a patient from a prominent "New patient"
  action and with the F2 key from anywhere in the app.
- **FR-010**: Quick registration MUST require only a name and a phone number.
- **FR-011**: The system MUST validate the name (not empty after trimming, at least two characters)
  and the phone number (a plausible phone number), and MUST explain any problem in plain words
  beside the field without clearing what was typed.
- **FR-012**: The system MUST store phone numbers in one consistent international form regardless
  of how they were typed, and display them left-to-right in both languages.
- **FR-013**: The system MUST give every new patient a patient number, created on the device at the
  moment of saving, that is unique and never changes.
- **FR-014**: Saving MUST complete at once without any waiting indicator, close the form, highlight
  the new patient in the list and confirm with the name and patient number.
- **FR-015**: Saving MUST be safe against repeats: one action creates exactly one patient.

**Shared phone numbers**

- **FR-016**: When the phone number entered belongs to existing patients, the system MUST show
  those patients and ask whether this is the same person or a family member before saving.
- **FR-017**: Choosing "same person" MUST open the existing patient and create nothing.
- **FR-018**: Choosing "family member" MUST create the new patient and link them to the same family
  as the existing patients on that number.
- **FR-019**: A phone number MUST NOT be treated as unique to one patient.
- **FR-020**: A patient's profile MUST list the other members of their family with a way to open
  each.

**Finding patients**

- **FR-021**: Users MUST be able to search patients by name, phone number or patient number from
  the Patients screen and from a global search opened with Ctrl+K anywhere in the app.
- **FR-022**: Results MUST update as the user types, show name, patient number and phone, and be
  ordered with the closest matches first.
- **FR-023**: Search MUST ignore case, extra spaces, Arabic diacritics and the common Arabic
  spelling variations (forms of alef, taa marbuta and haa, alef maqsura and yaa), and MUST treat
  Western and Arabic-Indic digits as the same.
- **FR-024**: Search MUST match any part of a name, any part of a phone number and any part of a
  patient number.
- **FR-025**: With no search text, the list MUST show the most recently registered or changed
  patients first.
- **FR-026**: The patient list MUST present five distinct states: first load, empty, data,
  updating while showing data, and error with a retry.
- **FR-027**: An empty search result MUST offer to register a new patient, carrying over what was
  typed.

**Patient profile**

- **FR-028**: Users MUST be able to open a patient and see: patient number, full name, phone,
  second phone, gender, birth date or age, area and notes.
- **FR-029**: Users MUST be able to edit all of those except the patient number, with the same
  validation and guidance as registration.
- **FR-030**: Users MUST be able to enter either a birth date or an age in years; an age MUST be
  kept as an approximate birth date so the displayed age stays correct over time.
- **FR-031**: A saved change MUST appear immediately in the profile, the list and search results.

**Keyboard and guidance**

- **FR-032**: Every action in this slice MUST be possible with the keyboard alone: F2 new patient,
  Ctrl+K search, Tab and Enter through forms, arrow keys and Enter in lists, Esc to close.
- **FR-033**: Shortcut keys MUST be shown beside the actions they trigger.
- **FR-034**: Closing a form with typed content MUST ask once before discarding it.
- **FR-035**: Every field that could confuse MUST have a short plain-language hint.

**Nothing is lost, and privacy**

- **FR-036**: Every patient creation and every profile change MUST be recorded in a history that
  cannot be edited: what happened, when, on which device and by whom.
- **FR-037**: Every stored record MUST carry who created and last changed it, when, and on which
  device. Until sign-in exists these use a fixed temporary identity for this device.
- **FR-038**: All patient data stored on the device MUST be unreadable outside the app, and MUST
  open automatically for the same Windows user.
- **FR-039**: Patient names, phone numbers and notes MUST NOT appear in logs, error reports or
  error messages.
- **FR-040**: Patients MUST NOT be permanently deleted in this slice (no delete action is offered).
- **FR-041**: All features of this slice MUST work with no internet connection, and data MUST
  survive closing the app and unexpected shutdown.

**Design foundation**

- **FR-042**: Every screen in this slice MUST be built only from the shared building blocks and
  design values defined in `docs/DESIGN_SYSTEM.md`, in both appearances and both languages.
- **FR-043**: A gallery MUST show each shared building block created in this slice in each of its
  states, with switches for language and appearance, and MUST be reachable only in test builds.
- **FR-044**: Every screen in this slice MUST pass the screen checklist in `docs/DESIGN_SYSTEM.md`
  §13 before the slice is accepted.
- **FR-045**: The build MUST fail automatically when a screen uses a raw colour, a raw text style,
  left/right-specific spacing or text typed directly into a screen.

**Foundations proof**

- **FR-046**: A test action in the gallery MUST raise an alert that appears in an in-app alerts
  list and as a Windows notification when the app is in the background.
- **FR-047**: Every change pushed to the repository MUST automatically produce a downloadable
  Windows build and run the automated checks and tests.

### Key Entities *(include if feature involves data)*

- **Patient**: a person the clinic serves. Has a permanent patient number, full name, main phone,
  optional second phone, gender, birth date (exact or approximate), area, notes, an optional family
  link, and the stamps of who created and last changed it, when and on which device. Stored in the
  product's generic "contact" record so other kinds of organisations can reuse it later.
- **Family**: a link shared by patients who belong together, typically those sharing a phone
  number. In this slice it only groups patients; managing families comes later.
- **History entry (event)**: an unchangeable record that something happened to a patient
  (registered, details changed), with when, where and by whom. Later slices and the marketing phase
  read this history.
- **Device identity (temporary)**: the fixed stand-in for clinic, branch, staff member and device
  used to stamp records until sign-in arrives in slice 002.
- **Preferences**: the language and appearance chosen on this device.
- **Alert**: a short notice for staff shown in the in-app list and optionally as a Windows
  notification. In this slice only the test alert exists.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A receptionist who has never seen SYNAPSE registers a new patient in under 20 seconds
  from pressing "New patient", with no help.
- **SC-002**: In a first-use test, at least 4 of 5 people with basic computer skills register one
  patient and then find them again without any explanation.
- **SC-003**: With 20,000 patients on the device, search results appear within 0.3 seconds of the
  last key press on a typical reception PC.
- **SC-004**: Saving a patient or a profile change shows its result within 0.1 seconds, with no
  waiting indicator.
- **SC-005**: The app is ready to use within 3 seconds of starting on a typical reception PC.
- **SC-006**: 100% of the slice's features work with the network cable unplugged, and 100% of
  patients registered survive an app restart and a forced power-off test (20 of 20 trials).
- **SC-007**: Every screen and message appears fully in both Arabic and English with zero
  untranslated or truncated texts, and every screen passes the design checklist in both languages
  and both appearances.
- **SC-008**: Every action in the slice can be completed without a mouse.
- **SC-009**: Zero duplicate patient numbers after registering 1,000 patients in a rapid automated
  run.
- **SC-010**: Opening the stored data with ordinary tools reveals zero patient names or phone
  numbers.
- **SC-011**: The owner can download a working Windows build for any pushed change within 20
  minutes of the push.
- **SC-012**: The owner reviews the gallery and accepts the look as the standard for later slices.

## Assumptions

- **Temporary identity**: there is no sign-in yet, so one fixed stand-in clinic, branch, staff
  member and device stamp every record. Slice 002 replaces them with real ones.
- **Patient numbers before sign-in**: numbers follow the permanent format (branch code, device
  code, serial) using the temporary branch and device codes. Data created during this slice is test
  data, not a real clinic's; no real clinic uses the app before slice 002, so no real patient
  number will ever need to change.
- **One device**: there is no sharing between devices in this slice; that is slice 002.
- **Phone numbers**: Egypt is the default country, so a number typed without a country code is read
  as Egyptian. Other countries' numbers are accepted when typed with their code.
- **Phone is required** at quick registration, as the product decision log states ("name and phone
  only"). A patient without a phone uses a relative's number.
- **Digits** are shown as Western digits (0–9) in both languages, as the design system sets.
- **Area** is free text in this slice; a list of areas can come later.
- **Gender** offers male and female, and may be left empty.
- **No deleting and no merging** of patients in this slice; merge is slice 009.
- **Medical alerts, guardian, insurance, timeline, flags and consent** are not shown in the profile
  yet; they are slice 009.
- **Tablet** means the same app in a narrower window or on a Windows or Android tablet; phone
  layouts are out of scope.
- **A typical reception PC** is a Windows 10 or 11 machine with 8 GB of memory and a 1366 × 768
  screen.
- **Sample data**: a test-only action can load thousands of sample patients to check speed; it is
  not available in a clinic build.
- **Glossary**: the approved Arabic and English words for this slice's labels are written into
  `docs/glossary.md` as part of this slice.
- **No server work**: nothing in this slice touches Supabase; `docs/SUPABASE.md` already records
  this.
