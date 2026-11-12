# Tasks: Booking and Queue (slice 004)

**Input**: `specs/004-booking-queue/` — [spec.md](spec.md), [plan.md](plan.md), [research.md](research.md),
[data-model.md](data-model.md), [contracts/](contracts/), [quickstart.md](quickstart.md)

**Who implements**: written for **Claude Sonnet 5.5** (`/model claude-sonnet-5-5`), one phase at a time.
Each task names the file to write and an existing file to copy the pattern from. Where a task says
"review with Opus", switch to `/model claude-opus-5-5` for that task only.

**Tests — kept small on purpose** (owner's request, to save tokens): only the tests that guard what
breaks silently. These are the queue and booking rules, one offline data test, the locator test, one
widget flow (book → arrive → call next) and one short pgTAP file. There are no goldens and no test per
screen. This meets constitution Principle X's floor (the rules, the offline test, one widget test for
the main flow) and nothing more.

## Rules for the implementer (read once)

- **Branch**: work and push on `claude/stoic-gates-nedwap`. Never push to `main`. No pull request
  unless asked.
- **Before every commit**, run the gate in this order, in the background if it is slow:
  `dart format --set-exit-if-changed .`, `flutter analyze` (no issues), `dart run tool/check_ui_rules.dart`,
  `bash tool/check_no_stubs.sh`, `flutter test`. The 8 known stale golden failures in
  `test/goldens/lock_components_test.dart` and `test/goldens/slice2_screens_test.dart` are expected
  until the owner regenerates them. Any other failure must be fixed.
- **Commit trailer**: end every commit message with
  `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` and the session line the system gives.
- **Strings**: no visible text in widgets, cubits or failures. Add keys with
  `python3 tool/add_strings.py lib/core/strings/<x>_strings.dart <Class> rows.json`. A row is
  `[ConstName, dotted.key, english, arabic]`. Arabic is Egyptian, written for a female receptionist
  ("احجزي", "اختاري"). Then add glossary rows to `docs/glossary.md` (same table format as the slice 003
  section).
- **Server changes**: write the migration file in `supabase/migrations/` first, then apply the same
  SQL to the dev project `cusbnavrvygblecvqlcj` with the Supabase MCP `apply_migration`. Then run
  `get_advisors` (security and performance) and check there is no new ERROR. pgTAP runs through
  `python3 tool/pgtap_wrap.py supabase/tests/booking_security.test.sql` and MCP `execute_sql`. The
  result comes back as an exception whose text is the TAP output; every line must be `ok`.
- **Registration**: every new use case, repository and data source is registered in
  `lib/core/utils/services_locator.dart`, and every new use case class is added to the second test of
  `test/core/utils/services_locator_test.dart`. Slice 003 froze for a day because of a missing
  registration.
- **Patterns to copy** (slice 003):
  - data source: `lib/features/doctors/data/datasources/local_doctors_datasource.dart`
    (transactions, `Uuid().v4()`, `DeterministicId.of`, `_auditRow`, `tx.insertEvent`);
  - repository: `lib/features/doctors/data/repo/doctors_repo_impl.dart` (`execute`, `executeStream`);
  - use cases: `lib/features/doctors/domain/usecases/period_usecases.dart` (permission check first,
    then validation);
  - cubits: `lib/features/doctors/presentation/manager/doctor_cubits.dart` (`StreamCubit`);
  - wall-clock times: `lib/features/doctors/data/models/schedule_model.dart` (`HH:MM`, dates);
  - clinic time: `lib/core/utils/clinic_time.dart` (`ClinicTime.at`);
  - local counters: `lib/core/utils/numbering_service.dart`.
- **Widgets**: only `lib/core/widgets/*` (AppButton, AppSelect, AppTabs, AppTable, AppSideSheet,
  AppDialog, AppTimeField, AppMoneyField, AppCheckbox, AppStatusChip, AppEmptyState, AppPageHeader,
  AppWeekGrid, `showAppReasonDialog`, AppToast). Use directional padding only. The UI rules script
  checks this.
- **Widget tests**: use fakes (copy `test/features/doctors/presentation/doctors_screen_test.dart`).
  Pass `settle: false` to `pumpApp` and pump fixed durations. Never mount the real PowerSync database
  in a widget test, because its live queries never return under the test clock.

## Format: `[ID] [P?] [Story] Description`

`[P]` means the task can run in parallel with other `[P]` tasks of the same phase (different files).

---

## Phase 1: Setup

- [X] T001 Add the route constants `calendar = '/calendar'` and `queue = '/queue'` to `lib/core/router/app_routes.dart`, and remove `'calendar'` and `'queue'` from `soonSections` in the same file.
- [X] T002 [P] Create the empty feature folders with a `.gitkeep`: `lib/features/booking/{domain/{entities,rules,params,repo,usecases},data/{datasources,models,repo},presentation/{manager,widgets}}` and `lib/features/queue/` with the same layout, plus `lib/core/region/`.
- [X] T003 [P] Create `lib/core/strings/booking_strings.dart` (`abstract class BookingStrings {}`) and `lib/core/strings/queue_strings.dart` (`abstract class QueueStrings {}`) with a one-line doc comment each, like `lib/core/strings/doctors_strings.dart`.

