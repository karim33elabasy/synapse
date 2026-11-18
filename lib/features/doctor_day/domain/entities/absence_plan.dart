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
  const FreePlace({required this.day, required this.startsMin, this.period, this.left});

  final DateTime day;
  final int startsMin;

  /// Set for a period or booking-order doctor.
  final PeriodEntity? period;

  /// Places left in the period; null for a clock time (one place) or a period with no maximum.
  final int? left;

  bool get isPeriod => period != null;

  @override
  List<Object?> get props => <Object?>[day, startsMin, period?.id, left];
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
