# Research: Setup Wizard

**Planning brief (2026-11-19):** "Make sure it suits all polyclinics in Egypt, so it should be customizable, and check the
patient and staff flow very well against different clinics' situations."

This file has three parts:

- §0 maps what the code does today against every requirement.
- §1 is the survey of Egyptian clinic situations, and the patient and staff flows each one needs.
- §2 onwards are the decisions (R1…R16), each with the alternatives weighed.

## 0. Gap map against the code

Code read: `lib/features/setup/**` (the guide, 1,971 lines), `catalog` (presets, bulk change, branch prices),
`core/region/booking_policy.dart` (five policies × four levels), `setup_work_page.dart` ("How does your clinic work?"),
`settings` (money and receipts, staff and the `staff-admin` function), `sign_in/practice_data_screen.dart`,
the tenancy, payments, cash accounts and licence migrations, and `powersync/sync-config.yaml`.

| FR | What exists | Status | Gap |
|---|---|---|---|
| FR-001 pages | `SetupPage`: basics, specialties, doctors, prices, work, money, staff, finish (8) | Partial | There is no branches page and no booking-style page. "work" mixes the work mode, the clinic-wide policy and the follow-up rule. |
| FR-002 auto open, clinic progress | `SetupAutoOpen` opens once per app start. Progress is in `device_settings` (`setup_page`, `setup_confirmed`, `setup_dismissed`). | Partial | Progress belongs to the **PC**, not the clinic. A second PC starts over. "Skip for now" is per PC. |
| FR-003 page frame | `_PageFrame`: step n of N, one question, why, info icon, Back and Next | Done | Missing the "about 20 minutes" estimate and the per-page recommended choice on new pages. |
| FR-004 done from data | `SetupStatus.isDone` reads counts | Partial | `workStyle` and `money` are done by a click only, and `staff > 1` counts any member, not a ready one. There is no check for branches or booking style. |
| FR-005 hidden pages | `SetupAccess.allows` | Done | The summary does not say "Owner to finish". |
| FR-006 review mode | The guide can be reopened from Settings | Partial | It reopens on the old page. There is no review mode with saved values, and no "finished" state. |
| FR-007 bar | `SetupBanner` | Done | It links to the guide, not to the exact page. |
| FR-008/009 identity | Name in `organizations.name`. Header, footer and logo in `brand` (money and receipts screen, logo upload online). Country and time on "basics". | Partial | Spread over three screens. No patient phone field (only the receipt header text). WhatsApp is in clinic rules. |
| FR-010/011/012 branches | Only `admin_add_branch` (platform admin). `branches` has no address or phone. `devices` syncs without `last_seen_at`. | Missing | No owner path, no licence count, no code lock, no PC list. |
| FR-013 presets | `clinic_catalog.json` v1: 10 specialties, 145 services. `preset_merge` creates the department (`preset_key`) once. | Partial | **No diagnoses in the presets.** Diagnoses exist as `catalog_items.kind = 'diagnosis'` with their own dialog. Cardiology preset missing. |
| FR-014 untick | `ChooseSpecialtiesCubit` adds; the catalog turns items off | Partial | Unticking a specialty does nothing. |
| FR-015 bulk | `BulkChangePlan` (−90 % … +300 %) with preview and rounding | Partial | No "Set all to…" and no "unpriced" highlight inside the guide (the price entry screen has it). |
| FR-016 exceptions | `item_prices` (branch or doctor), `SetBranchPriceUsecase`, `PriceResolver`, `price_changes` | Done | Not reachable from the guide's prices step in one place; "2 exceptions" count missing. |
| FR-017 doctors | Doctors screen, `doctor_schedules` / `doctor_periods` per branch | Done | Opened from the guide; fine. |
| FR-018/019 booking style | `booking_policy_settings` at 4 levels, `set_booking_policy()`, advanced policies screen. The guide asks the policy **for the whole clinic** only. | Partial | No per-department or per-doctor picture question. No follow-up for periods or booking numbers. |
| FR-020 money | `payment_methods` (cash, card, instapay, wallet, custom), `cash_accounts` (drawer, safe, bank, owner, wallet) | Partial | **No link from a method to where its money goes.** |
| FR-021/022 staff | `staff-admin` edge function: member + temporary password; PIN at first sign-in | Partial | No "Ready / Not signed in yet". No print slip. No desk warning. |
| FR-023…027 practice | `practice_data_screen.dart`: a one-time notice that drops everything typed on a PC **before** registration (`clearSyncedData`). | Missing | No practice run after registration, no "Start for real". |
| FR-028 languages | All guide strings in `SetupStrings`, male and female Arabic adopted | Done | New pages need strings. |
| FR-029 offline | Everything except staff and logo works offline | Done | Branch add (licence) and staff need "Needs the internet". |
| FR-030 one copy | The guide uses the settings cubits | Done | Keep it so for every new page. |
| FR-031 search | `settings_search_index.dart` | Partial | New pages need entries. |

