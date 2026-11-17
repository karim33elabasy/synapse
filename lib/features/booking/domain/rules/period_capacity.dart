import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/rules/booking_numbers.dart';

/// How full one period is.
class PeriodLoad {
  const PeriodLoad({required this.active, required this.extras, required this.max});

  /// Bookings that take a place (not cancelled, no-show or deleted), extras included.
  final int active;

  /// How many of the active bookings are extras (over the limit).
  final int extras;

  /// The period limit, or null for no limit.
  final int? max;
}

enum BookDecision {
  ok('ok'),
  fullCanOverbook('full_can_overbook'),
  fullNeedsApproval('full_needs_approval'),
  fullOverbookOff('full_overbook_off'),
  overMaxReached('over_max_reached');

  const BookDecision(this.wire);
  final String wire;
}

PeriodLoad load(Iterable<ApptLite> appts, String periodId, int? periodMax) {
  int active = 0;
  int extras = 0;
  for (final ApptLite a in appts) {
    if (a.periodId != periodId || !a.isActive) {
      continue;
    }
    active++;
    if (a.isExtra) {
      extras++;
    }
  }
  return PeriodLoad(active: active, extras: extras, max: periodMax);
}

BookDecision decide(PeriodLoad l, BookingSettings s, {required bool hasOverbook}) {
  final int? max = l.max;
  if (max == null || l.active < max) {
    return BookDecision.ok;
  }
  if (!s.allowOver) {
    return BookDecision.fullOverbookOff;
  }
  if (l.extras >= s.overMax) {
    return BookDecision.overMaxReached;
  }
  return hasOverbook ? BookDecision.fullCanOverbook : BookDecision.fullNeedsApproval;
}
