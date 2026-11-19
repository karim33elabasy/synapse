import 'package:equatable/equatable.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';

/// What was done to the patient's booking, so reception can tell them.
enum CallChange {
  cancelled('cancelled'),
  sentHome('sent_home'),
  otherDoctor('other_doctor'),
  later('later'),

  /// The change could not be made: the patient must be booked again.
  notChanged('not_changed'),

  /// Another doctor sees the patient at the same time and number (specs/011 R5).
  substitute('substitute'),

  /// The doctor starts later on the day (late arrival, period or booking order).
  startsLater('starts_later');

  const CallChange(this.value);
  final String value;

  static CallChange fromWire(Object? v) {
    for (final CallChange c in values) {
      if (c.value == v) {
        return c;
      }
    }
    return CallChange.notChanged;
  }
}

/// What came of one phone call.
enum CallTryOutcome {
  /// Told: the patient knows. Any PC's "Told" ends the call item.
  told('reached'),
  noAnswer('no_answer'),

  /// The number is not the patient's (specs/011 US3): the call ends, the phone gets checked.
  wrongNumber('wrong_number');

  const CallTryOutcome(this.value);

  /// The `reminder_calls.outcome` value.
  final String value;
}

/// How a call item ended (`call_items.outcome`, specs/011 US3); null while it is open.
enum CallItemOutcome {
  told('told'),
  noAnswer('no_answer'),
  wrongNumber('wrong_number'),
  couldNotReach('could_not_reach'),

  /// The absence ended or the choice was changed: nobody calls.
  notNeeded('not_needed');

  const CallItemOutcome(this.value);
  final String value;

  /// Told, wrong number, could not reach and not needed end the call; a late "no answer" from
  /// another PC never replaces them (the server keeps them too).
  bool get isFinal => this != noAnswer;

  static CallItemOutcome? fromWire(Object? v) {
    for (final CallItemOutcome o in values) {
      if (o.value == v) {
        return o;
      }
    }
    return null;
  }
}

/// What reception marks for one patient's call (all their bookings at once).
enum CallMark { told, noAnswer, wrongNumber, couldNotReach }

/// One phone call made for a call item (a `reminder_calls` row).
class CallTry extends Equatable {
  const CallTry({required this.outcome, required this.at});

  /// `reached` or `no_answer`.
  final String outcome;
  final DateTime at;

  @override
  List<Object?> get props => <Object?>[outcome, at];
}

/// One patient to phone after a change (a doctor not available), on every PC.
class CallItem extends Equatable {
  const CallItem({
    required this.id,
    required this.branchId,
    required this.appointment,
    required this.date,
    required this.change,
    required this.createdAt,
    this.sourceId,
    this.doctorId,
    this.newDoctorId,
    this.newDate,
    this.newStartsMin,
    this.doctorName,
    this.newDoctorName,
    this.wasDate,
    this.wasStartsMin,
    this.closed = false,
    this.tries = const <CallTry>[],
    this.absenceId,
    this.groupKey,
    this.outcome,
    this.oldPriceMinor,
    this.newPriceMinor,
    this.patientPhone2,
  });

  /// The same as the reminder calls: "no answer" comes back after an hour, three tries at most.
  static const int retryAfterMin = 60;
  static const int maxNoAnswer = 3;

  /// The `reminder_calls.rule_key` of every attempt.
  static const String ruleKey = 'doctor_absent';

  final String id;
  final String branchId;

  /// The booking as it was (the patient's name and phone).
  final AppointmentEntity appointment;

  /// The day of the change (yyyy-MM-dd).
  final String date;
  final CallChange change;
  final DateTime createdAt;

  /// The doctor's day override behind it.
  final String? sourceId;

  /// The doctor who is not available.
  final String? doctorId;

  /// Where the patient is now (moved).
  final String? newDoctorId;
  final String? newDate;
  final int? newStartsMin;

  /// The doctors' names, for the words of the call.
  final String? doctorName;
  final String? newDoctorName;

