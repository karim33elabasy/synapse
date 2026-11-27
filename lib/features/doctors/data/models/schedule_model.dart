import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/doctors_cols.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';

/// Schedule rows: dates are stored as `YYYY-MM-DD` text.
abstract class ScheduleModel {
  static ScheduleEntity fromRow(DbRow r) => ScheduleEntity(
    id: r['id']! as String,
    doctorId: r['doctor_id']! as String,
    kind: ScheduleKind.fromValue(r['kind'] as String?),
    validFrom: parseDate(r['valid_from'] as String?),
    validTo: parseDate(r['valid_to'] as String?),
    label: r['label'] as String?,
  );

  static DateTime? parseDate(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final DateTime? d = DateTime.tryParse(raw);
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }

  static String formatDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// Period rows: times are stored as `HH:MM` text (specs/003 data-model), read here as minutes.
abstract class PeriodModel {
  static PeriodEntity fromRow(DbRow r) => PeriodEntity(
    id: r['id']! as String,
    scheduleId: r['schedule_id']! as String,
    doctorId: r['doctor_id']! as String,
    branchId: r['branch_id']! as String,
    weekday: (r['weekday'] as int?) ?? 1,
    startsMin: parseClock(r['starts'] as String? ?? '00:00'),
    endsMin: parseClock(r['ends'] as String? ?? '00:00'),
    room: r['room'] as String?,
    label: r['label'] as String?,
    policy: BookingPolicy.values
        .where((BookingPolicy b) => b.wire == r[DoctorPeriodsCols.policy])
        .firstOrNull,
    branchName: r['branch_name'] as String?,
  );

  static int parseClock(String text) {
    final List<String> parts = text.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  static String formatClock(int minutes) {
    final int m = minutes % (24 * 60);
    return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
  }
}
