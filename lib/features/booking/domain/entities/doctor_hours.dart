import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/rules/schedule_resolver.dart';

/// A doctor's schedules and periods, enough to know the hours of any day.
class DoctorHours {
  const DoctorHours({required this.schedules, required this.periods});

  final List<ScheduleEntity> schedules;
  final List<PeriodEntity> periods;

  /// The periods that start on [day], at [branchId] when given.
  List<PeriodEntity> on(DateTime day, {String? branchId}) => <PeriodEntity>[
    for (final PeriodEntity p in ScheduleResolver.periodsOn(schedules, periods, day))
      if (branchId == null || p.branchId == branchId) p,
  ];
}
