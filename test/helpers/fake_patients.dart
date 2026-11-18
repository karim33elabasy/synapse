import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_repo.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/sync/data/clinic_watch.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/age_util.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/family_member.dart';
import 'package:synapse/features/patients/domain/entities/merge_preview.dart';
import 'package:synapse/features/patients/domain/entities/merge_request.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/entities/patient_flag.dart';
import 'package:synapse/features/patients/domain/entities/patient_history_entry_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';
import 'package:synapse/features/patients/domain/entities/timeline_entry.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';
import 'package:synapse/features/patients/domain/repo/merge_repo.dart';
import 'package:synapse/features/patients/domain/repo/patient_filter_repo.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';
import 'package:synapse/features/patients/domain/repo/profile_repo.dart';
import 'package:synapse/features/patients/domain/repo/timeline_repo.dart';
import 'package:synapse/features/patients/domain/usecases/family_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/find_patients_by_national_id_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/find_patients_by_phone_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/merge_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/patient_filter_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/register_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/timeline_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/update_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patient_profile_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patient_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';
import 'package:synapse/features/patients/domain/validators/patient_validators.dart';

import 'fake_clock.dart';
import 'in_memory_secure_store.dart';

/// In-memory patients for widget tests (widget tests cannot wait on real file IO).
/// The real data source is tested separately against a real database.
class FakePatientsRepo implements PatientsRepo {
  FakePatientsRepo(this.clock);

  final FakeClockService clock;
  final List<PatientEntity> patients = <PatientEntity>[];
  final Map<String, List<PatientHistoryEntryEntity>> history =
      <String, List<PatientHistoryEntryEntity>>{};
  final StreamController<void> _changed = StreamController<void>.broadcast(sync: true);
  int _serial = 0;
  int _ids = 0;

  /// When set, every call fails with it.
  Failure? failWith;

  Stream<Either<Failure, T>> _live<T>(T Function() read) {
    late StreamController<Either<Failure, T>> c;
    StreamSubscription<void>? sub;
    void push() {
      if (failWith != null) {
        c.add(Left<Failure, T>(failWith!));
        return;
      }
      try {
        c.add(Right<Failure, T>(read()));
      } on Failure catch (f) {
        c.add(Left<Failure, T>(f));
      }
    }

    c = StreamController<Either<Failure, T>>(
      sync: true,
      onListen: () {
        push();
        sub = _changed.stream.listen((_) => push());
      },
      onCancel: () => sub?.cancel(),
    );
    return c.stream;
  }

  PatientSummaryEntity _summary(PatientEntity p) => PatientSummaryEntity(
    id: p.id,
    code: p.code,
    fullName: p.fullName,
    phone: p.phone,
    birthDate: p.birthDate,
    updatedAt: p.updatedAt,
  );

  String _searchText(PatientEntity p) => SearchNormalizer.buildSearchText(
    fullName: p.fullName,
    code: p.code,
    phones: <String?>[p.phone, p.phone2],
  );

  void _log(String id, PatientHistoryType type, [List<String> fields = const <String>[]]) {
    history
        .putIfAbsent(id, () => <PatientHistoryEntryEntity>[])
        .insert(
          0,
          PatientHistoryEntryEntity(
            id: 'e${_ids++}',
            type: type,
            occurredAt: clock.now(),
            changedFields: fields,
          ),
        );
  }

  @override
  Stream<Either<Failure, List<PatientSummaryEntity>>> watchPatients({
    required String query,
    int limit = 50,
  }) {
    return _live(() {
      final List<PatientEntity> list =
          patients
              .where((PatientEntity p) => query.isEmpty || _searchText(p).contains(query))
              .toList()
            ..sort((PatientEntity a, PatientEntity b) => b.updatedAt.compareTo(a.updatedAt));
      return list.take(limit).map(_summary).toList();
    });
  }

  @override
  Stream<Either<Failure, PatientEntity>> watchPatient({required String id}) {
    return _live(() {
      return patients.firstWhere(
        (PatientEntity p) => p.id == id,
        orElse: () => throw const NotFoundFailure(),
      );
    });
  }