---

## Phase 2: Foundational (blocks every story)

### Server (review the whole group with Opus before applying)

- [X] T004 Migration `supabase/migrations/20261113100000_create_doctor_booking_settings.sql`. Table `public.doctor_booking_settings` with the common columns of `20261112110700_create_doctor_schedules.sql` (`id uuid primary key`, `org_id`, `created_at`, `updated_at`, `created_by`, `updated_by`, `device_id`, `deleted_at`, `server_received_at`, `field_times`). Columns:
  - `doctor_id uuid not null`, same-clinic FK `(doctor_id, org_id)` → `doctors (id, org_id)`, unique live `(org_id, doctor_id)`;
  - `mode text not null check (mode in ('fixed_time','walk_in','mixed'))`;
  - `queue_rule text not null default 'first_due' check (queue_rule in ('first_due','booked_when_due','booked_always'))`;
  - `default_minutes smallint not null default 30 check (default_minutes between 5 and 480 and default_minutes % 5 = 0)`;
  - `max_per_period smallint check (max_per_period is null or max_per_period between 1 and 500)`;
  - `allow_over boolean not null default false`;
  - `late_after_min smallint not null default 15 check (late_after_min between 0 and 240)`;
  - `follow_up_days smallint not null default 14 check (follow_up_days between 0 and 365)`.

  Also: the stamp trigger, RLS enabled, and a select policy `org_id in (select public.my_org_ids())`.
- [X] T005 Migration `20261113100100_create_appointments.sql`: table `public.appointments` with the common columns, and:
  - `branch_id`, `doctor_id`, `contact_id` as same-clinic FKs (`contacts` for `contact_id`), and `item_id uuid` null, FK to `catalog_items`;
  - `kind text not null check (kind in ('new','follow_up','walk_in','urgent'))`;
  - `source text not null default 'desk' check (source in ('desk','phone','landing_page','whatsapp'))`;
  - `date date not null`, and `starts text`, `ends text`, each `check (x ~ '^([01][0-9]|2[0-3]):[0-5][05]$')`;
  - `check ((kind = 'walk_in' and starts is null and ends is null) or (kind <> 'walk_in' and starts is not null and ends is not null))`;
  - `status text not null check (status in ('booked','confirmed','arrived','in_room','done','no_show','cancelled'))`;
  - `cancel_reason_code text`, `cancel_reason_text text check (char_length(cancel_reason_text) <= 200)`;
  - `confirm_state text not null default 'none' check (confirm_state in ('none','confirmed','no_answer'))`, `confirm_at timestamptz`, `confirm_by uuid references members`;
  - `notes text check (char_length(notes) <= 500)`.

  Indexes `(org_id, branch_id, date)`, `(org_id, doctor_id, date)` and `(org_id, contact_id, date)`, the stamp trigger, RLS and a select policy.
- [X] T006 Migration `20261113100200_create_queue_tickets.sql`: table `public.queue_tickets` with the common columns, and:
  - `appointment_id` same-clinic FK → `appointments`, unique live `(org_id, appointment_id)`;
  - `branch_id`, `doctor_id`, `contact_id`, and `date date not null`;
  - `ticket_no text not null check (ticket_no ~ '^[A-Z]{1,2}-[0-9]+$')`, unique live `(org_id, branch_id, date, ticket_no)`;
  - `due_key double precision not null`, and `urgent`, `booked_on_time` and `pinned` (`boolean not null default false`);
  - `status text not null check (status in ('waiting','called','in_room','done','left','undone'))`;
  - `arrived_at`, `called_at`, `in_room_at` and `done_at` (`timestamptz`).

  Index `(org_id, branch_id, date)`, the stamp trigger, RLS and a select policy.
- [X] T007 Migration `20261113100300_create_queue_moves.sql`: insert-only `public.queue_moves`. Copy the shape and policies of `20261112110300_create_price_changes.sql`. Columns:
  - `ticket_id` and `appointment_id` as same-clinic FKs;
  - `action text not null check (action in ('move','urgent','not_urgent','called_later','undo_arrival'))`;
  - `from_key double precision`, `to_key double precision`;
  - `reason_code text`, `reason_text text check (char_length(reason_text) <= 200)`, and `check (action in ('called_later','not_urgent') or reason_code is not null)`;
  - `moved_by uuid not null references members`, `at timestamptz not null`.

  Insert policy: `has_permission(org_id,'queue.manage') and moved_by = my_member_id(org_id)`. Add the `forbid_change` trigger.
