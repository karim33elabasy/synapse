import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';

/// Which schedule applies on a date, and what counts as in use (specs/003 T097).
abstract class ScheduleResolver {
  /// The dated schedule covering [date] when there is one, else the regular week.
  static ScheduleEntity? inForce(List<ScheduleEntity> schedules, DateTime date) {
    for (final ScheduleEntity s in schedules) {
      if (s.kind == ScheduleKind.dated && s.covers(date)) {
        return s;
      }
    }
    for (final ScheduleEntity s in schedules) {
      if (s.kind == ScheduleKind.regular) {
        return s;
      }
    }
    return null;
  }

  /// Two dated schedules overlap when their date ranges share a day.
  static bool datedOverlap(ScheduleEntity a, ScheduleEntity b) {
    if (a.kind != ScheduleKind.dated || b.kind != ScheduleKind.dated) {
      return false;
    }
    final DateTime aFrom = ScheduleEntity.dayOf(a.validFrom!);
    final DateTime aTo = ScheduleEntity.dayOf(a.validTo!);
    final DateTime bFrom = ScheduleEntity.dayOf(b.validFrom!);
    final DateTime bTo = ScheduleEntity.dayOf(b.validTo!);
    return !(aTo.isBefore(bFrom) || bTo.isBefore(aFrom));
  }

  /// A schedule is in use once it is in force: the regular week always is; a dated one from its first day.
  /// Changing hours in use needs a reason (specs/003 T100).
  static bool isInUse(ScheduleEntity schedule, DateTime today) {
    if (schedule.kind == ScheduleKind.regular) {
      return true;
    }
    return !ScheduleEntity.dayOf(schedule.validFrom!).isAfter(ScheduleEntity.dayOf(today));
  }
}