  @override
  Stream<Either<Failure, List<PatientSummaryEntity>>> watchFamilyMembers({
    required String patientId,
  }) {
    return _live(() {
      final String? family = patients
          .where((PatientEntity p) => p.id == patientId)
          .firstOrNull
          ?.familyId;
      if (family == null) {
        return <PatientSummaryEntity>[];
      }
      return patients
          .where((PatientEntity p) => p.familyId == family && p.id != patientId)
          .map(_summary)
          .toList();
    });
  }

  @override
  Stream<Either<Failure, List<FamilyMember>>> watchFamilyBalances({required String patientId}) {
    return _live(() {
      final String? family = patients
          .where((PatientEntity p) => p.id == patientId)
          .firstOrNull
          ?.familyId;
      if (family == null) {
        return <FamilyMember>[];
      }
      return patients
          .where((PatientEntity p) => p.familyId == family)
          .map((PatientEntity p) => FamilyMember(patient: _summary(p)))
          .toList();
    });
  }

  @override
  Stream<Either<Failure, List<PatientHistoryEntryEntity>>> watchPatientHistory({
    required String patientId,
  }) {
    return _live(
      () => List<PatientHistoryEntryEntity>.of(history[patientId] ?? <PatientHistoryEntryEntity>[]),
    );
  }

  @override
  Future<Either<Failure, List<PatientSummaryEntity>>> findByPhone({
    required PhoneNumber phone,
    String? exceptPatientId,
  }) async {
    return Right<Failure, List<PatientSummaryEntity>>(
      patients
          .where((PatientEntity p) => p.phone == phone.e164 && p.id != exceptPatientId)
          .map(_summary)
          .toList(),
    );
  }

  @override
  Future<Either<Failure, List<PatientSummaryEntity>>> findByNationalId({
    required String nationalId,
    String? exceptPatientId,
  }) async {
    return Right<Failure, List<PatientSummaryEntity>>(
      nationalId.isEmpty
          ? const <PatientSummaryEntity>[]
          : patients
                .where((PatientEntity p) => p.nationalId == nationalId && p.id != exceptPatientId)
                .map(_summary)
                .toList(),
    );
  }

  String _joinFamily(String relativeId, String phone) {
    final PatientEntity relative = patients.firstWhere((PatientEntity p) => p.id == relativeId);
    if (relative.familyId != null) {
      return relative.familyId!;
    }
    final String family = 'family${_ids++}';
    for (int i = 0; i < patients.length; i++) {
      if (patients[i].id == relativeId || patients[i].phone == phone) {
        patients[i] = _copy(patients[i], familyId: family);
        _log(patients[i].id, PatientHistoryType.familyLinked);
      }
    }
    return family;
  }

  PatientEntity _copy(PatientEntity p, {String? familyId}) {
    return PatientEntity(
      id: p.id,
      code: p.code,
      fullName: p.fullName,
      phone: p.phone,
      phone2: p.phone2,
      gender: p.gender,
      birthDate: p.birthDate,
      isBirthDateEstimate: p.isBirthDateEstimate,
      area: p.area,
      notes: p.notes,
      familyId: familyId ?? p.familyId,
      createdAt: p.createdAt,
      updatedAt: p.updatedAt,
    );
  }

  @override
  Future<Either<Failure, PatientEntity>> registerPatient({
    required RegisterPatientParams params,
  }) async {
    if (failWith != null) {
      return Left<Failure, PatientEntity>(failWith!);
    }
    final String phone = PhoneUtil.parse(params.phoneInput)!.e164;
    final String? family = params.familyOfPatientId == null
        ? null
        : _joinFamily(params.familyOfPatientId!, phone);
    final PatientEntity p = PatientEntity(
      id: 'p${_ids++}',
      code: PatientCodeFormat.format('LOC', 'A', ++_serial),
      fullName: PatientValidators.tidyName(params.fullName),
      phone: phone,
      familyId: family,
      createdAt: clock.now(),
      updatedAt: clock.now(),
    );
    patients.add(p);
    _log(p.id, PatientHistoryType.registered);
    clock.current = clock.current.add(const Duration(seconds: 1));
    _changed.add(null);
    return Right<Failure, PatientEntity>(p);
  }