- [X] T008 Migration `20261113100400_extend_merge_row_booking.sql`: `create or replace function public.merge_row` from `20261112110900_create_merge_row.sql`, with three changes:
  - add the whitelist cases from `contracts/server-contract.md` for `doctor_booking_settings` (`doctors.manage`), `appointments` and `queue_tickets` (`queue.manage`);
  - for `appointments`, require `appointments.manage`, except when the changed columns are only `status` (to `arrived`, `in_room` or `done`), `updated_at` and `device_id`, where `queue.manage` is enough; a walk-in `PUT` with `kind = 'walk_in'` is also allowed with `queue.manage`;
  - add `contact_id` → `contacts` and `appointment_id` → `appointments` to the same-clinic FK arrays.

  Review with Opus.
- [X] T009 Migration `20261113100500_extend_permissions_booking.sql`: add `appointments.manage` and `queue.manage` (true) to the `owner` and `receptionist` role templates and to existing roles with those keys. Copy `20261112111000_extend_permissions_catalog.sql`. Also add `appointmentsManage('appointments.manage')` and `queueManage('queue.manage')` to `lib/core/auth/domain/entities/permission.dart`.
- [X] T010 Migration `20261113100600_create_set_clinic_rules.sql`: function `public.set_clinic_rules(p_org uuid, p_patch jsonb) returns jsonb`, exactly as in `contracts/server-contract.md`:
  - `security definer`, `set search_path = ''`, needs `settings.clinic`;
  - allowed keys `country`, `week_start`, `clock`, `booking`, `reasons`, `timezone`, `currency`;
  - validates each key; `currency` raises `currency_locked` when any `catalog_items.default_price_minor`, `item_prices` or `price_changes` row exists;
  - writes `timezone` and `currency` to their columns and the rest into `settings`;
  - one `audit_log` row `clinic_rules_changed`;
  - `grant execute` to authenticated.
- [X] T011 Migration `20261113100700_extend_audit_log_booking.sql`: add `queue_moved`, `queue_urgent`, `queue_arrival_undone`, `appointment_cancelled`, `appointment_rescheduled`, `appointment_no_show`, `booking_settings_changed` and `clinic_rules_changed` to `audit_log_action_check` (copy `20261112111100_extend_audit_log_catalog.sql`, keep all existing actions).
- [X] T012 Migration `20261113100800_publication_booking.sql`: add the four tables to the PowerSync publication (copy `20261112111300_publication_catalog.sql`). Add four queries to `powersync/sync-config.yaml`, with columns listed explicitly and without `field_times`, in the same style as the doctors queries.
- [ ] T013 Apply T004–T012 to dev in order with MCP `apply_migration` (same SQL as the files), then run `get_advisors` (security and performance). Record the result in `specs/004-booking-queue/notes.md` (create it).
- [ ] T014 pgTAP `supabase/tests/booking_security.test.sql` with **6 checks**, using fixtures like `supabase/tests/catalog_security.test.sql`:
  1. clinic B cannot read clinic A's appointments;
  2. a member without `appointments.manage` cannot book through `merge_row`;
  3. a member with only `queue.manage` can set `status = 'arrived'` but not `starts`;
  4. `queue_moves` cannot be updated;
  5. a second live ticket with the same branch, day and number is refused;
  6. `set_clinic_rules` refuses `currency` once a price exists.

  Run it (see Rules) and record the TAP result in `notes.md`.

### App foundation

- [ ] T015 Add the four table names to `lib/core/db/tables.dart` (and to the `withMetadata` list for the three mergeable tables). Create `lib/core/db/cols/booking_cols.dart` with column-name classes for the four tables, like `lib/core/db/cols/doctors_cols.dart`.
- [ ] T016 Add the four local tables to `lib/core/db/schema.dart` (`Column.text` for text, dates, `HH:MM` and timestamps; `Column.integer` for smallints and booleans; `Column.real` for `due_key`, `from_key` and `to_key`; `trackMetadata: true` on the three mergeable tables). Update `test/core/db/schema_test.dart` if it lists tables.
- [ ] T017 In `lib/core/sync/data/synapse_connector.dart`, route `doctor_booking_settings`, `appointments` and `queue_tickets` to `mergeRow` (the case list), and `queue_moves` to the insert-only branch. Add `allow_over`, `urgent`, `booked_on_time` and `pinned` to `_booleanColumns`. Review with Opus.
- [ ] T018 [P] Create `lib/core/region/region_defaults.dart` with `RegionPreset { timezone, weekStart, currency, phoneRegion }` and `RegionDefaults.forCountry(String code)`, using the table in `research.md` R1: EG, SA, AE, KW, QA, BH, OM, and otherwise Africa/Cairo, Monday, EGP, EG. Keep `lib/core/utils/region_defaults.dart` working by making its `weekStart` delegate to the new class.
- [ ] T019 Create `lib/core/region/clinic_rules.dart`. It holds `ClinicRules` (country, timezone, weekStart, currency, `use24h`, `BookingDefaults`, move reasons and cancel reasons) and `ClinicRules.fromSettings(Map settings, {String? timezone, String? currency})`. Missing keys fall back to `RegionDefaults.forCountry` and to the FR-030 defaults (`mode fixed_time`, `queue_rule first_due`, `default_minutes 30`, `max_per_period null`, `allow_over false`, `late_after_min 15`, `follow_up_days 14`). A `Reason { code, textFor(lang) }` type covers starting codes (glossary keys `booking.reasons.move.<code>` / `booking.reasons.cancel.<code>`) and `c_` codes with their own text.
- [ ] T020 Create `lib/core/region/clinic_rules_repo.dart` (`watchClinicRules()`, `saveClinicRules(patch)`) with its implementation `clinic_rules_repo_impl.dart`:
  - reading is a live query `SELECT settings, timezone, currency FROM organizations LIMIT 1`;
  - saving calls `set_clinic_rules` through a new method in `lib/features/settings/data/settings_remote.dart` (copy `setIdleLock`), mapping `currency_locked` to `CurrencyLockedFailure` (new, in `lib/core/failure/failure.dart`);
  - add use cases `WatchClinicRulesUsecase` and `SaveClinicRulesUsecase` (needs `settings.clinic`) in `lib/core/region/clinic_rules_usecases.dart`, and register all of it.
