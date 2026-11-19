# UI contract: Setup Wizard

Route: `AppRoutes.setup` with an optional `?page=<name>`. One frame for every page (the existing `_PageFrame`):

- "Step n of N · about 20 minutes";
- one plain question;
- one line on why it matters;
- an info icon;
- the body;
- Back and Next.

Next is never disabled. When a required page is not done, Next says what is missing ("2 services have no price") and
moves on anyway. The summary collects what is left.

Text follows the glossary and the member's address form (male, female, Saudi, standard, English). Every string is a
key in `SetupStrings`, adopted with `tool/make_male_arabic.py`.

## Page 1 · Clinic identity

- **Question:** "What do patients call your clinic, and how do they reach you?"
- **Fields:**
  - name (Arabic), name (English, optional);
  - patient phone;
  - address (optional);
  - WhatsApp for patient messages (optional, "same as phone" tick);
  - logo (online; a preview on a small receipt card);
  - the country and time block (existing, with the recommended values pre-selected).
- **Last block:** "What kind of clinic is this?" as seven picture cards:
  - One doctor;
  - Polyclinic;
  - Dental centre;
  - Sessions (physio, laser);
  - Big centre with a cashier;
  - Charity clinic;
  - Something else.

  The chosen card shows under the title of every later page: "Set up for: Dental centre · Change".

## Page 2 · Branches and PCs

- **Question:** "Where does your clinic work?"
- **Each branch:** a card with name, code, address, phone, and its PCs as chips "A · Reception · seen 2 min ago".
- **A branch with no PC:** "No PC yet. Sign in on the branch PC and choose this branch."
- **Add branch:** a sheet with name, code (suggested from the name, 2–4 letters), address and phone. Offline: "Needs
  the internet" with the form kept.
- **Messages:**
  - licence: "Your licence allows 2 branches. Contact us to add more.";
  - a locked code shows a lock and "The code is on receipts already, so it cannot change.";
  - turning off a branch where doctors work: "Dr Mona and Dr Hany still work here. Their bookings stay as they are."

## Page 3 · Specialties

- **Question:** "Which specialties does your clinic have?"
- **Each specialty:** a tile showing "12 services · 30 diagnoses". "Other" asks for the name.
- **After ticking:** an inline review grouped by specialty, with two tabs, Services and Diagnoses. Each row can be
  unticked or renamed, and there is "+ Add".
- **Unticking a used specialty:** "Laser hair removal was used in 4 visits. It is turned off, not deleted."

## Page 4 · Services and prices

- **Question:** "How much does each service cost?"
- **Groups:** one per specialty. Unpriced services are highlighted in amber, with a count in the group header.
- **Group menu:** "Set all to…" and "Raise / lower by %". Both show a preview table (old → new) before Save.
- **Service row:** "Exceptions (2)" opens a sheet listing branch and doctor prices. "+ Branch price" and "+ Doctor
  price" use the existing price input.

## Page 5 · Doctors and hours

Unchanged: a list with "Add doctor" opening the doctors screen, and the return to the page. Done when every doctor has
hours.

## Page 6 · How doctors take patients

- **Question:** "How does each doctor take patients?"
- **Departments:** each one is a row with the five picture cards:
  - At a fixed time;
  - Times and walk-ins;
  - In periods;
  - By booking number;
  - Walk-ins only.
- **The recommended card:** the recipe's card is marked "(recommended for Dental centre)" until the owner picks one.
- **Doctors:** listed under their department with the effective style. "Change" sets the doctor's own style, and the
  row then shows "Own style".
- **Follow-ups:** "In periods" opens the doctor's periods (prefilled from the recipe). "By booking number" asks "How
  many bookings in one period?" (recommended value).
- **Two clinic questions under the doctors** (moved from the old "work" page, same settings):
  - "Who records what the doctor did?": Reception for everyone / The doctor on the room screen;
  - "When is a visit a follow-up?": the existing follow-up rule.

## Page 7 · Payments and money

- **Questions:** "How do patients pay you?" then "When does the patient pay?" (on arrival / after the visit).
- **Methods:** a list with Cash ticked. Each other method asks "Where does this money go?" with a dropdown of the
  clinic's accounts (bank, owner, wallet, safe), "+ Add account" inline, and a recommended account per method.
- **Cash:** one line, "Cash goes to the drawer of the PC that takes it. Each PC has its own day."
- **Receipts:** the existing receipt basics stay on this page.

## Page 8 · Staff

- **Question:** "Who works at the front?"
- **The recipe's suggestion:** "For a Dental centre with 4 doctors we suggest 1 receptionist and 2 room assistants".
  Each suggestion has an "Add" button that opens the add-member sheet with the role chosen.
- **Roles:** described in one line each:
  - Reception: books, checks in, collects;
  - Room assistant: checks in, calls, records the visit, no money;
  - Cashier: collects and closes the drawer;
  - Branch manager: everything in their branches;
  - Accountant: money reports.
- **After adding:** the temporary password is shown once, with "Copy" and "Print slip".
- **Readiness:** "Ready" or "Not signed in yet" (with "last checked 10:42" offline).
- **Warning:** "Nobody but you can work the desk."

## Page 9 · Ready

- **Ready:** "Your clinic is ready for its first patient" (or the list of what is missing, each with "Go").
- **Summary:** one row per page with "Change". Pages hidden by permission show "Owner to finish".
- **Buttons:** "Practice with a pretend patient" (primary when not practised), "Start for real", and "Finish
  without practice".

## Practice mode

- **Orange bar on every screen:** "Practice · nothing here is real", with "Stop practice".
- **Hint card:** docked at the end side of the screen. One line per step, a "Next" that is enabled when the step's data
  exists, and "Skip step".
- **The six steps:**
  1. Register the pretend patient (name prefilled: "Practice patient").
  2. Book them with any doctor.
  3. Check them in.
  4. Call them.
  5. Record the visit.
  6. Collect.
- **Receipt:** printed with a diagonal watermark "Practice — not a receipt".
- **End:** "Well done. Start for real?" → "Start for real" or "Practice again".

## Review mode (after finishing)

- **Entry:** Settings › "Set up your clinic" opens the same pages in review mode.
- **Behaviour:** no Next or Back. Each page shows its saved values and edits in place. The stepper is all ticks. There
  is no auto-open and no bar.

## The bar above every screen

"Setup: 2 steps left · Continue" links to the first missing page (`?page=`). It is hidden in review mode and in
practice mode.
