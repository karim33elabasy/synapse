import 'package:equatable/equatable.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/utils/time_input.dart';

enum PartOfDay { morning, afternoon, evening }

/// One block of hours on one weekday at one branch. Minutes since midnight; [weekday] is ISO (1 Monday).
/// An empty [id] means a new period (the data source gives it an id).
class PeriodEntity extends Equatable {
  const PeriodEntity({
    required this.id,
    required this.scheduleId,
    required this.doctorId,
    required this.branchId,
    required this.weekday,
    required this.startsMin,
    required this.endsMin,
    this.room,
    this.label,
    this.policy,
    this.branchName,
  });

  final String id;
  final String scheduleId;
  final String doctorId;
  final String branchId;
  final int weekday;
  final int startsMin;
  final int endsMin;
  final String? room;
  final String? label;

  /// How this period books, when it differs from the doctor ("morning by appointment, evening first come");
  /// null follows the doctor's policy.
  final BookingPolicy? policy;
  final String? branchName;

  /// The policy in force in this period, given the doctor's.
  BookingPolicy policyOr(BookingPolicy doctor) => policy ?? doctor;

  /// Ends at or before it starts: the period runs past midnight into the next day.
  bool get endsNextDay => endsMin <= startsMin;

  int get lengthMin =>
      endsNextDay ? endsMin + TimeInput.minutesPerDay - startsMin : endsMin - startsMin;

  /// Morning before 12:00, afternoon before 17:00, evening after.
  PartOfDay get partOfDay {
    if (startsMin < 12 * 60) {
      return PartOfDay.morning;
    }
    if (startsMin < 17 * 60) {
      return PartOfDay.afternoon;
    }
    return PartOfDay.evening;
  }

  PeriodEntity copyWith({int? weekday, String? id, BookingPolicy? Function()? policy}) =>
      PeriodEntity(
        id: id ?? this.id,
        scheduleId: scheduleId,
        doctorId: doctorId,
        branchId: branchId,
        weekday: weekday ?? this.weekday,
        startsMin: startsMin,
        endsMin: endsMin,
        room: room,
        label: label,
        policy: policy != null ? policy() : this.policy,
        branchName: branchName,
      );

  @override
  List<Object?> get props => <Object?>[
    id,
    scheduleId,
    doctorId,
    branchId,
    weekday,
    startsMin,
    endsMin,
    room,
    label,
    policy,
  ];
}
