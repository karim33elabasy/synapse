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
  attendanceCheck('attendance_check'),

  // Online booking (specs/024 US8, FR-029): same levels and resolver; changed with `booking.online_settings`.

  /// `off`, `request` or `instant`.
  onlineMode('online_mode'),

  /// What the patient picks: `day`, `day_period`, `exact_time` or `queue_number`.
  onlinePick('online_pick'),

  /// Online places per slot or period; null = no count of its own (the share decides).
  onlineCap('online_cap'),

  /// Share of capacity open online (0–100); the rest stays for phone and desk.
  onlineSharePct('online_share_pct'),

  /// `instant`, `reception` or `wa_code` (WhatsApp code: off until the clinic turns it on).
  onlineConfirm('online_confirm'),
  onlineAheadDays('online_ahead_days'),
  onlineMinNoticeMin('online_min_notice_min'),

  /// Who may book online: `all`, `new` or `existing`; the others are turned into requests.
  onlineWho('online_who'),
  onlineShowPrices('online_show_prices'),

  /// A request holds a place (an appointment in the `requested` state) until reception answers.
  onlineRequestHold('online_request_hold'),

  /// How a hold counts: `capacity`, `online_share` or `outside`.
  onlineHoldCounts('online_hold_counts'),

  /// Most held places per doctor, per period (or per day); null = no extra limit.
  onlineHoldMax('online_hold_max'),
  onlineHoldExpireMin('online_hold_expire_min'),

  /// No-shows in 90 days after which a phone gets request only (0 = off).
  onlineNoShowLimit('online_no_show_limit'),

  // The urgent visit today from the website (specs/024 US10): off by default.

  /// Offer «كشف مستعجل النهارده» on the website.
  onlineUrgent('online_urgent'),

  /// The catalog service (its id) whose price is the urgent fee; null = not offered.
  onlineUrgentItem('online_urgent_item'),

  /// Most website urgent visits per doctor per day.
  onlineUrgentCap('online_urgent_cap'),

  /// `{from: "HH:MM", to: "HH:MM"}` the urgent visit is offered; null = the doctor's periods today.
  onlineUrgentHours('online_urgent_hours');

  const PolicyKey(this.wire);
  final String wire;

  /// An online-booking key (Settings › Booking › Online booking; needs `booking.online_settings`).
  bool get isOnline => wire.startsWith('online_');

  /// The online keys, in the order the screen lists them.
  static List<PolicyKey> get online => values.where((PolicyKey k) => k.isOnline).toList();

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
      case PolicyKey.onlineMode:
        return 'request';
      case PolicyKey.onlinePick:
        return 'day';
      case PolicyKey.onlineCap:
        return null;
      case PolicyKey.onlineSharePct:
        return 50;
      case PolicyKey.onlineConfirm:
        return 'reception';
      case PolicyKey.onlineAheadDays:
        return 14;
      case PolicyKey.onlineMinNoticeMin:
        return 120;
      case PolicyKey.onlineWho:
        return 'all';
      case PolicyKey.onlineShowPrices:
        return false;
      case PolicyKey.onlineRequestHold:
        return true;
      case PolicyKey.onlineHoldCounts:
        return 'capacity';
      case PolicyKey.onlineHoldMax:
        return null;
      case PolicyKey.onlineHoldExpireMin:
        return 1440;
      case PolicyKey.onlineNoShowLimit:
        return 2;
      case PolicyKey.onlineUrgent:
        return false;
      case PolicyKey.onlineUrgentItem:
        return null;
      case PolicyKey.onlineUrgentCap:
        return 3;
      case PolicyKey.onlineUrgentHours:
        return null;
    }
  }

  /// The allowed words of an online key that takes one of a few words; empty for the others.
  List<String> get choices => switch (this) {
    PolicyKey.onlineMode => const <String>['off', 'request', 'instant'],
    PolicyKey.onlinePick => const <String>['day', 'day_period', 'exact_time', 'queue_number'],
    PolicyKey.onlineConfirm => const <String>['reception', 'instant', 'wa_code'],
    PolicyKey.onlineWho => const <String>['all', 'new', 'existing'],
    PolicyKey.onlineHoldCounts => const <String>['capacity', 'online_share', 'outside'],
    _ => const <String>[],
  };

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
      case PolicyKey.onlineMode:
      case PolicyKey.onlinePick:
      case PolicyKey.onlineConfirm:
      case PolicyKey.onlineWho:
      case PolicyKey.onlineHoldCounts:
        return choices.contains(value);
      case PolicyKey.onlineCap:
      case PolicyKey.onlineHoldMax:
        return value == null || _intIn(value, 1, 500);
      case PolicyKey.onlineSharePct:
        return _intIn(value, 0, 100);
      case PolicyKey.onlineAheadDays:
        return _intIn(value, 1, 90);
      case PolicyKey.onlineMinNoticeMin:
        return _intIn(value, 0, 10080);
      case PolicyKey.onlineShowPrices:
      case PolicyKey.onlineRequestHold:
        return value is bool;
      case PolicyKey.onlineHoldExpireMin:
        return _intIn(value, 15, 10080);
      case PolicyKey.onlineNoShowLimit:
        return _intIn(value, 0, 20);
      case PolicyKey.onlineUrgent:
        return value is bool;
      case PolicyKey.onlineUrgentItem:
        return value == null || (value is String && _uuid.hasMatch(value));
      case PolicyKey.onlineUrgentCap:
        return _intIn(value, 1, 50);
      case PolicyKey.onlineUrgentHours:
        return value == null || urgentHoursOf(value) != null;
    }
  }

  static final RegExp _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  static final RegExp _clock = RegExp(r'^([01][0-9]|2[0-3]):[0-5][0-9]$');

  /// `{from, to}` of `online_urgent_hours` as ("HH:MM", "HH:MM") when it is valid (both clock times, from before
  /// to, nothing else in the map); null otherwise.
  static (String, String)? urgentHoursOf(Object? value) {
    if (value is! Map || value.length != 2) {
      return null;
    }
    final Object? from = value['from'];
    final Object? to = value['to'];
    if (from is! String || to is! String || !_clock.hasMatch(from) || !_clock.hasMatch(to)) {
      return null;
    }
    return from.compareTo(to) < 0 ? (from, to) : null;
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
