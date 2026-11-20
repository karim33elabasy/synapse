import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';

/// Advance recovery (FR-016, research.md R7). An advance is split into its instalments (largest
/// remainder), due in the months after the one it was given. Each month takes its due, plus what
/// earlier months could not take, from that month's earnings as they come (never more than the
/// month has earned so far); the rest carries forward to the next month.
abstract final class AdvanceRecovery {
  /// Works out what is taken back month by month. Returns the total recovered before [from] and
  /// through [to], and one `(day, amount)` per month inside the period.
  static ({int before, int through, List<(String, int)> lines}) compute({
    required List<DoctorMoney> advances,
    required String from,
    required String to,
    required int Function(String day) earnedOn,
  }) {
    if (advances.isEmpty) {
      return (before: 0, through: 0, lines: const <(String, int)>[]);
    }
    final List<(String, int)> lines = <(String, int)>[];
    final Map<String, int> due = <String, int>{};
    String first = PayDay.addMonths(advances.first.paidAt, 1);
    for (final DoctorMoney a in advances) {
      final int n = a.instalments < 1 ? 1 : a.instalments;
      final List<int> parts = PayMath.spread(a.amountMinor, List<int>.filled(n, 1));
      for (int k = 0; k < n; k++) {
        final String m = PayDay.addMonths(a.paidAt, k + 1);
        due[m] = (due[m] ?? 0) + parts[k];
      }
      first = PayDay.min(first, PayDay.addMonths(a.paidAt, 1));
    }
    int done = 0;
    int before = 0;
    int carry = 0;
    for (String m = first; m.compareTo(to) <= 0; m = PayDay.addMonths(m, 1)) {
      final int given = advances
          .where((DoctorMoney a) => a.paidAt.compareTo(m) < 0)
          .fold<int>(0, (int s, DoctorMoney a) => s + a.amountMinor);
      int want = (due[m] ?? 0) + carry;
      if (want > given - done) {
        want = given - done;
      }
      final String last = PayDay.min(PayDay.monthEnd(m), to);
      int cum = 0;
      int best = 0;
      int taken = 0;
      int atPeriodStart = 0;
      for (String d = m; d.compareTo(last) <= 0; d = PayDay.add(d, 1)) {
        if (d == from) {
          atPeriodStart = taken;
        }
        cum += earnedOn(d);
        if (cum > best) {
          best = cum;
        }
        taken = best < want ? best : want;
        if (d.compareTo(from) < 0) {
          before = done + taken;
          atPeriodStart = taken;
        }
      }
      final int inside = taken - atPeriodStart;
      if (inside > 0 && last.compareTo(from) >= 0) {
        lines.add((last, inside));
      }
      carry = want - taken;
      done += taken;
    }
    return (before: before, through: done, lines: lines);
  }
}
