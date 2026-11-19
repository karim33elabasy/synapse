# Tasks: Setup Wizard (slice 012)

**Input**: Design documents from `specs/012-setup-wizard/`:
- [plan.md](plan.md)
- [spec.md](spec.md)
- [research.md](research.md)
- [data-model.md](data-model.md)
- [contracts/](contracts/)
- [quickstart.md](quickstart.md)
- [supabase-steps.md](supabase-steps.md)

**Baseline**: code at `75d9ae3`. A first guide already exists (`lib/features/setup`, eight pages; see research.md §0).
These tasks **extend** it and the catalog, settings, billing and sign-in features. They do not rebuild them.

**Tests**: kept small at the owner's request ("decrease the test tasks"). The suite is:
- one domain test file driven by `contracts/recipe-cases.json`;
- one catalog rules test;
- one pgTAP file for the new server functions.

Everything else is proven by the quickstart walks (Q1–Q16). No goldens and no widget tests.

**House rules for every task (production level)**:
- **Strings:** UI strings only through `tool/add_strings.py` (ar-EG, ar-EG-male, ar-SA, ar, en), then
  `python3 tool/make_male_arabic.py --adopt` and `--check`. No literal user-visible text in widgets, cubits or
  failures.
- **Sizes:** screen and page files stay under 300 lines, data sources under 400. Split by widget, not by layer.
- **Layers:** domain is pure Dart. Presentation never imports `data/`. Every action is one use case returning
  `Either<Failure, T>` through the shared executor. Streams are cancelled in `close()`.
- **Migrations:** every migration is append-only, `security definer` with `set search_path = ''`, takes the actor from
  the session, raises stable `P0001` keys, and is recorded in `docs/SUPABASE.md` in the same commit. Run `get_advisors`
  (security and performance) after each one.
- **Synced columns:** new synced columns go to `powersync/sync-config.yaml` **and** `lib/core/db/schema.dart` **and**
  the column constants in `lib/core/db/cols/`.
- **Errors:** every server error key maps to a plain message in the feature's strings. Offline-only failures show
  "Needs the internet" and keep the form's input.
- **UI:** only `App*` widgets and design tokens. Directional layout (start/end). At least 48 dp touch targets on
  tablet. Every interactive control has a semantic label and a stable `ValueKey`.
- **Gate:** after each story, run `flutter analyze lib test` (no new issues), `dart run tool/check_ui_rules.dart` and
  `bash tool/check_no_stubs.sh`.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task).
- **[Story]**: US1–US9 from spec.md.

---

## Phase 1: Setup

- [X] T001 Add column constants in `lib/core/db/cols/`:
  - `BranchesCols.address`, `phone` and `codeLockedAt` in `branches_cols.dart`;
  - `DevicesCols.lastSeenAt` in `devices_cols.dart`;
  - `PaymentMethodsCols.destAccountId` and `PaymentsCols.accountId` in `billing_cols.dart`.
- [X] T002 [P] Add the event key `branch_changed` in `lib/core/db/event_keys.dart`, and the audit action keys
  `branch_added`, `branch_changed`, `branch_turned_off` wherever audit actions are listed for the audit screen labels
  (`lib/features/audit/`).
- [X] T003 [P] Create the empty folders and barrel files `lib/features/setup/presentation/pages/` and
  `lib/features/setup/presentation/practice/`. Add the route parameter `page` to `AppRoutes.setup` in
  `lib/core/router/app_routes.dart` and read it in `lib/core/router/app_router.dart` (`?page=<SetupPage.name>`).

---

## Phase 2: Foundational (blocks every story)

