import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/domain/entities/clinic_entity.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/settings/data/clinic_settings_repo_impl.dart';
import 'package:synapse/features/settings/data/settings_remote.dart';
import 'package:synapse/features/settings/data/staff_repo_impl.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';

import '../../helpers/test_database.dart';

class _Identity implements CurrentIdentity {
  @override
  String get orgId => 'org1';
  @override
  String get branchId => 'b1';
  @override
  String get branchCode => 'AA';
  @override
  String get memberId => 'sara';
  @override
  String get deviceId => 'd1';
  @override
  String get deviceCode => 'A';
}

class _Remote implements SettingsRemote {
  Object? error;
  final List<Map<String, Object?>> sent = <Map<String, Object?>>[];
  final List<int> idle = <int>[];

  @override
  Future<Object?> staffAction({
    required String memberId,
    required Map<String, Object?> body,
  }) async {
    sent.add(body);
    if (error != null) {
      throw error!;
    }
    return null;
  }

  final List<String> rpcs = <String>[];
  Object? rpcResult;

  @override
  Future<Object?> rpc({
    required String memberId,
    required String function,
    required Map<String, dynamic> params,
  }) async {
    rpcs.add('$function:${params.values.join(',')}');
    if (error != null) {
      throw error!;
    }
    return rpcResult;
  }

  @override
  Future<void> setIdleLock({
    required String memberId,
    required String orgId,
    required int minutes,
  }) async {
    idle.add(minutes);
    if (error != null) {
      throw error!;
    }
  }

  @override
  Future<void> setClinicRules({
    required String memberId,
    required String orgId,
    required Map<String, dynamic> patch,
  }) async {}
}

FunctionException _code(String code, [int status = 400]) =>
    FunctionException(status: status, details: <String, Object?>{'code': code});

Failure _left<T>(Either<Failure, T> e) => e.fold((Failure f) => f, (_) => fail('expected Left'));