**Totals:** 7 done, 15 partial, 9 missing.

**Plan rule:** keep what works, add the missing pages, and move progress from the PC to the clinic.

## 1. Egyptian clinic situations, and the patient and staff flows

The guide must fit every common Egyptian set-up. The pilots and the decision log show the same few axes over and over.

### 1.1 The six situations

| # | Situation (Arabic name used by owners) | Typical size | Who is at the front | When the patient pays | How doctors take patients | Who records the visit |
|---|---|---|---|---|---|---|
| S1 | عيادة خاصة, one doctor | 1 doctor, 1 assistant | The doctor's assistant (مساعد / ممرضة): books, takes the fee, calls patients in | Before seeing the doctor (كشف first) | By booking number in an evening period (الحجز بالدور) plus walk-ins | Assistant ("reception records all") |
| S2 | مجمع عيادات / مركز طبي, many specialties | 3–40 doctors, 1–5 receptionists, shifts | Central reception desk | Before the doctor, at the desk | Mixed: periods for consultants, booking number for popular doctors, fixed time for procedures | Reception, or the doctor on the room screen |
| S3 | مركز أسنان (dental centre) | 2–10 dentists | Reception, plus a dental assistant per room | After the visit (the price depends on what was done); treatment plans and part payment | Fixed-time appointments | The doctor or the room assistant |
| S4 | مركز علاج طبيعي / تجميل وليزر (physio, laser) | Several therapists | Reception | Per session, often prepaid packages (packages are slice 017) | Fixed time, by room | Reception |
| S5 | مستشفى أو مركز كبير with a separate cashier (خزنة) | 10+ doctors | Reception books and checks in; a **cashier** window collects | Before the doctor, at the cashier | Periods with a ticket queue and a waiting screen | Doctor (room screen) |
| S6 | مستوصف خيري (charity, mosque or church clinic) | Volunteer doctors by shift | One window | Small fixed fee before the doctor, sometimes free | Walk-ins only, ticket number, first come first served | Reception |

Branches cut across all six: a polyclinic (S2) or a dental chain (S3) with two to ten branches, each with its own PCs,
drawers and receptionists, under one owner.

### 1.2 The flow axes, and the setting that already holds each one

Every difference in §1.1 is a value of a setting that already exists (or is added by this slice). The guide's job is to
**pick good starting values from a few plain questions**, then let the owner change any one of them.

| Axis | Values | Setting (existing unless marked) |
|---|---|---|
| A1 Who works the front | reception staff / the doctor's assistant / the doctor alone | Roles of the staff added (a new **room assistant** role preset, R11) |
| A2 When the patient pays | on arrival / after the visit | `settings.money.fee_due` (exists) |
| A3 Who takes the money | the same person who checks in / a separate cashier | Role permissions: `billing.collect` on reception or on a **cashier** preset (R11) |
| A4 How each doctor takes patients | the five policies | `booking_policy_settings` key `policy` at department and doctor level (exists) |
| A5 Who records the visit | reception for everyone / the doctor on the room screen | `booking_policy_settings` key `work_mode` (`reception_all`, `doctor_records`) (exists) |
| A6 Follow-ups | auto within N days / doctor decides / none; free or paid | Follow-up rule doctor → specialty → clinic (exists) |
| A7 Calling patients in | the reception calls / the room calls / the assistant calls | Queue call rights by role, the voice calls (exist) |
| A8 Ticket on arrival | print a slip / no slip | `settings.money.print_slip_on_arrival` (exists) |
| A9 Money destinations | drawer / bank / owner / wallet per method | **New:** `payment_methods.dest_account_id` (R9) |
| A10 Branches | one / many, each with PCs and drawers | `branches`, `devices`, `cash_accounts` (owner management new, R6) |

