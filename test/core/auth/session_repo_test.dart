import 'dart:async';
import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/data/member_model.dart';
import 'package:synapse/core/auth/data/pin_hasher.dart';
import 'package:synapse/core/auth/data/security_events_writer.dart';
import 'package:synapse/core/auth/data/session_datasource.dart';
import 'package:synapse/core/auth/data/session_remote.dart';
import 'package:synapse/core/auth/data/session_repo_impl.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/auth/domain/params/pin_params.dart';
import 'package:synapse/core/auth/domain/params/sign_in_params.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/clock/run_waits.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

import '../../helpers/test_database.dart';

const PinHasher _fast = PinHasher(iterations: 20);

class _Remote implements SessionRemote {
  MemberModel? member;
  Object? signInError;
  Object? enrollError;
  Object? pinError;
  final List<String> log = <String>[];
  String? lastPinHash;

  @override
  Future<MemberModel> signIn({required String signInName, required String password}) async {
    log.add('signIn:$signInName');
    if (signInError != null) {
      throw signInError!;
    }
    return member!;
  }

  @override
  Future<void> enroll({required String memberId, required String deviceId}) async {
    log.add('enroll:$deviceId');
    if (enrollError != null) {
      throw enrollError!;
    }
  }

  @override
  Future<void> setPin({required String memberId, required String pinHash}) async {
    log.add('setPin');
    if (pinError != null) {
      throw pinError!;
    }
    lastPinHash = pinHash;
  }

  /// What `my_pin_hash` returns; [pinFetchError] makes it fail (offline).
  ({String? hash, String? setAt}) serverPin = (hash: null, setAt: null);
  Object? pinFetchError;

  @override
  Future<({String? hash, String? setAt})> myPinHash({
    required String memberId,
    Duration? timeout,
  }) async {
    log.add('myPinHash');
    if (pinFetchError != null) {
      throw pinFetchError!;
    }
    return serverPin;
  }

  @override
  Future<void> changePassword({required String memberId, required String newPassword}) async {
    log.add('changePassword');
  }

  Object? revokeError;

  @override
  Future<void> revokeDevice({required String memberId, required String deviceId}) async {
    log.add('revoke:$deviceId');
    if (revokeError != null) {
      throw revokeError!;
    }
  }

  @override
  Future<void> forget({required String memberId}) async => log.add('forget:$memberId');
}

MemberModel _member({
  String id = 'm1',
  String name = 'Mona',
  String? pinHash,
  String? pinSetAt = '2026-11-01T10:00:00+00:00',
  bool mustChange = false,
  RoleKey role = RoleKey.receptionist,
}) => MemberModel(
  id: id,
  displayName: name,
  signInName: name.toLowerCase(),
  roleKey: role,
  isActive: true,
  hasPin: pinHash != null,
  mustChangePassword: mustChange,
  permissions: const <Permission>{Permission.patientsView, Permission.patientsCreate},
  pinHash: pinHash,
  pinSetAt: pinHash == null ? null : pinSetAt,
);

class _ClockStore implements LicenceClockStore {
  ClockSnapshot snap = const ClockSnapshot();
  @override
  Future<ClockSnapshot> load() async => snap;
  @override
  Future<void> save(ClockSnapshot snapshot) async => snap = snapshot;
}

Failure _left<T>(Either<Failure, T> e) => e.fold((Failure f) => f, (_) => fail('expected Left'));