/// Each `staff-admin` error code reaches the person as its own translated failure (T086).
void main() {
  late TestDatabase t;
  late _Remote remote;
  late StaffRepoImpl repo;

  setUp(() async {
    t = await TestDatabase.open();
    remote = _Remote();
    repo = StaffRepoImpl(db: t.db, remote: remote, identity: _Identity());
  });
  tearDown(() => t.dispose());

  const CreateStaffParams create = CreateStaffParams(
    displayName: 'Mona Ali',
    signInName: 'mona.ali',
    password: 'a-good-password',
    roleKey: RoleKey.receptionist,
  );

  group('error codes', () {
    final Map<String, Matcher> cases = <String, Matcher>{
      'not_allowed': isA<NotAllowedFailure>(),
      'sign_in_name_taken': isA<SignInNameTakenFailure>(),
      'last_owner': isA<LastOwnerFailure>(),
      'sign_in_name_invalid': isA<ValidationFailure>(),
      'password_invalid': isA<ValidationFailure>(),
      'reason_required': isA<ValidationFailure>(),
      'member_not_found': isA<NotFoundFailure>(),
      'role_not_found': isA<NotFoundFailure>(),
    };
    cases.forEach((String code, Matcher expected) {
      test(code, () async {
        remote.error = _code(code);
        expect(_left(await repo.createMember(params: create)), expected);
      });
    });

    test('an unknown code is a generic failure, never the server text', () async {
      remote.error = _code('something_else', 500);
      final Failure f = _left(await repo.createMember(params: create));
      expect(f.messageKey, 'errors.generic');
    });

    test('a timeout needs the internet', () async {
      remote.error = TimeoutException('slow');
      expect(_left(await repo.createMember(params: create)), isA<NeedsInternetFailure>());
    });
  });

  group('rules checked before anything is sent', () {
    test('a short password and a bad name never leave the PC', () async {
      expect(
        _left(
          await repo.createMember(
            params: const CreateStaffParams(
              displayName: 'Mona',
              signInName: 'mona.ali',
              password: 'short',
              roleKey: RoleKey.receptionist,
            ),
          ),
        ),
        isA<ValidationFailure>(),
      );
      expect(
        _left(
          await repo.createMember(
            params: const CreateStaffParams(
              displayName: 'M',
              signInName: 'mona.ali',
              password: 'a-good-password',
              roleKey: RoleKey.receptionist,
            ),
          ),
        ),
        isA<ValidationFailure>(),
      );
      expect(remote.sent, isEmpty);
    });

    test('disabling needs a reason', () async {
      expect(
        _left(await repo.setActive(params: const SetActiveParams(memberId: 'm', isActive: false))),
        isA<ValidationFailure>(),
      );
      expect(remote.sent, isEmpty);
    });
  });

  test('a good request carries the clinic and the action, nothing else of the person', () async {
    expect((await repo.createMember(params: create)).isRight(), isTrue);
    expect(remote.sent.single['org_id'], 'org1');
    expect(remote.sent.single['action'], 'create_member');
    expect(remote.sent.single['role_key'], 'receptionist');
    expect(
      (await repo.setActive(
        params: const SetActiveParams(memberId: 'm', isActive: false, reason: ' Left '),
      )).isRight(),
      isTrue,
    );
    expect(remote.sent.last['reason'], 'Left');
    expect(
      (await repo.setRole(
        params: const SetRoleParams(memberId: 'm', roleKey: RoleKey.owner),
      )).isRight(),
      isTrue,
    );
    expect(remote.sent.last['role_key'], 'owner');
  });

  test(
    'the staff list is read from the synced members, with roles; the Synapse team is hidden',
    () async {
      await t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          "INSERT INTO roles (id, key, name, is_system, permissions) VALUES ('r1', 'owner', 'owner', 1, '{}')",
        );
        await tx.executeLocal(
          "INSERT INTO members (id, role_id, display_name, sign_in_name, is_active, must_change_password) "
          "VALUES ('m1', 'r1', 'Sara', 'sara', 1, 0), ('m2', 'r1', 'Old Staff', 'old.staff', 0, 1)",
        );
        await tx.executeLocal(
          "INSERT INTO members (id, role_id, display_name, sign_in_name, is_active, is_system) "
          "VALUES ('team', 'r1', 'Synapse', 'synapse.a.b', 1, 1)",
        );
      });
      final List<MemberEntity> list = (await repo.watchStaff().first).getOrElse(
        () => <MemberEntity>[],
      );
      expect(list.map((MemberEntity m) => m.displayName), <String>['Sara', 'Old Staff']);
      expect(list.first.roleKey, RoleKey.owner);
      expect(list.last.isActive, isFalse);
      expect(list.last.mustChangePassword, isTrue);
    },
  );

  group('clinic settings', () {
    late ClinicSettingsRepoImpl clinic;
    setUp(() => clinic = ClinicSettingsRepoImpl(db: t.db, remote: remote, identity: _Identity()));

    test('0 and 31 are refused before sending; 1 and 30 are sent', () async {
      for (final int bad in <int>[0, 31]) {
        expect(
          _left(await clinic.setIdleLockMinutes(params: SetIdleLockParams(minutes: bad))),
          isA<ValidationFailure>(),
        );
      }
      expect(
        _left(await clinic.setIdleLockMinutes(params: const SetIdleLockParams(minutes: null))),
        isA<ValidationFailure>(),
      );
      for (final int ok in <int>[1, 30]) {
        expect(
          (await clinic.setIdleLockMinutes(params: SetIdleLockParams(minutes: ok))).isRight(),
          isTrue,
        );
      }
      expect(remote.idle, <int>[1, 30]);
    });

    test('the server refusing the range maps to the same message', () async {
      remote.error = _code('idle_minutes_range');
      final Failure f = _left(
        await clinic.setIdleLockMinutes(params: const SetIdleLockParams(minutes: 10)),
      );
      expect(f.messageKey, 'settings.validation.idle_minutes_range');
    });

    test('watchClinic reads the synced organization and its idle time', () async {
      expect((await clinic.watchClinic().first).getOrElse(() => null), isNull);
      await t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          'INSERT INTO organizations (id, name, settings) VALUES (?, ?, ?)',
          <Object?>['org1', 'Nile Dental', '{"idle_lock_minutes": 12}'],
        );
      });
      final ClinicEntity? c = (await clinic.watchClinic().first).getOrElse(() => null);
      expect(c?.name, 'Nile Dental');
      expect(c?.idleLockMinutes, 12);
    });
  });

  group('review D item 9: sign-in locks', () {
    test('a paused sign-in is read from the server; lifting it needs a reason', () async {
      remote.rpcResult = <Map<String, Object?>>[
        <String, Object?>{'member_id': 'm2', 'failures': 10},
      ];
      expect((await repo.signInLocked(memberId: 'm2')).getOrElse(() => false), isTrue);
      expect((await repo.signInLocked(memberId: 'm3')).getOrElse(() => true), isFalse);
      final Failure f = _left(
        await repo.unlockSignIn(
          params: const UnlockSignInParams(memberId: 'm2', reason: ' '),
        ),
      );
      expect(f, isA<ValidationFailure>());
      expect(
        (await repo.unlockSignIn(
          params: const UnlockSignInParams(memberId: 'm2', reason: 'I checked it was her'),
        )).isRight(),
        isTrue,
      );
      expect(remote.rpcs.last, 'unlock_member_sign_in:m2,I checked it was her');
    });
  });
}