  @override
  Future<Either<Failure, PatientEntity>> updatePatient({
    required UpdatePatientParams params,
  }) async {
    if (failWith != null) {
      return Left<Failure, PatientEntity>(failWith!);
    }
    final int i = patients.indexWhere((PatientEntity p) => p.id == params.id);
    if (i == -1) {
      return const Left<Failure, PatientEntity>(NotFoundFailure());
    }
    final PatientEntity before = patients[i];
    final String phone = PhoneUtil.parse(params.phoneInput)!.e164;
    String? tidy(String? v) => (v ?? '').trim().isEmpty ? null : v!.trim();
    final String? family = params.familyOfPatientId == null
        ? before.familyId
        : _joinFamily(params.familyOfPatientId!, phone);
    final bool fromAge = params.ageYears != null;
    final PatientEntity after = PatientEntity(
      id: before.id,
      code: before.code,
      fullName: PatientValidators.tidyName(params.fullName),
      phone: phone,
      phone2: (params.phone2Input ?? '').trim().isEmpty
          ? null
          : PhoneUtil.parse(params.phone2Input!)!.e164,
      gender: params.gender,
      birthDate: fromAge
          ? AgeUtil.birthDateFromAge(params.ageYears!, clock.now())
          : params.birthDate,
      isBirthDateEstimate: fromAge,
      area: tidy(params.area),
      notes: tidy(params.notes),
      familyId: family,
      createdAt: before.createdAt,
      updatedAt: clock.now(),
    );
    patients[i] = after;
    _log(after.id, PatientHistoryType.detailsChanged, <String>['full_name']);
    clock.current = clock.current.add(const Duration(seconds: 1));
    _changed.add(null);
    return Right<Failure, PatientEntity>(after);
  }
}

/// Registers the use cases the router needs, backed by [repo]. Call `getIt.reset()` after.
FakePatientsRepo registerFakeLocator([FakePatientsRepo? repo]) {
  final FakeClockService clock = repo?.clock ?? FakeClockService(DateTime.utc(2026, 11, 11, 9));
  final FakePatientsRepo r = repo ?? FakePatientsRepo(clock);
  getIt.registerSingleton<ClockService>(clock);
  getIt.registerSingleton<PatientsRepo>(r);
  getIt.registerLazySingleton(() => WatchPatientsUsecase(repo: getIt()));
  getIt.registerSingleton<PatientFilterRepo>(_PlainFilterRepo(r));
  getIt.registerLazySingleton(() => WatchFilteredPatientsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadPatientFilterOptionsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchSavedPatientViewsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SavePatientViewsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchFamilyMembersUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchFamilyBalancesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientHistoryUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => FindPatientsByPhoneUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RegisterPatientUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => FindPatientsByNationalIdUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => UpdatePatientUsecase(repo: getIt(), clock: getIt()));
  getIt.registerSingleton<ProfileRepo>(EmptyProfileRepo());
  getIt.registerSingleton<MergeRepo>(const NoMergeRepo());
  getIt.registerLazySingleton(() => PreviewMergeUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MergePatientsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientProfileUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => JoinFamilyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LeaveFamilyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetGuardianUsecase(repo: getIt()));
  getIt.registerLazySingleton<WatchPatientDiagnosesUsecase>(_NoDiagnoses.new);
  getIt.registerSingleton<TimelineRepo>(_EmptyTimelineRepo());
  getIt.registerLazySingleton(() => LoadTimelinePageUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientAlertsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPayerUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPayersUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchFlagCatalogueUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchFlagsOfUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchConsentsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => AddAlertUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => EditAlertUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RemoveAlertUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => KeepPregnancyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetPayerUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SavePayerUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveFlagUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchAllPayersUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchAllFlagsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => PayerUseUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => FlagUseUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ToggleFlagUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetConsentUsecase(repo: getIt()));
  getIt.registerSingleton<ClinicRulesWatcher>(ClinicRulesWatcher(watchClinicRules: _NoRules()));
  getIt.registerLazySingleton<ClinicClosedNotice>(
    () => ClinicClosedNotice(store: InMemorySecureStore()),
  );
  return r;
}

