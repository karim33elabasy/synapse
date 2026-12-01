import 'package:synapse/core/region/booking_policy.dart';

/// The five one-tap ways patients book online (specs/024 FR-031). They set [PolicyKey.onlineMode],
/// [PolicyKey.onlinePick] and [PolicyKey.onlineConfirm] together and stay editable after. The server's
/// `apply_online_preset` sets them in one call; `_online_preset_of` / `_online_fit` match [of] and [OnlineFit].
enum OnlinePreset {
  /// «اطلب حجز وهنكلمك» (the default): a request; reception confirms or declines.
  request('request', 'request', 'day', 'reception'),

  /// «احجز ميعادك»: an exact free time, booked at once.
  exactTime('exact_time', 'instant', 'exact_time', 'instant'),

  /// «احجز دورك»: a day and a period; a number and an estimated time.
  queue('queue', 'instant', 'day_period', 'instant'),

  /// «احجز يوم بس»: a day; comes in the working hours.
  day('day', 'instant', 'day', 'instant'),

  /// «بالدور من غير حجز»: nothing to book; the page shows the hours and WhatsApp.
  walkIn('walk_in', 'off', null, null);

  const OnlinePreset(this.wire, this.mode, this.pick, this.confirm);
  final String wire;
  final String mode;
  final String? pick;
  final String? confirm;

  /// Doctor policies the preset fits (FR-031); every policy for [request] and [walkIn].
  bool fits(BookingPolicy p) => OnlineFit.of(p, mode, pick).fits;

  /// The preset a set of values matches, or null ("your own mix").
  static OnlinePreset? of(Object? mode, Object? pick, Object? confirm) {
    if (mode == 'off') {
      return walkIn;
    }
    if (mode == 'request') {
      return pick == 'day' && confirm == 'reception' ? request : null;
    }
    if (mode != 'instant' || (confirm != 'instant' && confirm != 'wa_code')) {
      return null;
    }
    return switch (pick) {
      'exact_time' => exactTime,
      'day_period' => queue,
      'day' => day,
      _ => null,
    };
  }
}

/// Why an online way does not fit how a doctor books.
enum OnlineMisfit {
  /// The doctor gives no clock times (period or booking order).
  noTimes,

  /// The doctor books by clock time.
  needsTime,

  /// The doctor takes no bookings ahead.
  walkInOnly,
}

/// Does the online way fit the doctor's own booking policy, and what the booking page does instead.
class OnlineFit {
  const OnlineFit({required this.mode, required this.pick, this.reason});

  /// Null when it fits.
  final OnlineMisfit? reason;

  /// The way used in the end (the same as asked when it fits).
  final String mode;
  final String? pick;

  bool get fits => reason == null;

  /// The preset the way used in the end matches.
  OnlinePreset? get preset =>
      OnlinePreset.of(mode, pick, mode == 'request' ? 'reception' : 'instant');

  static OnlineFit of(BookingPolicy policy, Object? mode, Object? pick) {
    final String m = mode is String ? mode : 'request';
    final String? p = pick is String ? pick : null;
    OnlineFit no(OnlineMisfit r, {String? mode, String? pick}) =>
        OnlineFit(mode: mode ?? m, pick: pick ?? p, reason: r);
    if (m == 'off') {
      return OnlineFit(mode: m, pick: p);
    }
    final bool times = policy == BookingPolicy.fixedTime || policy == BookingPolicy.mixed;
    final bool places = policy == BookingPolicy.period || policy == BookingPolicy.bookingOrder;
    if (p == 'exact_time' && places) {
      return no(OnlineMisfit.noTimes, pick: 'day_period');
    }
    if (p == 'exact_time' && policy == BookingPolicy.walkIn) {
      return no(OnlineMisfit.walkInOnly, pick: 'day');
    }
    if ((p == 'day_period' || p == 'queue_number') && policy == BookingPolicy.fixedTime) {
      return no(OnlineMisfit.needsTime, pick: 'exact_time');
    }
    if ((p == 'day_period' || p == 'queue_number') && policy == BookingPolicy.walkIn) {
      return no(OnlineMisfit.walkInOnly, pick: 'day');
    }
    if (p == 'day' && m == 'instant' && times) {
      return no(OnlineMisfit.needsTime, mode: 'request');
    }
    return OnlineFit(mode: m, pick: p);
  }
}
