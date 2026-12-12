import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/ad_cash/domain/rules/figures.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/rules/periods.dart';

/// How the Growth screens show money, months and periods (specs/019 ui-contract): exact money with its currency,
/// Western digits read left to right in Arabic too (018), a dash for a figure that cannot be worked out.
abstract final class GrowthFormat {
  static String money(int minor, String currency) =>
      '${MoneyFormat.amount(Money(minor, CurrencyCode.of(currency)))} '
      '${AppFormat.currencyLabel(CurrencyCode.of(currency))}';

  static String moneyOrDash(int? minor, String currency) =>
      minor == null ? AppFormat.emptyValue : money(minor, currency);

  static final NumberFormat _n = NumberFormat.decimalPattern('en');

  /// A count with Western digits ("1,234").
  static String count(int v) => _n.format(v);

  /// ROAS × 1000 as "×1.8" (018's rule: one decimal, half away from zero, read left to right in Arabic too).
  static String roas(int x1000) {
    final int tenths = AdFiguresRules.roundDiv(x1000, 100);
    return '×${tenths ~/ 10}.${(tenths % 10).abs()}';
  }

  /// A share in permille as "12.5%".
  static String permille(int p) => '${p ~/ 10}${p % 10 == 0 ? '' : '.${p % 10}'}%';

  /// Minutes as "45 min" / "3 h 5 min".
  static String minutes(int m) => m < 60
      ? GrowthStrings.minutesShort.tr(args: <String>['$m'])
      : GrowthStrings.hoursMinutes.tr(args: <String>['${m ~/ 60}', '${m % 60}']);

  /// "October 2026".
  static String month(DateTime m, String languageCode) => AppFormat.monthYear(m, languageCode);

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
