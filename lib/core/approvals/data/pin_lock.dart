import 'package:synapse/core/auth/data/security_events_writer.dart';
import 'package:synapse/core/clock/run_waits.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/approvals_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';

/// Five wrong approver PINs lock that approver on this PC for 15 minutes (research R12).
/// The counter lives in a local-only table and never syncs. Since review D item 9 the lock is counted in the
/// app's running time ([waits]), so moving the PC clock forward does not end it, and each wrong PIN is noted
/// for the clinic ([events], uploaded with the session of the member at work).
class PinLock {
  const PinLock({required this.db, required this.clock, this.waits, this.events, this.author});

  final AppDatabase db;
  final ClockService clock;
  final RunWaits? waits;
  final SecurityEventsWriter? events;

  /// The member at work on this PC (who asked for the approval); null when nobody is.
  final String? Function()? author;

  static const int maxTries = 5;
  static const Duration lockFor = Duration(minutes: 15);

  /// When the lock ends, or null when [memberId] may try a PIN now.
  Future<DateTime?> lockedUntil(String memberId) async {
    final RunWaits? w = waits;
    if (w != null) {
      final Duration left = await w.left(_key(memberId));
      return left > Duration.zero ? clock.now().add(left) : null;
    }
    final DbRow? r = await _row(memberId);
    final DateTime? until = DateTime.tryParse(
      (r?[ApprovalPinAttemptsCols.lockedUntil] ?? '') as String,
    );
    if (until == null || !clock.now().isBefore(until)) {
      return null;
    }
    return until;
  }

  /// Counts a wrong PIN. Returns how many tries are left; 0 means the approver is now locked.
  Future<int> recordFailure(String memberId) async {
    final DbRow? r = await _row(memberId);
    final DateTime now = clock.now().toUtc();
    final DateTime? until = DateTime.tryParse(
      (r?[ApprovalPinAttemptsCols.lockedUntil] ?? '') as String,
    );
    // An ended lock starts a fresh count.
    final int before = until != null && !now.isBefore(until)
        ? 0
        : ((r?[ApprovalPinAttemptsCols.failedCount] as num?) ?? 0).toInt();
    final int count = waits != null && before >= maxTries ? 1 : before + 1;
    final bool lock = count >= maxTries;
    await _save(memberId, r, count, lock ? now.add(lockFor) : null);
    if (lock) {
      await waits?.start(_key(memberId), lockFor);
    }
    final String? by = author?.call();
    if (by != null) {
      await events?.record(
        kind: lock ? SecurityEventsWriter.approverPinLocked : SecurityEventsWriter.approverPinWrong,
        authorId: by,
        memberId: memberId,
        details: <String, Object?>{'failed': count},
      );
    }
    return lock ? 0 : maxTries - count;
  }

  /// A right PIN clears the count.
  Future<void> recordSuccess(String memberId) async {
    final DbRow? r = await _row(memberId);
    if (r != null) {
      await _save(memberId, r, 0, null);
    }
    await waits?.clear(_key(memberId));
  }

  static String _key(String memberId) => 'approver_pin.$memberId';

  Future<DbRow?> _row(String memberId) => db.getOptional(
    'SELECT * FROM ${Tables.approvalPinAttempts} WHERE ${ApprovalPinAttemptsCols.memberId} = ?',
    <Object?>[memberId],
  );

  Future<void> _save(String memberId, DbRow? existing, int count, DateTime? until) =>
      db.writeTransaction<void>((DbTransaction tx) async {
        final String now = clock.now().toUtc().toIso8601String();
        if (existing == null) {
          await tx.executeLocal(
            'INSERT INTO ${Tables.approvalPinAttempts} '
            '(id, ${ApprovalPinAttemptsCols.memberId}, ${ApprovalPinAttemptsCols.failedCount}, '
            '${ApprovalPinAttemptsCols.lockedUntil}, ${ApprovalPinAttemptsCols.updatedAt}) '
            'VALUES (uuid(), ?, ?, ?, ?)',
            <Object?>[memberId, count, until?.toIso8601String(), now],
          );
        } else {
          await tx.executeLocal(
            'UPDATE ${Tables.approvalPinAttempts} SET ${ApprovalPinAttemptsCols.failedCount} = ?, '
            '${ApprovalPinAttemptsCols.lockedUntil} = ?, ${ApprovalPinAttemptsCols.updatedAt} = ? '
            'WHERE ${ApprovalPinAttemptsCols.memberId} = ?',
            <Object?>[count, until?.toIso8601String(), now, memberId],
          );
        }
      });
}
