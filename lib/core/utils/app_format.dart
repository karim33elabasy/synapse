import 'package:intl/intl.dart';

/// The one place numbers and dates are formatted. Digits are Western (0-9) in both
/// languages (docs/DESIGN_SYSTEM.md section 3), so formatting always uses the `en` rules
/// for digits while month names follow the language.
abstract class AppFormat {
  /// Shown where a value is missing (a dash, the same in both languages).
  static const String emptyValue = '—';

  /// 11 Nov 2026 / 11 نوفمبر 2026.
  static String date(DateTime d, String languageCode) {
    final String month = DateFormat.MMM(languageCode == 'ar' ? 'ar' : 'en').format(d);
    return '${d.day} $month ${d.year}';
  }

  /// 11 Nov 2026, 14:05.
  static String dateTime(DateTime utc, String languageCode) {
    final DateTime l = utc.toLocal();
    final String hh = l.hour.toString().padLeft(2, '0');
    final String mm = l.minute.toString().padLeft(2, '0');
    return '${date(l, languageCode)}, $hh:$mm';
  }
}
