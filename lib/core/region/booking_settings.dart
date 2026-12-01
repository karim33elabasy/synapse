import 'package:synapse/core/region/booking_policy.dart';

/// The older three-way "way of taking patients" (specs/004), kept only to read the clinic's old
/// `settings.booking.mode`. Since slice 010 the [BookingPolicy] is the one source of truth;
/// [BookingSettings.mode] is a read-only view of it.
enum BookingMode {
  fixedTime('fixed_time'),
  walkIn('walk_in'),
  mixed('mixed');

  const BookingMode(this.value);
  final String value;

  static BookingMode fromValue(Object? v) =>
      BookingMode.values.firstWhere((BookingMode m) => m.value == v, orElse: () => fixedTime);

  /// The policy an old clinic `booking.mode` stands for (the institution fallback).
  BookingPolicy get policy => switch (this) {
    BookingMode.fixedTime => BookingPolicy.fixedTime,
    BookingMode.walkIn => BookingPolicy.walkIn,
    BookingMode.mixed => BookingPolicy.mixed,
  };

  /// The old clinic `booking.mode` of [m], or null when it is missing or unknown.
  static BookingMode? tryParse(Object? m) {
    for (final BookingMode b in values) {
      if (b.value == m) {
        return b;
      }
    }
    return null;
  }
}

/// The order of a doctor's waiting list (research R3).
enum QueueRule {
  firstDue('first_due'),
  bookedWhenDue('booked_when_due'),
  bookedAlways('booked_always');

  const QueueRule(this.value);
  final String value;

  static QueueRule fromValue(Object? v) =>
      QueueRule.values.firstWhere((QueueRule r) => r.value == v, orElse: () => firstDue);
}

class BookingSettings {
  const BookingSettings({
    this.queueRule = QueueRule.firstDue,
    this.defaultMinutes = 30,
    this.maxPerPeriod,
    this.allowOver = false,
    this.lateAfterMin = 15,
    this.followUpDays = 14,
    this.followUpMode,
    this.followUpFee = 'free',
    this.followUpMaxFree = 1,
    this.policy = BookingPolicy.fixedTime,
    this.overMax = 3,
    this.walkInsBetween = true,
    this.workMode = 'reception_all',
    this.waitLimitMin = 30,
    this.estimateTimes = false,
    this.walkInCutoffMin = 0,
    this.confirmBookings = ConfirmBookings.dayBefore,
    this.attendanceCheck = false,
    this.from = const <PolicyKey, String>{},
    this.online = const <PolicyKey, Object?>{},
  });

