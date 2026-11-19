import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/rules/day_status_rules.dart';
import 'package:synapse/features/doctors/domain/rules/schedule_resolver.dart';

/// A doctor's schedules and periods, enough to know the hours of any day, and the day overrides
/// reception set (closed, a maximum, leaves at, not available: specs/011).
class DoctorHours {
  const DoctorHours({
    required this.schedules,
    required this.periods,
    this.dayStatuses = const <DoctorDayStatus>[],
  });

  final List<ScheduleEntity> schedules;
  final List<PeriodEntity> periods;
  final List<DoctorDayStatus> dayStatuses;

  /// The periods that start on [day], at [branchId] when given (the schedule, no override).
  List<PeriodEntity> on(DateTime day, {String? branchId}) => <PeriodEntity>[
    for (final PeriodEntity p in ScheduleResolver.periodsOn(schedules, periods, day))
      if (branchId == null || p.branchId == branchId) p,
  ];

  /// The override for [day] at [branchId]; null when none (or "Back today").
  DoctorDayStatus? statusOn(DateTime day, {String? branchId}) {
    final String key =
        '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    for (final DoctorDayStatus s in dayStatuses) {
      if (s.date == key && (branchId == null || s.branchId == branchId) && !s.isAvailable) {
        return s;
      }
    }
    return null;
  }

  /// The periods of [day] still open to new bookings: [on] with the day's override applied.
  /// [liveCount] is the day's patients so far (for a maximum).
  List<PeriodEntity> openOn(DateTime day, {String? branchId, int liveCount = 0}) =>
      DayStatusRules.openPeriods(
        on(day, branchId: branchId),
        statusOn(day, branchId: branchId),
        liveCount: liveCount,
      );

  /// The first day after [after], within [days] days, when the doctor works at [branchId] and is
  /// not away or closed for the whole day ("Next working day", specs/011 US1). Mirrors the
  /// server's `_next_working_date`.
  DateTime? nextWorkingDay(DateTime after, {required String branchId, int days = 60}) {
    for (int i = 1; i <= days; i++) {
      final DateTime d = DateTime(after.year, after.month, after.day + i);
      if (on(d, branchId: branchId).isEmpty) {
        continue;
      }
      final DoctorDayStatus? s = statusOn(d, branchId: branchId);
      final bool wholeDayOff =
          s != null && (s.kind == DayStatusKind.closed || (s.isAbsent && !s.hasWindow));
      if (!wholeDayOff) {
        return d;
      }
    }
    return null;
  }
}
