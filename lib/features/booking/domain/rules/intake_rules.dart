import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

/// Why a walk-in cannot simply be added now.
enum WalkInRefusal {
  /// The doctor (or the period running now) books by appointment only: book the patient instead.
  bookingsOnly,

  /// The doctor's day is about to end (the walk-in cut-off): only "Add anyway" adds one.
  afterCutoff,

  /// The doctor's last period today has ended: only "Add anyway" adds one.
  dayOver,

  /// The doctor has working hours, but not on today's weekday (a day off): only the owner or a manager adds one,
  /// with a reason that goes to the audit log.
  dayOff,
}

/// The answer for one walk-in: null [refusal] means add it.
class WalkInVerdict {
  const WalkInVerdict({this.refusal, this.lastMin, this.policy});

  final WalkInRefusal? refusal;

  /// The last minute walk-ins are taken today (the cut-off), or the end of the doctor's day.
  final int? lastMin;

  /// The policy in force for this walk-in (the period running now, or the doctor's).
  final BookingPolicy? policy;

  /// The owner or a manager can add it anyway, with a reason (a doctor who is off today).
  bool get needsManager => refusal == WalkInRefusal.dayOff;

  /// "Add anyway" can add it (the doctor agreed); a doctor who books by appointment only is booked instead.
  bool get canOverride => refusal == WalkInRefusal.afterCutoff || refusal == WalkInRefusal.dayOver;

  static const WalkInVerdict ok = WalkInVerdict();
}

/// The doctor's mode decides who can be added and how (review B item 3, "smarter than the receptionist").
/// Pure Dart: the walk-in sheet asks it before the button, and the data layer asks it again inside the write,
/// so no caller (desk shortcut, guided step) adds a walk-in the doctor does not take.
abstract final class IntakeRules {
  /// Whether a doctor with [settings] takes a walk-in under [policy] (the period's own, else the doctor's):
  /// walk-in only, times with walk-ins, a period or a number (seen in arrival order), or timed bookings with
  /// "walk-ins between bookings" on.
  static bool takesWalkIns(BookingSettings settings, [BookingPolicy? policy]) {
    final BookingPolicy p = policy ?? settings.policy;
    return p == BookingPolicy.walkIn ||
        p == BookingPolicy.mixed ||
        p.takesPlaces ||
        settings.walkInsBetween;
  }

  /// The period running at [nowMin] (minutes since the day's midnight), else the next one today; null when
  /// the day is over or there is none.
  static PeriodEntity? periodAt(List<PeriodEntity> periods, int nowMin) {
    PeriodEntity? next;
    for (final PeriodEntity p in periods) {
      final int end = p.startsMin + p.lengthMin;
      if (nowMin >= p.startsMin && nowMin < end) {
        return p;
      }
      if (p.startsMin > nowMin && (next == null || p.startsMin < next.startsMin)) {
        next = p;
      }
    }
    return next;
  }

  /// May a walk-in be added for this doctor now? [periods] are the doctor's periods today at the branch
  /// (after the day's late start or early leave), [nowMin] the clinic minute now. With no periods today the
  /// doctor's policy alone decides when the doctor has no hours at all ([hasAnyHours] false: never blocked by
  /// the clock); a doctor who HAS hours on other days but none today is refused ([WalkInRefusal.dayOff]).
  static WalkInVerdict walkIn({
    required BookingSettings settings,
    required List<PeriodEntity> periods,
    required int nowMin,
    bool hasAnyHours = false,
  }) {
    final PeriodEntity? current = periodAt(periods, nowMin);
    final BookingPolicy policy = current?.policyOr(settings.policy) ?? settings.policy;
    if (!takesWalkIns(settings, policy)) {
      return WalkInVerdict(refusal: WalkInRefusal.bookingsOnly, policy: policy);
    }
    if (periods.isEmpty) {
      return hasAnyHours
          ? WalkInVerdict(refusal: WalkInRefusal.dayOff, policy: policy)
          : WalkInVerdict(policy: policy);
    }
    int end = 0;
    for (final PeriodEntity p in periods) {
      final int e = p.startsMin + p.lengthMin;
      if (e > end) {
        end = e;
      }
    }
    if (nowMin >= end) {
      return WalkInVerdict(refusal: WalkInRefusal.dayOver, lastMin: end, policy: policy);
    }
    final int cutoff = settings.walkInCutoffMin;
    if (cutoff > 0 && nowMin >= end - cutoff) {
      return WalkInVerdict(
        refusal: WalkInRefusal.afterCutoff,
        lastMin: end - cutoff,
        policy: policy,
      );
    }
    return WalkInVerdict(policy: policy);
  }
}