/// Filters are not applied here (the real query is tested on the database); the list is the
/// plain search, no choices, and saved views live in memory.
class _PlainFilterRepo implements PatientFilterRepo {
  _PlainFilterRepo(this.patients);

  final FakePatientsRepo patients;
  final StreamController<List<SavedPatientView>> _views =
      StreamController<List<SavedPatientView>>.broadcast();
  List<SavedPatientView> _saved = const <SavedPatientView>[];

  @override
  Stream<Either<Failure, FilteredPatients>> watchFiltered({
    required PatientFilter filter,
    required String query,
    required PatientSort sort,
    int limit = 50,
  }) {
    return patients
        .watchPatients(query: query, limit: limit)
        .map(
          (Either<Failure, List<PatientSummaryEntity>> r) => r.map(
            (List<PatientSummaryEntity> l) => FilteredPatients(patients: l, total: l.length),
          ),
        );
  }

  @override
  Future<Either<Failure, PatientFilterOptions>> loadOptions() async =>
      const Right<Failure, PatientFilterOptions>(PatientFilterOptions());

  @override
  Stream<Either<Failure, List<SavedPatientView>>> watchSavedViews() async* {
    yield Right<Failure, List<SavedPatientView>>(_saved);
    yield* _views.stream.map(Right<Failure, List<SavedPatientView>>.new);
  }

  @override
  Future<Either<Failure, Unit>> saveViews(List<SavedPatientView> views) async {
    _saved = views;
    _views.add(views);
    return const Right<Failure, Unit>(unit);
  }
}

/// A profile with nothing on it: no alerts, flags, payer or consents. Writes are not expected.
class EmptyProfileRepo implements ProfileRepo {
  Stream<Either<Failure, T>> _one<T>(T v) => Stream<Either<Failure, T>>.value(Right<Failure, T>(v));

  @override
  Stream<Either<Failure, List<PatientAlert>>> watchAlerts({required String contactId}) =>
      _one(const <PatientAlert>[]);
  @override
  Stream<Either<Failure, Payer?>> watchPayer({required String contactId}) => _one<Payer?>(null);
  @override
  Stream<Either<Failure, List<Payer>>> watchPayers() => _one(const <Payer>[]);
  @override
  Stream<Either<Failure, List<PatientFlag>>> watchFlagCatalogue() => _one(const <PatientFlag>[]);
  @override
  Stream<Either<Failure, List<ContactFlag>>> watchFlagsOf({required String contactId}) =>
      _one(const <ContactFlag>[]);
  @override
  Stream<Either<Failure, List<ChannelConsent>>> watchConsents({required String contactId}) =>
      _one(const <ChannelConsent>[]);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _NoDiagnoses implements WatchPatientDiagnosesUsecase {
  @override
  Stream<Either<Failure, List<PatientDiagnosis>>> call({required String params}) =>
      Stream<Either<Failure, List<PatientDiagnosis>>>.value(
        const Right<Failure, List<PatientDiagnosis>>(<PatientDiagnosis>[]),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A merge repo that finds nobody; tests that need a merge pass their own fake.
class NoMergeRepo implements MergeRepo {
  const NoMergeRepo();
  @override
  Future<Either<Failure, MergePreview>> preview({required String a, required String b}) async =>
      const Left<Failure, MergePreview>(NotFoundFailure());
  @override
  Future<Either<Failure, Unit>> merge({required MergeRequest request}) async =>
      const Left<Failure, Unit>(NotFoundFailure());
}

/// Clinic rules that never arrive: the watcher keeps its defaults.
class _NoRules implements WatchClinicRulesUsecase {
  @override
  ClinicRulesRepo get repo => throw UnimplementedError();

  @override
  Stream<Either<Failure, ClinicRules>> call({required NoParams params}) =>
      const Stream<Either<Failure, ClinicRules>>.empty();
}

class _EmptyTimelineRepo implements TimelineRepo {
  @override
  Future<Either<Failure, TimelinePage>> page({
    required String patientId,
    required Set<TimelineGroup> groups,
    required bool withAudit,
    TimelineCursor? cursor,
  }) async => const Right<Failure, TimelinePage>(TimelinePage(entries: <TimelineEntry>[]));
}
