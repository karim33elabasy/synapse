import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;
import 'package:synapse/core/approvals/data/pin_lock.dart';
import 'package:synapse/core/auth/data/security_events_writer.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/clock/run_waits.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';

import '../../helpers/test_database.dart';

class _Store implements LicenceClockStore {
  ClockSnapshot snap = const ClockSnapshot();
  @override
  Future<ClockSnapshot> load() async => snap;
  @override
  Future<void> save(ClockSnapshot snapshot) async => snap = snapshot;
}

const CurrentMember _approver = CurrentMember(
  memberId: 'o1',
  displayName: 'Owner',
  roleKey: RoleKey.owner,
  permissions: <Permission>{Permission.adminApproveRequests, Permission.billingCollect},
);
const CurrentMember _desk = CurrentMember(
  memberId: 'r1',
  displayName: 'Desk',
  roleKey: RoleKey.receptionist,
  permissions: <Permission>{Permission.billingCollect},
);

/// Review D item 9: sign-in and PIN brute force.
void main() {
  group('6-digit PINs for approvers', () {
    test('an approver must choose 6 digits; others 4 to 6', () {
      expect(AuthValidators.pinMinFor(_approver), 6);
      expect(AuthValidators.pinMinFor(_desk), 4);
      expect(
        AuthValidators.pin('2580', '2580', minLength: 6)?.messageKey,
        'auth.validation.pin_six',
      );
      expect(AuthValidators.pin('258031', '258031', minLength: 6), isNull);
      expect(AuthValidators.pin('2580', '2580'), isNull);
    });

    test('an approver unlocking with a 4-digit PIN is asked to change it', () {
      expect(AuthValidators.pinTooShortFor(_approver, '2580'), isTrue);
      expect(AuthValidators.pinTooShortFor(_approver, '258031'), isFalse);
      expect(AuthValidators.pinTooShortFor(_desk, '2580'), isFalse);
    });
  });

  group('the sign-in function answers', () {
    test('a wait or a lock carries its length; a wrong password stays generic', () {
      final Failure wait = FailureMapper.map(
        const FunctionException(
          status: 429,
          details: <String, dynamic>{
            'code': 'sign_in_throttled',
            'retry_after_s': 120,
            'locked': false,
          },
        ),
        StackTrace.empty,
      );
      expect(wait, isA<SignInThrottledFailure>());
      expect((wait as SignInThrottledFailure).shown, '2');
      expect(wait.messageKey, 'auth.errors.sign_in_wait_minutes');
      final Failure short = FailureMapper.map(
        const FunctionException(
          status: 429,
          details: <String, dynamic>{'code': 'sign_in_throttled', 'retry_after_s': 30},
        ),
        StackTrace.empty,
      );
      expect((short as SignInThrottledFailure).shown, '30');
      final Failure locked = FailureMapper.map(
        const FunctionException(
          status: 429,
          details: <String, dynamic>{
            'code': 'sign_in_throttled',
            'retry_after_s': 1800,
            'locked': true,
          },
        ),
        StackTrace.empty,
      );
      expect(locked.messageKey, 'auth.errors.sign_in_locked');
      expect(
        FailureMapper.map(
          const FunctionException(
            status: 401,
            details: <String, dynamic>{'code': 'wrong_credentials'},
          ),
          StackTrace.empty,
        ),
        isA<WrongCredentialsFailure>(),
      );
      expect(
        FailureMapper.map(
          const FunctionException(
            status: 403,
            details: <String, dynamic>{'code': 'account_disabled'},
          ),
          StackTrace.empty,
        ),
        isA<AccountDisabledFailure>(),
      );
    });
  });

  group('the approver PIN lock counts running time', () {
    late TestDatabase t;
    late Duration run;
    late TrustedClock trusted;
    late PinLock lock;

    setUp(() async {
      t = await TestDatabase.open();
      run = Duration.zero;
      trusted = TrustedClock(pcNow: t.clock.now, store: _Store(), runElapsed: () => run);
      await trusted.load();
      lock = PinLock(
        db: t.db,
        clock: t.clock,
        waits: RunWaits(db: t.db, clock: trusted),
        events: SecurityEventsWriter(db: t.db, clock: t.clock, identity: const TemporaryIdentity()),
        author: () => 'r1',
      );
    });
    tearDown(() => t.dispose());

    test(
      'moving the PC clock forward 15 minutes does not open it; 15 minutes of running do',
      () async {
        for (int i = 0; i < 5; i++) {
          await lock.recordFailure('o1');
        }
        expect(await lock.lockedUntil('o1'), isNotNull);
        t.clock.current = t.clock.current.add(const Duration(minutes: 16));
        expect(await lock.lockedUntil('o1'), isNotNull, reason: 'the clock alone does not end it');
        run = const Duration(minutes: 15);
        expect(await lock.lockedUntil('o1'), isNull);
        expect(await lock.recordFailure('o1'), 4, reason: 'a fresh count after the lock');
      },
    );

    test(
      'a server-confirmed clock ends a lock after its 15 minutes even if the app was closed',
      () async {
        for (int i = 0; i < 5; i++) {
          await lock.recordFailure('o1');
        }
        t.clock.current = t.clock.current.add(const Duration(minutes: 20));
        await trusted.recordContact(t.clock.current);
        expect(await lock.lockedUntil('o1'), isNull);
      },
    );

    test('each wrong approver PIN is noted, by the member at work, about the approver', () async {
      for (int i = 0; i < 5; i++) {
        await lock.recordFailure('o1');
      }
      final List<DbRow> rows = await t.db.getAll(
        'SELECT kind, member_id, created_by FROM security_events',
      );
      expect(rows.where((DbRow r) => r['kind'] == 'approver_pin_wrong').length, 4);
      expect(rows.where((DbRow r) => r['kind'] == 'approver_pin_locked').length, 1);
      expect(rows.every((DbRow r) => r['member_id'] == 'o1' && r['created_by'] == 'r1'), isTrue);
    });
  });
}
