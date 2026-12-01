# SYNAPSE Architecture & Coding Guide

Nov 11, 2026 · v2.0 (rewritten for SYNAPSE: Supabase + PowerSync, offline-first)

> **How to use this file.** Follow it exactly for every file you create or edit. If a request
> conflicts with it, say so before writing code. Order of authority:
> `.specify/memory/constitution.md` → this file and `docs/DESIGN_SYSTEM.md` → `docs/Master Plan.md`.
>
> The conventions come from the DentalX guide (feature-first clean architecture, bloc, get_it,
> dartz). Everything specific to Firebase was replaced, and the rules that do not fit an
> offline-first app were changed. Section 16 lists the differences.

---

## 0. Rules to read first

1. **Vertical slices.** A task builds one user story through all three layers and ends with the
   story working in the running app. Never "all entities first".
2. **Feature-first folders.** `lib/core/` for shared code, `lib/features/<feature>/` for everything
   else. Each feature has exactly three layers: `domain/`, `data/`, `presentation/`.
3. **Dependency direction:** `presentation → domain ← data`. Domain imports nothing from Flutter,
   Supabase, PowerSync or SQLite. Presentation never imports `data/`.
4. **Local first.** Data sources read and write the local PowerSync database. Nothing in a daily
   screen calls Supabase. There is no connectivity check before a read or a write.
5. **Lists are streams.** A list comes from a watch query and updates by itself.
6. **Errors never throw past the repository.** Data sources throw; the repository returns
   `Either<Failure, T>` or `Stream<Either<Failure, T>>`.
7. **One use case = one action = one class**, including pass-through ones.
8. **State = `flutter_bloc`.** Cubits by default; Bloc with events only for flows with many
   overlapping events (session and lock).
9. **DI = `get_it`**, registered by abstract type; read only in the composition root.
10. **No hardcoded strings, colours, sizes, table names or column names.** They live in
    `core/strings`, `core/theme`, `core/db`.
11. **Money is an integer** of minor units, in a `Money` value object. Never `double`.
12. **Money rows are insert-only**; other rows are soft-deleted. No `DELETE`, no `UPDATE` of amounts.
13. **Every write stamps** `id` (UUID made on the device), `org_id`, `updated_by`, `device_id`,
    `updated_at`, and sensitive actions also write `audit_log` and `events` rows in the same
    transaction.
14. **No secrets in the app.** The Supabase URL and anon key are public by design; nothing else.
15. **Tests are part of the task** (section 14).

---

## 1. Tech stack

| Concern | Package | Notes |
| --- | --- | --- |
| State | `flutter_bloc` | Cubits by default |
| Errors | `dartz` | `Either<Failure, T>` |
| Equality | `equatable` | Entities and data-carrying states |
| DI | `get_it` | One `setupLocator()` |
| Routing | `go_router` | Shell route for the app frame |
| Local data and sync | `powersync` | SQLite with SQLCipher encryption |
| Backend | `supabase_flutter` | Auth and RPC only; used in `core/sync`, `core/auth`, reports and the admin console |
| Secure storage | `flutter_secure_storage` | Sessions and the database key (Windows credential store) |
| Translations | `easy_localization` | `assets/translations/ar.json`, `en.json` |
| Formatting | `intl` | Behind `AppFormat` |
| PDF | `pdf`, `printing` | Builders in `core/printing` |
| Alerts | `flutter_local_notifications` | Behind `AlertsService`; the in-app list works without it |
| Icons | `lucide_icons_flutter` | Through `AppIcons` constants |
| Tests | `flutter_test`, `mocktail`, `bloc_test` | pgTAP for SQL |

A package outside this table needs a reason in the spec's plan. No second state manager, DI
container, router or HTTP client.

---

## 2. Project structure

