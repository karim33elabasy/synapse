import 'package:synapse/features/doctors/domain/entities/doctor_day_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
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

  /// The periods of one doctor that start on [date] (its in-force schedule that day). Used by the week grid.
  static List<PeriodEntity> periodsOn(
    List<ScheduleEntity> schedules,
    List<PeriodEntity> periods,
    DateTime date,
  ) {
    final ScheduleEntity? s = inForce(schedules, date);
    if (s == null) {
      return <PeriodEntity>[];
    }
    return <PeriodEntity>[
      for (final PeriodEntity p in periods)
        if (p.scheduleId == s.id && p.weekday == date.weekday) p,
    ]..sort((PeriodEntity a, PeriodEntity b) => a.startsMin.compareTo(b.startsMin));
  }

  /// The Today view (specs/003 T105): the periods of [date] for the doctors who work in [branchId], grouped
  /// now / later / finished at [nowMinutes]. A period from the day before that runs past midnight counts
  /// for [date] until it ends.
  static List<DoctorDay> dayView({
    required List<DoctorEntity> doctors,
    required List<ScheduleEntity> schedules,
    required List<PeriodEntity> periods,
    required String branchId,
    required DateTime date,
    required int nowMinutes,
  }) {
    final DateTime yesterday = date.subtract(const Duration(days: 1));
    final List<DoctorDay> out = <DoctorDay>[];
    for (final DoctorEntity doctor in doctors) {
      if (!doctor.isActive || !doctor.worksIn(branchId)) {
        continue;
      }
      final List<ScheduleEntity> mine = <ScheduleEntity>[
        for (final ScheduleEntity s in schedules)
          if (s.doctorId == doctor.id) s,
      ];
      final List<PeriodEntity> myPeriods = <PeriodEntity>[
        for (final PeriodEntity p in periods)
          if (p.doctorId == doctor.id && p.branchId == branchId) p,
      ];
      final ScheduleEntity? todaySchedule = inForce(mine, date);
      final ScheduleEntity? yesterdaySchedule = inForce(mine, yesterday);
      for (final PeriodEntity p in myPeriods) {
        if (todaySchedule != null &&
            p.scheduleId == todaySchedule.id &&
            p.weekday == date.weekday) {
          out.add(_place(doctor, p, p.startsMin, p.startsMin + p.lengthMin, nowMinutes));
        }
        if (yesterdaySchedule != null &&
            p.scheduleId == yesterdaySchedule.id &&
            p.weekday == yesterday.weekday &&
            p.endsNextDay) {
          final int start = p.startsMin - 1440;
          out.add(_place(doctor, p, start, start + p.lengthMin, nowMinutes));
        }
      }
    }
    int rank(DayGroup g) => g.index;
    out.sort((DoctorDay a, DoctorDay b) {
      final int byGroup = rank(a.group).compareTo(rank(b.group));
      if (byGroup != 0) {
        return byGroup;
      }
      return a.group == DayGroup.now
          ? a.endsMin.compareTo(b.endsMin)
          : a.startsMin.compareTo(b.startsMin);
    });
    return out;
  }

  static DoctorDay _place(DoctorEntity doctor, PeriodEntity p, int start, int end, int nowMinutes) {
    final DayGroup group;
    if (end <= nowMinutes) {
      group = DayGroup.finished;
    } else if (start <= nowMinutes) {
      group = DayGroup.now;
    } else {
      group = DayGroup.later;
    }
    return DoctorDay(doctor: doctor, period: p, startsMin: start, endsMin: end, group: group);
  }
}