- [ ] T021 Make the app follow the clinic rules everywhere:
  - add `static String clinicRegion = 'EG'` to `PhoneUtil` (`lib/core/utils/phone_util.dart`) and use it as the default of `defaultRegion`;
  - add `static bool use24h = false` to `TimeInput` (`lib/core/utils/time_input.dart`) so that `clock()` returns `HH:MM` when it is true;
  - create `lib/core/region/clinic_rules_watcher.dart`, which listens to `WatchClinicRulesUsecase` and sets both statics. Start it where the app starts its other watchers (search `startSync` or the app providers in `lib/app.dart`).
- [ ] T022 Add `nextTicketSerial(DbTransaction tx, String date)` to `lib/core/utils/numbering_service.dart` (counter id `ticket:<deviceCode>:<date>`, same read-increment-write as `nextPatientCode`). Add a `reconcileTickets(String date)` that raises the counter to the highest serial already in `queue_tickets` for this device's prefix today.
- [ ] T023 [P] Create `lib/features/booking/domain/entities/`: `booking_settings.dart` (`BookingSettings` with the seven fields and `mode` and `queue_rule` enums), `appointment_entity.dart` (`AppointmentEntity`: id, branchId, doctorId, contactId, itemId?, kind, source, date, startsMin?, endsMin?, status, cancel fields, confirmState, notes, deviceId, patientName?, doctorName?, serviceName?), and enums `AppointmentKind`, `AppointmentStatus`, `ConfirmState` with `value` and `fromValue`, like `OfferRule` in `lib/features/doctors/domain/entities/doctor_service_rule_entity.dart`.
- [ ] T024 [P] Create `lib/features/queue/domain/entities/ticket_entity.dart` (`TicketEntity`: id, appointmentId, branchId, doctorId, contactId, date, ticketNo, dueKey, urgent, bookedOnTime, pinned, status, arrivedAt, calledAt, inRoomAt, doneAt, patientName?, bookedStartsMin?) with enum `TicketStatus`, and `queue_move_entity.dart`.

**Checkpoint**: server applied and tested, local tables sync, clinic rules readable, phone and clock
follow the clinic.

---

## Phase 3: User Story 1 — Book a patient at a fixed time (P1) 🎯 MVP

**Goal**: book a patient at a free time inside the doctor's hours; it shows on the patient's profile.
**Independent test**: spec User Story 1 — book three patients for one doctor and check that free times skip them.

- [ ] T025 [US1] Create `lib/features/booking/domain/rules/free_times.dart` with `FreeTimes.of(...)` as in `contracts/domain-contract.md`:
  - periods from `ScheduleResolver.inForce` for the day and branch;
  - steps of the service length (or `default_minutes`) from each period start;
  - drop overlaps with live (not cancelled or no-show) appointments;
  - stop at `max_per_period` unless `allowOver` (then mark `overLimit`);
  - overnight periods keep the start day.
- [ ] T026 [US1] Create `lib/features/booking/domain/rules/booking_rules.dart` with `AppointmentStatusRules.can(from, action)` (the machine in `data-model.md` §3), `FollowUp.isFollowUp(...)` and `NextWorkingDay.of(...)`.
- [ ] T027 [US1] Rules test `test/features/booking/domain/booking_rules_test.dart`, **6 cases only**:
  - FreeTimes steps and end-of-period;
  - FreeTimes skips a booking;
  - FreeTimes stops at the maximum;
  - status machine refuses `done → booked`;
  - follow-up inside and outside the window;
  - NextWorkingDay skips a day with no bookings.