```text
lib/
├── main.dart                     # bootstrap only (locale, DI, database, runApp)
├── app.dart                      # MaterialApp.router, theme, localization
├── app_providers.dart            # app-wide cubits only (Session, Sync status, Locale, Alerts)
├── core/
│   ├── auth/                     # sessions per member, PIN, current member, permissions
│   ├── db/                       # Tables, Cols (name constants), AppDatabase wrapper, write stamps
│   ├── failure/                  # Failure, AppException types, FailureMapper, RepoExecutor
│   ├── printing/                 # PDF builders
│   ├── router/                   # AppRouter, route names, guards
│   ├── strings/                  # <Feature>Strings (translation keys)
│   ├── sync/                     # PowerSync schema, connector, sync issues, review flags
│   ├── theme/                    # tokens: AppColors, AppTypography, AppSizes, AppMotion, AppTheme
│   ├── usecases/                 # MainUsecase, StreamUsecase, NoParams
│   ├── utils/                    # services_locator, AppFormat, Money, numbering, small helpers
│   └── widgets/                  # App* shared components
└── features/
    └── <feature>/
        ├── domain/
        │   ├── entities/         # <name>_entity.dart
        │   ├── params/           # <action>_params.dart (when a use case needs more than one input)
        │   ├── repo/             # <feature>_repo.dart (abstract)
        │   └── usecases/         # <verb>_<name>_usecase.dart
        ├── data/
        │   ├── models/           # <name>_model.dart (extends entity)
        │   ├── datasources/      # main_<feature>_datasource.dart + local_<feature>_datasource.dart
        │   └── repo/             # <feature>_repo_impl.dart
        └── presentation/
            ├── <screen>_screen.dart
            ├── manager/          # cubits and states
            ├── params/           # navigation argument classes
            └── widgets/          # widgets used only by this feature
```

Beside `lib/`: `assets/translations`, `assets/fonts`, `supabase/` (migrations, seed, tests),
`powersync/` (sync rules), `specs/`, `docs/`.

Rules:

- A widget used by two or more features moves to `core/widgets/`.
- A feature may depend on another feature's **domain**, never its `data` or `presentation`.
- File size: at most 300 lines per screen file and 400 per data source. Split before passing it.
- A screen gets `presentation/desktop/` and `presentation/tablet/` variants only when the layout
  truly differs; cubits and everything below are shared.

---

## 3. Naming

| Thing | Convention | Example |
| --- | --- | --- |
| Files | `snake_case.dart` | `watch_patients_usecase.dart` |
| Entity / Model | `<Name>Entity` / `<Name>Model` | `PatientEntity`, `PatientModel` |
| Abstract repo / impl | `<Feature>Repo` / `<Feature>RepoImpl` | `PatientsRepo`, `PatientsRepoImpl` |
| Data source | `Main<Feature>Datasource` / `Local<Feature>Datasource` | `LocalPatientsDatasource` |
| Use case | `<Verb><Name>Usecase` | `WatchPatientsUsecase`, `RegisterPatientUsecase` |
| List cubit | `Watch<Name>sCubit` | `WatchPatientsCubit` |
| Action cubit | `<Name>Cubit` | `PatientCubit` |
| States | `Initial…`, `Loading…`, `Success…`, `Failure…` + `<Name>State` | `FailurePatientState` |
| Screens | `<Name>Screen` in `<name>_screen.dart` | `PatientsScreen` |
| Shared widgets | `App<Thing>` | `AppButton`, `AppTable` |
| Strings classes | `<Feature>Strings` | `PatientsStrings` |
| Routes | `AppRoutes.<name>` | `AppRoutes.patientProfile` |
| Booleans | `is/has/can` prefix | `isActive`, `hasAlerts` |

The product word is "patient" in the UI and in feature code; the table is the generic `contacts`
(Master Plan §5). The mapping lives in the model only.

---

## 4. Layer contracts

### 4.1 Domain (pure Dart)

**Entity:** immutable, `Equatable`, `const` constructor, `copyWith`, a `fake` for tests and the
gallery, computed getters for derived values.

```dart
class PatientEntity extends Equatable {
  final String id;

  /// Patient number made on the device: branch code, device code, serial (MN-A-000123).
  final String code;
  final String fullName;

  /// E.164. Not unique: a family can share one number.
  final String phone;
  final String? familyId;
  final PatientAlerts alerts;
  final DateTime? deletedAt;

  const PatientEntity({
    required this.id,
    required this.code,
    required this.fullName,
    required this.phone,
    this.familyId,
    this.alerts = PatientAlerts.none,
    this.deletedAt,
  });

  bool get hasAlerts => alerts.isNotEmpty;

  // copyWith, fake, props ...
}
```

