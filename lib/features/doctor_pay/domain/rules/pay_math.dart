/// Integer money and date helpers for doctor pay (research.md R12). Money is never a double.
abstract final class PayMath {
  static final BigInt _two = BigInt.two;

  /// [num] / [den] rounded half away from zero (half up on the size, so a take-back is exactly the
  /// negative of what it takes back). [den] must be positive.
  static int roundHalfUp(BigInt num, BigInt den) {
    final bool negative = num.isNegative;
    final BigInt a = num.abs();
    final BigInt q = (a * _two + den) ~/ (den * _two);
    return (negative ? -q : q).toInt();
  }

  /// [roundHalfUp] for small integers.
  static int ratio(int num, int den) => roundHalfUp(BigInt.from(num), BigInt.from(den));

  /// Splits [total] over [weights] (≥ 0) so the parts add up exactly: largest remainder, ties to the
  /// earlier one. A negative total is split by its size and given back negative. All zeros when
  /// every weight is zero.
  static List<int> spread(int total, List<int> weights) {
    final int sum = weights.fold<int>(0, (int a, int b) => a + (b > 0 ? b : 0));
    if (sum <= 0 || total == 0) {
      return List<int>.filled(weights.length, 0);
    }
    final int size = total.abs();
    final BigInt s = BigInt.from(sum);
    final List<int> parts = <int>[];
    final List<BigInt> rem = <BigInt>[];
    for (final int w in weights) {
      final BigInt x = BigInt.from(size) * BigInt.from(w > 0 ? w : 0);
      parts.add((x ~/ s).toInt());
      rem.add(x % s);
    }
    int left = size - parts.fold<int>(0, (int a, int b) => a + b);
    final List<int> order = List<int>.generate(weights.length, (int i) => i)
      ..sort((int a, int b) {
        final int byRem = rem[b].compareTo(rem[a]);
        return byRem != 0 ? byRem : a.compareTo(b);
      });
    for (final int i in order) {
      if (left == 0) {
        break;
      }
      if (weights[i] > 0) {
        parts[i] += 1;
        left -= 1;
      }
    }
    return total < 0 ? <int>[for (final int p in parts) -p] : parts;
  }

  /// [amount] × [bp] / 10000, half up (withholding, card fee).
  static int bp(int amount, int bp) => ratio(amount * bp, 10000);
}

/// Clinic days as `yyyy-MM-dd` text (they sort as text).
abstract final class PayDay {
  static DateTime parse(String day) {
    final List<String> p = day.split('-');
    return DateTime.utc(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }

  static String of(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String add(String day, int days) => of(parse(day).add(Duration(days: days)));

  static int daysInMonth(int year, int month) => DateTime.utc(year, month + 1, 0).day;

  /// `yyyy-MM-01` of the month of [day].
  static String monthStart(String day) => '${day.substring(0, 7)}-01';

  static String monthEnd(String day) {
    final DateTime d = parse(day);
    return of(DateTime.utc(d.year, d.month + 1, 0));
  }

  /// The first day of the month [months] after the month of [day].
  static String addMonths(String day, int months) {
    final DateTime d = parse(day);
    return of(DateTime.utc(d.year, d.month + months, 1));
  }

  static String min(String a, String b) => a.compareTo(b) <= 0 ? a : b;

  static String max(String a, String b) => a.compareTo(b) >= 0 ? a : b;
}
