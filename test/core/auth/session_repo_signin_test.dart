import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/data/member_model.dart';
import 'package:synapse/core/auth/data/session_datasource.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/data/session_remote.dart';
import 'package:synapse/core/auth/data/session_repo_impl.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/params/sign_in_params.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/failure/failure.dart';

const MemberModel _owner = MemberModel(
  id: 'm-owner',
  displayName: 'Dr Owner',
  signInName: 'owner.a',
  roleKey: RoleKey.owner,
  isActive: true,
  hasPin: false,
  mustChangePassword: false,
  permissions: <Permission>{Permission.devicesRegister, Permission.patientsView},
);

class _Local implements MainSessionDatasource {
  final List<String> log = <String>[];
  String? deviceId;

  @override
  Future<String?> registeredDeviceId() async => deviceId;

  @override
  Future<void> recordSignIn(MemberModel member) async => log.add('record:${member.id}');

  @override
  Future<void> removeSignIn(String memberId) async => log.add('remove:$memberId');
}

class _Remote implements SessionRemote {
  Object? error;
  final List<String> log = <String>[];
  Object? enrollError;

  @override
  Future<MemberModel> signIn({required String signInName, required String password}) async {
    log.add('signIn:$signInName');
    if (error != null) {
      throw error!;
    }
    return _owner;
  }

  @override
  Future<void> enroll({required String memberId, required String deviceId}) async {
    log.add('enroll:$deviceId');
    if (enrollError != null) {
      throw enrollError!;
    }
  }

  @override
  Future<void> forget({required String memberId}) async => log.add('forget:$memberId');
}

void main() {
  late _Local local;
  late _Remote remote;
  late SessionIdentity identity;
  late SessionRepoImpl repo;

  setUp(() {
    local = _Local();
    remote = _Remote();
    identity = SessionIdentity();
    repo = SessionRepoImpl(local: local, remote: remote, identity: identity);
  });

  const SignInParams params = SignInParams(signInName: 'owner.a', password: 'secret-password');

  test('signIn records the member on this PC and makes them the acting member', () async {
    final Either<Failure, MemberEntity> r = await repo.signIn(params: params);
    expect(r.isRight(), isTrue);
    expect(local.log, <String>['record:m-owner']);
    expect(identity.member?.memberId, 'm-owner');
    expect(identity.member?.can(Permission.devicesRegister), isTrue);
    expect(remote.log, <String>['signIn:owner.a'], reason: 'no enrolment on an unregistered PC');
  });

  test(
    'signIn enrols the member when the PC is registered, and survives an enrol failure',
    () async {
      local.deviceId = 'dev-1';
      expect((await repo.signIn(params: params)).isRight(), isTrue);
      expect(remote.log, contains('enroll:dev-1'));

      remote.enrollError = TimeoutException('offline');
      expect((await repo.signIn(params: params)).isRight(), isTrue);
    },
  );

  test('a refused sign-in changes nothing', () async {
    remote.error = const AccountDisabledException();
    final Either<Failure, MemberEntity> r = await repo.signIn(params: params);
    expect(r.fold((Failure f) => f, (_) => null), isA<AccountDisabledFailure>());
    expect(local.log, isEmpty);
    expect(identity.member, isNull);
  });

  test('offline sign-in is NeedsInternetFailure', () async {
    remote.error = TimeoutException('offline');
    final Either<Failure, MemberEntity> r = await repo.signIn(params: params);
    expect(r.fold((Failure f) => f, (_) => null), isA<NeedsInternetFailure>());
  });

  test('discardSignIn forgets the session, the row and the acting member', () async {
    await repo.signIn(params: params);
    await repo.discardSignIn(memberId: 'm-owner');
    expect(remote.log, contains('forget:m-owner'));
    expect(local.log, contains('remove:m-owner'));
    expect(identity.member, isNull);
  });

  group('SignInUsecase validates before any network call', () {
    late SignInUsecase usecase;
    setUp(() => usecase = SignInUsecase(repo: repo));

    test('Arabic letters give the keyboard hint', () async {
      final Either<Failure, MemberEntity> r = await usecase(
        params: const SignInParams(signInName: 'كريم', password: 'x'),
      );
      expect(r.fold((Failure f) => f.messageKey, (_) => null), 'auth.validation.keyboard_language');
      expect(remote.log, isEmpty);
    });

    test('an empty password says what is missing', () async {
      final Either<Failure, MemberEntity> r = await usecase(
        params: const SignInParams(signInName: 'mona', password: ''),
      );
      expect(r.fold((Failure f) => f.messageKey, (_) => null), 'auth.validation.password_required');
      expect(remote.log, isEmpty);
    });

    test('valid input reaches the repo', () async {
      expect((await usecase(params: params)).isRight(), isTrue);
    });
  });

  test('SignInParams never prints or compares the password', () {
    expect(params.toString(), isNot(contains('secret')));
    expect(
      const SignInParams(signInName: 'a', password: '1'),
      const SignInParams(signInName: 'a', password: '2'),
    );
  });
}