**Repository (abstract):** one method per use case, named parameters, a doc comment each.

```dart
abstract class PatientsRepo {
  /// Live list of patients matching [query] (name, phone or code). Empty query = recent patients.
  Stream<Either<Failure, List<PatientEntity>>> watchPatients({required String query});

  /// People already registered on this phone number.
  Future<Either<Failure, List<PatientEntity>>> findByPhone({required String phone});

  /// Create a patient from name and phone. Returns the saved patient with its code.
  Future<Either<Failure, PatientEntity>> registerPatient({required RegisterPatientParams params});
}
```

**Use cases:** two base contracts in `core/usecases/`.

```dart
abstract class MainUsecase<T, Param> {
  const MainUsecase();
  Future<Either<Failure, T>> call({required Param params});
}

abstract class StreamUsecase<T, Param> {
  const StreamUsecase();
  Stream<Either<Failure, T>> call({required Param params});
}
```

- Every cubit call goes through a use case, even when it only forwards to the repository.
- Business rules live in use cases or in small pure domain services they call: invoice pricing,
  doctor share, queue order, numbering, permission and limit checks. These are mirrored from SQL
  and share test cases with pgTAP (Master Plan §11).

### 4.2 Data

**Model** extends the entity and owns all conversion: `fromRow`, `toRow`, `fromEntity`. Column names
come from `Cols`, never raw strings. Parse defensively with safe defaults.

**Data source** talks to the local database only, and throws.

```dart
class LocalPatientsDatasource implements MainPatientsDatasource {
  final AppDatabase db;
  const LocalPatientsDatasource({required this.db});

  @override
  Stream<List<PatientModel>> watchPatients({required String query}) {
    return db
        .watch(PatientsSql.search, parameters: [PatientsSql.like(query)])
        .map((rows) => rows.map(PatientModel.fromRow).toList(growable: false));
  }

  @override
  Future<PatientModel> registerPatient({required PatientModel patient}) {
    return db.writeTransaction((tx) async {
      await tx.insert(Tables.contacts, patient.toRow());
      await tx.insertEvent(EventKeys.contactCreated, contactId: patient.id);
      return patient;
    });
  }
}
```

Data source rules:

- SQL text lives in a `<feature>_sql.dart` file beside the data source, built from `Tables` and
  `Cols` constants, always with bound parameters.
- `AppDatabase` (in `core/db`) wraps PowerSync. Its `insert` and `update` add the write stamps
  (`org_id`, `updated_by`, `device_id`, `updated_at`) so no feature can forget them. It exposes no
  `delete`: use `softDelete`, and for money tables only `insert`.
- A user action that touches several tables is **one** `writeTransaction`, including its `events`
  and `audit_log` rows.
- Every read adds `deleted_at IS NULL` unless the screen shows deleted rows on purpose.
- Queries that feed lists have a `LIMIT`; long lists page or search.
- Reads that need the server (heavy reports, admin console) use a `Remote<Feature>Datasource` with
  `supabase.rpc(...)`. Only these may fail for lack of internet.

**Repository implementation:** the only place that turns exceptions into `Failure`, through one
mixin. It does not check connectivity.

```dart
mixin RepoExecutor {
  Future<Either<Failure, T>> execute<T>(Future<T> Function() action) async {
    try {
      return Right(await action());
    } catch (e, trace) {
      return Left(FailureMapper.map(e, trace));
    }
  }

  Stream<Either<Failure, T>> executeStream<T>(Stream<T> Function() source) {
    return source()
        .map<Either<Failure, T>>(Right.new)
        .handleError((Object e, StackTrace trace) => Left<Failure, T>(FailureMapper.map(e, trace)));
  }
}
```

### 4.3 Failure

```dart
class Failure extends Equatable {
  /// Technical text for logs. Never shown, and never contains patient data.
  final String errorMessage;

  /// Translation key, resolved in the UI with `.tr()`.
  final String messageKey;
  final String errorTrace;

  const Failure({required this.errorMessage, required this.messageKey, this.errorTrace = ''});
}
```

