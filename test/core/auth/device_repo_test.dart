import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:synapse/core/auth/data/branch_model.dart';
import 'package:synapse/core/auth/data/device_datasource.dart';
import 'package:synapse/core/auth/data/device_registration_model.dart';
import 'package:synapse/core/auth/data/device_remote.dart';
import 'package:synapse/core/auth/data/device_repo_impl.dart';
import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/params/register_device_params.dart';
import 'package:synapse/core/failure/failure.dart';

import '../../helpers/fake_clock.dart';

class _FakeLocal implements MainDeviceDatasource {
  _FakeLocal(this.log);

  final List<String> log;
  DeviceRegistrationModel? stored;
  bool practice = true;

  @override
  Stream<DeviceRegistrationModel?> watchRegistration() =>
      Stream<DeviceRegistrationModel?>.value(stored);

  @override
  Future<bool> hasPracticeData() async => practice;

  @override
  Future<void> clearPracticeData() async {
    log.add('clear');
    practice = false;
  }

  @override
  Future<void> storeRegistration(DeviceRegistrationModel registration) async {
    log.add('store');
    stored = registration;
  }

  @override
  Future<void> clearRegistration() async {
    log.add('unregister');
    stored = null;
  }
}

class _FakeRemote implements DeviceRemote {
  _FakeRemote(this.log);

  final List<String> log;
  Object? registerError;
  Object? enrollError;
  RegisteredDevice device = const RegisteredDevice(
    deviceId: 'dev-1',
    code: 'B',
    orgId: 'org-1',
    branchCode: 'MN',
  );

  @override
  Future<List<BranchModel>> fetchBranches({required String memberId}) async {
    log.add('branches:$memberId');
    return const <BranchModel>[BranchModel(id: 'b1', name: 'Main', code: 'MN')];
  }

  @override
  Future<RegisteredDevice> registerDevice({
    required String memberId,
    required String branchId,
    required String name,
    required String appVersion,
  }) async {
    log.add('register:$memberId:$branchId:$name:$appVersion');
    if (registerError != null) {
      throw registerError!;
    }
    return device;
  }

  @override
  Future<void> enrollMember({required String memberId, required String deviceId}) async {
    log.add('enroll:$deviceId');
    if (enrollError != null) {
      throw enrollError!;
    }
  }
}

void main() {
  late List<String> log;
  late _FakeLocal local;
  late _FakeRemote remote;
  late DeviceRepoImpl repo;

  setUp(() {
    log = <String>[];
    local = _FakeLocal(log);
    remote = _FakeRemote(log);
    repo = DeviceRepoImpl(
      local: local,
      remote: remote,
      clock: FakeClockService(DateTime.utc(2026, 11, 12, 9)),
      appVersion: '0.2.0',
    );
  });

  const RegisterDeviceRequest request = RegisterDeviceRequest(
    memberId: 'owner-1',
    params: RegisterDeviceParams(branchId: 'b1', name: '  Reception 2 '),
  );

  Failure left(Either<Failure, Object?> e) =>
      e.fold((Failure f) => f, (_) => fail('expected Left'));

  test(
    'registerDevice clears practice data BEFORE the server call, then stores and enrols',
    () async {
      final Either<Failure, DeviceRegistrationEntity> r = await repo.registerDevice(
        request: request,
      );
      expect(log, <String>[
        'clear',
        'register:owner-1:b1:Reception 2:0.2.0',
        'store',
        'enroll:dev-1',
      ]);
      final DeviceRegistrationEntity reg = r.getOrElse(() => fail('expected Right'));
      expect(reg.deviceCode, 'B');
      expect(reg.branchCode, 'MN');
      expect(reg.deviceName, 'Reception 2');
      expect(reg.registeredAt, DateTime.utc(2026, 11, 12, 9));
      expect(local.stored!.deviceId, 'dev-1');
    },
  );

  test('a name that is too short is refused before anything is cleared or sent', () async {
    final Either<Failure, DeviceRegistrationEntity> r = await repo.registerDevice(
      request: const RegisterDeviceRequest(
        memberId: 'owner-1',
        params: RegisterDeviceParams(branchId: 'b1', name: 'x'),
      ),
    );
    expect(left(r), isA<ValidationFailure>());
    expect(log, isEmpty);
  });

  test('not_allowed from the server becomes NotAllowedFailure and nothing is stored', () async {
    remote.registerError = const PostgrestException(message: 'not_allowed', code: 'P0001');
    final Either<Failure, DeviceRegistrationEntity> r = await repo.registerDevice(request: request);
    expect(left(r), isA<NotAllowedFailure>());
    expect(local.stored, isNull);
    expect(log, isNot(contains('store')));
  });

  test('a timeout becomes NeedsInternetFailure', () async {
    remote.registerError = TimeoutException('slow');
    final Either<Failure, DeviceRegistrationEntity> r = await repo.registerDevice(request: request);
    expect(left(r), isA<NeedsInternetFailure>());
  });

  test('an enrolment that fails does not undo the registration', () async {
    remote.enrollError = TimeoutException('slow');
    final Either<Failure, DeviceRegistrationEntity> r = await repo.registerDevice(request: request);
    expect(r.isRight(), isTrue);
    expect(local.stored, isNotNull);
  });

  test('fetchBranches returns the clinic branches; offline gives NeedsInternetFailure', () async {
    final Either<Failure, List<BranchEntity>> ok = await repo.fetchBranches(memberId: 'owner-1');
    expect(ok.getOrElse(() => <BranchEntity>[]).single.code, 'MN');
    final _FakeRemote broken = _FakeRemote(log);
    final DeviceRepoImpl offline = DeviceRepoImpl(
      local: local,
      remote: _Throwing(broken),
      clock: FakeClockService(DateTime.utc(2026)),
    );
    expect(left(await offline.fetchBranches(memberId: 'owner-1')), isA<NeedsInternetFailure>());
  });

  test('hasPracticeData reports what the local source says', () async {
    expect((await repo.hasPracticeData()).getOrElse(() => false), isTrue);
    local.practice = false;
    expect((await repo.hasPracticeData()).getOrElse(() => true), isFalse);
  });

  test('watchRegistration emits null while unregistered and the registration after', () async {
    expect((await repo.watchRegistration().first).getOrElse(() => null), isNull);
    await repo.registerDevice(request: request);
    expect((await repo.watchRegistration().first).getOrElse(() => null)?.deviceCode, 'B');
  });
}

class _Throwing implements DeviceRemote {
  _Throwing(this.inner);

  final DeviceRemote inner;

  @override
  Future<List<BranchModel>> fetchBranches({required String memberId}) =>
      Future<List<BranchModel>>.error(TimeoutException('offline'));

  @override
  Future<RegisteredDevice> registerDevice({
    required String memberId,
    required String branchId,
    required String name,
    required String appVersion,
  }) => inner.registerDevice(
    memberId: memberId,
    branchId: branchId,
    name: name,
    appVersion: appVersion,
  );

  @override
  Future<void> enrollMember({required String memberId, required String deviceId}) =>
      inner.enrollMember(memberId: memberId, deviceId: deviceId);
}