- [X] T004 Write migration `supabase/migrations/20261130100400_clinic_rules_setup.sql` (M5). It patches
  `set_clinic_rules` by exact anchor to accept the top-level key `setup`:
  - `kind` must be one of "`solo, polyclinic, dental, sessions, with_cashier, charity, other`", else `invalid_input`;
  - `accepted` is merged as a set union; only the page names "`identity, branches, specialties, prices, doctors,
    booking_style, money, staff, finish`" are allowed;
  - `finished: true` sets `finished_at = now()` and `finished_by = actor` only when not already set;
  - `finished: false` is ignored.

  Permission `settings.clinic`. Record it in `docs/SUPABASE.md`.
- [X] T005 Rewrite `lib/features/setup/domain/setup_status.dart` per `contracts/domain-contract.md`:
  - `SetupPage` = `identity, branches, specialties, prices, doctors, bookingStyle, money, staff, finish` with
    `required` (all except `staff`, `finish`) and `hasDefault` (`identity`, `bookingStyle`, `money`);
  - `byName` maps the old names `basics → identity` and `work → bookingStyle`;
  - `SetupStatus` gets the inputs `kind`, `accepted`, `finishedAt`, `activeBranches`, `branchesWithoutCode`,
    `departmentsNeedingStyle`, `methodsWithoutDestination`, `deskMembers`;
  - `isPageDone` follows data-model.md §1 exactly;
  - add `missing`, `firstMissing` and `reviewMode`;
  - remove `confirmed` and `dismissed` from the clinic status (`dismissed` becomes a separate PC value).
- [X] T006 [P] Create `lib/features/setup/domain/clinic_kind.dart` with the enum
  `ClinicKind { solo, polyclinic, dental, sessions, withCashier, charity, other }`. Wire names come from
  `contracts/recipe-cases.json` (`with_cashier` for `withCashier`), with `fromWire` falling back to null.
- [X] T007 [P] Create `lib/features/setup/domain/rules/clinic_recipes.dart`:
  - `ClinicRecipe.of(ClinicKind?)` holds exactly the values in `contracts/recipe-cases.json` §recipes (null →
    `other`);
  - `staffFor({required int branches, required int doctors})`:
    - `per_extra_branch` = branches − 1;
    - `per_doctors: n` = ceil(doctors / n);
    - entries with count 0 are dropped;
  - `Recommended<T>.pick(saved, recipe)` returns `(value, isRecommended)`, and a saved value always wins.
- [X] T008 Update `lib/features/setup/domain/setup_access.dart`, or the `SetupAccess` class inside
  `setup_status.dart`, to the page-permission table in `contracts/domain-contract.md`:
  - identity, branches and money need `settings.clinic`;
  - specialties and prices need `catalog.manage`;
  - doctors needs `doctors.manage`;
  - bookingStyle needs `booking.settings` or `settings.clinic`;
  - staff needs `staff.manage`;
  - finish is always shown.
- [X] T009 Rewrite the SQL in `lib/features/setup/data/setup_datasource.dart`:
  - read `organizations.settings.setup` (`kind`, `accepted`, `finished_at`);
  - read the counts for active branches, branches without code, departments with active doctors and no
    department- or doctor-level `policy` row in `booking_policy_settings`, active non-cash `payment_methods` with
    null `dest_account_id`, and non-owner active members whose role has `appointments.manage` or `queue.manage`;
  - keep `setup_page` and `setup_dismissed` in `device_settings`;
  - drop `setup_confirmed`;
  - on first read, migrate a non-empty `setup_confirmed` to `set_clinic_rules` `setup.accepted` once (online), then
    delete it.
- [X] T010 Add use cases in `lib/features/setup/domain/setup_usecases.dart`, implemented in
  `lib/features/setup/data/setup_repo_impl.dart` through the existing clinic-rules write path:
  - `SetClinicKindUsecase`;
  - `AcceptSetupDefaultUsecase(SetupPage)`;
  - `FinishSetupUsecase`.
- [X] T011 Create the domain test `test/features/setup/setup_rules_test.dart`. It
  loads `specs/012-setup-wizard/contracts/recipe-cases.json` and asserts every case:
  - recipe values;
  - `Recommended.pick`;
  - `staffFor` counts;
  - plus a table of `SetupStatus.isPageDone` cases (one done and one not done per page).

  **This is the only Dart test file added for the setup feature.**

**Checkpoint**: the domain compiles, M5 is applied, and the rules test passes.

---

## Phase 3: User Story 1 · One guided session (Priority: P1) 🎯 MVP

**Goal**: the nine pages in order, with clinic-wide progress, resume on any PC, review mode after finishing, and the bar
opening the exact page.

**Independent Test**: quickstart Q1 and Q6:
1. Walk an empty clinic.
2. Stop halfway.
3. Resume on PC 2 at the first unfinished page.
4. After finishing, Settings › Set up your clinic opens in review mode.

- [X] T012 [US1] Split `lib/features/setup/presentation/setup_screen.dart` (865 lines) into:
  - `setup_screen.dart`: the frame, stepper, Back and Next, routing, `?page=`. Under 250 lines.
  - `widgets/setup_page_frame.dart`: the existing `_PageFrame`, `_Footer`, `_Stepper` and `_StepChip`, made public.
  - one page file per `SetupPage` under `presentation/pages/`.

  Existing bodies move unchanged into `specialties_page.dart`, `prices_page.dart`, `doctors_page.dart`,
  `money_page.dart`, `staff_page.dart` and `ready_page.dart`. Empty scaffolds go into `identity_page.dart`,
  `branches_page.dart` and `booking_style_page.dart` until their stories.
- [X] T013 [US1] Split `lib/features/setup/presentation/setup_work_page.dart` (423 lines):
  - the work mode and follow-up questions become `widgets/work_mode_question.dart` and
    `widgets/follow_up_question.dart` (used later by the booking style page, US6);
  - the "when does the patient owe the fee" question becomes `widgets/fee_due_question.dart` (used by the money
    page, US7);
  - the clinic-wide policy question is removed (US6 replaces it);
  - delete `setup_work_page.dart`.
- [X] T014 [US1] Next behaviour in `setup_screen.dart`:
  - when the page is `required` and not done, Next shows a one-line toast naming what is missing (keys per page in
    `SetupStrings`, for example "2 services have no price"), then moves on;
  - when the page `hasDefault` and is not done, Next calls `AcceptSetupDefaultUsecase`;
  - the header shows "Step n of N · about 20 minutes" (string key `setup.duration_hint`).
- [X] T015 [US1] Review mode in `setup_screen.dart`, when `status.reviewMode`:
  - no Back or Next;
  - the stepper shows all ticks and is tappable;
  - every page renders its saved values with in-place editing (each page reads `reviewMode` from the cubit state);
  - the title becomes "Your clinic setup".
- [X] T016 [US1] Update `lib/features/setup/presentation/setup_auto_open.dart`:
  - no auto-open when `finishedAt != null`;
  - clear the PC's `setup_dismissed` when `finishedAt` arrives;
  - **migrated-clinic prompt:** when the clinic has services > 0, doctors > 0 and bookings > 0 and no `finishedAt`,
    show one `AppDialog`, "Your clinic already works. Mark setup as finished?", with "Mark finished"
    (`FinishSetupUsecase`) and "Open the setup", instead of opening the guide.
- [X] T017 [US1] Update `lib/features/setup/presentation/setup_banner.dart`:
  - hidden in review mode and in practice mode;
  - the text "Setup: n steps left · Continue";
  - "Continue" opens `AppRoutes.setup` with `page=firstMissing`.
- [X] T018 [US1] Ready page summary in `lib/features/setup/presentation/pages/ready_page.dart`:
  - one row per page (done or missing, with "Change" or "Go");
  - pages hidden by `SetupAccess` show "Owner to finish";
  - the title "Your clinic is ready for its first patient" when nothing required is missing;
  - add a "Finish without practice" button calling `FinishSetupUsecase`, then go to the desk.

  Practice buttons come in US9.
- [X] T019 [P] [US1] Add every new page and its plain name to the Settings search index in
  `lib/features/settings/presentation/search/settings_search_index.dart`. Each entry opens
  `AppRoutes.setup?page=<name>` (FR-031).
- [X] T020 [US1] Add all US1 strings to `lib/core/strings/setup_strings.dart` with `tool/add_strings.py`:
  - the page titles and questions for all nine pages;
  - the missing-item toasts;
  - the duration hint;
  - review mode;
  - the migrated prompt.

  Then adopt the male-form Arabic.

**Checkpoint**: Q1 and Q6 pass, in Arabic and English, on desktop and tablet.

---

## Phase 4: User Story 2 · Clinic identity and "What kind of clinic" (Priority: P1)

**Goal**: name, phone, address, WhatsApp, logo, country and time on one page, ending with the situation question that
drives every recommended answer.

**Independent Test**: quickstart Q2. The receipt preview and the top bar show the new name, phone and logo. PC 2 shows
them after sync, and later pages read "Set up for: Polyclinic".

- [X] T021 [US2] Add `SaveClinicIdentityUsecase` and `ClinicIdentity` (entity) in
  `lib/features/setup/domain/`. Validation:
  - name (Arabic) 2–60 characters, required;
  - English name ≤ 60, optional;
  - patient phone 8–15 digits, required;
  - address ≤ 200, optional;
  - WhatsApp E.164 (`+` and 8–15 digits), optional, with "same as phone".

  Implement it in `setup_repo_impl.dart`:
  - `organizations.name` through the existing organization write path;
  - `brand.{name_en, phone, address}` through the brand write path used by the money settings cubit;
  - `patient_whatsapp` through `set_clinic_rules`.
- [X] T022 [US2] Build `lib/features/setup/presentation/pages/identity_page.dart`:
  - the form fields above;
  - the logo picker reusing the money settings logo upload (online only, with a "Needs the internet" message
    otherwise; the file is validated as an image under 1 MB, and a bad file keeps the old logo with a plain message);
  - a small receipt preview card (name, phone, logo);
  - the existing country and time block moved here from the old basics body.
- [X] T023 [US2] Add the "What kind of clinic is this?" block at the end of `identity_page.dart`:
  - seven `AppChoiceCard`s with SVGs `assets/images/clinic_kinds/{solo,polyclinic,dental,sessions,with_cashier,charity,other}.svg`
    (drawn in the design-system line style, light and dark safe);
  - selecting one calls `SetClinicKindUsecase`;
  - add the assets to `pubspec.yaml`.
- [X] T024 [P] [US2] Add a "Set up for: {kind} · Change" chip in `widgets/setup_page_frame.dart`, shown on every page
  after identity when `kind != null`. "Change" jumps to the identity page's kind block.
- [X] T025 [P] [US2] Add situation-aware wording: one string key per kind for the front-desk noun
  (`setup.front_noun.<kind>`: "your assistant", "your receptionists", …) in `setup_strings.dart`. Use it in the staff
  and ready pages.
- [X] T026 [US2] Add the US2 strings (fields, hints, errors, the seven kind names and one-line descriptions) with
  `tool/add_strings.py`.

**Checkpoint**: Q2 passes.

---

## Phase 5: User Story 3 · Branches and the PCs in each (Priority: P1)

**Goal**: the owner adds, renames and turns off branches within the licence, with locked codes and the PC list.

**Independent Test**: quickstart Q3. Add a second branch. A third is refused by the licence. A new PC in the branch gets
letter "A". Audit rows exist.

- [X] T027 [US3] Write migration `supabase/migrations/20261130100000_branches_owner.sql` (M1):
  - **Columns:**
    - `branches.address text null` "Up to 200 characters";
    - `branches.phone text null` "8–15 digits";
    - `branches.code_locked_at timestamptz null` "never cleared";
    - `subscriptions.max_branches int null check (max_branches is null or max_branches >= 1)`.
  - **`manage_branch(p_action, p_branch, p_name, p_code, p_address, p_phone, p_active) returns uuid`**, exactly per
    `contracts/server-contract.md`:
    - permission `settings.clinic`;
    - errors `not_permitted`, `invalid_input`, `branch_code_taken`, `branch_code_locked`, `branch_limit` (counted
      against the latest subscription's `max_branches`), `last_active_branch`;
    - writes the audit rows `branch_added`, `branch_changed` (old and new for changed fields) and
      `branch_turned_off`, plus the event `branch_changed`.
  - **Triggers `branches_lock_code`:** after insert on `queue_tickets`, `invoices`, `payments` and `contacts`, run
    `update branches set code_locked_at = now() where id = new.branch_id and code_locked_at is null`.
  - **Backfill:** `code_locked_at` for branches that already have any of those rows.
  - **Admin:** patch `admin_set_subscription` by anchor to accept `max_branches`.

  Record it in `docs/SUPABASE.md`.
- [X] T028 [P] [US3] Add `address`, `phone` and `code_locked_at` to the `branches` select and `last_seen_at` to the
  `devices` select in `powersync/sync-config.yaml`. Add the same columns to `lib/core/db/schema.dart`.
- [X] T029 [P] [US3] Add a "Branches allowed" number field (empty = no limit) to the subscription form in
  `admin/index.html`, sending `max_branches`. Rebuild with `python3 tool/build_admin_site.py`.
- [X] T030 [P] [US3] Create `lib/features/setup/domain/rules/branch_rules.dart` per `contracts/domain-contract.md`:
  - `suggestCode(name, takenCodes)`: 2–4 Latin capitals from an Arabic-to-Latin table, never a taken code, with the
    fallbacks `BR`, `BRA`, `BRB`…;
  - `validate(name, code, phone, address)` with the server limits;
  - `canChangeCode(lockedAt)`;
  - `canTurnOff(activeCount)`.
- [X] T031 [US3] Create `lib/features/setup/data/branch_remote.dart` (calls `manage_branch`, maps each error key to a
  `Failure` with a message key) and `WatchBranchesWithDevicesUsecase`. The latter is a live local query of branches
  with their devices (code letter, name, `last_seen_at`) and the doctors working in each, from `doctor_periods`.
  Implement both through a new `BranchRepo` in `lib/features/setup/data/branch_repo_impl.dart`, registered in
  `lib/core/utils/services_locator.dart`.
- [X] T032 [US3] Build `lib/features/setup/presentation/pages/branches_page.dart`:
  - a branch card per branch (name, code with a lock icon when locked, address, phone, PC chips
    "A · Reception · seen 2 min ago");
  - an empty-PC line;
  - "Add branch" and "Edit" open `widgets/branch_sheet.dart`, with the suggested code, validation, the licence
    message, the locked-code hint and "Needs the internet" offline with the input kept;
  - "Turn off" confirms with the "Dr X still works here" list;
  - a single-branch clinic is done at once.

  The cubit is `presentation/manager/branches_cubit.dart`.
- [X] T033 [US3] Add the US3 strings, including every error message, with `tool/add_strings.py`.

**Checkpoint**: Q3 passes. pgTAP for `manage_branch` comes in T073.

---

## Phase 6: User Story 4 · Specialties bring services, diagnoses and a department (Priority: P1)

**Goal**: ticking a specialty brings services and diagnoses once, creates its department, and unticking keeps used
items.

**Independent Test**: quickstart Q4.

- [X] T034 [US4] Update `assets/presets/clinic_catalog.json` to `version: 2`:
  - add `diagnoses: [{key, names: {ar, en}}]` with 20–40 common diagnoses for each of the 10 specialties;
  - add the specialty `cardiology` (about 10 services and about 25 diagnoses);
  - add the entry `other` with no services, no diagnoses and `"typed_name": true`.

  Keys follow `<specialty>.<snake_name>`. Arabic in Egyptian clinic wording.
- [X] T035 [US4] Update `lib/features/catalog/domain/entities/preset.dart`: parse `diagnoses` into
  `List<PresetDiagnosis>` and `typed_name`. Version 1 files parse with empty diagnoses.
- [X] T036 [US4] Update `lib/features/catalog/domain/rules/preset_merge.dart`:
  - the plan gains `diagnosesToAdd`, written as `catalog_items(kind='diagnosis', department_id, preset_key)`, and
    never duplicates by `preset_key`;
  - add an untick plan with `toTurnOff` (unused items: `is_active = 0`) and `usedKept` (items with any appointment,
    visit item or invoice line: turned off, counted for the message);
  - the department is turned off only when it has no active doctor.

  Implement the writes in the catalog local datasource used by `ChooseSpecialtiesCubit`.
- [X] T037 [US4] Update `lib/features/catalog/presentation/choose_specialties_screen.dart` and its cubit so they can
  be embedded in `pages/specialties_page.dart`:
  - each tile shows "12 services · 30 diagnoses";
  - "Other" asks for the department name;
  - after ticking, an inline review with Services and Diagnoses tabs offers untick, rename and "+ Add";
  - unticking a used specialty shows "{item} was used in n visits. It is turned off, not deleted."
- [X] T038 [US4] Add the test cases for diagnoses, re-tick without duplicates, and untick with used items to the
  existing catalog rules test `test/features/catalog/preset_merge_test.dart` (create it if missing). **This is the
  only catalog test change.**
- [X] T039 [US4] Add the US4 strings with `tool/add_strings.py`.

**Checkpoint**: Q4 passes. P1 is complete, and this is the MVP demo point.

---

## Phase 7: User Story 5 · Prices in one go, then exceptions (Priority: P2)

**Goal**: unpriced services highlighted, "Set all to…" and "Raise / lower by %" with a preview, and branch and doctor
exceptions in one sheet.

**Independent Test**: quickstart Q5.

- [X] T040 [US5] Add `BulkChangePlan.setAll({services, price, step})` in
  `lib/features/catalog/domain/rules/bulk_plan.dart`:
  - every service gets `price` rounded by `step`, unpriced ones included;
  - `price` must be > 0, else `ValidationFailure(field: 'price', messageKey: 'catalog.validation.price_positive')`.
- [X] T041 [P] [US5] Add `SetDoctorPriceUsecase` in `lib/features/catalog/domain/usecases/set_doctor_price_usecase.dart`,
  mirroring `SetBranchPriceUsecase`:
  - an `item_prices` row with `doctor_id` and null `branch_id`;
  - removal is a soft delete;
  - writes a `price_changes` row with old and new.
- [X] T042 [US5] Update `lib/features/catalog/presentation/bulk_change_sheet.dart` with a mode toggle "Set all to…" /
  "Raise / lower by %". Both show the old → new preview table before Save, and rounding follows the clinic money rule.
- [X] T043 [US5] Create `lib/features/catalog/presentation/price_exceptions_sheet.dart`:
  - lists the service's branch and doctor prices, with "+ Branch price" and "+ Doctor price";
  - each row can be edited or removed;
  - shows which price wins (doctor over branch over clinic, from `PriceResolver`).
- [X] T044 [US5] Embed the price entry in `pages/prices_page.dart`:
  - groups per specialty;
  - unpriced rows highlighted, with a count in the group header;
  - a group menu with the bulk sheet;
  - "Exceptions (n)" on each row opens the exceptions sheet.
- [X] T045 [US5] Add the US5 strings with `tool/add_strings.py`.

**Checkpoint**: Q5 passes.

---

## Phase 8: User Story 6 · How each doctor takes patients (Priority: P2)

**Goal**: five picture cards per department with a per-doctor override, the follow-up per style, and the work mode and
follow-up rule here, all writing the existing policy tree.

**Independent Test**: quickstart Q7. The advanced booking policies screen shows the same values.

- [X] T046 [US6] Add `SetBookingStyleUsecase({level: department|doctor, scopeId, policy})` in
  `lib/features/setup/domain/setup_usecases.dart`. It calls the existing `set_booking_policy()` write path (key
  `policy`), and clearing an override soft-deletes the doctor row.
- [X] T047 (done with icons, no SVG package; see backlog) [P] [US6] Add five SVGs to `assets/images/booking_styles/`, one each for `fixed_time`, `mixed`, `period`,
  `booking_order` and `walk_in` (design-system line style, light and dark safe), and register them in `pubspec.yaml`.
- [X] T048 [US6] Build `lib/features/setup/presentation/pages/booking_style_page.dart`:
  - one row per department with five `AppChoiceCard`s;
  - the recipe card marked "(recommended for {kind})" through `Recommended.pick`;
  - doctors listed under each department with the effective style (from the existing policy resolver), "Change"
    (a doctor override, shown as "Own style") and "Follow department";
  - the cubit is `presentation/manager/booking_style_cubit.dart`.
- [X] T049 [US6] Follow-ups in `booking_style_page.dart`:
  - "In periods" opens the doctor's periods editor prefilled with the recipe's period names and hours, for doctors
    without periods;
  - "By booking number" shows an inline number field "How many bookings in one period?" writing `period_max` at the
    same level (range 1–200, recommended from the recipe);
  - "At a fixed time" writes the recipe `slot_minutes` only when none is set.
- [X] T050 [US6] Place `widgets/work_mode_question.dart` and `widgets/follow_up_question.dart` (from T013) under the
  doctors list on the booking style page. Pre-select them with `Recommended.pick` from the recipe. They are unchanged
  settings.
- [X] T051 [US6] Add the US6 strings with `tool/add_strings.py`.

**Checkpoint**: Q7 passes.

---

## Phase 9: User Story 7 · Payment methods and where the money goes (Priority: P2)

**Goal**: common Egyptian methods, each non-cash method linked to an account, the payment snapshot, and account totals.

**Independent Test**: quickstart Q8. The cash day counts drawer money only, and the account totals show the rest.

- [X] T052 [US7] Write migration `supabase/migrations/20261130100100_payment_destinations.sql` (M2):
  - `payment_methods.dest_account_id uuid null`:
    - FK `(dest_account_id, org_id) → cash_accounts (id, org_id)`;
    - check that it is null when `kind = 'cash'`;
  - `payments.account_id uuid null`, FK to `cash_accounts`;
  - patch `merge_row` by anchor:
    - accept `dest_account_id` on `payment_methods` with `settings.clinic`, referencing an active non-drawer account
      of the same clinic, else `invalid_input`;
    - accept `account_id` on the payment insert;
    - on a mismatch with the method's current destination, or its destination within the last 24 hours from
      `audit_log`, **keep the row** and insert `review_flags` kind `payment_account_mismatch`;
  - audit row `payment_destination_changed` on a destination change;
  - view `account_money(org_id, account_id, day, total_minor)` over non-cash payments with RLS-safe
    `security_invoker`.

  Record it in `docs/SUPABASE.md`.
- [X] T053 [P] [US7] Add `dest_account_id` to `payment_methods` and `account_id` to `payments` in
  `powersync/sync-config.yaml` and `lib/core/db/schema.dart`.
- [X] T054 [US7] Write the snapshot at collection in `lib/features/billing/data/datasources/local_billing_datasource.dart`:
  set `payments.account_id` to the chosen method's `dest_account_id` (null for cash) inside the same transaction as
  the payment insert. Add the field to `lib/features/billing/data/models/billing_models.dart` and the payment entity.
- [X] T055 [US7] Add `SetMethodDestinationUsecase` in `lib/features/settings/domain/usecases/settings_usecases.dart`
  (a `merge_row` write on `payment_methods`). On the payment methods list in
  `lib/features/settings/presentation/money_settings_screen.dart`, each non-cash method gets a "Where does this money
  go?" dropdown of the active non-drawer accounts, with "+ Add account" (bank, owner, wallet, safe) inline.
  Recommended accounts: InstaPay, card and bank transfer → bank; wallets → owner wallet.
- [X] T056 [US7] Build `lib/features/setup/presentation/pages/money_page.dart`:
  - the method list with the common Egyptian methods (Cash ticked; Card, InstaPay, Vodafone Cash, other wallets,
    bank transfer; "Add another");
  - the destination per method (the same widget as T055);
  - the cash line "Cash goes to the drawer of the PC that takes it. Each PC has its own day.";
  - `widgets/fee_due_question.dart` (from T013), pre-selected from the recipe;
  - the existing receipt basics.
- [X] T057 [P] [US7] Show the account totals (today, from the `account_money` view when online, otherwise "Needs the
  internet") as a section on the owner's money overview in `lib/features/cash/presentation/`.
- [X] T058 [US7] Add the US7 strings with `tool/add_strings.py`.

**Checkpoint**: Q8 passes.

---

## Phase 10: User Story 8 · Staff who can actually sign in (Priority: P2)

**Goal**: role presets for every situation, a recipe-driven suggestion, a print slip, and Ready / Not signed in yet.

**Independent Test**: quickstart Q9, plus Q10 and Q14 for the room assistant and cashier staff flows.

- [X] T059 [US8] Write migration `supabase/migrations/20261130100200_role_presets_assistant_cashier.sql` (M3):
  - insert the roles `room_assistant` (مساعد/ة غرفة الكشف / Room assistant) with permissions
    "`patients.view`, `patients.create`, `queue.manage`, `visits.record`";
  - insert `cashier` (خزنة / Cashier) with "`patients.view`, `billing.collect`, `cash.manage`" and `max_discount_pct`
    equal to the receptionist's (10);
  - both `is_system = false`, for every clinic lacking that `key`;
  - patch the preset lists in `create_clinic` and `admin_create_clinic` by anchor.

  Record it in `docs/SUPABASE.md`.
- [X] T060 [US8] Write migration `supabase/migrations/20261130100300_staff_readiness.sql` (M4):
  - `staff_readiness() returns table(member_id uuid, ready boolean, first_device_at timestamptz)` for the caller's
    clinic;
  - ready = `must_change_password = false and exists(member_devices)`;
  - an empty set without `staff.manage`.

  Record it in `docs/SUPABASE.md`.
- [X] T061 [US8] Create `lib/features/setup/data/readiness_remote.dart` and `WatchStaffReadinessUsecase`:
  - online, it calls the RPC and caches the result in `device_settings` key `staff_readiness_cache` (JSON with
    `checked_at`);
  - offline, it emits the cache with its time.
- [X] T062 [US8] Add the role one-liners (Reception, Room assistant, Cashier, Branch manager, Accountant) to the role
  picker in `lib/features/settings/presentation/widgets/member_sheet.dart`, with Reception marked recommended. Add a
  "Print slip" action next to "Copy" on the one-time temporary password panel: a small printout with the clinic name,
  username, temporary password and "Choose your own password and PIN at first sign-in", through the existing receipt
  printer service.
- [X] T063 [US8] Build `lib/features/setup/presentation/pages/staff_page.dart`:
  - the recipe suggestion line ("For a Dental centre with 4 doctors we suggest 1 receptionist and 2 room assistants",
    from `ClinicRecipe.staffFor`), with "Add" opening the member sheet with that role chosen;
  - the member list with "Ready" or "Not signed in yet" (and "last checked hh:mm" offline);
  - the warning "Nobody but you can work the desk." when `deskMembers == 0`, shown again on the ready page.
- [X] T064 [US8] Add the US8 strings with `tool/add_strings.py`, including the role names for the permission catalogue
  in `lib/core/strings/permission_strings.dart` where role labels are shown.

**Checkpoint**: Q9 passes.

---

## Phase 11: User Story 9 · Practice run, then "Start for real" (Priority: P2)

**Goal**: a practice copy of the PC's database, the real screens with hints, a watermark, and a clean return. "Start for
real" works offline.

**Independent Test**: quickstart Q9b and Q9c. Zero practice rows anywhere afterwards, and the first real numbers are
unused.

- [X] T065 [US9] Create `lib/core/db/practice_sandbox.dart`:
  - `start()`:
    1. writes `practice_started_at` in the real `device_settings`;
    2. runs `SELECT sqlcipher_export('practice')` after `ATTACH DATABASE '<dir>/practice.db' AS practice KEY '<same key>'`
       (if the PowerSync opener exposes no raw handle, copy the file with the WAL checkpointed);
    3. returns the path.
  - `discard()` closes and deletes `practice.db`, `-wal` and `-shm`, and clears `practice_started_at`.
  - `cleanupOnStart()` deletes a leftover file when `practice_started_at` is set.

  Reuse `DatabaseOpener.openAt` (`lib/core/db/database_opener.dart`) to open the copy **without** connecting sync.
- [X] T066 [US9] Create `lib/core/app/app_scope.dart`:
  - a root widget holding a `Key` and `isPractice`;
  - `relaunch({required bool practice})`:
    1. awaits `getIt.reset(dispose: true)`;
    2. reruns the service locator setup (`lib/core/utils/services_locator.dart`) with the practice database from
       `PracticeSandbox` or the real one;
    3. never connects sync in practice;
    4. changes the key to rebuild the app.

  Wrap the app root in `lib/main.dart` (or the current root widget). Call `PracticeSandbox.cleanupOnStart()` before
  the first setup.
- [X] T067 [P] [US9] Expose `isPractice` as a `PracticeMode` value registered in the service locator. Read it in:
  - the receipt printer (diagonal watermark "Practice — not a receipt");
  - the voice announcer (prefix nothing; no change needed beyond allowing calls);
  - `SetupBanner` (hidden);
  - the sync status indicator ("Practice · not syncing").
- [X] T068 [US9] Create `lib/features/setup/presentation/practice/practice_bar.dart`, an orange top bar on every screen
  in practice mode: "Practice · nothing here is real" and "Stop practice" (confirm, then
  `AppScope.relaunch(practice: false)`, then `discard()`). Insert it in the shell layout.
- [X] T069 [US9] Create `lib/features/setup/presentation/practice/practice_hints.dart`:
  - a docked hint card with the six fixed steps (register "Practice patient", book with any doctor, check in, call,
    record the visit, collect);
  - each step's "Next" is enabled by a live local query (a contact named with the practice prefix exists, an
    appointment exists, a ticket exists, the ticket was called, a visit exists, a payment exists);
  - "Skip step";
  - the end card "Well done. Start for real?" with "Start for real" and "Practice again".

  `StartPracticeUsecase` and `StopPracticeUsecase` go in `setup_usecases.dart`.
- [X] T070 [US9] Wire the ready page (`pages/ready_page.dart`):
  - "Practice with a pretend patient" → `StartPracticeUsecase`, then open the desk with hints;
  - "Start for real" (in practice: relaunch to the real database, discard, then `FinishSetupUsecase` on the real
    database; outside practice: `FinishSetupUsecase` directly), then open the desk;
  - it works offline.
- [ ] T071 [US9] Align the pre-registration notice text in `lib/features/sign_in/presentation/practice_data_screen.dart`
  with the sandbox wording ("Practice on this PC is never sent to the clinic"). The behaviour is unchanged
  (`clearSyncedData`).
- [X] T072 [US9] Add the US9 strings with `tool/add_strings.py`.

**Checkpoint**: Q9b and Q9c pass on Windows and on the Android tablet: no leaked stream, the real file is untouched
during practice, and the practice file is gone afterwards.

---

## Phase 12: Polish and cross-cutting

- [X] T073 Create the pgTAP file `supabase/tests/012_setup.sql`:
  - `manage_branch`: permission, `branch_limit`, `branch_code_taken`, `branch_code_locked` after a ticket,
    `last_active_branch`, audit row written;
  - `staff_readiness`: another clinic's members are never returned;
  - the payment with a wrong `account_id` is kept and flagged.

  **This is the only server test file.**
- [X] T074 [P] Update the user-facing docs: `docs/SUPABASE.md` index (M1–M5), the Master Plan §7.1 status line, and
  `docs/backlog.md` with the deferred ideas (self-signup, data import 7.14, packages 017, guided steps engine 013,
  per-branch clinic names).
- [ ] T075 [P] Accessibility and keyboard pass on the nine pages:
  - Tab order follows the visual order;
  - Enter triggers Next;
  - Escape closes the sheets;
  - every picture card has a semantic label naming the choice and "recommended" when it is.
- [ ] T076 Performance check per plan Technical Context:
  - each page opens in under 200 ms;
  - ticking a specialty with 30 services and 40 diagnoses writes in under 1 s (one transaction);
  - practice start takes under 5 s on a pilot-size database.

  Fix any query without an index.
- [ ] T077 Run the clinic situation walks Q10–Q15 and the offline test Q16 from `quickstart.md`, each with a fresh
  empty clinic and every recommended answer accepted. Note any recipe value the walk shows to be wrong, and fix it in
  `clinic_recipes.dart` and `recipe-cases.json` together.
- [ ] T078 Final gate:
  - `flutter analyze lib test`: no new issues;
  - `dart run tool/check_ui_rules.dart`;
  - `bash tool/check_no_stubs.sh`;
  - `python3 tool/make_male_arabic.py --check`;
  - `flutter test test/features/setup test/features/catalog`.

  Then mark the quickstart sign-off.

- [X] T079 [P] Gulf country profiles (owner request "Egypt and Gulf countries"): add `QA`, `BH` and `OM` to
  `specs/009-full-patient-profile/contracts/country-profiles.json`:
  - dial codes `+974`, `+973`, `+968`;
  - mobile patterns `^[3567][0-9]{7}$`, `^3[0-9]{7}$`, `^[79][0-9]{7}$`;
  - currencies `QAR`, `BHD`, `OMR`;
  - national ID: QID 11 digits, CPR 9 digits, Omani civil ID up to 9 digits;
  - `hijri_default` false.

  Regenerate `lib/core/region/country_profiles.g.dart` with `dart run tool/gen_country_profiles.dart`, and write a
  migration patching `public._country_profile` so the server knows the same three. Record it in `docs/SUPABASE.md`.
- [X] T080 Country-aware payment method suggestions: create `lib/features/setup/domain/rules/payment_presets.dart`
  mapping the clinic country to the methods the money page lists (codes within the server check
  `^(cash|card|instapay|wallet|c_[a-z0-9]{4,12})$`):

  | Country | Methods |
  |---|---|
  | EG | cash, card, instapay, wallet (Vodafone Cash), `c_banktr` |
  | SA | cash, card (mada), `c_applepay`, `c_stcpay`, `c_banktr` |
  | AE | cash, card, `c_applepay`, `c_banktr` |
  | KW | cash, `c_knet`, card, `c_banktr` |
  | QA | cash, card, `c_banktr` |
  | BH | cash, card, `c_benefit`, `c_banktr` |
  | OM | cash, card, `c_banktr` |

  Each entry has a `kind`, Arabic and English names, and a recommended destination kind. The money page (T056) uses
  it.

---

## Dependencies and execution order

- **Phase 1 → Phase 2 → stories.**
- **US1 depends on Phase 2.** Every later story fills a page scaffold that US1 creates.
- **US2** comes right after US1, because it saves `kind`, which drives the recommended values in US6, US7 and US8.
- **US3, US4 and US5 are independent of each other** after US1. US5 needs US4's services to show anything.
- **US6** needs doctors (existing page) and benefits from US4's departments.
- **US7** is independent after US1 (its migration M2 stands alone).
- **US8** is independent after US1 (M3 and M4).
- **US9** needs the ready page from US1. It can run in parallel with US3–US8, but is best done last, so the practice
  walk covers every page.
- **Polish** comes after all stories.

## Parallel examples

- **Phase 2:** T006 and T007 in parallel, then T005, T008 and T009.
- **US3:** T028, T029 and T030 in parallel after T027.
- **US5:** T040 and T041 in parallel.
- **US7:** T053 and T057 in parallel after T052.
- **Across stories, once US1 and US2 are in:** US3 (branches), US4 (specialties), US7 (money) and US8 (staff) touch
  different files and can be built by separate agents.

## Implementation strategy

1. **MVP (P1):**
   1. Phases 1–2.
   2. US1, with the nine-page guide, clinic progress and review mode.
   3. US2, with identity and the clinic kind.
   4. US3, branches.
   5. US4, specialties with diagnoses.

   Demo it: an empty clinic reaches the ready page with its name, branches and catalog, resumable on any PC.
2. **Increment 2:** US5 (prices) and US6 (booking style). The clinic can now book correctly per doctor.
3. **Increment 3:** US7 (money destinations) and US8 (staff). The clinic can collect and staff can sign in.
4. **Increment 4:** US9 (practice and "Start for real"). Then the polish phase and the situation walks.

## Task counts

| Phase | Tasks |
|---|---|
| Setup | 3 |
| Foundational | 8 |
| US1 | 9 |
| US2 | 6 |
| US3 | 7 |
| US4 | 6 |
| US5 | 6 |
| US6 | 6 |
| US7 | 7 |
| US8 | 6 |
| US9 | 8 |
| Polish | 8 |
| **Total** | **80** |

There are 3 test tasks in all (T011, T038, T073).
