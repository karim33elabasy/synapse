import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

/// Where a period stands at the moment of the Today view (specs/003 T105).
enum DayGroup { now, later, finished }

/// One doctor's period on the chosen day. [startsMin] and [endsMin] are minutes of that day; a period
/// that started the day before has a negative start, and one that runs past midnight an end past 1440.
class DoctorDay extends Equatable {
  const DoctorDay({
    required this.doctor,
    required this.period,
    required this.startsMin,
    required this.endsMin,
    required this.group,
  });

  final DoctorEntity doctor;
  final PeriodEntity period;
  final int startsMin;
  final int endsMin;
  final DayGroup group;

  @override
  List<Object?> get props => <Object?>[doctor, period, startsMin, endsMin, group];
}
