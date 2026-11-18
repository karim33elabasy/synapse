/// Before or after the booking.
enum ReminderWhen {
  before,
  after;

  static ReminderWhen? fromWire(Object? v) => switch (v) {
    'before' => ReminderWhen.before,
    'after' => ReminderWhen.after,
    _ => null,
  };
}

enum ReminderUnit {
  minutes,
  hours,
  days;

  static ReminderUnit? fromWire(Object? v) => switch (v) {
    'minutes' => ReminderUnit.minutes,
    'hours' => ReminderUnit.hours,
    'days' => ReminderUnit.days,
    _ => null,
  };

  /// The most the server accepts for one reminder (`set_clinic_rules`).
  int get max => switch (this) {
    ReminderUnit.minutes => 600,
    ReminderUnit.hours => 72,
    ReminderUnit.days => 60,
  };
}

/// One call reception makes around a booking: "1 day before", "2 days after"…
/// Stored in `organizations.settings.call_reminders` (a list; empty = off).
class CallReminder {
  const CallReminder({required this.when, required this.amount, required this.unit, this.label});

  /// The recommended one: phone the day before to confirm.
  static const CallReminder recommended = CallReminder(
    when: ReminderWhen.before,
    amount: 1,
    unit: ReminderUnit.days,
  );

  final ReminderWhen when;
  final int amount;
  final ReminderUnit unit;

  /// The owner's words for the reason ("Confirm the visit"); null shows a default.
  final String? label;

  /// Stable key of the rule; a call attempt (`reminder_calls.rule_key`) names it.
  String get key => '${when.name}_${amount}_${unit.name}';

  Duration get offset => switch (unit) {
    ReminderUnit.minutes => Duration(minutes: amount),
    ReminderUnit.hours => Duration(hours: amount),
    ReminderUnit.days => Duration(days: amount),
  };

  /// When to phone for a booking that starts at [start].
  DateTime dueFor(DateTime start) =>
      when == ReminderWhen.before ? start.subtract(offset) : start.add(offset);

  Map<String, dynamic> toMap() => <String, dynamic>{
    'when': when.name,
    'amount': amount,
    'unit': unit.name,
    if (label != null && label!.trim().isNotEmpty) 'label': label!.trim(),
  };

  static CallReminder? fromMap(Object? m) {
    if (m is! Map) {
      return null;
    }
    final ReminderWhen? when = ReminderWhen.fromWire(m['when']);
    final ReminderUnit? unit = ReminderUnit.fromWire(m['unit']);
    final Object? amount = m['amount'];
    if (when == null || unit == null || amount is! num || amount < 1) {
      return null;
    }
    final Object? label = m['label'];
    return CallReminder(
      when: when,
      amount: amount.toInt(),
      unit: unit,
      label: label is String && label.trim().isNotEmpty ? label : null,
    );
  }

  static List<CallReminder> listFrom(Object? raw) => raw is List
      ? <CallReminder>[for (final Object? r in raw) ?CallReminder.fromMap(r)]
      : const <CallReminder>[];

  @override
  bool operator ==(Object other) =>
      other is CallReminder &&
      other.when == when &&
      other.amount == amount &&
      other.unit == unit &&
      other.label == label;

  @override
  int get hashCode => Object.hash(when, amount, unit, label);
}
