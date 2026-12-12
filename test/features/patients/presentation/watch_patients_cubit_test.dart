import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/repo/patient_filter_repo.dart';
import 'package:synapse/features/patients/domain/usecases/patient_filter_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/register_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/update_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';
import 'package:synapse/features/patients/presentation/manager/patient_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/fake_patients.dart';

/// A filter engine that answers with a page of one and a total of 803, whatever is asked.
class _CountingFilterRepo implements PatientFilterRepo {
  @override
  Stream<Either<Failure, FilteredPatients>> watchFiltered({
    required PatientFilter filter,
    required String query,
    required PatientSort sort,
    int limit = 50,
  }) => Stream<Either<Failure, FilteredPatients>>.value(
    const Right<Failure, FilteredPatients>(
      FilteredPatients(patients: <PatientSummaryEntity>[], total: 803),
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  final FakeClockService clock = FakeClockService(DateTime.utc(2026, 11, 11));
  late FakePatientsRepo repo;

  setUp(() => repo = FakePatientsRepo(clock));

  WatchPatientsCubit cubit() => WatchPatientsCubit(
    watchPatientsUsecase: WatchPatientsUsecase(repo: repo),
    debounce: const Duration(milliseconds: 20),
  );

  test('typing quickly re-subscribes once and never goes back to loading', () async {
    await repo.registerPatient(
      params: const RegisterPatientParams(fullName: 'Ahmed Samir', phoneInput: '01012345678'),
    );
    final WatchPatientsCubit c = cubit()..watch();
    final List<WatchPatientsState> states = <WatchPatientsState>[];
    final StreamSubscription<WatchPatientsState> sub = c.stream.listen(states.add);
    await Future<void>.delayed(Duration.zero);
    c
      ..search('a')
      ..search('ah')
      ..search('ahm');
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(c.query, 'ahm');
    final Iterable<SuccessWatchPatientsState> ok = states.whereType<SuccessWatchPatientsState>();
    expect(ok.last.query, 'ahm');
    expect(ok.where((SuccessWatchPatientsState s) => s.query == 'a' || s.query == 'ah'), isEmpty);
    expect(
      states.skip(1).whereType<LoadingWatchPatientsState>(),
      isEmpty,
      reason: 'data stays on screen while the new results arrive',
    );
    await sub.cancel();
    await c.close();
  });

  test('with the filter engine wired the plain list is counted too (QA round D, F6)', () async {
    final WatchPatientsCubit c = WatchPatientsCubit(
      watchPatientsUsecase: WatchPatientsUsecase(repo: repo),
      watchFilteredUsecase: WatchFilteredPatientsUsecase(repo: _CountingFilterRepo()),
      debounce: const Duration(milliseconds: 20),
    )..watch();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final WatchPatientsState s = c.state;
    expect(s, isA<SuccessWatchPatientsState>());
    expect((s as SuccessWatchPatientsState).total, 803);
    expect(s.isFiltered, isFalse, reason: 'still the plain list, only counted');
    await c.close();
  });

  test('a failing stream becomes a failure state', () async {
    repo.failWith = const StorageFailure();
    final WatchPatientsCubit c = cubit()..watch();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.state, isA<FailureWatchPatientsState>());
    await c.close();
  });

  test('a new patient arrives through the stream', () async {
    final WatchPatientsCubit c = cubit()..watch();
    await Future<void>.delayed(Duration.zero);
    expect((c.state as SuccessWatchPatientsState).patients, isEmpty);
    await repo.registerPatient(
      params: const RegisterPatientParams(fullName: 'New One', phoneInput: '01012345678'),
    );
    await Future<void>.delayed(Duration.zero);
    expect((c.state as SuccessWatchPatientsState).patients.length, 1);
    await c.close();
  });

  test(
    'PatientCubit: success and failure sequences; a second call while busy is ignored',
    () async {
      final PatientCubit p = PatientCubit(
        registerPatientUsecase: RegisterPatientUsecase(repo: repo),
        updatePatientUsecase: UpdatePatientUsecase(repo: repo, clock: clock),
      );
      final List<PatientState> seen = <PatientState>[];
      p.stream.listen(seen.add);
      const RegisterPatientParams params = RegisterPatientParams(
        fullName: 'Once Only',
        phoneInput: '01012345678',
      );
      unawaited(p.register(params));
      unawaited(p.register(params));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repo.patients.length, 1);
      expect(seen.first, isA<LoadingPatientState>());
      expect(seen.last, isA<SuccessRegisterPatientState>());

      await p.register(const RegisterPatientParams(fullName: '', phoneInput: '01012345678'));
      await Future<void>.delayed(Duration.zero);
      final PatientState last = p.state;
      expect(last, isA<FailurePatientState>());
      expect((last as FailurePatientState).failure, isA<ValidationFailure>());
      await p.close();
    },
  );
}
