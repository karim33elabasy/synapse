import 'package:easy_localization/easy_localization.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:synapse/core/strings/money_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';

/// The one place numbers and dates are formatted (QA2 F61 / F63). Digits are Western (0-9) in every
/// language and every Arabic form (docs/DESIGN_SYSTEM.md section 3): the text is always made with the
/// plain `ar` or `en` rules, never with `ar_EG` (whose digits are Arabic-Indic), and [latin] turns
/// any stray Arabic-Indic digit into a Western one. The month names follow the language.
///
/// Three forms of a date, nothing else:
/// * prose: [date] `10 ديسمبر 2026` / `10 Dec 2026` (with [weekdayDate], [dayMonth], [monthYear]);
/// * numeric, for tables and fields: [dateNumeric] `10/12/2026`, [dateTimeNumeric] `10/12/2026 14:05`;
/// * time of day: [time] `2:05 م` / `2:05 PM`.
/// Pass the language code of the screen (`context.locale.languageCode`); `ar_EG`, `ar-SA` are accepted.
abstract class AppFormat {
  /// Shown where a value is missing (a dash, the same in both languages).
  static const String emptyValue = '—';

  /// `ar` for any Arabic form, `en` otherwise: the two rule sets the app formats with.
  static String rules(String languageCode) =>
      languageCode.toLowerCase().startsWith('ar') ? 'ar' : 'en';

  static final RegExp _indic = RegExp('[\u0660-\u0669\u06F0-\u06F9]');

  /// [text] with Arabic-Indic and Persian digits written as Western digits.
  static String latin(String text) => text.replaceAllMapped(_indic, (Match m) {
    final int c = m[0]!.codeUnitAt(0);
    return String.fromCharCode(48 + (c >= 0x06F0 ? c - 0x06F0 : c - 0x0660));
  });

  /// 11 Nov 2026 / 11 نوفمبر 2026.
  static String date(DateTime d, String languageCode) {
    final String month = DateFormat.MMM(rules(languageCode)).format(d);
    return latin('${d.day} $month ${d.year}');
  }

  /// Tuesday 25 Nov / الثلاثاء 25 نوفمبر.
  static String weekdayDate(DateTime d, String languageCode) {
    final String l = rules(languageCode);
    return latin('${DateFormat.EEEE(l).format(d)} ${d.day} ${DateFormat.MMM(l).format(d)}');
  }

  /// Tuesday 25 Nov 2026 / الثلاثاء 25 نوفمبر 2026.
  static String weekdayDateYear(DateTime d, String languageCode) =>
      '${weekdayDate(d, languageCode)} ${d.year}';

  /// 25 Nov / 25 نوفمبر.
  static String dayMonth(DateTime d, String languageCode) =>
      latin('${d.day} ${DateFormat.MMM(rules(languageCode)).format(d)}');

  /// Nov 2026 / نوفمبر 2026.
  static String monthYear(DateTime d, String languageCode) =>
      latin('${DateFormat.MMMM(rules(languageCode)).format(d)} ${d.year}');

  /// The name of the weekday: Tue / الثلاثاء.
  static String weekday(DateTime d, String languageCode, {bool short = false}) {
    final String l = rules(languageCode);
    return short ? DateFormat.E(l).format(d) : DateFormat.EEEE(l).format(d);
  }

  /// A time of day with the day period: `2:05 PM` / `2:05 م`.
  static String time(DateTime d, String languageCode) =>
      latin(DateFormat.jm(rules(languageCode)).format(d.toLocal()));

  /// 10 Dec 2026, 2:05 PM / 10 ديسمبر 2026, 2:05 م: the prose date and the time of day.
  static String dateTimeProse(DateTime d, String languageCode) =>
      '${date(d.toLocal(), languageCode)}, ${time(d, languageCode)}';

  /// 14:05: a 24-hour clock time with Western digits.
  static String time24(DateTime d) {
    final DateTime l = d.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  /// 11 Nov 2026, 14:05.
  static String dateTime(DateTime utc, String languageCode) {
    final DateTime l = utc.toLocal();
    final String hh = l.hour.toString().padLeft(2, '0');
    final String mm = l.minute.toString().padLeft(2, '0');
    return '${date(l, languageCode)}, $hh:$mm';
  }

  /// 10/12/2026: the one numeric date (day first), the same in both languages.
  static String dateNumeric(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  /// 10/12/2026 14:05.
  static String dateTimeNumeric(DateTime d) {
    final DateTime l = d.toLocal();
    return '${dateNumeric(l)} ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  /// The currency as written in the current language, once: `ج.م` in Arabic, `EGP` in English (the
  /// `money.symbol.*` words); a currency without a word shows its code.
  static String currencyLabel(CurrencyCode currency) {
    final String? key = MoneyStrings.symbolKey(currency.code);
    if (key == null) {
      return currency.code;
    }
    final String word = key.tr();
    // Where no translations are loaded (a unit test) `tr` hands the key back.
    return word == key ? currency.code : word;
  }

  /// A whole number with thousands separators, Western digits: 1,234,567.
  static String number(num n, String languageCode) => NumberFormat.decimalPattern('en').format(n);

  /// The Umm al-Qura date, for example `12 رجب 1448` / `12 Rajab 1448`. Digits are Western.
  static String hijriDate(DateTime d, String languageCode) {
    final String previous = HijriCalendar.language;
    HijriCalendar.language = rules(languageCode);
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