- `const` and side-effect free. Logging happens in `FailureMapper`, in debug and to Sentry, with
  patient data removed.
- `FailureMapper.map` is the single table from exception (SQLite, PowerSync, Supabase `AuthException`
  and `PostgrestException`, `AppException`) to `Failure`.
- A `Failure` subclass exists only when the UI must branch on the type (`ValidationFailure` with the
  field, `PermissionFailure`, `NeedsInternetFailure`).

### 4.4 Presentation

**States** are plain classes: `Initial / Loading / Success / Failure`.

**List cubit** subscribes to a watch use case. The stream is the single source of truth; there are
no `addItem` or `updateItem` methods, because a saved row comes back through the stream.

```dart
class WatchPatientsCubit extends Cubit<WatchPatientsState> {
  final WatchPatientsUsecase watchPatientsUsecase;
  WatchPatientsCubit({required this.watchPatientsUsecase}) : super(const InitialWatchPatientsState());

  StreamSubscription<Either<Failure, List<PatientEntity>>>? _subscription;

  void watch({String query = ''}) {
    _subscription?.cancel();
    if (state is! SuccessWatchPatientsState) emit(const LoadingWatchPatientsState());
    _subscription = watchPatientsUsecase(params: query).listen((result) {
      result.fold(
        (failure) => emit(FailureWatchPatientsState(failure)),
        (patients) => emit(SuccessWatchPatientsState(patients)),
      );
    });
  }

  @override
  Future<void> close() {
    _subscription?.cancel();
    return super.close();
  }
}
```

**Action cubit** runs one-shot actions (register, edit, collect).

```dart
class PatientCubit extends Cubit<PatientState> {
  final RegisterPatientUsecase registerPatientUsecase;
  PatientCubit({required this.registerPatientUsecase}) : super(const InitialPatientState());

  Future<void> register(RegisterPatientParams params) async {
    emit(const LoadingPatientState());
    final result = await registerPatientUsecase(params: params);
    if (isClosed) return;
    result.fold(
      (failure) => emit(FailurePatientState(failure)),
      (patient) => emit(SuccessRegisterPatientState(patient)),
    );
  }
}
```

Cubit rules:

- Cubits call **use cases only**. They never touch `BuildContext`, navigation, toasts, the database
  or Supabase.
- Cubits do not hold references to each other. The screen listens and reacts.
- Search input is debounced in the cubit (150 ms) before re-subscribing.
- After any `await`, check `if (isClosed) return;`.

**Screens**

- Built only from `App*` components and tokens (`docs/DESIGN_SYSTEM.md`). No raw `Scaffold`,
  `ElevatedButton`, `TextFormField`, `DataTable`, `Color(…)` or `TextStyle(…)` in a feature.
- `BlocConsumer`: `listener` for side effects (toast, navigation), `builder` for UI, `buildWhen` to
  limit rebuilds.
- Every list handles the five states in the design system §6.1.
- Permissions: `context.can(Permission.billingDiscount)` hides or disables. The server checks again;
  hiding is not security.
- Private sub-widgets are classes, not methods that return widgets. `const` wherever possible.
- Keyboard: every daily action has a shortcut registered with `AppShortcut`.

---

## 5. Dependency injection

One `setupLocator()` in `core/utils/services_locator.dart`, called in `main()`, with sections in
this order: Core → Secure storage → Database and sync → Auth → Data sources → Repositories → Use
cases (grouped per feature).

- Data sources and repositories are registered **by abstract type**.
- `getIt` is read only in `app_providers.dart` and route builders. A `getIt` call inside a widget,
  cubit, use case or repository is a violation; pass dependencies through constructors.
- Cubits are not registered in `get_it`; they are created in `BlocProvider`.

---

## 6. Providers and routing

- `app_providers.dart` holds only app-wide cubits: `SessionBloc` (who is unlocked, lock, switch
  user), `SyncStatusCubit`, `LocaleCubit`, `AlertsCubit`. Everything else is provided at its route.
- `go_router` with one `ShellRoute` for the frame (rail, top bar, colleague panel). Route paths are
  constants in `AppRoutes`. Arguments that are not a simple id use a typed `<Screen>Params` passed
  as `extra`; a missing or wrong argument shows the not-found screen.
