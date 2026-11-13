import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// The clinic's wall clock: its calendar date and the minute of its day (specs/003 T107).
class ClinicNow {
  const ClinicNow({required this.date, required this.minutes});

  /// The clinic's calendar day, at midnight (no time zone of its own).
  final DateTime date;

  /// Minutes since the clinic's midnight.
  final int minutes;
}

/// Converts an instant to the clinic's time zone. The zone database loads once per run.
abstract class ClinicTime {
  static const String fallbackZone = 'Africa/Cairo';

  /// The clinic's own time zone, set by `ClinicRulesWatcher` (specs/004).
  static String clinicZone = fallbackZone;
  static bool _loaded = false;

  static ClinicNow at(DateTime instant, String timezone) {
    if (!_loaded) {
      tzdata.initializeTimeZones();
      _loaded = true;
    }
    final tz.Location location;
    try {
      location = tz.getLocation(timezone);
    } on tz.LocationNotFoundException {
      return at(instant, fallbackZone);
    }
    final tz.TZDateTime local = tz.TZDateTime.from(instant.toUtc(), location);
    return ClinicNow(
      date: DateTime(local.year, local.month, local.day),
      minutes: local.hour * 60 + local.minute,
    );
  }
}
