import 'package:hijri/hijri_calendar.dart';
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

  /// Tuesday 25 Nov / الثلاثاء 25 نوفمبر.
  static String weekdayDate(DateTime d, String languageCode) {
    final String l = languageCode == 'ar' ? 'ar' : 'en';
    return '${DateFormat.EEEE(l).format(d)} ${d.day} ${DateFormat.MMM(l).format(d)}';
  }

  /// 11 Nov 2026, 14:05.
  static String dateTime(DateTime utc, String languageCode) {
    final DateTime l = utc.toLocal();
    final String hh = l.hour.toString().padLeft(2, '0');
    final String mm = l.minute.toString().padLeft(2, '0');
    return '${date(l, languageCode)}, $hh:$mm';
  }

  /// The Umm al-Qura date, for example `12 رجب 1448` / `12 Rajab 1448`. Digits are Western.
  static String hijriDate(DateTime d, String languageCode) {
    final String previous = HijriCalendar.language;
    HijriCalendar.language = languageCode == 'ar' ? 'ar' : 'en';
    try {
      final HijriCalendar h = HijriCalendar.fromDate(DateTime(d.year, d.month, d.day));
      return '${h.hDay} ${h.longMonthName} ${h.hYear}';
    } finally {
      HijriCalendar.language = previous;
    }
  }

  /// The Gregorian line, and an Umm al-Qura line when [hijri] is on (`PatientRules.hijri`).
  static List<String> withHijri(DateTime d, String languageCode, {required bool hijri}) {
    return <String>[date(d, languageCode), if (hijri) hijriDate(d, languageCode)];
  }
}