- [ ] T028 [US1] Create `lib/features/booking/domain/params/booking_params.dart` (`BookParams`, `RescheduleParams`, `CancelParams`, `ConfirmCallParams`, each with `CurrentMember? member`) and `lib/features/booking/domain/repo/booking_repo.dart` with the methods the use cases below need.
- [ ] T029 [US1] Create `lib/features/booking/data/models/appointment_model.dart` (row ↔ entity; `HH:MM` ↔ minutes via `PeriodModel.parseClock` / `formatClock`) and `booking_settings_model.dart`, plus `lib/features/booking/data/datasources/booking_sql.dart` (a day's appointments for a branch joined with `contacts.full_name`, `doctors.name` and `catalog_items.name`; a patient's appointments; a doctor's live appointments on a day).
- [ ] T030 [US1] Create `lib/features/booking/data/datasources/local_booking_datasource.dart`:
  - `watchDay(branchId, date)`, `watchPatientAppointments(contactId)`, `watchDoctorDay(doctorId, date)`, `watchBookingSettings(doctorId)`;
  - `book(BookParams)`: one transaction that re-checks the overlap and inserts the appointment (`status 'booked'`, `confirm_state 'none'`) plus `tx.insertEvent(contactId:, typeKey: 'appointment_booked', data: {appointment id, doctor id})`.

  Also create the repository implementation `booking_repo_impl.dart`.
- [ ] T031 [US1] Use cases in `lib/features/booking/domain/usecases/booking_usecases.dart`:
  - `WatchBookingSettingsUsecase`, which merges the doctor row over `ClinicRules.booking`;
  - `WatchFreeTimesUsecase`, which combines periods (from the doctors repo), the doctor's day and the settings with `combineLatest3` from `lib/core/usecases/combine_latest.dart`;
  - `BookAppointmentUsecase` (`appointments.manage`), with the failures `TimeTakenFailure`, `OutsideHoursFailure`, `PeriodFullFailure` and `SameDayBookingWarning` added to `lib/core/failure/failure.dart`;
  - `WatchPatientAppointmentsUsecase`.

  Register everything and add the classes to the locator test.
- [ ] T032 [US1] Strings: rows for the book sheet (title, patient, service, doctor, branch, day, time, kind new or follow-up, desk or phone, notes, save, the saved toast "{} — {} {} with {}", the four failure messages, and "{} doesn't work on {}") into `BookingStrings` via `tool/add_strings.py`, plus glossary rows.
- [ ] T033 [US1] Create `lib/features/booking/presentation/manager/book_cubit.dart` (state: patient, service, doctor, branch, day, free times, chosen time, kind, source, notes, failure, busy, saved) and `lib/features/booking/presentation/book_sheet.dart`, following `contracts/ui-contract.md` "Book":
  - opened with `showBookSheet(context, {patient?})`;
  - the patient field reuses the patients search use cases and the slice 001 quick register;
  - doctors filtered with `OfferedServices.resolve`;
  - time chips grouped by part of day;
  - Save says what is missing.
- [ ] T034 [US1] Show the patient's appointments (upcoming, then past) as a section in the patient profile (find the profile screen under `lib/features/patients/presentation/`), with a "Book" button that opens the sheet with the patient.
- [ ] T035 [US1] Add the Ctrl+B shortcut in the shell (find where Ctrl+K is bound in `lib/features/shell/`) to open the book sheet. Register a `BookCubit` factory in the locator or build it in the sheet from `getIt()` use cases.

**Checkpoint**: run the app, book three patients; commit.

---

## Phase 4: User Story 2 — Check in and give a ticket (P1)

**Goal**: "Arrived" puts the patient in the doctor's queue with a ticket like `A-12`.
**Independent test**: spec User Story 2.

- [ ] T036 [US2] Create `lib/features/queue/domain/rules/queue_rules.dart` with `TicketNumber.format`, `DueKey.at` (booked start in minutes when `arrivalMinute <= start + lateAfterMin`, else the arrival minute; sets `bookedOnTime`), `QueueOrder.of(waiting, rule, clinicMinute)` for the three rules of `research.md` R3 (pinned tickets by `dueKey` alone; ties by `ticketNo`), `QueueOrder.keyBetween` and `QueueOrder.afterNext`. Review with Opus.
- [ ] T037 [US2] Rules test `test/features/queue/domain/queue_rules_test.dart`, **7 cases only**:
  - on-time and late `DueKey`;
  - one ordering case for each of the three rules (use the 18:10 / 18:30 / urgent example from spec User Story 4);
  - `keyBetween` lands between its neighbours;
  - a pinned ticket keeps its place under `booked_when_due`.
- [ ] T038 [US2] Create `lib/features/queue/data/models/ticket_model.dart`, `lib/features/queue/data/datasources/queue_sql.dart` (today's arrivals: booked or confirmed appointments of a branch and day not yet arrived; tickets of a branch and day joined with the patient name and booked start; moves of a day) and `lib/features/queue/domain/repo/queue_repo.dart`.
- [ ] T039 [US2] Create `lib/features/queue/data/datasources/local_queue_datasource.dart` with:
  - `watchArrivals`, `watchQueue(branchId, date)`, `watchMoves(branchId, date)`;
  - `arrive(appointment, rules)`: one transaction that writes the serial via `NumberingService.nextTicketSerial`, `TicketNumber.format(identity.deviceCode, serial)`, `DueKey.at` with `ClinicTime.at(clock.now(), rules.timezone)`, inserts the ticket (`status 'waiting'`), sets the appointment to `arrived` and adds the event `patient_arrived`;
  - `undoArrival(ticket, reason)`: ticket `undone` (number kept), appointment back to its previous status, a `queue_moves` row (`action 'undo_arrival'`), `_auditRow` `queue_arrival_undone`.

  Also create the repository implementation and register both.
- [ ] T040 [US2] Use cases in `lib/features/queue/domain/usecases/queue_usecases.dart`: `WatchArrivalsUsecase`, `ArriveUsecase` (`queue.manage`) and `UndoArrivalUsecase` (`queue.manage`; refused after the call with `NotCallableFailure`, new). Register them and add them to the locator test.
- [ ] T041 [US2] Offline data test `test/features/queue/data/queue_offline_test.dart` with `TestDatabase` (copy `test/features/doctors/data/local_doctors_datasource_test.dart`), **3 cases only**:
  - two arrivals get `A-1` and `A-2`, and after `reconcileTickets` a fresh counter continues at `A-3`;
  - an undone ticket's number is never given again;
  - the rows are queued for upload in `ps_crud`.
- [ ] T042 [US2] Strings (arrivals list, Arrived, the ticket line "{} is {} with {} — {} before", undo, the failure), and `lib/features/queue/presentation/manager/queue_cubits.dart` (`ArrivalsCubit`, `QueueCubit` as `StreamCubit`s).
- [ ] T043 [US2] Create `lib/features/queue/presentation/queue_screen.dart` with `AppTabs` (Arrivals · Queue · Done) and build the **Arrivals** tab: search, list, Enter or "Arrived", then the big ticket number and the next-step line. Add the `/queue` route in `lib/core/router/app_router.dart` (replacing the coming-soon page) and point the rail's Queue item at it (`lib/features/shell/presentation/widgets/app_rail.dart`).

---

## Phase 5: User Story 3 — Take a walk-in (P1)

**Goal**: a walk-in gets a ticket in one step; nothing is reserved; the receptionist sees how busy the doctor is.
**Independent test**: spec User Story 3.

- [ ] T044 [US3] Add `DoctorBusy.of(...)` to `lib/features/queue/domain/rules/queue_rules.dart`. It returns the waiting count, the next free time today (from `FreeTimes` with `default_minutes`) and the number still booked today.
- [ ] T045 [US3] Add `addWalkIn(patient, doctor, branch, rules)` to the queue data source: one transaction that inserts an appointment (`kind 'walk_in'`, no times, `status 'arrived'`), a ticket (`due_key` = arrival minute, `booked_on_time false`) and the event `walk_in_added`. Add `AddWalkInUsecase` (`queue.manage`; `PeriodFullFailure` when `max_per_period` is reached unless `allow_over`) and `WatchDoctorBusyUsecase`. Register them and add them to the locator test.
- [ ] T046 [US3] Strings, and `lib/features/queue/presentation/walk_in_dialog.dart`:
  - patient (search or new), doctor, the busy line "{} waiting · next free time {} · {} more booked today", Add, and "Add anyway" only when over is allowed;
  - open it from the Queue header and with Ctrl+Shift+W in the shell.

---

## Phase 6: User Story 4 — Run the queue (P1)

**Goal**: call next, in the room, done, called again later, left; every PC shows the same.
**Independent test**: spec User Story 4.

- [ ] T047 [US4] Add these to the queue data source:
  - `callNext(branch, doctor, rules)` (the head of `QueueOrder.of`; ticket `called` and `called_at`; event `patient_called`);
  - `setStage(ticket, stage)`: `in_room` sets the ticket `in_room` and the appointment `in_room`, with event `visit_in_room`; `done` sets both `done`, with event `visit_done`; `left` sets the ticket `left` and the appointment `no_show`; `called_later` sets `due_key = QueueOrder.afterNext`, `status 'waiting'` and a `queue_moves` row `called_later`.
- [ ] T048 [US4] Use cases `CallNextUsecase` and `SetTicketStageUsecase` (`queue.manage`) and `WatchQueueUsecase`. The queue rule of each doctor comes from `WatchBookingSettingsUsecase`. Under `booked_when_due`, `QueueCubit` re-sorts every minute with `minuteTicker` from `lib/features/doctors/domain/usecases/day_week_usecases.dart`. Register them and add them to the locator test.
- [ ] T049 [US4] Build the **Queue** and **Done** tabs of `queue_screen.dart`:
  - a doctor picker;
  - the groups Waiting (place number, ticket, name, due time, urgent mark), Called and In the room, and Done today;
  - a large **Call next** with Ctrl+Enter, and per-row actions.
- [ ] T050 [US4] Widget flow test `test/features/queue/presentation/book_arrive_call_test.dart`, **1 test**, with fake repositories (copy the fakes style of `test/features/doctors/presentation/today_week_test.dart`): one booked appointment, open the queue screen on Arrivals, press Arrived, see the ticket, switch to Queue, press Call next, and the patient moves to Called. Use `settle: false`.

**Checkpoint**: the slice's "done" definition holds (booked, checked in, called). Run the full gate and commit.

---

## Phase 7: User Story 5 — Move with a reason, urgent (P2)

**Goal**: moves and urgent need a reason and are recorded.
**Independent test**: spec User Story 5.

- [ ] T051 [US5] Add `moveTicket(ticket, before, after, reason)` (`due_key = QueueOrder.keyBetween`, `pinned true`, a `queue_moves` row `move` with `from_key`, `to_key`, reason code and text, and `_auditRow` `queue_moved`) and `setUrgent(ticket, urgent, reason)` (a `queue_moves` row `urgent` or `not_urgent`, and an audit row when it is set) to the queue data source. Add `MoveTicketUsecase` and `SetUrgentUsecase` (`queue.manage`; `ReasonRequiredFailure` without a reason) and `WatchQueueMovesUsecase`. Register them and add them to the locator test.
- [ ] T052 [US5] Strings for the starting move reasons `booking.reasons.move.{urgent,elderly,child,doctor_request,back_from_test}` and the cancel reasons `booking.reasons.cancel.{patient_called,doctor_away,booked_by_mistake}` (used again in US6), plus "Changes today ({})". In the queue rows, Move up, Move down and Urgent open `showAppReasonDialog` with `ClinicRules.moveReasons` (visible ones, in the screen language). Add a "Changes today" link to a dialog listing today's moves with who, when and why.

---

## Phase 8: User Story 6 — The calendar (P2)

**Goal**: day columns per doctor, a doctor's week, move, cancel, no-show.
**Independent test**: spec User Story 6.

- [ ] T053 [US6] Add to the booking data source:
  - `reschedule(appointment, doctor?, date, starts)`: re-checks free time, `_auditRow` `appointment_rescheduled`, event `appointment_rescheduled`;
  - `cancel(appointment, reason)`: `status 'cancelled'`, `cancel_reason_code` and `cancel_reason_text`, audit and event;
  - `markNoShow(appointments)`: each one late only, `status 'no_show'`, audit and event.

  Add `RescheduleAppointmentUsecase`, `CancelAppointmentUsecase` and `MarkNoShowUsecase` (`appointments.manage`; reason required for cancel), plus `WatchDayCalendarUsecase` and `WatchDoctorWeekUsecase`. Register them and add them to the locator test.
- [ ] T054 [US6] Strings, and `lib/features/booking/presentation/calendar_screen.dart` with `AppTabs` (Day · Week · Confirm tomorrow; Confirm is built in US8), following `contracts/ui-contract.md` "Calendar":
  - Day: one column per doctor of the branch (specialty filter), working-period bands, blocks coloured by status with a legend, ← → and T keys;
  - Week: `AppWeekGrid` for one doctor;
  - a block opens a side sheet (Arrived, Change time, Cancel with reason, Didn't come);
  - drag a block to another free time to reschedule; refused drops show the reason;
  - "Late" mark, and the end-of-day bar "Mark {} as didn't come".

  Add the `/calendar` route and point the rail's Calendar item at it.

---

## Phase 9: User Story 7 — Doctor settings and the clinic's rules (P2)

**Goal**: the owner sets each doctor's way of working and the clinic's rules for Egypt or the Gulf.
**Independent test**: spec User Story 7, scenarios 1–10.

- [ ] T055 [US7] Add `saveBookingSettings(doctorId, settings)` (id `DeterministicId.of(org,'booking:<doctorId>')`, insert or update, `_auditRow` `booking_settings_changed`) and `applyDefaultsToAll(defaults)` (one row per active doctor) to the booking data source. Add `SaveBookingSettingsUsecase` and `ApplyBookingDefaultsToAllUsecase` (`doctors.manage`; validate the ranges in `data-model.md` §2). Register them and add them to the locator test.
- [ ] T056 [US7] Add the **Booking** tab to the doctor profile (`lib/features/doctors/presentation/doctor_profile_screen.dart`, `_ProfileTab`), as a new widget `lib/features/booking/presentation/widgets/doctor_booking_tab.dart`. It has the way of taking patients (AppSegmented: Fixed time · Walk-in only · Mixed), the queue order (three options, each with a one-line example) and the five number fields with hints. It also has "Use clinic defaults". Fields are read-only without `doctors.manage`.
- [ ] T057 [US7] Add two sections to `lib/features/settings/presentation/clinic_settings_screen.dart`:
  - **Region and calendar**: country (the seven first), time zone, first day of week, clock 12/24, currency (read-only with the reason when locked). Changing the country shows the values it will set before saving, via `SaveClinicRulesUsecase`.
  - **Booking and queue**: the clinic defaults, "Apply to all doctors", and the two reason lists with add (Arabic and English text), rename, reorder and hide.

  Add the strings under `settings.clinic.region.*` and `settings.clinic.booking.*` with `SettingsStrings`, plus glossary rows.

---

## Phase 10: User Story 8 — Confirm tomorrow (P3)

**Goal**: call tomorrow's patients and mark confirmed, no answer or cancelled.
**Independent test**: spec User Story 8.

- [ ] T058 [US8] Add `recordConfirmCall(appointment, outcome, reason?)` to the booking data source (`confirm_state`, `confirm_at`, `confirm_by`; `confirmed` also sets `status 'confirmed'`; event `appointment_confirm_call`; `cancelled` delegates to `cancel`). Add `RecordConfirmCallUsecase` (`appointments.manage`) and `WatchConfirmListUsecase` (`NextWorkingDay.of` over the branch's booked days; uncalled first). Register them and add them to the locator test.
- [ ] T059 [US8] Strings, and the **Confirm tomorrow** tab of `calendar_screen.dart`: a heading naming the day, rows with time, doctor, patient, phone and state, and per row Confirmed, No answer and Cancel (reason).

---

## Phase 11: User Story 9 — Time clash after offline work (P3)

**Goal**: overlapping bookings made on two PCs are kept, marked and alerted.
**Independent test**: spec User Story 9.

- [ ] T060 [US9] Add `ClashFinder.of(day)` to `lib/features/booking/domain/rules/booking_rules.dart`: live appointments of the same doctor and day whose times overlap and whose `deviceId` differs. Add **1 case** to `booking_rules_test.dart`.
- [ ] T061 [US9] Make `WatchDayCalendarUsecase` attach the clash marks, so the calendar shows a "Time clash" badge in `danger` with "booked on {} at {}". Create `lib/features/booking/presentation/clash_watcher.dart`, started with the clinic rules watcher (T021). It watches today's and the next 13 days' appointments and raises one alert per clash through `RaiseAlertUsecase`, with id `clash:<first id>:<second id>` (remember raised ids so each clash is raised once). Add the strings.

---

## Phase 12: Polish

- [ ] T062 [P] Check that every `BookingStrings`, `QueueStrings` and new `SettingsStrings` key has a glossary row in `docs/glossary.md`; `flutter test test/core/strings` passes.
- [ ] T063 [P] Update `docs/Master Plan.md` §6.4: replace `booking_policies` with `doctor_booking_settings` (the columns of `data-model.md` §2), update `appointments` and `queue_tickets` to `data-model.md` §3–4, and add `queue_moves`.
- [ ] T064 [P] Add the "Slice 004" entry to `docs/SUPABASE.md` §8 (the nine migrations, the advisors result, the pgTAP result) and a §10 change-log row. Check the migration list against MCP `list_migrations`.
- [ ] T065 Run the full gate and fix everything except the 8 known golden failures. Run `/code-review high` with Opus 5.5 on the slice's changes and fix what it finds.
- [ ] T066 Write the summary in `specs/004-booking-queue/notes.md`: what was built, the gate result, what is left for the owner's manual checks (`quickstart.md` scenarios 1–5, including the two-PC offline test and one real week at the pilot clinic).

---

## Dependencies and execution order

- **Phase 1 → Phase 2** (all of it, T013–T014 before any data source writes) **→ stories**.
- **Stories**: US1 → US2 → US3 → US4 is the MVP chain. US2 needs US1's appointments, US3 needs the queue data source from US2, and US4 needs US2 and US3's tickets. US5 needs US4. US6 needs US1. US7 can start after Phase 2 (it only needs `ClinicRules` and the settings table). US8 needs US6's cancel. US9 needs US6's calendar.
- **Within a story**: rules → models and SQL → data source and repo → use cases and registration → strings → screens.
- **Commit** at the end of each phase after the gate.

## Parallel opportunities

- Phase 1: T002 and T003.
- Phase 2: T018 runs alongside the migrations; T023 and T024 (entities) run alongside T015–T017.
- US7 (T055–T057) can be built alongside US4–US6 by a second session once Phase 2 is done.
- Polish: T062, T063 and T064.

## Implementation strategy

1. **MVP**: Phases 1–6 (US1–US4). The receptionist can book, check in, take walk-ins and call next.
   This is the slice's "done" definition; ship it to the pilot dental clinic for a first try.
2. **Then** US5 (moves) and US6 (calendar), which the pilot will ask for in the first days.
3. **Then** US7 (settings for Egypt and the Gulf), US8 (confirm tomorrow) and US9 (clashes).
4. **Polish** last.

## Test budget (owner's request)

| Test | Cases |
| --- | --- |
| `booking_rules_test.dart` | 7 (6 in US1, 1 in US9) |
| `queue_rules_test.dart` | 7 |
| `queue_offline_test.dart` | 3 |
| `book_arrive_call_test.dart` | 1 |
| `services_locator_test.dart` | list additions only |
| `booking_security.test.sql` | 6 checks |