- Redirects, in order: no device registration → device setup; no unlocked member → lock screen;
  licence read-only → allow read routes only; missing permission → no-permission screen.
- No patient data in a route path or query string: ids only.

---

## 7. Theme, tokens and shared widgets

`docs/DESIGN_SYSTEM.md` is the specification. In code:

- `core/theme/app_colors.dart` is a `ThemeExtension` with every colour token for light and dark,
  read as `context.colors.<token>`. `AppSizes`, `AppTypography`, `AppMotion`, `AppShadows` hold the
  rest. `AppTheme` builds `ThemeData` only from these.
- A missing shade or size is added to the tokens and to the design system first.
- Shared components are prefixed `App`, live in `core/widgets/`, and appear in the component gallery
  (`features/dev_gallery`) in the same task that creates them.
- RTL: `EdgeInsetsDirectional`, `AlignmentDirectional`, start and end only.
- Amounts, dates and phones are rendered only through `AppMoney`, `AppDateText`, `AppPhoneText`.

---

## 8. Translations

- `easy_localization` with `assets/translations/ar.json` and `en.json`. Arabic is the default and
  the fallback is English.
- Every user-visible string is a constant in `core/strings/<feature>_strings.dart` with a semantic
  dotted key, rendered with `.tr()`:

  ```dart
  abstract class PatientsStrings {
    static const String quickRegisterTitle = 'patients.quick_register.title';
    static const String samePhoneQuestion = 'patients.same_phone.question';
  }
  ```

- Arguments use named args (`{name}`, `{amount}`); plurals use the plural form of the package, since
  Arabic has six plural forms.
- `Failure.messageKey`, validation messages, PDF text and guided-step text are keys too.
- `test/core/strings/translations_test.dart` fails when the two JSON files do not have identical
  keys, when a `<Feature>Strings` constant has no entry, or when a JSON key has no constant.
- Words come from `docs/glossary.md`.
- `.tr()` does not make a widget rebuild when the language changes. Always switch language through
  `LanguageSwitcher.switchTo` (`core/utils/language_switcher.dart`): it loads the new words and then
  recreates every page once (each page is wrapped in a widget keyed by a language generation, so
  every route must be created through `AppRouter._page`). Never call
  `context.setLocale` directly, and do not work around this per screen.

---

## 9. Database names and the local schema

- `core/db/tables.dart` holds table names; `core/db/cols/<table>_cols.dart` holds column names, one
  file per table.
- `core/sync/schema.dart` is the PowerSync schema. A table is added to it, to the Supabase
  migration, to the RLS policies and to `powersync/sync-rules.yaml` in the **same task**, only when a
  slice needs it.
- Values stored as text (statuses, kinds, modes) are explicit string codes with a Dart enum that has
  `value` and `fromValue` with a safe default. Never store `enum.toString()` or an index.
- Dates are stored as UTC ISO-8601 text; business dates (cash day, appointment day) as `YYYY-MM-DD`.
- Migrations are append-only files in `supabase/migrations`; a released one is never edited. Changes
  are additive: new tables, new nullable columns or columns with a default.
- `docs/SUPABASE.md` holds the backend conventions, reusable SQL, commands and the per-slice log.
  Read it before touching the backend and update it in the same commit.

---

## 10. Sync, identity and money

**Upload connector (`core/sync`)**

- Each queued change is uploaded with the Supabase session of the member in its `updated_by`, so
  the server identifies the actor from the session. The app never sends "who did this" as trusted
  data.
- Plain tables are written under RLS. Tables with rules go through an RPC (`book_appointment`,
  `post_payment`, `close_cash_day`).
- A refused non-money change becomes a `sync_issues` row shown in "Needs attention". It is never
  dropped.
- Money rows are never refused for breaking a business rule. The server keeps the row and writes a
  `review_flags` row, shown to the owner under "To review".
- Uploads are idempotent: the row id is the key, so a retry does nothing.

**Identity (`core/auth`)**

- A member signs in online once per device; the session is stored with `flutter_secure_storage`.
- Unlock is by PIN, checked against a salted hash kept locally. Five wrong attempts require the
  full sign-in. The app locks after idle time.
