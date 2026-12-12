import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';

/// Turns a report's cells into words and numbers, the same way for the screen, the PDF and the
/// Excel file (FR-024).
class ReportText {
  ReportText({required this.languageCode, required String currency})
    : currency = CurrencyCode.of(currency);

  final String languageCode;
  final CurrencyCode currency;

  String label(ReportLabel l) {
    if (l.text != null) {
      return l.text!;
    }
    if (l.ar != null || l.en != null) {
      final String own = languageCode == 'ar' ? (l.ar ?? '') : (l.en ?? '');
      final String other = languageCode == 'ar' ? (l.en ?? '') : (l.ar ?? '');
      if (own.isNotEmpty) {
        return own;
      }
      if (other.isNotEmpty && l.key == null) {
        return other;
      }
      return l.key == null ? other : l.key!.tr();
    }
    return l.key == null ? '' : trCounted(l.key!, l.args);
  }

  /// The kind a cell is shown as: its own for a [ReportNumber], else its column's.
  static ReportColumnKind kindOf(Object? v, ReportColumn col) =>
      v is ReportNumber ? v.kind : col.kind;

  static int? numberOf(Object? v) => v is ReportNumber ? v.value : (v is int ? v : null);

  String money(int minor) => MoneyFormat.amount(Money(minor, currency));

  String date(String day) {
    final DateTime? d = DateTime.tryParse(day.length == 7 ? '$day-01' : day);
    if (d == null) {
      return day;
    }
    return day.length == 7
        ? AppFormat.monthYear(d, languageCode)
        : AppFormat.weekdayDateYear(d, languageCode);
  }

  String dateTime(String iso) {
    final DateTime? d = DateTime.tryParse(iso)?.toLocal();
    return d == null
        ? iso
        : '${AppFormat.date(d, languageCode)}, ${AppFormat.time(d, languageCode)}';
  }

  static String percent(int bp) {
    final String s = (bp / 100).toStringAsFixed(1);
    return '${s.endsWith('.0') ? s.substring(0, s.length - 2) : s}%';
  }

  /// The cell as text (empty for an empty cell).
  String cell(Object? v, ReportColumn col) {
    if (v == null) {
      return '';
    }
    if (v is ReportLabel) {
      return label(v);
    }
    final int? n = numberOf(v);
    switch (kindOf(v, col)) {
      case ReportColumnKind.money:
        return n == null ? '$v' : money(n);
      case ReportColumnKind.count:
        return n == null ? '$v' : AppFormat.number(n, languageCode);
      case ReportColumnKind.percent:
        return n == null ? '$v' : percent(n);
      case ReportColumnKind.date:
        return v is String ? date(v) : '$v';
      case ReportColumnKind.dateTime:
        return v is String ? dateTime(v) : '$v';
      case ReportColumnKind.text:
        return '$v';
    }
  }

  /// The cell for Excel: amounts in the main unit as numbers, counts as whole numbers, percents as
  /// numbers (12.5 for 12.5%), everything else as its text.
  Object? excel(Object? v, ReportColumn col) {
    if (v == null) {
      return null;
    }
    final int? n = numberOf(v);
    if (n != null) {
      switch (kindOf(v, col)) {
        case ReportColumnKind.money:
          return n / currency.scale;
        case ReportColumnKind.percent:
          return n / 100;
        case ReportColumnKind.count:
          return n;
        case ReportColumnKind.date:
        case ReportColumnKind.dateTime:
        case ReportColumnKind.text:
          break;
      }
    }
    return cell(v, col);
  }

  /// A column's heading; amounts carry the currency once (design system §6.3).
  String heading(ReportColumn col) => col.kind == ReportColumnKind.money
      ? '${col.titleKey.tr()} (${AppFormat.currencyLabel(currency)})'
      : col.titleKey.tr();
}
