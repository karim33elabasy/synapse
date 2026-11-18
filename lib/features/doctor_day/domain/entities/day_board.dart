import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

/// One doctor's patients today at a branch: the Doctors tab's Today view (specs/011).
class DoctorDayLoad extends Equatable {
  const DoctorDayLoad({this.booked = 0, this.waiting = 0, this.inRoomName});

  /// Today's patients that are not cancelled (bookings and walk-ins).
  final int booked;

  /// Patients in the queue now (waiting or called).
  final int waiting;

  /// The patient in the room now, if any.
  final String? inRoomName;

  @override
  List<Object?> get props => <Object?>[booked, waiting, inRoomName];
}

/// The branch's day: each doctor's load and override, by doctor id.
class DayBoard extends Equatable {
  const DayBoard({
    this.loads = const <String, DoctorDayLoad>{},
    this.statuses = const <String, DoctorDayStatus>{},
  });

  final Map<String, DoctorDayLoad> loads;
  final Map<String, DoctorDayStatus> statuses;

  DoctorDayLoad loadOf(String doctorId) => loads[doctorId] ?? const DoctorDayLoad();

  /// The override in force (or the lateness); null when none or "Back today".
  DoctorDayStatus? statusOf(String doctorId) {
    final DoctorDayStatus? s = statuses[doctorId];
    return s == null || !s.hasNews ? null : s;
  }

  @override
  List<Object?> get props => <Object?>[loads, statuses];
}

/// Where a doctor stands today, in reception's words.
enum TodayDoctorState { workingNow, notStarted, left, unavailable, bookingsClosed }

abstract class TodayDoctorRule {
  /// The state from the doctor's periods ([group], the best of them), the override and the load.
  static TodayDoctorState of({
    required DayGroup group,
    required DoctorDayStatus? status,
    required DoctorDayLoad load,
    required int nowMin,
  }) {
    if (status != null) {
      switch (status.kind) {
        case DayStatusKind.absent:
          return TodayDoctorState.unavailable;
        case DayStatusKind.closed:
          return group == DayGroup.finished
              ? TodayDoctorState.left
              : TodayDoctorState.bookingsClosed;
        case DayStatusKind.limited:
          final int? max = status.maxBookings;
          if (max != null && load.booked >= max && group != DayGroup.finished) {
            return TodayDoctorState.bookingsClosed;
          }
        case DayStatusKind.leavesAt:
          final int? leaves = status.leavesAtMin;
          if (leaves != null && nowMin >= leaves) {
            return TodayDoctorState.left;
          }
        case DayStatusKind.available:
          break;
      }
    }
    return switch (group) {
      DayGroup.now => TodayDoctorState.workingNow,
      DayGroup.later => TodayDoctorState.notStarted,
      DayGroup.finished => TodayDoctorState.left,
    };
  }
}
