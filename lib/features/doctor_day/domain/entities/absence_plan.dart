import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// A patient touched by the doctor leaving or not coming today (specs/011 US5, first slice): a
/// booking still to come, or a patient already waiting in the queue ([ticket] set).
class AffectedPatient extends Equatable {
  const AffectedPatient({required this.appointment, this.ticket});

  final AppointmentEntity appointment;
  final TicketEntity? ticket;

  /// Already here, in the queue.
  bool get isWaiting => ticket != null;
  String get id => ticket?.id ?? appointment.id;
  String get name => appointment.patientName ?? ticket?.patientName ?? '';
  String? get phone => appointment.patientPhone;

  @override
  List<Object?> get props => <Object?>[appointment, ticket];
}

/// What happens to one affected patient.
enum DecisionKind {
  /// Another doctor today (same specialty first). A waiting patient moves to that doctor's queue.
  otherDoctor,

  /// The same doctor on a later day, at one of his next free times or periods.
  sameDoctorLater,

  /// Cancel the booking, with the reason written for her.
  cancel,

  /// A waiting patient goes home: the arrival is undone and the booking cancelled.
  sendHome,
}

/// A free place of a doctor: a clock time, or a period (period and booking-order doctors).
class FreePlace extends Equatable {
  const FreePlace({
    required this.day,
    required this.startsMin,
    this.period,
    this.left,
    this.branchId,
  });

  final DateTime day;
  final int startsMin;

  /// The branch of the place; null when any (a booking keeps its own branch).
  final String? branchId;

  /// Set for a period or booking-order doctor.
  final PeriodEntity? period;

  /// Places left in the period; null for a clock time (one place) or a period with no maximum.
  final int? left;

  bool get isPeriod => period != null;

  /// Whether a booking of [branch] can move here.
  bool fits(String branch) => branchId == null || branchId == branch;

  @override
  List<Object?> get props => <Object?>[day, startsMin, period?.id, left, branchId];
}

class PatientDecision extends Equatable {
  const PatientDecision({required this.kind, this.doctorId, this.place});

  final DecisionKind kind;

  /// The other doctor ([DecisionKind.otherDoctor]).
  final String? doctorId;

  /// The new place ([DecisionKind.sameDoctorLater]).
  final FreePlace? place;

  @override
  List<Object?> get props => <Object?>[kind, doctorId, place];
}

/// The result of one patient's change, for the call list.
class AppliedChange extends Equatable {
  const AppliedChange({
    required this.patient,
    required this.decision,
    this.failure,
    this.day,
    this.startsMin,
    this.doctorId,
  });

  final AffectedPatient patient;
  final PatientDecision decision;

  /// Null when the change was made.
  final Failure? failure;

  /// Where the patient now is (moved): the day, time and doctor.
  final DateTime? day;
  final int? startsMin;
  final String? doctorId;

  bool get done => failure == null;

  @override
  List<Object?> get props => <Object?>[patient, decision, failure, day, startsMin, doctorId];
}

/// The doctor cannot take the moved patient today (no free time or period left, or the doctor
/// sees patients only in order of arrival).
class NoPlaceFailure extends Failure {
  const NoPlaceFailure()
    : super(errorMessage: 'no_place', messageKey: 'doctors.day.absence.no_place');
}

/// One payment of a visit paid on arrival, with what was already given back.
class PaidPayment extends Equatable {
  const PaidPayment({
    required this.id,
    required this.invoiceId,
    required this.amountMinor,
    required this.refundedMinor,
    this.methodId,
  });

  final String id;
  final String invoiceId;
  final int amountMinor;
  final int refundedMinor;
  final String? methodId;

  /// What is left to give back.
  int get netMinor => amountMinor - refundedMinor;

  @override
  List<Object?> get props => <Object?>[id, invoiceId, amountMinor, refundedMinor, methodId];
}

/// What a waiting patient already paid for this visit (specs/011): the bills of the booking that
/// are not voided and their payments. Empty when nothing was paid.
class PaidVisit extends Equatable {
  const PaidVisit({
    required this.appointmentId,
    required this.currency,
    this.contactId,
    this.invoiceIds = const <String>[],
    this.payments = const <PaidPayment>[],
  });

  final String appointmentId;
  final String currency;

  /// The patient the bills are for; null when nothing was billed.
  final String? contactId;
  final List<String> invoiceIds;
  final List<PaidPayment> payments;

  int get paidMinor => payments.fold<int>(0, (int a, PaidPayment p) => a + p.netMinor);
  bool get isPaid => paidMinor > 0;

  @override
  List<Object?> get props => <Object?>[appointmentId, currency, contactId, invoiceIds, payments];
}

/// What reception does with the money of a moved or sent-home patient.
enum MoneyChoice {
  /// Give all the money back (cash or the way it was paid).
  refund,

  /// Keep all the money as the patient's credit (used at the next bill).
  keepCredit,

  /// Moved to a dearer doctor: keep the money as credit and take the difference now.
  collectDifference,

  /// Moved to a cheaper doctor: keep the money as credit and give the difference back now.
  refundDifference,
}
