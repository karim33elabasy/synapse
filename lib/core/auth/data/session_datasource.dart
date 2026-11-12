import 'package:synapse/core/auth/data/member_model.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/member_sessions_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';

/// The PC's record of who is signed in (`member_sessions`).
abstract class MainSessionDatasource {
  /// The device id of this PC, or null when it is not registered yet.
  Future<String?> registeredDeviceId();

  /// Records that [member] signed in here: a fresh row with no failed PINs and no block.
  Future<void> recordSignIn(MemberModel member);

  Future<void> removeSignIn(String memberId);
}

class LocalSessionDatasource implements MainSessionDatasource {
  const LocalSessionDatasource({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  @override
  Future<String?> registeredDeviceId() async {
    final DbRow? row = await db.getOptional(
      'SELECT device_id FROM ${Tables.deviceRegistration} LIMIT 1',
    );
    return row?['device_id'] as String?;
  }

  @override
  Future<void> recordSignIn(MemberModel member) {
    final String now = clock.now().toUtc().toIso8601String();
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM ${Tables.memberSessions} WHERE id = ?', <Object?>[
        member.id,
      ]);
      await tx.executeLocal(
        'INSERT INTO ${Tables.memberSessions} '
        '(id, ${MemberSessionsCols.memberId}, ${MemberSessionsCols.displayName}, '
        '${MemberSessionsCols.signedInAt}, ${MemberSessionsCols.lastUnlockAt}, '
        '${MemberSessionsCols.failedPinAttempts}, ${MemberSessionsCols.pinBlocked}, '
        '${MemberSessionsCols.needsPasswordChange}) VALUES (?, ?, ?, ?, ?, 0, 0, ?)',
        <Object?>[
          member.id,
          member.id,
          member.displayName,
          now,
          now,
          member.mustChangePassword ? 1 : 0,
        ],
      );
    });
  }

  @override
  Future<void> removeSignIn(String memberId) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM ${Tables.memberSessions} WHERE id = ?', <Object?>[
        memberId,
      ]);
    });
  }
}
