import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_look.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// The one chip of a doctor's day for the Desk card: the override, with "Late 30 min" added when
/// the doctor comes late. Null when there is nothing to show.
(String, AppTone)? dayStatusLook(DoctorDayStatus? s) {
  final (String, AppTone)? kind = dayKindLook(s);
  final (String, AppTone)? late = dayLateLook(s);
  // Leaving early beside a closed or limited day (specs/011 US4).
  final String? leaves =
      s != null &&
          s.endsMin != null &&
          (s.kind == DayStatusKind.closed || s.kind == DayStatusKind.limited)
      ? DoctorsStrings.dayChipLeaves.tr(args: <String>[clockText(s.endsMin!)])
      : null;
  final List<String> parts = <String>[?kind?.$1, ?late?.$1, ?leaves];
  if (parts.isEmpty) {
    return null;
  }
  return (parts.join(' · '), kind?.$2 ?? late?.$2 ?? AppTone.info);
}

/// "Arrives 7:00 pm" when the doctor starts late that day (specs/011 US4), or "Late 30 min" for a
/// row written before; null otherwise.
(String, AppTone)? dayLateLook(DoctorDayStatus? s) {
  if (s == null || s.isAbsent) {
    return null;
  }
  if (s.startMin != null) {
    return (
      DoctorsStrings.dayChipArrives.tr(args: <String>[clockText(s.startMin!)]),
      AppTone.warning,
    );
  }
  if (!s.isLate) {
    return null;
  }
  return (DoctorsStrings.dayChipLate.tr(args: <String>['${s.lateMin}']), AppTone.warning);
}

/// The chip of a doctor's override for today: "Bookings closed", "Max 20", "Leaves 3:00 pm",
/// "Away · Sick" (specs/011). Null when there is none.
(String, AppTone)? dayKindLook(DoctorDayStatus? s) {
  if (s == null) {
    return null;
  }
  return switch (s.kind) {
    DayStatusKind.available => null,
    DayStatusKind.absent => (
      awayLabel(s.reason, fromMin: s.fromMin, toMin: s.toMin),
      AppTone.danger,
    ),
    DayStatusKind.closed => (DoctorsStrings.dayStateClosed.tr(), AppTone.warning),
    DayStatusKind.limited => (
      DoctorsStrings.dayChipMax.tr(args: <String>['${s.maxBookings ?? ''}']),
      AppTone.info,
    ),
    DayStatusKind.leavesAt => (
      DoctorsStrings.dayChipLeaves.tr(
        args: <String>[s.leavesAtMin == null ? '' : clockText(s.leavesAtMin!)],
      ),
      AppTone.info,
    ),
  };
}

/// Where the doctor stands today, as a chip.
(String, AppTone) todayStateLook(TodayDoctorState s) => switch (s) {
  TodayDoctorState.workingNow => (DoctorsStrings.dayStateWorkingNow.tr(), AppTone.success),
  TodayDoctorState.notStarted => (DoctorsStrings.dayStateNotStarted.tr(), AppTone.neutral),
  TodayDoctorState.left => (DoctorsStrings.dayStateLeft.tr(), AppTone.neutral),
  TodayDoctorState.unavailable => (DoctorsStrings.dayStateUnavailable.tr(), AppTone.danger),
  TodayDoctorState.bookingsClosed => (DoctorsStrings.dayStateClosed.tr(), AppTone.warning),
};