  /// The booking as it was before the change: its day (yyyy-MM-dd) and time. Null on items opened
  /// before these were kept (the booking itself then still tells the old day when it was not moved).
  final String? wasDate;
  final int? wasStartsMin;

  /// The change was undone ("Back today"): nobody calls.
  final bool closed;
  final List<CallTry> tries;

  /// specs/011 US3: the absence the call is about; null for the old "Dr X today" calls.
  final String? absenceId;

  /// `<absence>|<contact>`: the patient's other bookings in the absence share it.
  final String? groupKey;
  final CallItemOutcome? outcome;
  final int? oldPriceMinor;
  final int? newPriceMinor;

  /// The patient's second phone, when there is one.
  final String? patientPhone2;

  /// The group the item is listed in: its key, or the item alone.
  String get group => groupKey ?? 'item:$id';

  bool get told =>
      outcome == CallItemOutcome.told ||
      tries.any((CallTry t) => t.outcome == CallTryOutcome.told.value);

  int get noAnswers =>
      tries.where((CallTry t) => t.outcome == CallTryOutcome.noAnswer.value).length;

  /// Still to phone: not closed, nobody told the patient, fewer than three "no answer".
  bool get needsCall =>
      !closed && !told && !(outcome?.isFinal ?? false) && noAnswers < maxNoAnswer;

  /// The price changes for the patient.
  bool get priceChanges =>
      oldPriceMinor != null && newPriceMinor != null && oldPriceMinor != newPriceMinor;

  /// When the next call is due: at once, or an hour after the last "no answer".
  DateTime get dueAt {
    DateTime at = createdAt;
    for (final CallTry t in tries) {
      final DateTime retry = t.at.add(const Duration(minutes: retryAfterMin));
      if (retry.isAfter(at)) {
        at = retry;
      }
    }
    return at;
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    branchId,
    appointment,
    date,
    change,
    createdAt,
    sourceId,
    doctorId,
    newDoctorId,
    newDate,
    newStartsMin,
    doctorName,
    newDoctorName,
    wasDate,
    wasStartsMin,
    closed,
    tries,
    absenceId,
    groupKey,
    outcome,
    oldPriceMinor,
    newPriceMinor,
    patientPhone2,
  ];
}

/// The call item of one booking after a choice in an absence (specs/011 US3), opened or updated in
/// the choice's own write.
class AbsenceCallDraft extends Equatable {
  const AbsenceCallDraft({
    required this.absenceId,
    required this.appointment,
    required this.doctorId,
    required this.change,
    this.newDoctorId,
    this.newDate,
    this.newStartsMin,
    this.oldPriceMinor,
    this.newPriceMinor,
  });

  final String absenceId;

  /// The booking as it was before the choice.
  final AppointmentEntity appointment;

  /// The absent doctor.
  final String doctorId;
  final CallChange change;
  final String? newDoctorId;
  final String? newDate;
  final int? newStartsMin;
  final int? oldPriceMinor;
  final int? newPriceMinor;

  String get groupKey => '$absenceId|${appointment.contactId}';

  @override
  List<Object?> get props => <Object?>[
    absenceId,
    appointment.id,
    doctorId,
    change,
    newDoctorId,
    newDate,
    newStartsMin,
    oldPriceMinor,
    newPriceMinor,
  ];
}

/// A call item to open (Apply in the doctor's absence flow).
class CallItemDraft extends Equatable {
  const CallItemDraft({
    required this.appointment,
    required this.date,
    required this.change,
    required this.doctorId,
    this.newDoctorId,
    this.newDate,
    this.newStartsMin,
  });

  final AppointmentEntity appointment;

  /// The day of the doctor's override (yyyy-MM-dd); with [doctorId] and the booking's branch it
  /// names the override the item belongs to.
  final String date;
  final CallChange change;

  /// The doctor who is not available.
  final String doctorId;
  final String? newDoctorId;
  final String? newDate;
  final int? newStartsMin;

  @override
  List<Object?> get props => <Object?>[
    appointment.id,
    date,
    change,
    doctorId,
    newDoctorId,
    newDate,
    newStartsMin,
  ];
}
