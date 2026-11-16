import 'package:synapse/core/utils/clinic_time.dart';

/// The clinic day of an instant, as a date-only UTC value: the wall-clock date in the clinic's
/// zone, moved back one day before [dayChangeHour] (the twin of `public._clinic_date`).
abstract class ClinicDay {
  static DateTime of(DateTime instant, String timezone, int dayChangeHour) {
    final ClinicNow now = ClinicTime.at(instant, timezone);
    final DateTime d = DateTime.utc(now.date.year, now.date.month, now.date.day);
    return now.minutes < dayChangeHour * 60 ? d.subtract(const Duration(days: 1)) : d;
  }
}
