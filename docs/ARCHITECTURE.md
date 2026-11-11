# Flutter Architecture & Coding Guide (feature-first Clean Architecture)

> **How to use this file.** Copy it into a new project (as `CLAUDE.md`, `AGENTS.md`, or
> `docs/ARCHITECTURE.md` and reference it from your AI tool's instructions). Tell the AI:
> *"Follow `docs/ARCHITECTURE.md` exactly for every file you create or edit. If a request conflicts
> with it, say so before writing code."*
>
> This guide was extracted from the DentalX app (Flutter + Firebase + Cloudflare R2, 3 languages,
> admin + student roles) and **corrected where the original code was not best practice**.
> Every rule marked **[FIX]** is a deliberate improvement over how DentalX was first written.
> New projects must follow the corrected version. Section 17 lists every fix and what to do
> about it in an existing codebase.

---

## 0. TL;DR rules for the AI (read this first)

1. **Feature-first folders.** `lib/core/` for shared code, `lib/features/<feature>/` for everything
   else. Each feature has exactly three layers: `domain/`, `data/`, `presentation/`.
2. **Dependency direction:** `presentation → domain ← data`. Domain imports nothing from Flutter,
   Firebase, Dio, or any other layer. Presentation never imports `data/`.
3. **Errors never throw past the repository.** Data sources throw; the repository catches and returns
   `Either<Failure, T>` (dartz). Use cases and cubits only ever see `Either`.
4. **One use case = one action = one class**, extends `MainUsecase<T, Param>`, single `call({required Param params})`.
5. **State management = `flutter_bloc`.** `Cubit` for CRUD/list screens, `Bloc` + events only when
   there are many distinct, overlapping events (auth). States are plain `abstract class` +
   `Initial / Loading / Success / Failure` subclasses.
6. **DI = `get_it`**, registered once in `core/utils/services_locator.dart`, registered **by abstract
   type** **[FIX]**. `getIt` is used only in `AppProviders` / composition root, **never inside widgets**.
7. **No hardcoded user-visible strings, colors, sizes, collection names or field names.** They live in
   `core/strings`, `core/constants`, `core/api_data`. **[FIX: the original code leaked many literals into screens.]**
8. **No secrets in the app.** No API keys, service accounts, or storage secrets in Dart code or
   `assets/`. **[FIX: the original shipped some; see §15.]**
9. **Entities are immutable `Equatable`s with `copyWith`.** Models extend entities and own all
   JSON/Firestore conversion.
10. **Soft delete** (`isDeleted`) instead of hard delete for user-facing content.
11. **Every new entity gets a Mason brick run** (`get_cubit`, `save_cubit`) before hand-writing cubits.
12. **Write tests** for every use case, repository, and cubit you add. **[FIX: original had none.]**

---

## 1. Tech stack (defaults for every new project)

| Concern | Package | Notes |
| --- | --- | --- |
| State management | `flutter_bloc` | Cubits by default |
| Functional errors | `dartz` | `Either<Failure, T>` |
| Value equality | `equatable` | Entities and states that carry data |
| DI | `get_it` | Single `setupLocator()` |
| Backend | `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_messaging` | Swap the data layer for REST/Supabase by replacing datasources only |
| HTTP | `dio` | Only inside datasources/services |
| Localization | `easy_localization` | JSON files in `assets/translations/`, one per locale |
| Local prefs | `shared_preferences` wrapped in `SharedPrefServices` | Never call the plugin from UI |
| Connectivity | `internet_connection_checker_plus` behind `NetworkInfo` | Abstracted so it can be mocked |
| Images | `cached_network_image`, `flutter_svg`, `image_picker`, `flutter_image_compress` | |
| Loading UI | `skeletonizer` | Prefer skeletons over spinners for lists |
| Scaffolding | `mason_cli` bricks in `/bricks` | Generates cubits + states |
| Tests (add) | `flutter_test`, `mocktail`, `bloc_test` | **[FIX]** |

---

## 2. Project structure

```
lib/
├── main.dart                     # bootstrap only (Firebase, locale, DI, runApp)
├── app.dart                      # MaterialApp, theme, routes
├── app_providers.dart            # MultiBlocProvider for APP-WIDE cubits only
├── firebase_options.dart         # generated, committed, not a secret
├── core/
│   ├── api_data/                 # ApiData (collection + field names), enums that map to backend values
│   ├── constants/                # AppColors, AppSizes, AppAssets, AppGradient
│   ├── failure/                  # Failure, AppException types, FirebaseFailureMapper
│   ├── network/                  # NetworkInfo (abstract) + NetworkInfoImpl
│   ├── strings/                  # <Feature>Strings classes (localization keys)
│   ├── themes/                   # MyTheme + widget_themes/ (one file per widget theme)
│   ├── usecases/                 # MainUsecase<T, Param>, NoParams
│   ├── utils/                    # services_locator, app_routes, *_service.dart (device, biometrics, notifications...)
│   ├── validators_and_helpers/   # validation.dart, formatters, small pure helpers
│   ├── variables_and_enums/      # SharedPrefVariables, UI enums
│   └── widgets/                  # App* shared widgets (AppScaffold, AppBtn, AppTff...) + dialogs/ snack_bars/
└── features/
    └── <feature>/                # auth, courses, home, profile, notifications, admin, ...
        ├── domain/
        │   ├── entities/         # <name>_entity.dart
        │   ├── params/           # <action>_params.dart (only when a use case needs >1 input)
        │   ├── repo/             # <feature>_repo.dart  (abstract)
        │   └── usecases/         # <verb>_<name>_usecase.dart
        ├── data/
        │   ├── models/           # <name>_model.dart (extends entity)
        │   ├── datasources/      # main_<feature>_datasource.dart (abstract) + firestore_<feature>_datasource.dart
        │   └── repo/             # <feature>_repo_impl.dart
        └── presentation/
            ├── <screen>_screen.dart
            ├── manager/          # cubits / blocs + states (+ events)
            │   ├── get_<name>s_cubit/   # list/fetch cubit
            │   └── <name>_cubit/        # save/edit/delete cubit
            ├── params/           # navigation argument classes (e.g. video_screen_params.dart)
            └── widgets/          # widgets used only by this feature
```

Rules:
- A widget used by **two or more features** moves to `core/widgets/`. Used by one feature → stays in that
  feature's `widgets/`.
- A feature may depend on another feature's **domain** (entities/use cases) but never its `data` or `presentation` internals.
- **[FIX] File size limit:** ≤ 300 lines per screen file and ≤ 400 lines per datasource. When a file passes the
  limit, split it: extract private widgets into `widgets/`, split a god-datasource by sub-entity
  (e.g. `courses`, `lessons`, `lives`, `instructors` datasources instead of one 900-line file).

---

## 3. Naming conventions

| Thing | Convention | Example |
| --- | --- | --- |
| Files | `snake_case.dart` | `get_countries_usecase.dart` |
| Classes | `PascalCase` | `CountryEntity` |
| Entity / Model | `<Name>Entity` / `<Name>Model` | `CourseEntity`, `CourseModel` |
| Abstract repo | `<Feature>Repo` | `CountryRepo` |
| Repo impl | `<Feature>RepoImpl` | `CountryRepoImpl` **[FIX: original mixed `Impl`, `Implem`, `Implem`; use `Impl` only]** |
| Abstract datasource | `Main<Feature>Datasource` | `MainCountryDatasource` |
| Datasource impl | `<Backend><Feature>Datasource` | `FirestoreCountryDatasource` |
| Use case | `<Verb><Name>Usecase` | `GetCountriesUsecase`, `SaveCountryUsecase` |
| Cubit | `<Name>Cubit`, list cubit `Get<Name>sCubit` | `CountryCubit`, `GetInstructorsCubit` |
| States base | `<Name>States` (plural `s`) | `CountryStates` |
| States | `Initial<Name>State`, `Loading<Name>State`, `Success<Name>State`, `Failure<Name>State` | `FailureCountryState` |
| Screens | `<name>_screen.dart` / `<Name>Screen` | `CountriesScreen` |
| Shared widgets | `App<Thing>` | `AppBtn`, `AppScaffold`, `AppTff` |
| Strings classes | `<Feature>Strings` | `AuthStrings` |
| Route constants | `k<Name>Screen` in `AppRoutes` | `kSigninScreen` |
| Booleans | `is/has/can` prefix | `isDeleted`, `hasWhatsapp` |
| Private members | leading `_` | `_execute`, `_fetch` |

**[FIX]** Spelling matters (`device_indentifier_service` was misspelled). The AI must spell-check new file and
class names, and must not rename existing ones without being asked.

---

## 4. Layer contracts

### 4.1 Domain layer (pure Dart)

**Entity**: immutable, `Equatable`, `const` constructor, `copyWith`, optional `fake` for previews/tests, computed getters for
presentation-friendly derived values, a readable `toString`.

```dart
import 'package:equatable/equatable.dart';

class CountryEntity extends Equatable {
  final String id;
  final String name;

  /// eg, sa, ae ...
  final String countryIso;

  /// EGP, SAR, AED ...
  final String currency;

  final List<String> supportPhones;

  /// [FIX] non-nullable. The original used `bool?`, which forced `!= true` checks everywhere.
  final bool isDeleted;

  const CountryEntity({
    required this.id,
    required this.name,
    required this.countryIso,
    required this.currency,
    required this.supportPhones,
    this.isDeleted = false,
  });

  /// Sample data for previews and tests.
  static const fake = CountryEntity(
    id: 'egypt',
    name: 'Egypt',
    countryIso: 'eg',
    currency: 'EGP',
    supportPhones: ['+20123456789'],
  );

  CountryEntity copyWith({
    String? id,
    String? name,
    String? countryIso,
    String? currency,
    List<String>? supportPhones,
    bool? isDeleted,
  }) {
    return CountryEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      countryIso: countryIso ?? this.countryIso,
      currency: currency ?? this.currency,
      supportPhones: supportPhones ?? this.supportPhones,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  bool get hasSupportPhone => supportPhones.isNotEmpty;
  String? get primarySupportPhone => supportPhones.isEmpty ? null : supportPhones.first;

  @override
  List<Object?> get props => [id, name, countryIso, currency, supportPhones, isDeleted];
}
```

**Abstract repository**: one method per use case, always `Future<Either<Failure, T>>`, named parameters, doc comment per method.

```dart
abstract class CountryRepo {
  /// Get all non-deleted countries.
  Future<Either<Failure, List<CountryEntity>>> getCountries();

  /// Create or update a country.
  Future<Either<Failure, void>> saveCountry({required CountryEntity country});
}
```

**Use case**: base contract in `core/usecases/main_usecase.dart`:

```dart
abstract class MainUsecase<T, Param> {
  const MainUsecase();
  Future<Either<Failure, T>> call({required Param params});
}

class NoParams {
  const NoParams();
}
```

Concrete use case: thin, depends only on the abstract repo.

```dart
class GetCountriesUsecase extends MainUsecase<List<CountryEntity>, NoParams> {
  final CountryRepo countryRepo;
  const GetCountriesUsecase({required this.countryRepo});

  @override
  Future<Either<Failure, List<CountryEntity>>> call({required NoParams params}) {
    return countryRepo.getCountries();
  }
}

class SaveCountryUsecase extends MainUsecase<void, CountryEntity> {
  final CountryRepo countryRepo;
  const SaveCountryUsecase({required this.countryRepo});

  @override
  Future<Either<Failure, void>> call({required CountryEntity params}) {
    return countryRepo.saveCountry(country: params);
  }
}
```

- Need more than one input → create a `params` class in `domain/params/` (e.g. `GetBannersParams(isAdmin, currentCountryIso)`).
- A use case may hold business rules (validation, ordering, permission) when they are not UI concerns. Pure pass-through is fine; **don't skip the use case** to call a repo from a cubit.

### 4.2 Data layer

**Model** extends the entity. It owns *all* serialization: `fromEntity`, `toEntity`, `fromFirestore`, `fromJson`, `toJson`, `copyWith`.

```dart
class CountryModel extends CountryEntity {
  const CountryModel({
    required super.id,
    required super.name,
    required super.countryIso,
    required super.currency,
    required super.supportPhones,
    super.isDeleted,
  });

  //==========================================================================
  // FROM ENTITY / TO ENTITY
  //==========================================================================

  factory CountryModel.fromEntity(CountryEntity e) => CountryModel(
        id: e.id,
        name: e.name,
        countryIso: e.countryIso,
        currency: e.currency,
        supportPhones: List<String>.from(e.supportPhones),
        isDeleted: e.isDeleted,
      );

  CountryEntity toEntity() => this;

  //==========================================================================
  // FROM FIRESTORE / FROM JSON
  //==========================================================================

  factory CountryModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) =>
      CountryModel.fromJson(doc.data() ?? const {}, id: doc.id);

  factory CountryModel.fromJson(Map<String, dynamic> json, {required String id}) {
    return CountryModel(
      id: id,
      name: json[ApiData.name] as String? ?? '',
      countryIso: json[ApiData.iso] as String? ?? '',
      currency: json[ApiData.currency] as String? ?? '',
      supportPhones: List<String>.from(json[ApiData.supportPhones] ?? const []),
      isDeleted: json[ApiData.isDeleted] as bool? ?? false,
    );
  }

  //==========================================================================
  // TO JSON
  //==========================================================================

  Map<String, dynamic> toJson() => {
        ApiData.name: name,
        ApiData.iso: countryIso,
        ApiData.currency: currency,
        ApiData.supportPhones: supportPhones,
        ApiData.isDeleted: isDeleted,
      };
}
```

Rules:
- Parse defensively: every field has a safe default (`as String? ?? ''`, `(x as num?)?.toDouble() ?? 0.0`).
- **[FIX]** JSON keys come from `ApiData.<field>` constants, never raw string literals (the original mixed both, which makes
  renames dangerous).
- Multilingual content is stored as three fields or a map (`titleEn`, `titleAr`, `titleFr`) and resolved to the current locale
  in the model/entity getter, not in widgets.
- Section comments use the `//====` banner style shown above.

**Abstract datasource** (so the backend can be swapped and mocked):

```dart
abstract class MainCountryDatasource {
  Future<List<CountryModel>> getCountries();
  Future<void> saveCountry({required CountryModel country});
}
```

**Concrete datasource**: talks to Firestore only. It **throws** (`FirebaseException`, `AppException`, `ArgumentError`); it never returns `Either`.

```dart
class FirestoreCountryDatasource implements MainCountryDatasource {
  final FirebaseFirestore firestore;
  const FirestoreCountryDatasource({required this.firestore});

  CollectionReference<Map<String, dynamic>> get _countries =>
      firestore.collection(ApiData.countriesCollection);

  //══════════════════════════════════════════════
  // GET COUNTRIES
  //══════════════════════════════════════════════

  @override
  Future<List<CountryModel>> getCountries() async {
    final snapshot = await _countries.where(ApiData.isDeleted, isEqualTo: false).get();

    final countries = snapshot.docs.map(CountryModel.fromFirestore).toList(growable: false)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return countries;
  }

  //══════════════════════════════════════════════
  // SAVE COUNTRY
  //══════════════════════════════════════════════

  @override
  Future<void> saveCountry({required CountryModel country}) async {
    await _countries.doc(country.id).set(country.toJson(), SetOptions(merge: true));
  }
}
```

Datasource conventions:
- Collections are exposed through private getters (`_countries`) built from `ApiData` constants.
- Deterministic document ids where a pair must be unique (e.g. `'${userId}_$courseId'` for enrollments) so existence checks need no query.
- Soft delete = `isDeleted: true` and a `where(isDeleted == false)` in reads. Keep it consistent in every read.
- File/image uploads go through a dedicated service (`ImageStorageService`) called from the datasource. When a stable object key is
  reused, append a cache-busting `?v=<timestamp>` to the stored URL.
- **[FIX]** Never read `Firestore` snapshots with unbounded `.get()` on large collections. Paginate with `limit()` + `startAfterDocument`.

**Repository implementation**: the only place that converts exceptions → `Failure`. **[FIX]** Do not copy `_execute` into every repo (the
original did). Put it in one mixin and reuse it:

```dart
// core/failure/repo_executor.dart
mixin RepoExecutor {
  NetworkInfo get networkInfo;

  Future<Either<Failure, T>> execute<T>(Future<T> Function() action) async {
    try {
      if (!await networkInfo.isConnected) {
        return Left(Failure.noInternet());
      }
      return Right(await action());
    } on FirebaseException catch (e, trace) {
      return Left(FirebaseFailureMapper.map(e, trace));
    } on AppException catch (e, trace) {
      return Left(Failure.fromException(e, trace));
    } on Failure catch (e) {
      return Left(e);
    } catch (e, trace) {
      // [FIX] never show e.toString() to the user. Log it, show a generic message.
      return Left(Failure.unknown(error: e, trace: trace));
    }
  }
}
```

```dart
class CountryRepoImpl with RepoExecutor implements CountryRepo {
  final MainCountryDatasource datasource;
  @override
  final NetworkInfo networkInfo;

  const CountryRepoImpl({required this.datasource, required this.networkInfo});

  //==========================================================================
  // GET COUNTRIES
  //==========================================================================

  @override
  Future<Either<Failure, List<CountryEntity>>> getCountries() {
    return execute(() async {
      final models = await datasource.getCountries();
      return models.map((m) => m.toEntity()).toList(growable: false);
    });
  }

  //==========================================================================
  // SAVE COUNTRY
  //==========================================================================

  @override
  Future<Either<Failure, void>> saveCountry({required CountryEntity country}) {
    return execute(() => datasource.saveCountry(country: CountryModel.fromEntity(country)));
  }
}
```

### 4.3 Failure model

```dart
class Failure {
  final String errorMessage;       // technical, for logs
  final String userFriendlyMessage; // localized, safe to show
  final String errorTrace;         // stack trace, for logs

  const Failure({
    required this.errorMessage,
    required this.userFriendlyMessage,
    required this.errorTrace,
  });
}
```

- **[FIX]** The constructor must be `const` and side-effect free. The original `debugPrint`ed inside the constructor with a decorative
  `'/* ' * 20` banner. Log in the repository (`log(...)`/a logger) instead, and only in debug.
- **[FIX]** `userFriendlyMessage` must be a **localization key resolved with `.tr()`**, never a hardcoded English sentence. The original
  `FirebaseFailureMapper` and `AuthFailure` hardcoded English, which broke the Arabic/French UI.
  ```dart
  case 'user-not-found':
    return Failure(
      errorMessage: e.message ?? e.code,
      errorTrace: trace.toString(),
      userFriendlyMessage: ErrorStrings.userNotFound.tr(),
    );
  ```
- Use `FirebaseFailureMapper.map(e, trace)` for **every** Firebase exception (auth + Firestore + storage) so there is one mapping table.
- Add a `Failure` subclass only when the UI must branch on the type (e.g. `AuthFailure`). Otherwise use the base class.

### 4.4 Presentation layer

**States** (plain classes, no codegen):

```dart
abstract class CountryStates {
  const CountryStates();
}

class InitialCountryState extends CountryStates {
  const InitialCountryState();
}

class LoadingCountryState extends CountryStates {
  const LoadingCountryState();
}

class SuccessCountriesState extends CountryStates {
  final List<CountryEntity> countries;
  const SuccessCountriesState(this.countries);
}

class SuccessSaveCountryState extends CountryStates {
  final CountryEntity country;
  const SuccessSaveCountryState(this.country);
}

class FailureCountryState extends CountryStates {
  final Failure failure;
  const FailureCountryState(this.failure);
}
```

Naming: `Loading` states may be action-specific (`LoadingSigninAuthState`, `LoadingSaveCourseState`) when one cubit runs several actions and the UI must tell them apart.

**Fetch cubit** (list, with a cache that is the single source of truth). Generated by the `get_cubit` brick:

```dart
class GetInstructorsCubit extends Cubit<GetInstructorsStates> {
  final GetInstructorsUsecase getInstructorsUsecase;
  GetInstructorsCubit({required this.getInstructorsUsecase}) : super(const InitialGetInstructorsState());

  /// Local cache (single source of truth). Never expose the mutable list.
  final List<InstructorEntity> _instructors = [];
  List<InstructorEntity> get instructors => List.unmodifiable(_instructors);

  Future<void> load() async {
    emit(const LoadingGetInstructorsState());
    await _fetch();
  }

  Future<void> refresh() => _fetch();   // no Loading state → UI keeps showing cached data

  Future<void> _fetch() async {
    final result = await getInstructorsUsecase(params: const NoParams());
    result.fold(
      (failure) => emit(FailureGetInstructorsState(failure: failure)),
      (items) {
        _instructors
          ..clear()
          ..addAll(items);
        emit(SuccessGetInstructorsState(instructors: instructors));
      },
    );
  }

  // Local mutations after a successful save/delete: keep the list in sync without a refetch.
  void addItem(InstructorEntity item) { _instructors.add(item); _emitSuccess(); }
  void updateItem(InstructorEntity item) {
    final i = _instructors.indexWhere((e) => e.id == item.id);
    if (i == -1) return;
    _instructors[i] = item;
    _emitSuccess();
  }
  void removeItem(InstructorEntity item) { _instructors.removeWhere((e) => e.id == item.id); _emitSuccess(); }
  void clear() { _instructors.clear(); _emitSuccess(); }

  void _emitSuccess() => emit(SuccessGetInstructorsState(instructors: instructors));
}
```

**[FIX]** Do not `_items.clear()` *before* the fetch completes (the original brick did, so a failed refresh wiped the cached list). Clear only inside the success branch.
**[FIX]** Always compare by `id` in `removeItem`, not by object equality.

**Save cubit** (create / edit / delete one entity). Generated by the `save_cubit` brick:

```dart
class InstructorCubit extends Cubit<InstructorStates> {
  final SaveInstructorUsecase saveInstructorUsecase;
  InstructorCubit({required this.saveInstructorUsecase}) : super(const InitialInstructorState());

  Future<void> saveInstructor(InstructorEntity instructor) async {
    emit(const LoadingInstructorState());
    final result = await saveInstructorUsecase(params: instructor);
    result.fold(
      (failure) => emit(FailureInstructorState(failure: failure)),
      (saved) => emit(SuccessInstructorState(instructor: saved)),
    );
  }

  void reset() => emit(const InitialInstructorState());
}
```

Linking the two cubits: the **screen** listens to the save cubit and, on success, calls `getCubit.updateItem(...)` / `addItem(...)`.
Cubits do not hold references to each other.

Cubit rules:
- Cubits call **use cases only**, never repositories or datasources, and never `FirebaseFirestore`/`Dio`.
- Cubits never touch `BuildContext`, `Navigator`, or show snack bars. They emit states; the UI reacts.
- Always `emit` inside `fold` callbacks and guard with `if (isClosed) return;` after any long `await` where the screen can be popped.
- Use `final result = ...` (not `var`).
- Soft delete is a **save** with `copyWith(isDeleted: true)`, through the same save use case.

**Bloc + events** only for flows with many different, possibly concurrent events (auth). Events are in `<name>_event.dart`, handlers are
private `_signin`, `_signup` ... registered with `on<Event>(_handler)`.

**Screens**
- `StatelessWidget` by default; `StatefulWidget` only for controllers, `initState` loading, animations.
- Trigger initial loads in `initState` via `context.read<Cubit>().load()`; app-wide data (countries, banners) is loaded in `AppProviders` with `..load()`.
- Use `BlocConsumer`: `listener` for side effects (snack bars, navigation), `builder` for UI. Use `BlocBuilder` when there are no side effects, with `buildWhen` to limit rebuilds.
- Every list screen handles **five** UI states explicitly: initial/loading (skeleton or `AppLoadingWidget`), failure with nothing cached (`AppFailureWidget` with retry), empty (`NoDataWidget`), data, and refreshing-with-cached-data (thin `LinearProgressIndicator` over the list, never blank the list).
- Admin-only UI is guarded by `context.read<AuthBloc>().isAdmin`; the **authorization itself is also enforced by Firestore Security Rules** (UI hiding is not security).
- Confirm destructive actions with a dialog widget extracted to its own class.
- Private sub-widgets are classes (`_DeleteCountryDialog`), **not** helper methods that return widgets.
- Use `const` constructors everywhere possible; `ListView.separated`/`.builder` for lists.

Reference screen skeleton:

```dart
class CountriesScreen extends StatefulWidget {
  const CountriesScreen({super.key});
  @override
  State<CountriesScreen> createState() => _CountriesScreenState();
}

class _CountriesScreenState extends State<CountriesScreen> {
  @override
  void initState() {
    super.initState();
    context.read<CountryCubit>().getCountries();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: AppAppbar(title: CountryStrings.countries.tr()),            // [FIX] never a raw literal
      body: BlocConsumer<CountryCubit, CountryStates>(
        listener: (context, state) {
          if (state is FailureCountryState) {
            SnackBarServices.error(message: state.failure.userFriendlyMessage);
          }
          if (state is SuccessSaveCountryState) {
            SnackBarServices.success(message: CountryStrings.countrySaved.tr());
          }
        },
        builder: (context, state) {
          final countries = context.read<CountryCubit>().countries;

          if (state is LoadingCountryState && countries.isEmpty) return const AppLoadingWidget();
          if (state is FailureCountryState && countries.isEmpty) {
            return AppFailureWidget(
              failure: state.failure,
              retry: () => context.read<CountryCubit>().getCountries(forceRefresh: true),
            );
          }
          if (countries.isEmpty) return NoDataWidget(message: CountryStrings.noCountriesYet.tr());

          return ListView.separated(
            padding: const EdgeInsets.all(AppSizes.horizontalScaffoldPadding),
            itemCount: countries.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) => CardCountry(country: countries[i]),
          );
        },
      ),
    );
  }
}
```

---

## 5. Dependency injection (`core/utils/services_locator.dart`)

One `setupLocator()` called in `main()` before `runApp`, with banner-commented sections **in this order**:
Core → Shared Preferences → Firebase → Network → Data Sources → Repositories → Use Cases (grouped per feature).

```dart
final GetIt getIt = GetIt.instance;

Future<void> setupLocator() async {
  // ========================= Core =========================
  getIt.registerLazySingleton<Dio>(() => Dio());

  // =================== Shared Preferences =================
  final prefs = await SharedPreferences.getInstance();
  getIt.registerLazySingleton<SharedPreferences>(() => prefs);

  // ====================== Firebase ========================
  getIt.registerLazySingleton<FirebaseAuth>(() => FirebaseAuth.instance);
  getIt.registerLazySingleton<FirebaseFirestore>(() => FirebaseFirestore.instance);

  // ======================= Network ========================
  getIt.registerLazySingleton<InternetConnection>(() => InternetConnection());
  getIt.registerLazySingleton<NetworkInfo>(() => NetworkInfoImpl(internetConnection: getIt()));

  // ====================== Data sources ====================
  getIt.registerLazySingleton<MainCountryDatasource>(
    () => FirestoreCountryDatasource(firestore: getIt()),
  );

  // ====================== Repositories ====================
  getIt.registerLazySingleton<CountryRepo>(
    () => CountryRepoImpl(datasource: getIt(), networkInfo: getIt()),
  );

  // ======================= Use cases ======================
  // Countries
  getIt.registerLazySingleton(() => GetCountriesUsecase(countryRepo: getIt()));
  getIt.registerLazySingleton(() => SaveCountryUsecase(countryRepo: getIt()));
}
```

**[FIX]** Register datasources and repositories **by their abstract type** (`<MainCountryDatasource>`, `<CountryRepo>`). The original registered
concrete types (`getIt<CountryRepoImpl>()`), which defeats the abstraction and makes mocking impossible.

**[FIX]** `getIt` may be read only in `app_providers.dart` / route builders (the composition root). Any `getIt.get()` call inside a widget
or cubit is a violation. Pass dependencies through constructors.

Cubits are **not** registered in `get_it`; they are created in `BlocProvider`.

---

## 6. Providers and routing

### 6.1 `app_providers.dart`
`MultiBlocProvider` above `App` with a `BlocListener` for cross-cutting reactions (logout → clear stack and go to sign-in; profile updated → sync
the cached user in `AuthBloc`).

```dart
BlocProvider(create: (_) => CountryCubit(
  getCountriesUsecase: getIt(),
  saveCountryUsecase: getIt(),
)..getCountries()),
```

**[FIX]** Put only **app-wide** cubits here (Auth, Country, Locale/Settings, Notifications badge, current user profile). The original registered ~30
cubits globally, including admin-only and single-screen cubits, which wastes memory and starts work at launch. Screen-scoped cubits are provided at
the route level:

```dart
case kCourseScreen:
  return MaterialPageRoute(
    builder: (_) => BlocProvider(
      create: (_) => CourseCubit(saveCourseUsecase: getIt()),
      child: CourseScreen(course: args as CourseEntity),
    ),
  );
```

### 6.2 `AppRoutes` (named routes with typed args)
- Route names are `static const kXxxScreen`. Single `onGenerateRoute` with a `switch`.
- Arguments are validated with `if (args is T)`; otherwise return `_errorRoute()` (renders `NoDataScreen`).
- When a screen needs more than one argument, create `<Screen>Params` in `presentation/params/` instead of passing a `Map`.
- **[FIX]** Delete dead constants (the original kept `kPatientScreen`, `kClinicsScreen`, `kAddBookingScreen` from a previous app).
- Use `navigatorKey` (declared once in `main.dart`) only for navigation triggered outside the widget tree (logout, notification tap).

---

## 7. Theming, design tokens, and shared widgets

Single dark/light theme in `core/themes/my_theme.dart`, built from small files in `widget_themes/` (`appbar_theme.dart`, `text_field_theme.dart`...).

- **Colors:** only `AppColors.<token>` (`primary`, `scaffoldBG`, `surface`, `card`, `textPrimary`, `textSecondary`, `border`, `success`, `error`...). Grouped with
  `//====` banners: BRAND, BACKGROUNDS, SURFACES, GLASS, TEXT, ICONS, BORDERS, GLOWS, domain-specific (difficulty, rating, video).
  **[FIX]** No `Color(0xFF...)` or `Colors.white.withValues(alpha: .6)` in screens. If a shade is missing, add a token to `AppColors` first
  (the original repeated `Color(0xFF0D1424)` and `Colors.white.withValues(alpha: .6)` in many screens).
- **Sizes/spacing:** `AppSizes` (`horizontalScaffoldPadding`, `containerBorderRadius`...). **[FIX]** Use a spacing scale (4, 8, 12, 16, 24, 32) as `AppSizes.s4 ... s32` instead of magic numbers.
- **Text:** `Theme.of(context).textTheme.<style>`; fonts declared once in the theme.
- **Assets:** constants in `AppAssets`; never inline a path string.
- **Shared widgets** are prefixed `App` and live in `core/widgets/`: `AppScaffold` (safe area, edge-to-edge status bar, horizontal padding), `AppAppbar`, `AppBtn`
  (`onPressed`, `isLoading`, `text`, optional gradient/outline), `AppTff` (text field), `AppBottomSheet`, `AppLoadingWidget`, `AppFailureWidget`, `NoDataWidget`,
  `AppBadge`, `AppAvatarWidget`, `AppContainer`, `AppGlassContainer`... A new screen is assembled from these; do not use raw `Scaffold`, `ElevatedButton`, or `TextFormField`.
- **[FIX]** Shared widgets must use theme/tokens too. The original `AppFailureWidget` used a light-theme palette inside a dark app, and hardcoded `"Something Wrong!"` and `"Retry"`.
- Feedback: `SnackBarServices.success/error/info(message: ...)`. Dialogs live in `core/widgets/dialogs/`.
- Loading: `Skeletonizer` for list/detail placeholders (configured once in `App` via `SkeletonizerConfig`).
- RTL: use `EdgeInsetsDirectional`, `AlignmentDirectional`, `start/end` (not left/right) so Arabic works. Use `Directionality` from `context`, never assume LTR.
- Accessibility: tap targets ≥ 48 dp, `Semantics`/`tooltip` on icon-only buttons, text scales with the system.

---

## 8. Localization

- `easy_localization`, JSON per locale in `assets/translations/` (`en-US.json`, `ar-EG.json`, `fr-MA.json`). Supported locales declared in `AppLocalization`.
- **Every** user-visible string is a constant in a `core/strings/<feature>_strings.dart` class and rendered with `.tr()`:

  ```dart
  abstract class AuthStrings {
    static const String signIn = 'auth.sign_in';
    static const String waitBeforeRequestingAnotherEmail = 'auth.wait_before_another_email';
  }
  // usage
  Text(AuthStrings.signIn.tr())
  ```

  **[FIX]** DentalX used the English sentence itself as the key (`"Sign in to continue your learning journey"`). That breaks when the English copy is edited and
  collides on duplicates. New projects use **semantic dotted keys** (`feature.thing`) and keep the English text only in `en-US.json`. Keep the three JSON files key-identical (add a CI check).
- Arguments: `'courses.lessons_count'.tr(namedArgs: {'count': '$n'})` with `{count}` in the JSON.
- **Multilingual backend content** (course titles, descriptions): stored per language in Firestore, chosen by the entity getter for the current locale with English fallback.
- **[FIX]** Don't embed literals in screens or widgets (`"Countries"`, `"Retry"`, `"Delete country?"`, `"Country saved"`). Lint rule or review check: grep for `Text("` and `Text('` in `lib/features`.
- Dates/currency/numbers: `intl` formatters from `core/validators_and_helpers/date_time_formatter.dart` using the active locale.

---

## 9. Constants for backend names (`core/api_data/api_data.dart`)

One `abstract class ApiData` with sections: Firebase Collections, Object-storage sub-folders, User Fields, Course Fields, ... Every Firestore collection and field name is a constant.

```dart
abstract class ApiData {
  // ===== Collections =====
  static const String usersCollection = 'users';
  static const String countriesCollection = 'countries';

  // ===== Common fields =====
  static const String isDeleted = 'isDeleted';
  static const String order = 'order';
}
```

Enums that map to stored values (user roles, resource types, difficulty, payment type) live beside it with a `fromString`/`value` pair and a safe default.
**[FIX]** Split `ApiData` per feature once it passes ~150 lines (the original reached 339 lines).

---

## 10. Local storage

- `SharedPrefServices` is a thin wrapper over the plugin (`getBool/setBool/getString...`).
- `SharedPrefVariables` exposes typed static getters/setters with defaults and an in-memory cache:

  ```dart
  static bool get isAutoPlay { ... }       // default true, written back if missing
  static set isAutoPlay(bool v) { ... }
  ```
- UI never calls `SharedPreferences` directly. Never store tokens or secrets in plain `SharedPreferences`; use `flutter_secure_storage`. **[FIX]**

---

## 11. Core services

Platform/utility services live in `core/utils/` as small classes with one job, injected via `get_it` when they hold state:
`DeviceIdentifierService`, `BiometricService`, `NotificationsServices`, `ScheduleNotificationServices`, `PhoneUtil`, `WhatsappUtil`.
- Static utility classes are fine for pure helpers (`PhoneUtil.format`). Anything that touches the platform or network is an **instance** registered in DI so it can be mocked.
- Notification payload → navigation goes through a single handler that uses `navigatorKey` and `AppRoutes`.

---

## 12. Auth, roles, and security-sensitive behavior

- `AuthBloc` owns the in-memory current user (`user`, `isAdmin`); `ProfileCubit` updates push the new user back into `AuthBloc` via a `BlocListener` in `AppProviders`.
- **[FIX]** Avoid `context.read<AuthBloc>().user!` (the original had 24 force-unwraps that crash if the session expires). Expose `UserEntity get requireUser` that throws a typed `AuthException`, or navigate to sign-in when `user == null`.
- Roles are an enum (`UserRole.admin/student`) from `ApiData`.
- Sign-in flow: email + password → email verification screen → home. Optional biometric re-login using `local_auth`; the stored credential must live in secure storage.
- One-device policy: store a device id per user and block sign-in from a second device unless signed out (admin can reset).
- Content protection: `NoScreenshot.screenshotOff()` only in release; the screenshot service goes through DI.
- Account restriction (block with reason) and in-app account deletion are required by app stores. Keep both from day one.
- **Authorization is enforced server-side.** Every admin action must be backed by Firestore Security Rules (or a Cloud Function), not only by `isAdmin` in the UI.

---

## 13. Error handling & logging checklist

1. Datasource: throws.
2. Repository: `execute()` converts to `Left(Failure)`.
3. Use case: passes through (or applies a domain rule and returns its own `Failure`).
4. Cubit: `fold` → `FailureXState(failure)`.
5. Screen: listener shows `failure.userFriendlyMessage` via `SnackBarServices.error`; builder shows `AppFailureWidget` with retry when there is nothing cached.
6. Logging: technical details (`errorMessage`, `errorTrace`) go to a logger/Crashlytics, not to the UI. **[FIX]** use `package:logging` or `firebase_crashlytics`, remove stray `print`.

---

## 14. Code style

- `flutter_lints` is on, **[FIX]** plus these in `analysis_options.yaml`: `prefer_const_constructors`, `prefer_const_literals_to_create_immutables`, `avoid_print`,
  `always_declare_return_types`, `prefer_final_locals`, `unawaited_futures`, `use_build_context_synchronously`, `directives_ordering`, `require_trailing_commas`. Run `dart format .` and `flutter analyze` with zero warnings before finishing a task.
- Imports: `package:<app>/...` absolute imports everywhere. **[FIX]** The original mixed relative (`'../../domain/...'`, `'main.dart'`) and absolute. Use absolute only. Order: dart, flutter, packages, project.
- After `await`, check `if (!mounted) return;` (widgets) or `if (isClosed) return;` (cubits) before using `context`/`emit`.
- Prefer `final`, `const`, named parameters, and trailing commas.
- No commented-out code, no `TODO` without an owner/issue. **[FIX]** Remove dead code (e.g. unused `/*..autoSignIn()*/`).
- Section banners inside long files use `//====` blocks as in the examples above; keep them short.
- Doc comments (`///`) on entities' non-obvious fields (units, formats, example values) and on public repo/use-case methods.
- Comments explain **why**, not what. Write them in English.
- Keep `main.dart` to bootstrap only. Anything else goes in a service.

---

## 15. Secrets & configuration **[FIX: highest priority]**

The original project contained, in client code and assets, credentials that **anyone can extract from the app binary**:
an object-storage access key + secret in a Dart file, and a Google service-account JSON in `assets/`, used to send FCM pushes from the device.
This is a critical vulnerability. In every new project:

1. **Never** put API secrets, storage secret keys, or service-account files in Dart, `assets/`, or git. Anything in the app bundle is public.
2. File uploads: the app asks a backend (Cloud Function / small server) for a **pre-signed upload URL** or uploads to Firebase Storage under Security Rules.
3. Push notifications: send from a **Cloud Function / server** using the Admin SDK. The app only writes a "notification request" document or calls the function.
4. Public-by-design values (Firebase `google-services.json`, `firebase_options.dart`, public bucket URLs) are fine; restrict them with App Check and rules.
5. Build-time config uses `--dart-define-from-file=env/<flavor>.json` (git-ignored) for non-secret per-environment values.
6. Android signing: `key.properties` and keystores are git-ignored; CI injects them.
7. Add to `.gitignore`: `assets/service_account*.json`, `android/key.properties`, `*.jks`, `*.keystore`, `.env*`, `env/`.
8. If a secret was ever committed: **rotate it immediately** and purge history; deleting the file is not enough.

**Action for the existing DentalX repo:** rotate the object-storage keys and the service account now, remove them from the repo and history, and move uploads and FCM to server-side code.

---

## 16. Testing **[FIX: the original had only the default broken counter test]**

| Layer | What to test | Tools |
| --- | --- | --- |
| Models | `fromJson` ↔ `toJson` round-trip, defaults on missing fields | `flutter_test` |
| Use cases | forwards params to the repo, returns its result | `mocktail` |
| Repository impl | success → `Right`; each exception type → expected `Failure`; no network → `Failure.noInternet` | `mocktail` |
| Cubits | emitted state sequence for success and failure; cache behavior | `bloc_test` |
| Widgets | each of the 5 UI states of a list screen; golden for key shared widgets | `flutter_test` |

Test file path mirrors source: `test/features/<feature>/<layer>/<file>_test.dart`. Use `Entity.fake` for fixtures. Delete or fix `widget_test.dart` if it does not match the app.

Template:

```dart
blocTest<CountryCubit, CountryStates>(
  'emits [Loading, SuccessCountries] when use case succeeds',
  build: () {
    when(() => getCountries(params: any(named: 'params')))
        .thenAnswer((_) async => const Right([CountryEntity.fake]));
    return CountryCubit(getCountriesUsecase: getCountries, saveCountryUsecase: saveCountry);
  },
  act: (c) => c.getCountries(),
  expect: () => [isA<LoadingCountryState>(), isA<SuccessCountriesState>()],
);
```

---

## 17. Corrections applied to the DentalX style (summary)

| # | Original behavior | Corrected rule | Section |
| --- | --- | --- | --- |
| 1 | Storage secret keys and a service-account JSON shipped in the app | No secrets client-side; server-side uploads and push | 15 |
| 2 | Hardcoded English in `Failure` mappers, shared widgets, and screens | Everything through `<Feature>Strings` + `.tr()` | 4.3, 7, 8 |
| 3 | `Failure` printed to console inside its constructor | Const, side-effect-free; log in repo/logger | 4.3, 13 |
| 4 | `catch (e)` exposed `e.toString()` to users | Generic localized message; details to logs | 4.2 |
| 5 | `_execute` copy-pasted into every repository | One `RepoExecutor` mixin | 4.2 |
| 6 | DI registered concrete `…Impl`, `getIt` used inside a screen | Register by abstract type; `getIt` only in composition root | 5 |
| 7 | ~30 cubits provided globally at launch | App-wide cubits only; others per route | 6.1 |
| 8 | `user!` force-unwrapped 24× | `requireUser` / null-safe flow | 12 |
| 9 | Fetch cubit cleared cache before fetching | Replace cache only on success | 4.4 |
| 10 | Public mutable list on cubit (`countries`) | Private list + unmodifiable getter | 4.4 |
| 11 | `bool? isDeleted` | Non-null `bool isDeleted = false` | 4.1 |
| 12 | Raw `Color(0xFF…)` and magic numbers in screens | Tokens in `AppColors` / `AppSizes` | 7 |
| 13 | Mixed `Impl` / `Implem` suffixes, typos in file names | `Impl` only; spell-check | 3 |
| 14 | 800–900 line screens and datasources | ≤ 300 / ≤ 400 lines; split | 2 |
| 15 | English sentence used as translation key | Semantic dotted keys | 8 |
| 16 | JSON keys sometimes raw strings, sometimes `ApiData` | Always `ApiData` | 4.2, 9 |
| 17 | Mixed relative and absolute imports | Absolute only | 14 |
| 18 | Empty lint rules, leftover dead routes and commented code | Stricter lints, remove dead code | 6.2, 14 |
| 19 | No real tests | Test pyramid per layer | 16 |
| 20 | Unbounded `.get()` reads | Pagination with `limit` + cursor | 4.2 |

---

## 18. Checklist: add a new feature (the AI must follow in this order)

Example: feature `<feature>`, entity `<Name>`.

1. **ApiData:** add collection and field constants.
2. **Strings:** add `core/strings/<feature>_strings.dart` keys and add them to all locale JSON files.
3. **Domain:** `entities/<name>_entity.dart` → `repo/<feature>_repo.dart` → `usecases/get_<name>s_usecase.dart`, `save_<name>_usecase.dart` (+ `params/` if needed).
4. **Data:** `models/<name>_model.dart` → `datasources/main_<feature>_datasource.dart` + `firestore_<feature>_datasource.dart` → `repo/<feature>_repo_impl.dart` (with `RepoExecutor`).
5. **DI:** register datasource, repo (abstract types), and use cases in `services_locator.dart`.
6. **Cubits:** run `mason make get_cubit --name <Name> --feature <feature>` and `mason make save_cubit --name <Name> --feature <feature>`; adapt states if needed.
7. **Providers:** provide the cubits at the route (or in `AppProviders` if app-wide).
8. **UI:** screens + `widgets/` using `App*` widgets, `AppColors`, `AppSizes`, `.tr()`; handle the 5 list states.
9. **Routes:** add `kXxxScreen` and the `case` (with typed args/params).
10. **Security rules:** add Firestore rules for the new collection (read/write by role).
11. **Tests:** model, use case, repo, cubit tests.
12. **Verify:** `dart format .`, `flutter analyze` (0 issues), `flutter test`, run the screen in English and Arabic (RTL).

---

## 19. Mason bricks (scaffolding)

`mason.yaml` registers two bricks under `/bricks`; keep them in the repo and reuse in every project (copy the `bricks/` folder and update the package name in templates).

- `get_cubit` → `Get<Name>sCubit` + `Get<Name>sStates` (fetch + cache + add/update/remove/clear).
- `save_cubit` → `<Name>Cubit` + `<Name>States` (save/edit/delete).

Vars: `name` (singular PascalCase), `feature` (folder name). Generated path:
`lib/features/<feature>/presentation/manager/<name>s/...`.
Update the brick templates with the fixes in §4.4 (clear cache only on success, compare by `id`, `const` initial states).
`analysis_options.yaml` excludes `bricks/**`.

---

## 20. What the AI must NOT do

- Don't add packages that duplicate existing ones (another state manager, another DI, another HTTP client, another router) without asking.
- Don't call Firebase, Dio, or SharedPreferences from cubits or widgets.
- Don't put business logic in widgets; don't put UI code in cubits.
- Don't hardcode strings, colors, sizes, collection/field names, or asset paths.
- Don't add secrets to the repo; don't "temporarily" hardcode keys.
- Don't hard-delete user content; soft delete.
- Don't create one giant file; split by responsibility.
- Don't change files unrelated to the task; don't rename or reformat existing files unasked.
- Don't skip the checklist in §18 or the tests in §16.