void main() {
  late TestDatabase t;
  late _Remote remote;
  late LocalSessionDatasource local;
  late SessionRepoImpl repo;
  late String pin2580;

  setUp(() async {
    t = await TestDatabase.open();
    remote = _Remote();
    local = LocalSessionDatasource(db: t.db, clock: t.clock);
    repo = SessionRepoImpl(local: local, remote: remote, hasher: _fast);
    pin2580 = await _fast.hash('2580');
  });
  tearDown(() => t.dispose());

  Future<void> signInWithPin() async {
    remote.member = _member(pinHash: pin2580);
    await repo.signIn(
      params: const SignInParams(signInName: 'mona', password: 'secret-pass'),
    );
  }

  Future<Failure> unlockFail(String pin) async => _left(
    await repo.unlock(
      params: UnlockParams(memberId: 'm1', pin: pin),
    ),
  );

  group('review D item 9: PIN waits and notes', () {
    late Duration run;
    late TrustedClock trusted;

    setUp(() async {
      run = Duration.zero;
      trusted = TrustedClock(pcNow: t.clock.now, store: _ClockStore(), runElapsed: () => run);
      await trusted.load();
      repo = SessionRepoImpl(
        local: local,
        remote: remote,
        hasher: _fast,
        waits: RunWaits(db: t.db, clock: trusted),
        events: SecurityEventsWriter(db: t.db, clock: t.clock, identity: const TemporaryIdentity()),
      );
    });

    test(
      'the third wrong PIN waits 30 s in running time; a clock moved forward does not end it',
      () async {
        await signInWithPin();
        await unlockFail('0000');
        await unlockFail('0000');
        expect(await unlockFail('0000'), isA<WrongPinFailure>());
        final Failure f = await unlockFail('2580');
        expect(f, isA<PinWaitFailure>());
        expect((f as PinWaitFailure).seconds, 30);
        t.clock.current = t.clock.current.add(const Duration(hours: 1));
        expect(await unlockFail('2580'), isA<PinWaitFailure>());
        run = const Duration(seconds: 31);
        expect(
          (await repo.unlock(
            params: const UnlockParams(memberId: 'm1', pin: '2580'),
          )).isRight(),
          isTrue,
        );
      },
    );

    test('each wrong PIN and the block are noted for the clinic, never the digits', () async {
      await signInWithPin();
      for (int i = 0; i < 5; i++) {
        run += const Duration(minutes: 5);
        await unlockFail('0000');
      }
      final List<DbRow> rows = await t.db.getAll(
        'SELECT kind, member_id, created_by, details FROM security_events ORDER BY created_at, kind',
      );
      expect(rows.where((DbRow r) => r['kind'] == 'pin_wrong').length, 5);
      expect(rows.where((DbRow r) => r['kind'] == 'pin_blocked').length, 1);
      expect(rows.every((DbRow r) => r['member_id'] == 'm1' && r['created_by'] == 'm1'), isTrue);
      expect(rows.any((DbRow r) => (r['details'] as String).contains('0000')), isFalse);
    });
  });

  group('unlock', () {
    test('the right PIN returns the acting member with the role permissions', () async {
      await signInWithPin();
      final Either<Failure, CurrentMember> r = await repo.unlock(
        params: const UnlockParams(memberId: 'm1', pin: '2580'),
      );
      final CurrentMember m = r.getOrElse(() => fail('expected Right'));
      expect(m.memberId, 'm1');
      expect(m.displayName, 'Mona');
      expect(m.can(Permission.patientsCreate), isTrue);
      expect(m.can(Permission.staffManage), isFalse);
    });

    test(
      'wrong PINs say how many tries are left, then block at five and keep the session',
      () async {
        await signInWithPin();
        for (final int left in <int>[4, 3, 2, 1]) {
          final Failure f = await unlockFail('0000');
          expect(f, isA<WrongPinFailure>());
          expect((f as WrongPinFailure).triesLeft, left);
        }
        expect(await unlockFail('0000'), isA<PinBlockedFailure>());
        // Blocked: even the right PIN is refused until a full sign-in.
        expect(await unlockFail('2580'), isA<PinBlockedFailure>());
        final SessionRow? row = await local.read('m1');
        expect(row, isNotNull, reason: 'the session stays; only PIN unlock stops');
        expect(row!.pinBlocked, isTrue);
        expect(remote.log, isNot(contains('forget:m1')));
      },
    );

    test('an ended sign-in refuses even the right PIN until the password is used again', () async {
      await signInWithPin();
      await local.markSessionEnded('m1');
      expect(await unlockFail('2580'), isA<SessionEndedFailure>());
      expect((await local.read('m1'))!.toEntity().sessionEnded, isTrue);
      // Signing in with the password writes a fresh row: the PIN works again.
      await signInWithPin();
      expect((await local.read('m1'))!.sessionEnded, isFalse);
      expect(
        (await repo.unlock(
          params: const UnlockParams(memberId: 'm1', pin: '2580'),
        )).isRight(),
        isTrue,
      );
    });

    test('signing in sends the changes that were set aside for that member', () async {
      final List<String> resent = <String>[];
      repo = SessionRepoImpl(
        local: local,
        remote: remote,
        hasher: _fast,
        afterSignIn: (String id) async => resent.add(id),
      );
      await signInWithPin();
      expect(resent, <String>['m1']);
    });

    test('a right PIN resets the count', () async {
      await signInWithPin();
      await unlockFail('1111');
      await unlockFail('1111');
      expect(
        (await repo.unlock(
          params: const UnlockParams(memberId: 'm1', pin: '2580'),
        )).isRight(),
        isTrue,
      );
      expect(((await unlockFail('1111')) as WrongPinFailure).triesLeft, 4);
    });

    test('a member with no PIN must choose one first', () async {
      remote.member = _member();
      await repo.signIn(
        params: const SignInParams(signInName: 'mona', password: 'secret-pass'),
      );
      expect(await unlockFail('2580'), isA<PinNotSetFailure>());
    });

    test('a full sign-in clears a block and the count', () async {
      await signInWithPin();
      for (int i = 0; i < 5; i++) {
        await unlockFail('0000');
      }
      expect(await unlockFail('2580'), isA<PinBlockedFailure>());
      await signInWithPin();
      expect(
        (await repo.unlock(
          params: const UnlockParams(memberId: 'm1', pin: '2580'),
        )).isRight(),
        isTrue,
      );
    });

    test('an unknown member is not found', () async {
      expect(await unlockFail('2580'), isA<NotFoundFailure>());
    });

    test('the count is per member', () async {
      remote.member = _member(pinHash: pin2580);
      await repo.signIn(
        params: const SignInParams(signInName: 'mona', password: 'x'),
      );
      remote.member = _member(id: 'm2', name: 'Hala', pinHash: pin2580);
      await repo.signIn(
        params: const SignInParams(signInName: 'hala', password: 'x'),
      );
      for (int i = 0; i < 5; i++) {
        await unlockFail('0000');
      }
      expect(await unlockFail('2580'), isA<PinBlockedFailure>());
      expect(
        (await repo.unlock(
          params: const UnlockParams(memberId: 'm2', pin: '2580'),
        )).isRight(),
        isTrue,
      );
    });
  });

  group('setPin', () {
    test('refuses trivial, short and mismatching PINs before anything is sent', () async {
      await signInWithPin();
      for (final (String, String) c in <(String, String)>[
        ('0000', '0000'),
        ('1234', '1234'),
        ('123', '123'),
        ('2580', '2581'),
      ]) {
        final Either<Failure, Unit> r = await repo.setPin(
          request: SetPinRequest(
            memberId: 'm1',
            params: SetPinParams(pin: c.$1, confirm: c.$2),
          ),
        );
        expect(_left(r), isA<ValidationFailure>(), reason: c.toString());
      }
      expect(remote.log, isNot(contains('setPin')));
    });

    test('sends only a hash to the server, stores it, and unlocks with the new PIN', () async {
      remote.member = _member();
      await repo.signIn(
        params: const SignInParams(signInName: 'mona', password: 'x'),
      );
      final Either<Failure, Unit> r = await repo.setPin(
        request: const SetPinRequest(
          memberId: 'm1',
          params: SetPinParams(pin: '2580', confirm: '2580'),
        ),
      );
      expect(r.isRight(), isTrue);
      expect(remote.lastPinHash, startsWith('pbkdf2-sha256\$'));
      expect(remote.lastPinHash, isNot(contains('2580')));
      expect(
        (await repo.unlock(
          params: const UnlockParams(memberId: 'm1', pin: '2580'),
        )).isRight(),
        isTrue,
      );
    });

    test('offline: the server call fails, nothing is stored', () async {
      remote.member = _member();
      await repo.signIn(
        params: const SignInParams(signInName: 'mona', password: 'x'),
      );
      remote.pinError = TimeoutException('offline');
      final Either<Failure, Unit> r = await repo.setPin(
        request: const SetPinRequest(
          memberId: 'm1',
          params: SetPinParams(pin: '2580', confirm: '2580'),
        ),
      );
      expect(_left(r), isA<NeedsInternetFailure>());
      expect(await unlockFail('2580'), isA<PinNotSetFailure>());
    });
  });

  group('changeOwnPassword', () {
    test('clears needs_password_change after the server accepted it', () async {
      remote.member = _member(mustChange: true);
      await repo.signIn(
        params: const SignInParams(signInName: 'mona', password: 'temp-pass-1'),
      );
      expect((await local.read('m1'))!.needsPasswordChange, isTrue);
      final Either<Failure, Unit> r = await repo.changeOwnPassword(
        request: const ChangePasswordRequest(
          memberId: 'm1',
          params: ChangePasswordParams(newPassword: 'a-new-password', confirm: 'a-new-password'),
        ),
      );
      expect(r.isRight(), isTrue);
      expect((await local.read('m1'))!.needsPasswordChange, isFalse);
    });

    test('refuses a short, same-as-name or mismatching password', () async {
      remote.member = _member(mustChange: true);
      await repo.signIn(
        params: const SignInParams(signInName: 'mona', password: 'temp-pass-1'),
      );
      Future<Failure> attempt(String p, String c) async => _left(
        await repo.changeOwnPassword(
          request: ChangePasswordRequest(
            memberId: 'm1',
            params: ChangePasswordParams(newPassword: p, confirm: c),
          ),
        ),
      );
      expect((await attempt('short', 'short')).messageKey, 'auth.validation.password_too_short');
      expect((await attempt('mona', 'mona')).messageKey, 'auth.validation.password_too_short');
      expect(
        (await attempt('long-enough-1', 'long-enough-2')).messageKey,
        'auth.validation.password_mismatch',
      );
      expect(remote.log, isNot(contains('changePassword')));
    });
  });

  group('the synced member overrides the stored session', () {
    // Only pin_set_at syncs (review D item 9): the hash reaches a PC through my_pin_hash alone.
    Future<void> syncedMember({String? pinSetAt, int active = 1}) async {
      await t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal('DELETE FROM members');
        await tx.executeLocal(
          'INSERT INTO members (id, org_id, role_id, display_name, sign_in_name, pin_set_at, '
          'must_change_password, is_active) VALUES (?, ?, ?, ?, ?, ?, 0, ?)',
          <Object?>['m1', 'org', 'role', 'Mona', 'mona', pinSetAt, active],
        );
      });
    }

    test('the same PIN time in another spelling is not a change', () async {
      await signInWithPin();
      await syncedMember(pinSetAt: '2026-11-01 10:00:00.000Z');
      expect(
        (await repo.unlock(
          params: const UnlockParams(memberId: 'm1', pin: '2580'),
        )).isRight(),
        isTrue,
      );
      expect(remote.log, isNot(contains('myPinHash')));
    });

    test('a PIN changed on another PC is fetched with my_pin_hash and used here', () async {
      await signInWithPin();
      final String other = await _fast.hash('1357');
      remote.serverPin = (hash: other, setAt: '2026-11-20T10:00:00+00:00');
      await syncedMember(pinSetAt: '2026-11-20 10:00:00Z');
      expect(await unlockFail('2580'), isA<WrongPinFailure>());
      expect(remote.log, contains('myPinHash'));
      expect(
        (await repo.unlock(
          params: const UnlockParams(memberId: 'm1', pin: '1357'),
        )).isRight(),
        isTrue,
      );
    });

    test('offline, a PIN changed elsewhere keeps the copy on this PC working', () async {
      await signInWithPin();
      remote.pinFetchError = TimeoutException('offline');
      await syncedMember(pinSetAt: '2026-11-20 10:00:00Z');
      expect(
        (await repo.unlock(
          params: const UnlockParams(memberId: 'm1', pin: '2580'),
        )).isRight(),
        isTrue,
      );
    });

    test('a reset PIN (synced pin_set_at empty) means choose a new one', () async {
      await signInWithPin();
      await syncedMember();
      expect(await unlockFail('2580'), isA<PinNotSetFailure>());
    });

    test('a disabled account leaves the lock list and its session ends', () async {
      await signInWithPin();
      await syncedMember(pinSetAt: '2026-11-01T10:00:00Z', active: 0);
      final Either<Failure, List<SignedInMemberEntity>> first = await repo
          .watchSignedInMembers()
          .first;
      expect(first.getOrElse(() => fail('expected Right')), isEmpty);
      expect(remote.log, contains('forget:m1'));
      expect(await local.read('m1'), isNull);
    });
  });

  group('watchSignedInMembers', () {
    test('lists people most recently unlocked first', () async {
      remote.member = _member(pinHash: pin2580);
      await repo.signIn(
        params: const SignInParams(signInName: 'mona', password: 'x'),
      );
      t.clock.current = t.clock.current.add(const Duration(minutes: 1));
      remote.member = _member(id: 'm2', name: 'Hala', pinHash: pin2580);
      await repo.signIn(
        params: const SignInParams(signInName: 'hala', password: 'x'),
      );
      t.clock.current = t.clock.current.add(const Duration(minutes: 1));
      await repo.unlock(
        params: const UnlockParams(memberId: 'm1', pin: '2580'),
      );
      final List<SignedInMemberEntity> list = (await repo.watchSignedInMembers().first).getOrElse(
        () => fail('expected Right'),
      );
      expect(list.map((SignedInMemberEntity e) => e.memberId), <String>['m1', 'm2']);
      expect(list.first.hasPin, isTrue);
    });
  });

  group('signIn', () {
    const SignInParams params = SignInParams(signInName: 'mona', password: 'secret-pass');

    test('records the member, enrols on a registered PC, survives an enrol failure', () async {
      remote.member = _member(pinHash: pin2580);
      await t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          'INSERT INTO device_registration (id, org_id, branch_id, branch_code, device_id, '
          'device_code, device_name, registered_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
          <Object?>['d1', 'o', 'b', 'MN', 'd1', 'A', 'R1', '2026-11-12T00:00:00Z'],
        );
      });
      remote.enrollError = TimeoutException('offline');
      expect((await repo.signIn(params: params)).isRight(), isTrue);
      expect(remote.log, contains('enroll:d1'));
      expect((await local.read('m1'))?.hasPin, isTrue);
    });

    test('a refused sign-in records nothing; offline gives NeedsInternetFailure', () async {
      remote.signInError = const AccountDisabledException();
      expect(_left(await repo.signIn(params: params)), isA<AccountDisabledFailure>());
      remote.signInError = TimeoutException('offline');
      expect(_left(await repo.signIn(params: params)), isA<NeedsInternetFailure>());
      expect(await local.read('m1'), isNull);
    });

    test('the Synapse team member is never saved on this PC (specs/016 US7)', () async {
      const MemberModel team = MemberModel(
        id: 'team',
        displayName: 'Synapse',
        signInName: 'synapse.a.b',
        roleKey: RoleKey.synapseTeam,
        isActive: true,
        hasPin: false,
        mustChangePassword: false,
        permissions: <Permission>{Permission.settingsClinic},
        isSystem: true,
      );
      // Written directly: no quick sign-in row.
      await local.recordSignIn(team);
      expect(await local.savedMemberIds(), isEmpty);
      // Through the password form: refused, and its session is forgotten again.
      remote.member = team;
      expect(_left(await repo.signIn(params: params)), isA<WrongCredentialsFailure>());
      expect(remote.log, contains('forget:team'));
      expect(await local.read('team'), isNull);
    });

    test('discardSignIn forgets the session and the row', () async {
      remote.member = _member();
      await repo.signIn(params: params);
      await repo.discardSignIn(memberId: 'm1');
      expect(remote.log, contains('forget:m1'));
      expect(await local.read('m1'), isNull);
    });
  });

  group('signOutOfThisPc', () {
    Future<void> queueChangeBy(String memberId) async {
      await t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          'INSERT INTO contacts (id, full_name, code, _metadata) VALUES (?, ?, ?, ?)',
          <Object?>[
            'p-$memberId',
            'Queued Patient',
            'MN-A-1',
            jsonEncode(<String, String>{'m': memberId, 't': '2026-11-12T09:00:00.000Z'}),
          ],
        );
      });
    }

    test(
      'is refused with the number of waiting changes while the member has unsent changes',
      () async {
        await signInWithPin();
        await queueChangeBy('m1');
        final Failure f = _left(await repo.signOutOfThisPc(memberId: 'm1'));
        expect(f, isA<WaitingChangesFailure>());
        expect((f as WaitingChangesFailure).count, 1);
        expect(await local.read('m1'), isNotNull, reason: 'still signed in');
        expect(remote.log, isNot(contains('forget:m1')));
      },
    );

    test('another member\'s waiting changes do not stop this member signing out', () async {
      await signInWithPin();
      await queueChangeBy('someone-else');
      expect((await repo.signOutOfThisPc(memberId: 'm1')).isRight(), isTrue);
    });

    test('parked changes also count', () async {
      await signInWithPin();
      await t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          "INSERT INTO sync_issues (id, kind, reason_code, member_id, status, attempts) VALUES ('i1', 'contact_new', 'refused_by_server', 'm1', 'open', 0)",
        );
      });
      expect(_left(await repo.signOutOfThisPc(memberId: 'm1')), isA<WaitingChangesFailure>());
    });

    test('the browser copy is erased after the last person signed out', () async {
      int erased = 0;
      repo = SessionRepoImpl(
        local: local,
        remote: remote,
        hasher: _fast,
        afterLastSignOut: () async => erased++,
      );
      await signInWithPin();
      expect((await repo.signOutOfThisPc(memberId: 'm1')).isRight(), isTrue);
      expect(erased, 1, reason: 'nobody is left on this device');
    });

    test('a resolved issue does not count', () async {
      await signInWithPin();
      await t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          "INSERT INTO sync_issues (id, kind, reason_code, member_id, status, attempts) VALUES ('i1', 'contact_new', 'refused_by_server', 'm1', 'resolved', 0)",
        );
      });
      expect((await repo.signOutOfThisPc(memberId: 'm1')).isRight(), isTrue);
    });

    test(
      'with nothing waiting: the session, the lock-screen entry and the server enrolment go',
      () async {
        await signInWithPin();
        await t.db.writeTransaction((DbTransaction tx) async {
          await tx.executeLocal(
            'INSERT INTO device_registration (id, org_id, branch_id, branch_code, device_id, '
            'device_code, device_name, registered_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            <Object?>['d1', 'o', 'b', 'MN', 'd1', 'A', 'R1', '2026-11-12T00:00:00Z'],
          );
        });
        expect((await repo.signOutOfThisPc(memberId: 'm1')).isRight(), isTrue);
        expect(remote.log, containsAllInOrder(<String>['revoke:d1', 'forget:m1']));
        expect(await local.read('m1'), isNull);
      },
    );

    test(
      'offline: the person is still signed out here; closing the enrolment is best effort',
      () async {
        await signInWithPin();
        await t.db.writeTransaction((DbTransaction tx) async {
          await tx.executeLocal(
            'INSERT INTO device_registration (id, org_id, branch_id, branch_code, device_id, '
            'device_code, device_name, registered_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            <Object?>['d1', 'o', 'b', 'MN', 'd1', 'A', 'R1', '2026-11-12T00:00:00Z'],
          );
        });
        remote.revokeError = TimeoutException('offline');
        expect((await repo.signOutOfThisPc(memberId: 'm1')).isRight(), isTrue);
        expect(await local.read('m1'), isNull);
      },
    );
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
  });

  test('params never print or compare secrets', () {
    expect(
      const SignInParams(signInName: 'a', password: '1'),
      const SignInParams(signInName: 'a', password: '2'),
    );
    expect(const UnlockParams(memberId: 'm', pin: '1111').toString(), isNot(contains('1111')));
    expect(const SetPinParams(pin: '2580', confirm: '2580').toString(), isNot(contains('2580')));
    // ignore: unused_local_variable
    const NoParams noParams = NoParams();
  });
}