### 1.3 Situation recipes

A **recipe** is a pure-Dart table (no stored copy, R4) that maps the answers to "What kind of clinic is this?" to the
recommended value of each axis. Recipes only set what a page **pre-selects**. They never overwrite a value the clinic
already saved, and every value stays changeable on its page and in Settings.

| Axis | S1 one doctor | S2 polyclinic | S3 dental | S4 physio/laser | S5 with cashier | S6 charity |
|---|---|---|---|---|---|---|
| A2 pays | arrival | arrival | after visit | arrival | arrival | arrival |
| A3 collects | front person | reception | reception | reception | cashier | front person |
| A4 policy (new departments) | booking order, 1 evening period | period (consultants), booking order (popular) | fixed time, 30 min | fixed time, 45 min | period | walk-in |
| A5 records | reception all | reception all | doctor records | reception all | doctor records | reception all |
| A6 follow-up | auto 14 days, free | auto 14 days, free | doctor decides, paid | none | auto 7 days, free | none |
| A8 slip | yes | yes | no | no | yes | yes |
| Staff page suggests | 1 room assistant | 2 receptionists, 1 branch manager per extra branch | 1 receptionist, 1 room assistant per 2 dentists | 1 receptionist | receptionist + cashier | 1 receptionist |

The exact values and the test cases live in [contracts/recipe-cases.json](contracts/recipe-cases.json). Dart and the
quickstart share them.

### 1.4 Patient flow checks (what must work end to end for each situation)

These walks become quickstart scenarios Q10–Q15. Each checks that the settings the recipe picked produce the right
screens, without any extra code path per situation:

- **S1, assistant only:**
  1. The assistant books by number.
  2. At arrival she takes the fee and prints the slip.
  3. She calls the patient in by voice, and records the visit.

  The doctor never touches the PC.
- **S2, polyclinic with two branches:**
  1. Reception books by specialty.
  2. Each branch sees only its own queue and drawer.
  3. The consultant works in periods and the popular doctor by booking number.
  4. The owner sees both branches.
- **S3, dental:**
  1. A fixed-time booking.
  2. No fee on arrival.
  3. The doctor records the work on the room screen.
  4. Reception collects part payment at checkout.
- **S4, physio:**
  1. A fixed-time booking by room.
  2. The fee on arrival.
  3. No follow-up suggestion.
- **S5, with a cashier:**
  1. Reception checks in without collecting (no `billing.collect`).
  2. The patient goes to the cashier PC, which collects into its own drawer.
  3. The room screen calls the patient.
- **S6, charity:**
  1. Walk-ins only.
  2. A ticket on arrival with a small fixed fee (or zero).
  3. First come, first served.

### 1.5 Staff flow checks

- A room assistant can check in, call, and record the visit, but cannot see money totals or close a cash day.
- A cashier can collect and close their drawer's day, but cannot book or move the queue.
- A branch manager sees only their branches (existing scope) and can finish the branch-level setup pages that their
  permissions allow. Other pages show "Owner to finish".
