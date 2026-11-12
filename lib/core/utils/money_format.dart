import 'package:synapse/core/utils/money.dart';

/// Shows an amount with Western digits, grouped by thousands, with exactly the currency's
/// decimals (`25,000.00`, `12.250`). Never a double on the way.
abstract class MoneyFormat {
  static String amount(Money money) {
    final int scale = money.currency.scale;
    final int exponent = money.currency.exponent;
    final bool negative = money.minor < 0;
    final int absolute = negative ? -money.minor : money.minor;
    final String whole = _group((absolute ~/ scale).toString());
    final String sign = negative ? '-' : '';
    if (exponent == 0) {
      return '$sign$whole';
    }
    return '$sign$whole.${(absolute % scale).toString().padLeft(exponent, '0')}';
  }

  /// The amount with no grouping, for typing back into a field (`25000` minor = `250.00`).
  static String plain(Money money) {
    final int scale = money.currency.scale;
    final int exponent = money.currency.exponent;
    final int absolute = money.minor.abs();
    final String sign = money.minor < 0 ? '-' : '';
    if (exponent == 0) {
      return '$sign${absolute ~/ scale}';
    }
    return '$sign${absolute ~/ scale}.${(absolute % scale).toString().padLeft(exponent, '0')}';
  }

  static String _group(String digits) {
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        out.write(',');
      }
      out.write(digits[i]);
    }
    return out.toString();
  }
}
