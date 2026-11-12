import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';

/// A doctor who works in a branch, with the schedules and periods the week view needs (specs/003 T106).
class DoctorWeekEntry extends Equatable {
  const DoctorWeekEntry({required this.doctor, required this.schedules, required this.periods});

  final DoctorEntity doctor;

  /// All the doctor's non-deleted schedules.
  final List<ScheduleEntity> schedules;

  /// The doctor's non-deleted periods in this branch, across all schedules.
  final List<PeriodEntity> periods;

  @override
  List<Object?> get props => <Object?>[doctor, schedules, periods];
}
