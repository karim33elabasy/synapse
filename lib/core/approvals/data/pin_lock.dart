import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/approvals_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';

/// Five wrong approver PINs lock that approver on this PC for 15 minutes (research R12).
/// The counter lives in a local-only table and never syncs.
class PinLock {
  const PinLock({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  static const int maxTries = 5;
  static const Duration lockFor = Duration(minutes: 15);

  /// When the lock ends, or null when [memberId] may try a PIN now.
  Future<DateTime?> lockedUntil(String memberId) async {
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
    final int count = before + 1;
    final bool lock = count >= maxTries;
    await _save(memberId, r, count, lock ? now.add(lockFor) : null);
    return lock ? 0 : maxTries - count;
  }

  /// A right PIN clears the count.
  Future<void> recordSuccess(String memberId) async {
    final DbRow? r = await _row(memberId);
    if (r != null) {
      await _save(memberId, r, 0, null);
    }
  }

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
