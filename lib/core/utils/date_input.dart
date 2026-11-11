import 'package:synapse/core/utils/search_normalizer.dart';

/// Typed dates: day/month/year with `/`, `-` or `.`; Western or Arabic-Indic digits.
abstract class DateInput {
  /// Returns null when [input] is not a real calendar date.
  static DateTime? parse(String input) {
    final String s = SearchNormalizer.westernDigits(input).trim();
    final RegExpMatch? m = RegExp(
      r'^(\d{1,2})\s*[/\-.]\s*(\d{1,2})\s*[/\-.]\s*(\d{4})$',
    ).firstMatch(s);
    if (m == null) {
      return null;
    }
    final int day = int.parse(m.group(1)!);
    final int month = int.parse(m.group(2)!);
    final int year = int.parse(m.group(3)!);
    final DateTime d = DateTime.utc(year, month, day);
    // DateTime rolls over invalid dates (31/2 -> 3/3); reject those.
    if (d.day != day || d.month != month || d.year != year) {
      return null;
    }
    return d;
  }

  /// `5/3/1992`, the form shown in the field.
  static String format(DateTime d) => '${d.day}/${d.month}/${d.year}';
}
