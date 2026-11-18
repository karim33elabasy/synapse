import 'package:synapse/core/region/when_closed.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

/// Why a new booking or walk-in is refused for a doctor's day.
enum DayRefusal { closed, full, leaves }

/// The doctor's day override applied to booking (specs/011, first slice). Mirrors the server
/// trigger `_appointment_doctor_day_guard` so the screens never offer what the server refuses.
abstract class DayStatusRules {
  /// The periods still open to NEW bookings: none when the day is closed, absent or full, and cut
  /// at the leaving time. [liveCount] is the day's patients (bookings and walk-ins, not cancelled).
  static List<PeriodEntity> openPeriods(
    List<PeriodEntity> periods,
    DoctorDayStatus? s, {
    int liveCount = 0,
  }) {
    if (s == null) {
      return periods;
    }
    switch (s.kind) {
      case DayStatusKind.available:
        return periods;
      case DayStatusKind.closed:
      case DayStatusKind.absent:
        return const <PeriodEntity>[];
      case DayStatusKind.limited:
        final int? max = s.maxBookings;
        return max != null && liveCount >= max ? const <PeriodEntity>[] : periods;
      case DayStatusKind.leavesAt:
        final int? leaves = s.leavesAtMin;
        if (leaves == null) {
          return periods;
        }
        return <PeriodEntity>[
          for (final PeriodEntity p in periods)
            if (p.startsMin < leaves) (p.endsNextDay || p.endsMin > leaves) ? _endAt(p, leaves) : p,
        ];
    }
  }

  /// Whether the doctor takes the next patient in today ("Next in", "Send in", "Call next"): never
  /// when absent, nor when the bookings are closed and the clinic's [rule] is to stop completely.
  static bool canTakeNext(DoctorDayStatus? s, WhenClosed rule) {
    if (s == null) {
      return true;
    }
    return switch (s.kind) {
      DayStatusKind.absent => false,
      DayStatusKind.closed => rule != WhenClosed.stop,
      _ => true,
    };
  }

  /// Whether a booked patient may still be marked "Arrived" for the doctor today. Closed bookings
  /// stop arrivals unless the clinic's [rule] keeps seeing the patients already booked. (A new
  /// walk-in on a closed day is refused by [refuseNew] whatever the rule.)
  static bool canAddArrival(DoctorDayStatus? s, WhenClosed rule) =>
      s?.kind != DayStatusKind.closed || rule == WhenClosed.keepBooked;

  /// The bookings are closed and the clinic's [rule] stops the doctor completely: the screens say
  /// "Bookings closed — not taking patients" (an absent doctor has its own words).
  static bool closedAndStopped(DoctorDayStatus? s, WhenClosed rule) =>
      s?.kind == DayStatusKind.closed && rule == WhenClosed.stop;

  static PeriodEntity _endAt(PeriodEntity p, int endsMin) => PeriodEntity(
    id: p.id,
    scheduleId: p.scheduleId,
    doctorId: p.doctorId,
    branchId: p.branchId,
    weekday: p.weekday,
    startsMin: p.startsMin,
    endsMin: endsMin,
    room: p.room,
    label: p.label,
    branchName: p.branchName,
  );

  /// Null when a new booking (or walk-in) may be added; else why not. [startsMin]/[endsMin] are
  /// the booked clock time (null for a period or walk-in); [nowMin] is the clinic minute now, used
  /// for a walk-in after the leaving time. An urgent patient passes unless the doctor is absent.
  static DayRefusal? refuseNew(
    DoctorDayStatus? s, {
    required int liveCount,
    int? startsMin,
    int? endsMin,
    int? nowMin,
    bool urgent = false,
  }) {
    if (s == null || s.kind == DayStatusKind.available) {
      return null;
    }
    if (s.kind == DayStatusKind.absent) {
      return DayRefusal.closed;
    }
    if (urgent) {
      return null;
    }
    switch (s.kind) {
      case DayStatusKind.closed:
        return DayRefusal.closed;
      case DayStatusKind.limited:
        final int? max = s.maxBookings;
        return max != null && liveCount >= max ? DayRefusal.full : null;
      case DayStatusKind.leavesAt:
        final int? leaves = s.leavesAtMin;
        if (leaves == null) {
          return null;
        }
        if (startsMin != null && (startsMin >= leaves || (endsMin ?? startsMin) > leaves)) {
          return DayRefusal.leaves;
        }
        if (startsMin == null && nowMin != null && nowMin >= leaves) {
          return DayRefusal.leaves;
        }
        return null;
      case DayStatusKind.available:
      case DayStatusKind.absent:
        return null;
    }
  }
}
