import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

/// A period that collides with another period of the same schedule. [other] is the one it hits.
class PeriodOverlapFailure extends Failure {
  const PeriodOverlapFailure(this.other)
    : super(errorMessage: 'period_overlap', messageKey: DoctorsStrings.validationPeriodOverlap);

  final PeriodEntity other;
}

/// Period rules (specs/003 T096): 5-minute steps, 15 minutes to 16 hours, and overlap on a 7-day week
/// where a period that runs past midnight spills into the next day (Sunday wraps to Monday).
abstract class PeriodRules {
  static const int minLengthMin = 15;
  static const int maxLengthMin = 16 * 60;
  static const int weekMin = 7 * TimeInput.minutesPerDay;

  /// Null when the period is valid.
  static Failure? validate(PeriodEntity p) {
    if (p.weekday < 1 || p.weekday > 7 || p.startsMin % 5 != 0 || p.endsMin % 5 != 0) {
      return const ValidationFailure(
        field: 'period',
        messageKey: DoctorsStrings.validationPeriodStep,
      );
    }
    if (p.lengthMin < minLengthMin || p.lengthMin > maxLengthMin) {
      return const ValidationFailure(
        field: 'period',
        messageKey: DoctorsStrings.validationPeriodLength,
      );
    }
    return null;
  }

  static int _start(PeriodEntity p) => (p.weekday - 1) * TimeInput.minutesPerDay + p.startsMin;

  /// True when the two periods share a minute of the week (adjacent periods do not overlap).
  static bool overlaps(PeriodEntity a, PeriodEntity b) {
    final int aStart = _start(a);
    final int aEnd = aStart + a.lengthMin;
    final int bStart = _start(b);
    final int bEnd = bStart + b.lengthMin;
    for (final int shift in <int>[-weekMin, 0, weekMin]) {
      if (aStart < bEnd + shift && bStart + shift < aEnd) {
        return true;
      }
    }
    return false;
  }
}
