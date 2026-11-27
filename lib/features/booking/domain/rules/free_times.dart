import 'package:equatable/equatable.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

/// A bookable time. Minutes since the booked day's midnight; a period that runs past midnight gives
/// times of 1440 and more, still on its start day (specs/004 research R2).
class FreeTime extends Equatable {
  const FreeTime({
    required this.startsMin,
    required this.endsMin,
    required this.part,
    this.overLimit = false,
  });

  final int startsMin;
  final int endsMin;
  final PartOfDay part;

  /// Past the owner's maximum for the period; offered only when going over is allowed.
  final bool overLimit;

  @override
  List<Object?> get props => <Object?>[startsMin, endsMin, part, overLimit];
}

abstract class FreeTimes {
  /// The free times of one doctor on one day.
  ///
  /// [periods] are the doctor's periods that start on that day at the branch (see
  /// `ScheduleResolver.periodsOn`); [booked] the doctor's appointments that day. Times start on the doctor's
  /// slot grid ([step], else `settings.slotMinutes`) from each period's start; a visit lasts [minutes] (the
  /// service's slots × the grid) and is offered only when it fits in the period and overlaps no live
  /// appointment. Periods that book by place or take walk-ins only (their own policy, else the doctor's)
  /// offer no times; two periods that overlap offer each time once. [notBeforeMin] drops times already past
  /// (today).
  static List<FreeTime> of({
    required List<PeriodEntity> periods,
    required List<AppointmentEntity> booked,
    required int minutes,
    required BookingSettings settings,
    int? notBeforeMin,
    int? step,
  }) {
    final int grid = (step ?? settings.slotMinutes) > 0 ? (step ?? settings.slotMinutes) : 30;
    final int length = minutes > 0 ? minutes : grid;
    final List<FreeTime> out = <FreeTime>[];
    final Set<int> offered = <int>{};
    for (final PeriodEntity p in periods) {
      if (!p.policyOr(settings.policy).takesTimes) {
        continue;
      }
      final int start = p.startsMin;
      final int end = start + p.lengthMin;
      final List<(int, int)> taken = <(int, int)>[
        for (final AppointmentEntity a in booked)
          if (a.status.isLive && a.startsMin != null && a.endsMin != null)
            _unwrap(a.startsMin!, a.endsMin!, p),
      ];
      final int used = taken.where(((int, int) t) => t.$1 >= start && t.$1 < end).length;
      for (int t = start; t + length <= end; t += grid) {
        if (notBeforeMin != null && t < notBeforeMin) {
          continue;
        }
        if (!offered.add(t % TimeInput.minutesPerDay)) {
          continue;
        }
        final int tEnd = t + length;
        if (taken.any(((int, int) b) => b.$1 < tEnd && t < b.$2)) {
          continue;
        }
        final int? max = settings.maxPerPeriod;
        final bool over = max != null && used >= max;
        if (over && !settings.allowOver) {
          continue;
        }
        out.add(FreeTime(startsMin: t, endsMin: tEnd, part: p.partOfDay, overLimit: over));
      }
    }
    out.sort((FreeTime a, FreeTime b) => a.startsMin.compareTo(b.startsMin));
    return out;
  }

  /// An appointment's minutes on the scale of [p]: for an overnight period, a time before its start
  /// belongs to the hours after midnight.
  static (int, int) _unwrap(int s, int e, PeriodEntity p) {
    int start = s;
    int end = e <= s ? e + TimeInput.minutesPerDay : e;
    if (p.endsNextDay && s < p.startsMin) {
      start += TimeInput.minutesPerDay;
      end += TimeInput.minutesPerDay;
    }
    return (start, end);
  }

  /// The period of [periods] that holds the whole time [from, to), or null (outside the hours).
  static PeriodEntity? periodFor(List<PeriodEntity> periods, int from, int to) {
    for (final PeriodEntity p in periods) {
      final int start = p.startsMin;
      final int end = start + p.lengthMin;
      if (from >= start && to <= end) {
        return p;
      }
    }
    return null;
  }

  /// True when [from, to) on the scale of [p] overlaps a live appointment other than [exceptId].
  static bool isTaken(
    PeriodEntity p,
    List<AppointmentEntity> booked,
    int from,
    int to, {
    String? exceptId,
  }) {
    for (final AppointmentEntity a in booked) {
      if (a.id == exceptId || !a.status.isLive || a.startsMin == null || a.endsMin == null) {
        continue;
      }
      final (int s, int e) = _unwrap(a.startsMin!, a.endsMin!, p);
      if (s < to && from < e) {
        return true;
      }
    }
    return false;
  }

  /// Live fixed-time appointments that start inside [p].
  static int countIn(PeriodEntity p, List<AppointmentEntity> booked) {
    final int start = p.startsMin;
    final int end = start + p.lengthMin;
    return booked.where((AppointmentEntity a) {
      if (!a.status.isLive || a.startsMin == null || a.endsMin == null) {
        return false;
      }
      final (int s, _) = _unwrap(a.startsMin!, a.endsMin!, p);
      return s >= start && s < end;
    }).length;
  }
}
