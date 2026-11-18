/// What a doctor does once reception closes their bookings for today ("Stop new bookings today").
/// The clinic owner chooses it (`organizations.settings.when_closed`, written by `set_clinic_rules`);
/// it is clinic-wide.
enum WhenClosed {
  /// New bookings and walk-ins stop; the patients already booked still arrive and are seen.
  keepBooked('keep_booked'),

  /// The patients already waiting are seen; nobody new arrives (booked patients included).
  finishWaiting('finish_waiting'),

  /// The doctor takes nobody in, as if marked not available.
  stop('stop');

  const WhenClosed(this.value);
  final String value;

  /// Most Egyptian clinics close the book but finish the day.
  static const WhenClosed recommended = keepBooked;

  static WhenClosed of(Object? v) =>
      WhenClosed.values.firstWhere((WhenClosed w) => w.value == v, orElse: () => recommended);
}