- `CurrentMember` (member id, role, permissions, limits) is read from the session bloc and injected
  into `AppDatabase` for write stamps.

**Slice 002 implementation notes**

- `MemberSessionPool` keeps one non-singleton `SupabaseClient` per signed-in member (sessions in
  `SecureStore`, one `session.<memberId>` entry per member; every entry lives in a single
  keychain item, see docs/macos-signing.md). Calls made "as" a member (enrol, set PIN, upload, staff
  actions) always take the client of that member's id; nothing uses a global current user.
- Every write to `contacts`, `events` and `audit_log` carries `_metadata` `{"m": member id, "t":
  device time}` (PowerSync `trackMetadata`). The connector reads it to choose the session and the
  device time for the merge; the server takes the actor from the session, never from the payload.
- Parking: a change the server refuses (or whose member has no session) is copied whole into the
  local-only `sync_issues` table and the queue entry is completed, so one member's problem never
  blocks anybody else (FR-025). `UploadClassifier` decides retry or park from the error; codes and
  messages that could hold patient data are reduced by `safeServerCode` before they are stored or
  logged. "Try again" replays the stored entries through `SynapseConnector.replay`.
- `SyncRepo.watchStatus` joins the connection, the `ps_crud` queue length and the open issues into
  one state (needs attention > offline > waiting > up to date).
- Staff and clinic settings are online-only: `staff-admin` (Edge Function) and
  `set_idle_lock_minutes`, with a 10-second limit that reads as "needs the internet".

**Money**

- `Money` wraps an `int` of minor units, with `+`, `-`, `percent()` and one rounding rule
  defined once (half up, to the piastre). Parsing and display go through `AppFormat`.
- Money tables are insert-only: a correction is a new row pointing at the one it reverses, with a
  reason.
- Balances are computed by query; never stored.
- Numbers (patient code, ticket, invoice, receipt) come from `NumberingService`: branch code +
  device code + a serial kept in a local counter table, inside the same transaction as the row.
- Drawer money carries the `cash_day_id` of the open day. Closing a day inserts a
  `cash_day_closings` row and works offline.

---

## 11. Core services

Small classes with one job in `core/`, registered in DI when they hold state or touch the platform:
`AlertsService`, `PdfService`, `NumberingService`, `DeviceService`, `ClockService` (device time plus
the last server time seen), `SecureStore`. Pure helpers may be static (`PhoneUtil.toE164`).

