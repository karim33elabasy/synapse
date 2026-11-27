import 'package:synapse/core/region/when_closed.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

/// Why a new booking or walk-in is refused for a doctor's day.
enum DayRefusal {
  closed,
  full,
  leaves,

  /// The doctor is absent at that time (specs/011 US1): "Dr X is away on …".
  away,

  /// Before a late doctor's new start (specs/011).
  startsLate,
}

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
    final List<PeriodEntity> base = switch (s.kind) {
      DayStatusKind.available || DayStatusKind.leavesAt => periods,
      DayStatusKind.closed => const <PeriodEntity>[],
      // Part of a day: only the periods that overlap the window are hidden.
      DayStatusKind.absent =>
        s.hasWindow
            ? <PeriodEntity>[
                for (final PeriodEntity p in periods)
                  if (!s.absentDuring(p.startsMin, _endOf(p))) p,
              ]
            : const <PeriodEntity>[],
      DayStatusKind.limited =>
        s.maxBookings != null && liveCount >= s.maxBookings! ? const <PeriodEntity>[] : periods,
    };
    return _bound(base, s.startMin, s.dayEndMin);
  }

  static int _endOf(PeriodEntity p) => p.endsNextDay ? 24 * 60 : p.endsMin;

  /// The periods cut to a late start and an early end.
  static List<PeriodEntity> _bound(List<PeriodEntity> periods, int? start, int? end) {
    if (start == null && end == null) {
      return periods;
    }
    return <PeriodEntity>[
      for (final PeriodEntity p in periods)
        if ((end == null || p.startsMin < end) && (start == null || _endOf(p) > start))
          _cut(
            p,
            start != null && p.startsMin < start ? start : p.startsMin,
            end != null && (p.endsNextDay || p.endsMin > end) ? end : null,
          ),
    ];
  }

  /// Whether the doctor takes the next patient in today ("Next in", "Send in", "Call next"): never
  /// when absent, nor when the bookings are closed and the clinic's [rule] is to stop completely.
  /// A part-of-a-day absence only stops the doctor inside its window ([nowMin], clinic minutes;
  /// null counts as inside).
  static bool canTakeNext(DoctorDayStatus? s, WhenClosed rule, {int? nowMin}) {
    if (s == null) {
      return true;
    }
    return switch (s.kind) {
      DayStatusKind.absent => !s.absentAt(nowMin),
      DayStatusKind.closed => rule != WhenClosed.stop,
      _ => true,
    };
  }

  /// Whether a booked patient may still be marked "Arrived" for the doctor today. A doctor absent
  /// at [nowMin] (clinic minutes; null counts as inside a window) takes no arrival whatever the
  /// rule (specs/011 US5, `_arrivals_stopped`). Closed bookings stop arrivals unless the clinic's
  /// [rule] keeps seeing the patients already booked. (A new walk-in on a closed day is refused by
  /// [refuseNew] whatever the rule.)
  static bool canAddArrival(DoctorDayStatus? s, WhenClosed rule, {int? nowMin}) {
    if (s != null && s.absentAt(nowMin)) {
      return false;
    }
    return s?.kind != DayStatusKind.closed || rule == WhenClosed.keepBooked;
  }

  /// The bookings are closed and the clinic's [rule] stops the doctor completely: the screens say
  /// "Bookings closed — not taking patients" (an absent doctor has its own words).
  static bool closedAndStopped(DoctorDayStatus? s, WhenClosed rule) =>
      s?.kind == DayStatusKind.closed && rule == WhenClosed.stop;

  /// [p] starting at [startsMin] and, when [endsMin] is set, ending then (the same day).
  static PeriodEntity _cut(PeriodEntity p, int startsMin, int? endsMin) => PeriodEntity(
    id: p.id,
    scheduleId: p.scheduleId,
    doctorId: p.doctorId,
    branchId: p.branchId,
    weekday: p.weekday,
    startsMin: startsMin,
    endsMin: endsMin ?? p.endsMin,
    room: p.room,
    label: p.label,
    policy: p.policy,
    branchName: p.branchName,
  );

  /// Null when a new booking (or walk-in) may be added; else why not. [startsMin]/[endsMin] are
  /// the booked clock time (null for a period or walk-in); [periodStartsMin]/[periodEndsMin] the
  /// booked period; [nowMin] is the clinic minute now, used for a walk-in. An urgent patient passes
  /// unless the doctor is absent at that time. Mirrors `_appointment_doctor_day_guard`.
  static DayRefusal? refuseNew(
    DoctorDayStatus? s, {
    required int liveCount,
    int? startsMin,
    int? endsMin,
    int? nowMin,
    int? periodStartsMin,
    int? periodEndsMin,
    bool urgent = false,
  }) {
    if (s == null) {
      return null;
    }
    // The minutes the booking takes: its clock time, else its period, else now (a walk-in).
    final int? from = startsMin ?? periodStartsMin ?? nowMin;
    final int? to = startsMin != null
        ? (endsMin ?? startsMin + 1)
        : (periodStartsMin != null
              ? (periodEndsMin ?? 24 * 60)
              : (nowMin == null ? null : nowMin + 1));
    if (s.kind == DayStatusKind.absent) {
      if (!s.hasWindow || from == null || s.absentDuring(from, to ?? from + 1)) {
        return DayRefusal.away;
      }
    }
    if (urgent) {
      return null;
    }
    switch (s.kind) {
      case DayStatusKind.closed:
        return DayRefusal.closed;
      case DayStatusKind.limited:
        final int? max = s.maxBookings;
        if (max != null && liveCount >= max) {
          return DayRefusal.full;
        }
      case DayStatusKind.available:
      case DayStatusKind.absent:
      case DayStatusKind.leavesAt:
        break;
    }
    final int? leaves = s.dayEndMin;
    if (leaves != null && from != null) {
      if (startsMin != null ? (to ?? startsMin) > leaves : from >= leaves) {
        return DayRefusal.leaves;
      }
    }
    final int? start = s.startMin;
    if (start != null && startsMin != null && startsMin < start) {
      return DayRefusal.startsLate;
    }
    return null;
  }
}
