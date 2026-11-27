import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/utils/clock_service.dart';

/// Writes `security_events` on this PC (review D item 9): wrong PINs, a PIN blocked, wrong approver PINs.
/// Insert-only and uploaded later like the audit trail, with the session of [authorId] (the person whose
/// PIN was tried on the lock screen, or the member at work for an approver PIN). Never a PIN digit.
/// Ten wrong PINs for one person across the clinic's PCs within a day clear their PIN on the server.
class SecurityEventsWriter {
  const SecurityEventsWriter({required this.db, required this.clock, required this.identity});

  final AppDatabase db;
  final ClockService clock;
  final CurrentIdentity identity;

  static const String pinWrong = 'pin_wrong';
  static const String pinBlocked = 'pin_blocked';
  static const String approverPinWrong = 'approver_pin_wrong';
  static const String approverPinLocked = 'approver_pin_locked';

  /// Records [kind] about [memberId]; never throws (a lost note must not stop the lock screen).
  Future<void> record({
    required String kind,
    required String authorId,
    String? memberId,
    Map<String, Object?> details = const <String, Object?>{},
  }) async {
    try {
      final String now = clock.now().toUtc().toIso8601String();
      // A synced, insert-only table written without the row stamper: nobody may be unlocked yet.
      await db.writeTransaction(
        (DbTransaction tx) => tx.executeLocal(
          'INSERT INTO ${Tables.securityEvents} (id, org_id, member_id, device_id, kind, details, '
          'device_time, created_at, updated_at, created_by, updated_by) '
          'VALUES (uuid(), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          <Object?>[
            identity.orgId,
            memberId,
            identity.deviceId,
            kind,
            jsonEncode(details),
            now,
            now,
            now,
            authorId,
            authorId,
          ],
        ),
      );
    } on Object {
      AppLogger.error('security note not kept');
    }
  }
}
