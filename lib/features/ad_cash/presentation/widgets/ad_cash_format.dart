import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_person_row.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/rules/figures.dart';

/// How the report shows its figures (specs/018 ui-contract): Western digits read left to right in Arabic too,
/// money with its currency, ROAS as "×2.5", and a dash with its reason wherever a figure cannot be computed.
abstract final class AdCashFormat {
  static String money(int minor, String currency) =>
      '${MoneyFormat.amount(Money(minor, CurrencyCode.of(currency)))} '
      '${AppFormat.currencyLabel(CurrencyCode.of(currency))}';

  /// ROAS × 1000 as "×2.5" (one decimal, rounded half away from zero, no floating point).
  static String roas(int x1000) {
    final int tenths = AdFiguresRules.roundDiv(x1000, 100);
    return '×${tenths ~/ 10}.${(tenths % 10).abs()}';
  }

  static String dashReason(AdDash d) => switch (d) {
    AdDash.noSpend => AdCashStrings.dashNoSpend,
    AdDash.noRate => AdCashStrings.dashNoRate,
    AdDash.noLeads => AdCashStrings.dashNoLeads,
    AdDash.noBookings => AdCashStrings.dashNoBookings,
    AdDash.noPaying => AdCashStrings.dashNoPaying,
  }.tr();

  static String stage(AdStage s) => switch (s) {
    AdStage.lead => AdCashStrings.stageLead,
    AdStage.booked => AdCashStrings.stageBooked,
    AdStage.came => AdCashStrings.stageCame,
    AdStage.paid => AdCashStrings.stagePaid,
  }.tr();

  static String date(BuildContext context, DateTime d) =>
      AppFormat.date(d, context.locale.languageCode);

  /// A figure, left to right in both languages.
  static Widget cell(String text) => Text(text, textDirection: TextDirection.ltr);

  /// A cost or ROAS: the value, or a dash whose tooltip names the reason (FR-021).
  static Widget optional(AdFigures f, String key, int? value, String Function(int v) show) {
    if (value != null) {
      return cell(show(value));
    }
    final AdDash? why = f.dashes[key];
    return Tooltip(
      message: why == null ? '' : dashReason(why),
      child: Semantics(
        label: why == null ? AppFormat.emptyValue : dashReason(why),
        child: const ExcludeSemantics(child: Text(AppFormat.emptyValue)),
      ),
    );
  }
}
