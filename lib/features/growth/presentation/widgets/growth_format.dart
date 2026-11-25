import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/rules/periods.dart';

/// How the Growth screens show money, months and periods (specs/019 ui-contract): exact money with its currency,
/// Western digits read left to right in Arabic too (018), a dash for a figure that cannot be worked out.
abstract final class GrowthFormat {
  static String money(int minor, String currency) =>
      '${MoneyFormat.amount(Money(minor, CurrencyCode.of(currency)))} $currency';

  static String moneyOrDash(int? minor, String currency) =>
      minor == null ? AppFormat.emptyValue : money(minor, currency);

  /// "October 2026".
  static String month(DateTime m, String languageCode) => DateFormat.yMMMM(languageCode).format(m);

  /// A whole month as its name, else "1 Nov 2026 – 25 Nov 2026".
  static String period(GrowthPeriod p, String languageCode) {
    if (p.from.day == 1 && p.to == GrowthPeriods.monthEnd(p.from)) {
      return month(p.from, languageCode);
    }
    if (p.from == p.to) {
      return AppFormat.date(p.from, languageCode);
    }
    return '${AppFormat.date(p.from, languageCode)} – ${AppFormat.date(p.to, languageCode)}';
  }
}