`ClockService` is the only source of "now", so tests can control time and the cash day guard can
compare against server time. In the app it is `TrustedClockService` (review D item 23): the trusted clock
of the licence (PC time plus the server's offset, never below the highest time seen) stamps every record.
`ClockHealth` watches it; while the PC clock is more than 5 minutes off the server, or was set back, the
red `ClockAppStrip` shows and `LicenceWriteGuard.clockSensitive` tables (money, cash day, expenses, doctor
payouts, approvals, the queue) refuse saves with `ClockWrongFailure`. Never call `DateTime.now()` for a
stamp, a lock or a timer that a person could shorten by moving the clock.

### 11.1 Scheduling rules (phase 2)

Booking, walk-ins, arrival and Record visit share these pure domain rules; a screen never decides on its own:

| Rule | File | Decides |
| --- | --- | --- |
| `PolicyResolver` | `core/region/policy_resolver.dart` | Each booking setting for (doctor, branch): doctor@branch > doctor > specialty@branch > specialty > branch > clinic > default, with where it came from (`BookingSettings.from`). Mirrored by `_resolve_booking_policy`. |
| `SlotGrid` | `features/booking/domain/rules/slot_grid.dart` | The doctor's grid is `slot_minutes`; a service takes 1–4 slots in a row (`catalog_items.slots`, else its length in whole slots); the estimated time of the n-th patient of a period. |
| `FreeTimes.of` | `features/booking/domain/rules/free_times.dart` | Bookable starts on the grid, a visit of `slots × grid` that fits and overlaps nothing; periods that book by place (their own `doctor_periods.policy`, else the doctor's) offer no times. |
| `IntakeRules` | `features/booking/domain/rules/intake_rules.dart` | Whether a walk-in can be added now (bookings-only doctor or period, walk-in cut-off, day over). Asked by the walk-in sheet and again inside `addWalkIn`. |
| `EntryService` | `features/booking/domain/rules/entry_service.dart` | The visit's opening service (consultation, follow-up service, nothing for a free follow-up). Used by Book, Walk-in (`OfferedSql`), Record visit. |
| `VisitCharges` | `features/booking/domain/rules/visit_charges.dart` | Services charged automatically besides the opening one (`visit_charge_rules`: specialty rules, a doctor's own or "off"; every visit / new visits / first visit). Used by arrival (one multi-line invoice) and Record visit. Prices stay with the price resolver. |
| `TimeInput.parseSmart` | `core/utils/time_input.dart` | «7», «7م», «730», «٧ونص»: a bare hour is placed in the field's window (the doctor's hours) or `TimeInput.clinicHours` (`ClinicHoursWatcher`). |

**A website request is not a booking (specs/024 FR-034a).** An appointment in status `requested` holds a place until
reception confirms it (→ `booked`), declines it, or it expires (→ `cancelled`, `request_declined` /
`request_expired`). One rule, the same on the server and on this PC:

- **Takes a place** only when `hold_counts` is `capacity` (the default): free times, capacity, conflicts, the day and
  period maximum count it (`AppointmentEntity.takesPlace`, `ApptLite.isActive`, SQL `ApptStates.takesPlace*`; server
  `_appt_takes_place`). `online_share` holds count only against the online share (server, online booking);
  `outside` holds against nothing.
- **Is never a booking** (`AppointmentEntity.isBooking`, `ApptStates.isBooking*` / `notLive`; server
  `_appt_is_booking`): not called, queued, reminded or confirmed as a booking; not in attendance, no-shows,
  follow-ups, growth, AI rules, ads results, doctor pay or reports; it cannot arrive and it does not make a lead a
  patient. A declined or expired request was never a booking either. Positive status lists (`IN ('booked',
  'confirmed', …)`) leave it out by themselves; every negative list (`NOT IN ('cancelled', …)`) must say which side
  it is on.
- **Shows** on the calendar, the day grid and the patient's appointments as «طلب من الموقع · مستني تأكيد» with
  Confirm / Decline (`appointments.manage`), and in the appointment's story. Both answers close the request's
  `web_request` task (offline); the server settles the hold from it (`_site_hold_settle`, the only way out of
  `requested`) and this PC echoes the change at once (`RequestHold`, not uploaded).

---

## 12. Errors and logging

1. Data source: throws.
2. Repository: `execute` / `executeStream` → `Left(Failure)`.
3. Use case: passes through, or returns its own `Failure` for a broken rule.
4. Cubit: `fold` → `Failure…State`.
5. Screen: toast with `failure.messageKey.tr()`; `AppErrorState` with retry when there is nothing to
   show.
6. Logging: `package:logging` and Sentry. No `print`. No names, phones, diagnoses or amounts in any
   log line or error report: ids only.

---

## 13. Code style

- `flutter_lints` plus: `prefer_const_constructors`, `prefer_const_literals_to_create_immutables`,
  `avoid_print`, `always_declare_return_types`, `prefer_final_locals`, `unawaited_futures`,
  `use_build_context_synchronously`, `directives_ordering`, `require_trailing_commas`,
  `always_use_package_imports`.
- `tool/check_ui_rules.dart` (run in CI) fails on raw colours, raw text styles, `left`/`right`
  insets and string literals passed to `Text(` inside `lib/features`.
- Absolute `package:synapse/...` imports only.
- `main.dart` is bootstrap only.
- Comments explain why, in English. No commented-out code; no `TODO` without an issue.
- Before finishing a task: `dart format .`, `flutter analyze` with zero issues, `flutter test`.

---

## 14. Testing

| Layer | What to test | Tools |
| --- | --- | --- |
| Models | `fromRow` ↔ `toRow` round trip, defaults on missing columns | `flutter_test` |
| Domain rules | Pricing, shares, queue order, numbering, limits, with the shared case tables | `flutter_test` |
| Use cases | Forwards params, returns the repo result | `mocktail` |
| Repositories | Success → `Right`; each exception → expected `Failure` | `mocktail` |
| Data sources | Real queries against an in-memory SQLite with the app schema | `flutter_test` |
| Cubits | State sequence for success and failure; stream updates | `bloc_test` |
| Widgets | One test per main flow; five states of a list; goldens for core components (light/dark × AR/EN) | `flutter_test` |
| Offline | Per feature that writes: write with no connection, reconnect, verify on the server | integration |
| SQL | RLS isolation between two clinics, money rules, permission checks, flags | pgTAP |

Test paths mirror the source: `test/features/<feature>/<layer>/<file>_test.dart`. Use `Entity.fake`.
For money and sync, tests are written before the code.

---

## 15. Checklist: add a user story

Work through one story at a time, in this order, and run the app at the end.

1. **Words:** add keys to `<Feature>Strings`, `ar.json`, `en.json` (from the glossary).
2. **Schema (only if needed):** migration, RLS policy, sync rule, PowerSync schema, `Tables`/`Cols`.
3. **Domain:** entity → repo method → use case (+ params).
4. **Data:** model → data source method and SQL → repo impl.
5. **DI:** register by abstract type.
6. **Presentation:** cubit and states → screen and widgets from `App*` components → route.
7. **Tests:** as in section 14 for what was added.
8. **Verify:** format, analyze, test; run the story in Arabic and English; walk the screen
   checklist in `docs/DESIGN_SYSTEM.md` §13; try it with the network off.

### 15.1 Adding a permission (constitution IV)

Every new screen or action has a permission key; access is never decided by a role key.

1. **Matrix:** add the key to `supabase/tests/fixtures/permissions.json`: group, requires, sensitive, owner_only,
   writes, server_checked (or `client_only_reason`), and `true`/`false` for **every** preset role.
2. **Server:** `python3 tool/gen_permission_sql.py` prints `permission_catalogue()` and `role_templates()` for the
   migration; the same migration grants the key to live owner roles (and to the roles it was split from) and checks
   it with `has_permission(org, '<key>')` in the RPC or policy. Run `permission_matrix.test.sql`.
3. **Dart:** `Permission` enum (+ `Permission.writes` when it changes data) and `PermissionCatalogue`.
4. **Words:** `permissions.<key>.title` and `.hint` with `tool/add_strings.py` (all five language files).
5. **Tests:** `test/core/auth/permission_matrix_test.dart` fails when any of the above is missing, when the role
   editor does not show the key, or when a new `RoleKey.owner` test appears.

---

## 16. What changed from the DentalX guide

| Topic | DentalX guide | SYNAPSE |
| --- | --- | --- |
| Backend | Firebase, Firestore rules | Supabase Postgres with RLS, PowerSync local SQLite |
| Reads | Fetch, cache in the cubit, `addItem`/`updateItem` | Watch queries; the stream is the cache |
| Connectivity | Checked before every repository call | Never checked for local work |
| Deletes | `isDeleted` flag | `deleted_at`; money tables insert-only |
| Routing | Named routes with `onGenerateRoute` | `go_router` |
| Colours | Static `AppColors` | `ThemeExtension` tokens, light and dark |
| Failure text | Localized string | Translation key, resolved in the UI |
| Backend names | `ApiData` | `Tables` and `Cols` |
| Scaffolding | Mason bricks required | Optional; not required |
| Security | Firestore rules | RLS plus validating SQL functions; actor taken from the session |
| Build order | Layer by layer per feature | One user story through all layers |

---

## 17. What not to do

- Don't add a package that duplicates an existing one, or any package without a written reason.
- Don't call Supabase, PowerSync or secure storage from cubits or widgets.
- Don't put business logic in widgets or UI code in cubits.
- Don't hardcode strings, colours, sizes, table or column names, or asset paths.
- Don't use `double` for money, or update or delete a money row.
- Don't hard-delete anything; don't write a row without its stamps.
- Don't block a local action on the internet, and don't show a spinner for local work.
- Don't put patient data in logs, routes or error reports.
- Don't build a layer ahead of the story that needs it.
- Don't change files unrelated to the task.
