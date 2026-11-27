/// The four places a booking policy can be set. A lower level wins over the one above it.
enum PolicyLevel {
  institution('institution'),
  branch('branch'),
  department('department'),
  doctor('doctor');

  const PolicyLevel(this.wire);
  final String wire;

  static PolicyLevel? fromWire(Object? v) {
    for (final PolicyLevel l in values) {
      if (l.wire == v) {
        return l;
      }
    }
    return null;
  }
}

/// How a doctor takes patients.
enum BookingPolicy {
  fixedTime('fixed_time'),
  mixed('mixed'),
  period('period'),
  bookingOrder('booking_order'),
  walkIn('walk_in');

  const BookingPolicy(this.wire);
  final String wire;

  static BookingPolicy fromWire(Object? v) =>
      values.firstWhere((BookingPolicy p) => p.wire == v, orElse: () => fixedTime);
}

/// The policy keys. Wire names are snake_case and match the server's `_booking_policy_value_ok`.
enum PolicyKey {
  policy('policy'),
  slotMinutes('slot_minutes'),
  periodMax('period_max'),
  allowOver('allow_over'),
  overMax('over_max'),
  lateAfterMin('late_after_min'),
  followUpDays('follow_up_days'),
  queueRule('queue_rule'),
  walkInsBetween('walk_ins_between'),
  workMode('work_mode'),
  waitLimitMin('wait_limit_min'),

  /// Period and numbered bookings tell the patient an estimated time («دورك تقريبًا 7:40»).
  estimateTimes('estimate_times'),

  /// No walk-ins in the last N minutes of the doctor's day (0 = until the end).
  walkInCutoffMin('walk_in_cutoff_min'),

  /// Reception phones the doctor's bookings to confirm them: `none`, `day_before` or `same_day`.
  confirmBookings('confirm_bookings'),

  /// A desk card each working day: reception confirms the doctor arrived.
  attendanceCheck('attendance_check');

  const PolicyKey(this.wire);
  final String wire;

  static PolicyKey? fromWire(Object? v) {
    for (final PolicyKey k in values) {
      if (k.wire == v) {
        return k;
      }
    }
    return null;
  }

  /// `work_mode` is not set per department; `wait_limit_min` only at institution or branch.
  bool allowedAt(PolicyLevel level) {
    switch (this) {
      case PolicyKey.workMode:
        return level != PolicyLevel.department;
      case PolicyKey.waitLimitMin:
        return level == PolicyLevel.institution || level == PolicyLevel.branch;
      default:
        return true;
    }
  }

  /// The built-in value used when no level sets the key.
  Object? get defaultValue {
    switch (this) {
      case PolicyKey.policy:
        return 'fixed_time';
      case PolicyKey.slotMinutes:
        return 30;
      case PolicyKey.periodMax:
        return null;
      case PolicyKey.allowOver:
        return false;
      case PolicyKey.overMax:
        return 3;
      case PolicyKey.lateAfterMin:
        return 15;
      case PolicyKey.followUpDays:
        return 14;
      case PolicyKey.queueRule:
        return 'first_due';
      case PolicyKey.walkInsBetween:
        return true;
      case PolicyKey.workMode:
        return 'reception_all';
      case PolicyKey.waitLimitMin:
        return 30;
      case PolicyKey.estimateTimes:
        return false;
      case PolicyKey.walkInCutoffMin:
        return 0;
      case PolicyKey.confirmBookings:
        return 'day_before';
      case PolicyKey.attendanceCheck:
        return false;
    }
  }

  static bool _intIn(Object? v, int min, int max) => v is int && v >= min && v <= max;

  /// True when [value] (the unwrapped value) is allowed for this key.
  bool validate(Object? value) {
    switch (this) {
      case PolicyKey.policy:
        return value is String && BookingPolicy.values.any((BookingPolicy p) => p.wire == value);
      case PolicyKey.slotMinutes:
        return _intIn(value, 5, 480) && (value! as int) % 5 == 0;
      case PolicyKey.periodMax:
        return value == null || _intIn(value, 1, 500);
      case PolicyKey.allowOver:
      case PolicyKey.walkInsBetween:
      case PolicyKey.estimateTimes:
      case PolicyKey.attendanceCheck:
        return value is bool;
      case PolicyKey.walkInCutoffMin:
        return _intIn(value, 0, 240) && (value! as int) % 5 == 0;
      case PolicyKey.confirmBookings:
        return ConfirmBookings.values.any((ConfirmBookings c) => c.wire == value);
      case PolicyKey.overMax:
        return _intIn(value, 1, 50);
      case PolicyKey.lateAfterMin:
        return _intIn(value, 0, 240);
      case PolicyKey.followUpDays:
        return _intIn(value, 0, 365);
      case PolicyKey.queueRule:
        return value == 'first_due' || value == 'booked_when_due' || value == 'booked_always';
      case PolicyKey.workMode:
        return value == 'reception_all' || value == 'doctor_records';
      case PolicyKey.waitLimitMin:
        return _intIn(value, 5, 180);
    }
  }
}

/// A policy value and the level it came from; `from == null` means the built-in default.
class PolicyValue {
  const PolicyValue(this.v, this.from);
  final Object? v;
  final PolicyLevel? from;
}

/// `{"v": value}` as stored in `booking_policy_settings.value`.
Map<String, dynamic> wrap(Object? v) => <String, dynamic>{'v': v};

/// The value inside `{"v": value}`; null when the shape is wrong.
Object? unwrap(Map<String, dynamic> value) => value['v'];

/// When reception phones a doctor's bookings to confirm them.
enum ConfirmBookings {
  /// Nobody phones: the bookings stay as booked.
  none('none'),

  /// The working day before (the desk lists them from midday).
  dayBefore('day_before'),

  /// The same morning, before the doctor's first period.
  sameDay('same_day');

  const ConfirmBookings(this.wire);
  final String wire;

  static ConfirmBookings fromWire(Object? v) =>
      values.firstWhere((ConfirmBookings c) => c.wire == v, orElse: () => dayBefore);
}

/// How a booking is placed in one period: at a clock time, or as a place (a turn) in the period.
extension BookingPolicyPlacement on BookingPolicy {
  /// Bookings carry a clock time (fixed time, or fixed time with walk-ins between).
  bool get takesTimes => this == BookingPolicy.fixedTime || this == BookingPolicy.mixed;

  /// Bookings take a place in the period (arrival order or a number).
  bool get takesPlaces => this == BookingPolicy.period || this == BookingPolicy.bookingOrder;
}