  /// Reads a `settings.booking` object; missing or bad values
  /// fall back to [fallback].
  factory BookingSettings.fromMap(
    Map<String, dynamic>? m, {
    BookingSettings fallback = const BookingSettings(),
  }) {
    if (m == null) {
      return fallback;
    }
    int? asInt(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
    bool? asBool(Object? v) => v is bool ? v : (v is num ? v != 0 : null);
    String? oneOf(Object? v, List<String> allowed) => allowed.contains(v) ? v! as String : null;
    // The clinic keeps the policy as `follow_up: {mode, days, fee, max_free}`; a doctor's row has columns.
    final Object? rawPolicy = m['follow_up'];
    final Map<dynamic, dynamic>? f = rawPolicy is Map ? rawPolicy : null;
    final bool row = m.containsKey('follow_up_mode');
    final String? mode = oneOf(row ? m['follow_up_mode'] : f?['mode'], followUpModes);
    // `policy` (slice 010 wire) wins over the old `mode`; both only feed the institution fallback.
    final Object? wirePolicy = m['policy'];
    final BookingPolicy? policy =
        BookingPolicy.values.any((BookingPolicy p) => p.wire == wirePolicy)
        ? BookingPolicy.fromWire(wirePolicy)
        : BookingMode.tryParse(m['mode'])?.policy;
    return BookingSettings(
      policy: policy ?? fallback.policy,
      queueRule: m['queue_rule'] == null
          ? fallback.queueRule
          : QueueRule.fromValue(m['queue_rule']),
      defaultMinutes: asInt(m['default_minutes']) ?? fallback.defaultMinutes,
      maxPerPeriod: m.containsKey('max_per_period')
          ? asInt(m['max_per_period'])
          : fallback.maxPerPeriod,
      allowOver: asBool(m['allow_over']) ?? fallback.allowOver,
      lateAfterMin: asInt(m['late_after_min']) ?? fallback.lateAfterMin,
      followUpDays: asInt(f?['days']) ?? asInt(m['follow_up_days']) ?? fallback.followUpDays,
      followUpMode: row || f != null ? mode : fallback.followUpMode,
      followUpFee:
          oneOf(row ? m['follow_up_fee'] : f?['fee'], followUpFees) ??
          (mode == null ? fallback.followUpFee : 'free'),
      followUpMaxFree: row
          ? (mode == null ? fallback.followUpMaxFree : asInt(m['follow_up_max_free']))
          : (f != null && f.containsKey('max_free')
                ? asInt(f['max_free'])
                : fallback.followUpMaxFree),
    );
  }

  /// The older three-way view of [policy] (period and booking order read as mixed). Read-only:
  /// every reader that decides how to book must use [policy].
  BookingMode get mode => switch (policy) {
    BookingPolicy.fixedTime => BookingMode.fixedTime,
    BookingPolicy.walkIn => BookingMode.walkIn,
    _ => BookingMode.mixed,
  };

  final QueueRule queueRule;
  final int defaultMinutes;

  /// The booking policy in effect (slice 010): the one source of truth for how to book.
  final BookingPolicy policy;

  /// Extra bookings one period can take above its maximum.
  final int overMax;

  /// Whether walk-ins are served between booked patients.
  final bool walkInsBetween;

  /// `reception_all` or `doctor_records`.
  final String workMode;

  /// Minutes a patient waits before the desk is warned.
  final int waitLimitMin;

  /// Period and numbered bookings are told an estimated time.
  final bool estimateTimes;

  /// No walk-ins in the last N minutes of the doctor's day (0: until the end).
  final int walkInCutoffMin;

  /// When reception phones the doctor's bookings to confirm them.
  final ConfirmBookings confirmBookings;

  /// The desk asks each working day whether the doctor arrived.
  final bool attendanceCheck;

  /// Where each key came from: `doctor|department|branch|institution|default`. Empty when not resolved.
  final Map<PolicyKey, String> from;

  /// The online-booking values in force ([PolicyKey.isOnline] keys, wire-shaped), filled by the resolver.
  final Map<PolicyKey, Object?> online;

  /// The value of an online key in force (its built-in default when not resolved).
  Object? onlineValue(PolicyKey k) => online.containsKey(k) ? online[k] : k.defaultValue;

  int get slotMinutes => defaultMinutes;
  int? get periodMax => maxPerPeriod;

  /// Null means no maximum.
  final int? maxPerPeriod;
  final bool allowOver;
  final int lateAfterMin;
  final int followUpDays;

  /// `auto`, `doctor_decides` or `none` (specs/visit-flow §3.3). Null: a doctor follows the specialty
  /// or the clinic; for the clinic it means `auto`.
  final String? followUpMode;

  /// `free`, `paid` (reduced) or `full`.
  final String followUpFee;

  /// Free follow-ups one visit gives; null = no limit.
  final int? followUpMaxFree;

  static const List<String> followUpModes = <String>['auto', 'doctor_decides', 'none'];

  /// `paid` is the reduced fee (the follow-up service's price); `full` is the consultation's price.
  static const List<String> followUpFees = <String>['free', 'paid', 'full'];

  /// The clinic's `settings.booking` object.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'mode': mode.value,
    'policy': policy.wire,
    'queue_rule': queueRule.value,
    'default_minutes': defaultMinutes,
    'max_per_period': maxPerPeriod,
    'allow_over': allowOver,
    'late_after_min': lateAfterMin,
    'follow_up_days': followUpDays,
    'follow_up': <String, dynamic>{
      'mode': followUpMode ?? 'auto',
      'days': followUpDays,
      'fee': followUpFee,
      'max_free': followUpMaxFree,
    },
  };

  BookingSettings copyWith({
    QueueRule? queueRule,
    int? defaultMinutes,
    int? Function()? maxPerPeriod,
    bool? allowOver,
    int? lateAfterMin,
    int? followUpDays,
    String? Function()? followUpMode,
    String? followUpFee,
    int? Function()? followUpMaxFree,
    BookingPolicy? policy,
    int? overMax,
    bool? walkInsBetween,
    String? workMode,
    int? waitLimitMin,
    bool? estimateTimes,
    int? walkInCutoffMin,
    ConfirmBookings? confirmBookings,
    bool? attendanceCheck,
    Map<PolicyKey, String>? from,
    Map<PolicyKey, Object?>? online,
  }) => BookingSettings(
    online: online ?? this.online,
    estimateTimes: estimateTimes ?? this.estimateTimes,
    walkInCutoffMin: walkInCutoffMin ?? this.walkInCutoffMin,
    confirmBookings: confirmBookings ?? this.confirmBookings,
    attendanceCheck: attendanceCheck ?? this.attendanceCheck,
    policy: policy ?? this.policy,
    overMax: overMax ?? this.overMax,
    walkInsBetween: walkInsBetween ?? this.walkInsBetween,
    workMode: workMode ?? this.workMode,
    waitLimitMin: waitLimitMin ?? this.waitLimitMin,
    from: from ?? this.from,
    queueRule: queueRule ?? this.queueRule,
    defaultMinutes: defaultMinutes ?? this.defaultMinutes,
    maxPerPeriod: maxPerPeriod != null ? maxPerPeriod() : this.maxPerPeriod,
    allowOver: allowOver ?? this.allowOver,
    lateAfterMin: lateAfterMin ?? this.lateAfterMin,
    followUpDays: followUpDays ?? this.followUpDays,
    followUpMode: followUpMode != null ? followUpMode() : this.followUpMode,
    followUpFee: followUpFee ?? this.followUpFee,
    followUpMaxFree: followUpMaxFree != null ? followUpMaxFree() : this.followUpMaxFree,
  );
}
