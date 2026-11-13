import 'package:synapse/features/cash/domain/entities/cash_entities.dart';

/// The arithmetic of a cash day (specs/006 research R3). Only methods of kind `cash` count; refunds are
/// negative amounts; credit use has no method and never counts.
abstract class CashMath {
  /// Expected cash: opening + cash payments (refunds negative) - transfers out (a reversal adds back).
  static int expected({
    required int opening,
    required List<({int amount, String? methodKind})> payments,
    required List<int> transfers,
  }) {
    int sum = opening;
    for (final ({int amount, String? methodKind}) p in payments) {
      if (p.methodKind == 'cash') {
        sum += p.amount;
      }
    }
    for (final int t in transfers) {
      sum -= t;
    }
    return sum;
  }

  /// Counted minus expected: negative when the drawer is short.
  static int difference({required int counted, required int expected}) => counted - expected;

  /// Totals per method, in the order methods first appear.
  static List<MethodTotal> methodTotals(
    List<({String methodId, String kind, int amount})> payments,
  ) {
    final Map<String, ({String kind, int count, int total})> by =
        <String, ({String kind, int count, int total})>{};
    for (final ({String methodId, String kind, int amount}) p in payments) {
      final ({String kind, int count, int total}) c =
          by[p.methodId] ?? (kind: p.kind, count: 0, total: 0);
      by[p.methodId] = (kind: c.kind, count: c.count + 1, total: c.total + p.amount);
    }
    return <MethodTotal>[
      for (final MapEntry<String, ({String kind, int count, int total})> e in by.entries)
        MethodTotal(
          methodId: e.key,
          kind: e.value.kind,
          count: e.value.count,
          totalMinor: e.value.total,
        ),
    ];
  }

  /// What to move out at closing so the drawer keeps [floatMinor]; null when nothing should move.
  static int? suggestTransfer({required int expected, required int? floatMinor}) {
    if (floatMinor == null || floatMinor <= 0 || expected <= floatMinor) {
      return null;
    }
    return expected - floatMinor;
  }

  /// A level for the difference chip: ok (0), small (within the threshold) or large.
  static DifferenceLevel level({required int difference, required int threshold}) {
    if (difference == 0) {
      return DifferenceLevel.none;
    }
    return difference.abs() <= threshold ? DifferenceLevel.small : DifferenceLevel.large;
  }
}

enum DifferenceLevel { none, small, large }

/// The working date: before the clinic's day change hour, "today" is still yesterday (research R5).
abstract class WorkingDate {
  static String of(DateTime nowLocal, int changeHour) {
    final DateTime shifted = nowLocal.subtract(Duration(hours: changeHour));
    String two(int v) => v.toString().padLeft(2, '0');
    return '${shifted.year.toString().padLeft(4, '0')}-${two(shifted.month)}-${two(shifted.day)}';
  }
}

enum DayGuardResult { ok, clockBehind, alreadyOpen, previousOpen }

/// May this PC open a day now? (clock guard, one open day per PC).
abstract class DayGuard {
  /// A small drift between the PC and the server is normal; more than this is a set-back clock.
  static const Duration tolerance = Duration(minutes: 2);

  static DayGuardResult check({
    required DateTime? lastServer,
    required DateTime now,
    required CashDay? open,
    required String today,
  }) {
    if (lastServer != null && now.isBefore(lastServer.subtract(tolerance))) {
      return DayGuardResult.clockBehind;
    }
    if (open != null) {
      return open.businessDate == today ? DayGuardResult.alreadyOpen : DayGuardResult.previousOpen;
    }
    return DayGuardResult.ok;
  }

  /// Closing needs only the clock guard.
  static bool clockOk({required DateTime? lastServer, required DateTime now}) =>
      lastServer == null || !now.isBefore(lastServer.subtract(tolerance));
}