- A doctor signs in for the room screen only (Constitution: doctors' data stays with the owner).

## 2. Decisions

### R1 · Progress moves to the clinic

- **Decision:** keep progress in `organizations.settings.setup`, written through `set_clinic_rules()`:
  - `kind` (situation key);
  - `accepted` (page names whose default was accepted with Next);
  - `finished_at`;
  - `finished_by`.
- **Kept on the PC (device settings):** the page each person was on, and "Skip for now". These are personal and harmless.
- "Done" stays **derived from data** for every page with real data.
- **Rationale:**
  - FR-002 says progress is the clinic's.
  - `organizations.settings` already syncs, and `set_clinic_rules` already validates keys server-side.
  - No new table.
- **Alternatives considered:**
  - a `setup_progress` table: more schema for four values;
  - keeping it in `device_settings`: fails FR-002 and the "two people at once" edge case.

### R2 · The nine pages, mapped to existing code

| # | Page | Built from |
|---|---|---|
| 1 | Clinic identity | **New page** writing `organizations.name`, `brand.{name_en, phone, address, logo_*}`, clinic rules `patient_whatsapp`, and the existing country and time block (moved from "basics") |
| 2 | Branches and PCs | **New page** (R6) |
| 3 | Specialties | Existing `ChooseSpecialtiesScreen` embedded as the page body, plus diagnoses (R5) |
| 4 | Services and prices | Existing price entry embedded, plus "Set all to…" and an exceptions sheet (R8) |
| 5 | Doctors and hours | Existing doctors list opened from the page (unchanged), done from data |
| 6 | Booking style | **New page** (R7). It absorbs the clinic-wide policy question from "work". |
| 7 | Payments and money | Existing money body, plus destinations (R9) and the "when does the patient pay" question moved from "work" |
| 8 | Staff | Existing staff screen, plus a readiness list and the print slip (R10, R11) |
| 9 | Ready and practice | Existing finish page, plus the practice run and "Start for real" (R12) |

Two questions of "work" are kept:

- the **work mode** ("who records the visit") moves onto page 6;
- the **follow-up rule** moves onto page 6 too.

Both are flow questions about doctors. `setup_work_page.dart` is split; nothing it saves changes.

### R3 · "What kind of clinic is this?" opens the guide

- **Decision:** the identity page ends with one picture question: the six situations of §1.1 plus "Something else".
  - The answer is saved as `settings.setup.kind`.
  - It sets the **pre-selected** answers on later pages (R4).
  - The guide's text adapts with it. For example, S1 says "your assistant" where S2 says "your receptionists".
- **Rationale:** the brief asks for "suitable to all polyclinics … customizable". One question up front removes a dozen
  later decisions for most owners, while every value stays editable.
- **Alternatives considered:**
  - no profile, one fixed default set: wrong for S3, S5 and S6;
  - a long questionnaire: breaks the "one question per page" rule and the 30-minute target.

### R4 · Recipes are code, not data

- **Decision:** `ClinicRecipe` lives in `features/setup/domain/rules/clinic_recipes.dart`. It is a pure const map from
  the situation key to the recommended values of axes A2–A8 and the staff suggestion.
- A page shows a value as "(recommended for {situation})" only when the clinic has not saved its own.
- **Rationale:**
  - It is testable from the shared JSON cases.
  - There is no server copy to drift.
  - The settings it feeds are the real settings (FR-030).
- **Alternatives considered:** a server table of recipes. That would allow per-market tuning, but it is not needed for
  Egypt only, and adding a market later is one Dart map.

### R5 · Diagnoses in the presets

- **Decision:** bump `clinic_catalog.json` to version 2:
  - each specialty gets a `diagnoses` list (20–40 common, Arabic and English);
  - add the cardiology preset;
  - add "Other": a typed name, no services.
- `PresetMerge` adds diagnoses as `catalog_items(kind='diagnosis', department_id, preset_key)` once.
- Unticking a specialty turns its unused items off, and keeps used items.
- **Rationale:** diagnoses already exist as catalog items and already feed `diagnosis_recorded`. No schema change.
- **Alternatives considered:** a separate diagnosis table. Rejected: the visit-flow plan settled on catalog items.

### R6 · The owner manages branches

- **Migration M1:**
  - add `branches.address`, `branches.phone`, `branches.code_locked_at`;
  - add `subscriptions.max_branches int null` (null = no limit);
  - add `last_seen_at` to the synced `devices` columns.
- **New RPC `manage_branch(p_action, p_branch, p_name, p_code, p_address, p_phone, p_active)`**, gated by
  `settings.clinic`. It checks:
  - the licence count;
  - "one branch always active";
  - the code: 2–4 letters, unique, and locked once `code_locked_at` is set;
  - and writes `audit_log`.
- **Code lock:** a trigger sets `code_locked_at` on the first `queue_tickets`, `invoices`, `payments` or `contacts` row
  numbered in that branch.
- Adding a branch is online (it needs the licence check, FR-029). Renaming and the address are online too: branches
  have no `merge_row` path and stay a server-written table.
- **Rationale:** branches are rare and need the server checks. Keeping them RPC-only avoids an offline conflict on the
  code.
- **Alternatives considered:**
  - `merge_row` support for branches: offline, but two PCs could pick the same code while offline;
  - keeping branches admin-only: fails US3.

### R7 · Booking style per department and per doctor

- **Decision:** page 6 writes key `policy` through the existing `set_booking_policy()`:
  - at **department** level when the owner taps a card on a department row;
  - at **doctor** level for "Change" on one doctor.
- The follow-ups:
  - "In periods" opens the doctor's periods editor, prefilled with the recipe's period names and hours;
  - "By booking number" asks `period_max` with a recommended default.
- The card art is 5 local SVGs in `assets/images/booking_styles/`.
- **Rationale:** the four levels and the resolver already exist (spec 010), so FR-018 is a new front end on the same
  data.
- **Alternatives considered:** a separate setup-only style field. Rejected by FR-030.

### R8 · Prices: "Set all to…" and exceptions in one sheet

- **Decision:**
  - add `BulkChangePlan.setAll(price)` next to the percentage change;
  - add an **exceptions sheet** per service listing branch and doctor prices with "Add", built on
    `SetBranchPriceUsecase` and a new `SetDoctorPriceUsecase` (same `item_prices`, `doctor_id` scope);
  - the row shows "2 exceptions".
- **Rationale:** the data and the resolver exist. Only the doctor-price use case and the sheet are missing.

### R9 · Where each payment method's money goes

- **Migration M2:**
  - `payment_methods.dest_account_id uuid null`, FK to `cash_accounts`. Null for cash means "the drawer of the PC that
    took it".
  - `payments.account_id uuid null` as a **snapshot** set at collection from the method's destination. Insert-only
    rows keep the destination of the day (Principle III).
  - Old rows stay null and are read as before.
- The cash day still counts only drawer money. Account totals become a view by `account_id`.
- **Rationale:** without the snapshot, changing a method's destination later would move old money between accounts.
- **Alternatives considered:**
  - a join from the payment to the method at read time: history would change;
  - a destination per payment typed by reception: slower and error-prone.

### R10 · Staff readiness

- **Decision:** a member is "Ready" when they have signed in on at least one PC and chosen a PIN. Read from the synced
  member row's `must_change_password = false` together with the existence of a `member_devices` row.
- **New RPC `staff_readiness()`** returns the member ids that are ready, because `member_devices` is server-only and
  not synced. It runs online. Offline, the page shows the last known value with its time.
- The print slip is a small PDF built with the receipt printer:
  - clinic name;
  - username;
  - temporary password;
  - "Choose your own password and PIN at first sign-in".
- **Alternatives considered:** syncing `member_devices`. Rejected: it holds device-binding data the constitution keeps
  server-only.

### R11 · Two new role presets: room assistant and cashier

- **Migration M3:** add the presets `room_assistant` and `cashier` to the role presets and to `create_clinic`:

  | Preset | Has | Does not have |
  |---|---|---|
  | `room_assistant` | `queue.manage`, `visits.record`, `patients.view`, `patients.create` | money, settings |
  | `cashier` | `billing.collect`, `cash.manage`, `patients.view` | booking and queue changes |

- Existing clinics get them on the next migration run. They are not system-locked, so the owner can edit them.
- **Rationale:** S1, S3 and S5 need them, and today the owner would have to hand-build them in the role editor.
- **Alternatives considered:** recipes that create custom roles per clinic. That means more server writes in the guide
  and duplicated role names across clinics.

### R12 · The practice run happens in a sandbox copy

- **Decision:** "Practice with a pretend patient" does the following:
  1. Makes a copy of the local database on this PC (`practice.db`, made with SQLCipher's `sqlcipher_export`, so it is
     encrypted with the same key).
  2. Opens the copy **with sync disconnected**, and restarts the app scope on it, with an orange bar "Practice — nothing
     here is real".
  3. Walks the six steps with fixed hints (the guided steps engine is slice 013).
  4. "Stop practice" or "Start for real" closes the copy, deletes the file, and reopens the real database.

- **What this gives:**
  - **FR-025:** practice rows never reach the real database, the server or another PC. Real totals, cash days, reports
    and counters are untouched.
  - **FR-026:** there is nothing to remove from the server or other PCs, so "Start for real" works offline. It writes
    `setup.finished_at` and opens the desk.
  - **Numbers (US9 AS5):** counters are copied and thrown away, so no real number is consumed.
  - **Receipts:** printed in practice mode, they carry the "Practice — not a receipt" watermark. The printer reads the
    practice flag.
  - **FR-027:** the pre-registration practice data (`clearSyncedData`, research 002 R15) stays as is. It is the same
    idea, a database that is never synced and then thrown away. The notice text is aligned with this.
- **Spec impact:** the "Needs the internet" item for the final server clean-up disappears. The spec is updated to say
  "Start for real" works offline.
- **Rationale:** a practice flag on 12 synced tables would touch every money query and the append-only rule (practice
  money rows could never be deleted). A sandbox copy keeps the real data untouched by construction.
- **Alternatives considered:**
  - an `is_practice` column on every table, filtered everywhere and deleted later: it breaks Principle III and is a
    large surface for leaks;
  - a hidden practice branch: totals and numbering still mix;
  - a demo clinic on the server: needs online and a second sign-in.
- **Risk:** the app has no in-place restart today. `AppDatabase` is one `getIt` singleton
  (`core/utils/services_locator.dart:293`).
  - This slice adds a thin `AppScope` at the root. It is a widget whose key changes after it does the following:
    1. awaits `getIt.reset()` (each singleton's `dispose` runs);
    2. reruns the service locator with the practice database path;
    3. reopens the router at the desk.
  - The same `AppScope.relaunch()` returns to the real database.
  - Check in quickstart Q9 on Windows and Android tablet: no leaked stream, no write to the real file during practice.

### R13 · Review mode and finishing

- Once `settings.setup.finished_at` is set, the guide opens in **review mode**:
  - each page shows its saved values and a "Change" button;
  - the stepper shows all ticks;
  - there is no auto-open and no bar.
- "Start for real" sets `finished_at`, and so does "Finish without practice".
- **Migrated clinics:** a clinic that already has services, doctors and bookings but no `finished_at` gets one prompt,
  "Your clinic already works. Mark setup as finished?", instead of the guide.

### R14 · The bar links to the exact page

`SetupBanner` gets the first missing page from `SetupStatus.missing()` and opens `AppRoutes.setup?page=<name>`.

### R15 · Offline and the internet-only steps

| Step | Offline behaviour |
|---|---|
| Identity: name, phone, address, WhatsApp, country | Saved locally and synced (`set_clinic_rules` and the `brand` path) |
| Identity: logo | Online (upload); otherwise "Needs the internet", and the chosen file is kept for the session |
| Branches: add, rename, turn off | Online (RPC); otherwise "Needs the internet", and the form is kept |
| Specialties, prices, doctors, booking style, money | Offline (`merge_row`, `set_booking_policy`) |
| Staff: add | Online (edge function), as today |
| Staff: readiness | Last known value, with its time |
| Practice and "Start for real" | Offline |

### R16 · Testing scope

- **Domain:**
  - `SetupStatus` and `ClinicRecipe`, from shared JSON cases;
  - `PresetMerge` with diagnoses;
  - `BulkChangePlan.setAll`;
  - the branch code rules.
- **Server:** pgTAP for `manage_branch` (permission, licence, code lock, last active), `staff_readiness` (org
  scope), and the `payments.account_id` snapshot check.
- **Widget:** one golden per new page in Arabic and English is **not** added (the font goldens already fail; the
  standing instruction is "enough tests"). The quickstart walks replace them.
