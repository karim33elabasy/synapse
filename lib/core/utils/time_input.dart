import 'package:synapse/core/utils/search_normalizer.dart';

/// Times of day as minutes since midnight, typed and shown the way the clinic reads them
/// (specs/003 research R3): five-minute steps, 12-hour with a marker, Arabic-Indic digits allowed.
abstract class TimeInput {
  static const int minutesPerDay = 24 * 60;

  /// Minutes since midnight for a typed time (`17:00`, `5:30 pm`, `٥:٣٠ م`), rounded to the nearest
  /// five minutes. Null when the text is not a time.
  static int? parse(String text) {
    final String s = SearchNormalizer.westernDigits(text).trim().toLowerCase().replaceAll('٫', '.');
    final RegExp pattern = RegExp(r'^(\d{1,2})[:.](\d{2})\s*(am|pm|ص|م)?$');
    final RegExpMatch? m = pattern.firstMatch(s);
    if (m == null) {
      return null;
    }
    final int hours = int.parse(m.group(1)!);
    final int minutes = int.parse(m.group(2)!);
    final String? marker = m.group(3);
    if (minutes > 59) {
      return null;
    }
    int hour = hours;
    if (marker != null) {
      if (hours < 1 || hours > 12) {
        return null;
      }
      final bool afternoon = marker == 'pm' || marker == 'م';
      hour = hours % 12 + (afternoon ? 12 : 0);
    } else if (hours > 23) {
      return null;
    }
    final int total = hour * 60 + minutes;
    final int rounded = ((total + 2) ~/ 5) * 5;
    return rounded % minutesPerDay;
  }

  /// The clinic's clock (specs/004 R1): `true` shows `17:00`. Set by `ClinicRulesWatcher`.
  static bool use24h = false;

  /// `5:00 pm` style text for [minutes] (Western digits), or `17:00` when [use24h] is on.
  static String clock(int minutes, {required String amLabel, required String pmLabel}) {
    final int hour24 = (minutes ~/ 60) % 24;
    final int minute = minutes % 60;
    if (use24h) {
      return '${hour24.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    }
    final int hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final String marker = hour24 < 12 ? amLabel : pmLabel;
    return '$hour12:${minute.toString().padLeft(2, '0')} $marker';
  }
}
