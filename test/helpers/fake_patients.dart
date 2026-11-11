import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/age_util.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_history_entry_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';
import 'package:synapse/features/patients/domain/usecases/find_patients_by_phone_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/register_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/update_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patient_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';
import 'package:synapse/features/patients/domain/validators/patient_validators.dart';

import 'fake_clock.dart';

/// In-memory patients for widget tests (widget tests cannot wait on real file IO).
/// The real data source is tested separately against a real database.
class FakePatientsRepo implements PatientsRepo {
  FakePatientsRepo(this.clock);

  final FakeClockService clock;
  final List<PatientEntity> patients = <PatientEntity>[];
  final Map<String, List<PatientHistoryEntryEntity>> history =
      <String, List<PatientHistoryEntryEntity>>{};
  final StreamController<void> _changed = StreamController<void>.broadcast(
    sync: true,
  );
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

  void _log(
    String id,
    PatientHistoryType type, [
    List<String> fields = const <String>[],
  ]) {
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
              .where(
                (PatientEntity p) =>
                    query.isEmpty || _searchText(p).contains(query),
              )
              .toList()
            ..sort(
              (PatientEntity a, PatientEntity b) =>
                  b.updatedAt.compareTo(a.updatedAt),
            );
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
  Stream<Either<Failure, List<PatientHistoryEntryEntity>>> watchPatientHistory({
    required String patientId,
  }) {
    return _live(
      () => List<PatientHistoryEntryEntity>.of(
        history[patientId] ?? <PatientHistoryEntryEntity>[],
      ),
    );
  }

  @override
  Future<Either<Failure, List<PatientSummaryEntity>>> findByPhone({
    required PhoneNumber phone,
    String? exceptPatientId,
  }) async {
    return Right<Failure, List<PatientSummaryEntity>>(
      patients
          .where(
            (PatientEntity p) =>
                p.phone == phone.e164 && p.id != exceptPatientId,
          )
          .map(_summary)
          .toList(),
    );
  }

  String _joinFamily(String relativeId, String phone) {
    final PatientEntity relative = patients.firstWhere(
      (PatientEntity p) => p.id == relativeId,
    );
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
  final FakeClockService clock =
      repo?.clock ?? FakeClockService(DateTime.utc(2026, 11, 11, 9));
  final FakePatientsRepo r = repo ?? FakePatientsRepo(clock);
  getIt.registerSingleton<ClockService>(clock);
  getIt.registerSingleton<PatientsRepo>(r);
  getIt.registerLazySingleton(() => WatchPatientsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchFamilyMembersUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientHistoryUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => FindPatientsByPhoneUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RegisterPatientUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => UpdatePatientUsecase(repo: getIt(), clock: getIt()),
  );
  return r;
}
