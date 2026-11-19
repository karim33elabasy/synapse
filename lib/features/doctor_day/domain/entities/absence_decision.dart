import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';

/// What was decided for one affected booking (specs/011 data-model `absence_decisions.kind`).
enum AbsenceChoiceKind {
  /// Another doctor sees the patient at the same date, time, period and number.
  substitute('substitute'),

  /// The booking moves to a new time (the same doctor or another one).
  newTime('new_time'),
  cancel('cancel'),

  /// A patient waiting today goes home.
  sendHome('send_home'),

  /// A reversal: back to "needs a decision".
  keep('keep');

  const AbsenceChoiceKind(this.value);

  final String value;

  static AbsenceChoiceKind fromValue(Object? v) => AbsenceChoiceKind.values.firstWhere(
    (AbsenceChoiceKind k) => k.value == v,
    orElse: () => keep,
  );
}

/// One saved choice (`absence_decisions`, insert-only). A reversal names the choice it undoes
/// ([reversesId]) and has the next [round].
class AbsenceDecision extends Equatable {
  const AbsenceDecision({
    required this.id,
    required this.absenceId,
    required this.branchId,
    required this.appointmentId,
    required this.contactId,
    required this.kind,
    this.ticketId,
    this.substituteDoctorId,
    this.newAppointmentId,
    this.newDoctorId,
    this.newDate,
    this.newStartsMin,
    this.newPeriodId,
    this.newBookingNo,
    this.oldPriceMinor,
    this.newPriceMinor,
    this.wasDoctorId,
    this.wasDate,
    this.wasStartsMin,
    this.wasStatus,
    this.note,
    this.reversesId,
    this.round = 0,
    this.decidedAt,
  });

  factory AbsenceDecision.fake({
    String id = 'dec-1',
    String appointmentId = 'ap-1',
    AbsenceChoiceKind kind = AbsenceChoiceKind.substitute,
    String? reversesId,
    int round = 0,
  }) => AbsenceDecision(
    id: id,
    absenceId: 'abs-1',
    branchId: 'br-1',
    appointmentId: appointmentId,
    contactId: 'c-1',
    kind: kind,
    substituteDoctorId: kind == AbsenceChoiceKind.substitute ? 'doc-2' : null,
    reversesId: reversesId,
    round: round,
  );

  /// "Old time taken": the reversal could not put the booking back.
  static const String oldTimeTaken = 'old_time_taken';

  final String id;
  final String absenceId;
  final String branchId;
  final String appointmentId;
  final String? ticketId;
  final String contactId;
  final AbsenceChoiceKind kind;
  final String? substituteDoctorId;

  /// New time: the booking that holds the new place (the same one when it was moved in place).
  final String? newAppointmentId;
  final String? newDoctorId;

  /// `yyyy-MM-dd`.
  final String? newDate;
  final int? newStartsMin;
  final String? newPeriodId;
  final int? newBookingNo;

  /// The list price with the absent doctor and with the new one (piastres).
  final int? oldPriceMinor;
  final int? newPriceMinor;

  /// Where the booking was before this choice, so "Change choice" can put it back.
  final String? wasDoctorId;
  final String? wasDate;
  final int? wasStartsMin;
  final String? wasStatus;
  final String? note;
  final String? reversesId;
  final int round;
  final DateTime? decidedAt;

  bool get isReversal => reversesId != null;

  /// The price changes with the choice.
  bool get priceChanges =>
      oldPriceMinor != null && newPriceMinor != null && oldPriceMinor != newPriceMinor;

  @override
  List<Object?> get props => <Object?>[
    id,
    absenceId,
    branchId,
    appointmentId,
    ticketId,
    contactId,
    kind,
    substituteDoctorId,
    newAppointmentId,
    newDoctorId,
    newDate,
    newStartsMin,
    newPeriodId,
    newBookingNo,
    oldPriceMinor,
    newPriceMinor,
    wasDoctorId,
    wasDate,
    wasStartsMin,
    wasStatus,
    note,
    reversesId,
    round,
    decidedAt,
  ];
}

/// What reception picks for a row (or for "Same for all"), before it is saved.
class RowChoice extends Equatable {
  const RowChoice({required this.kind, this.doctorId, this.place});

  const RowChoice.substitute(String this.doctorId)
    : kind = AbsenceChoiceKind.substitute,
      place = null;

  const RowChoice.cancel() : kind = AbsenceChoiceKind.cancel, doctorId = null, place = null;

  const RowChoice.sendHome() : kind = AbsenceChoiceKind.sendHome, doctorId = null, place = null;

  final AbsenceChoiceKind kind;

  /// Substitute: who covers. New time: the doctor of the new place (null: the same doctor).
  final String? doctorId;

  /// New time: the place picked; null in "Same for all" (the next free place is taken per row).
  final FreePlace? place;

  @override
  List<Object?> get props => <Object?>[kind, doctorId, place];
}

/// How well a doctor fits to cover one booking (specs/011 R6), best group first.
enum SubstituteGroup { onShiftSameDept, onShift, notOnShift }

/// Why a doctor cannot cover one booking.
enum SubstituteExclusion { noService, otherBranch, absent, self }

/// One doctor who can cover a booking.
class SubstituteOption extends Equatable {
  const SubstituteOption({
    required this.doctorId,
    required this.name,
    required this.group,
    this.load = 0,
    this.suggested = false,
  });

  final String doctorId;
  final String name;
  final SubstituteGroup group;

  /// Bookings the doctor already has around that time.
  final int load;

  /// The absence's default substitute.
  final bool suggested;

  bool get onShift => group != SubstituteGroup.notOnShift;

  @override
  List<Object?> get props => <Object?>[doctorId, name, group, load, suggested];
}

/// The doctors who can cover one booking, in order, and why the others cannot.
class SubstituteRanking extends Equatable {
  const SubstituteRanking({
    this.options = const <SubstituteOption>[],
    this.excluded = const <String, SubstituteExclusion>{},
  });

  final List<SubstituteOption> options;
  final Map<String, SubstituteExclusion> excluded;

  SubstituteOption? optionOf(String doctorId) {
    for (final SubstituteOption o in options) {
      if (o.doctorId == doctorId) {
        return o;
      }
    }
    return null;
  }

  /// The pre-selected doctor: the suggestion, else the best fit.
  SubstituteOption? get best {
    for (final SubstituteOption o in options) {
      if (o.suggested) {
        return o;
      }
    }
    return options.isEmpty ? null : options.first;
  }

  @override
  List<Object?> get props => <Object?>[options, excluded];
}
