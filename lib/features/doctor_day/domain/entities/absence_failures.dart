import 'package:synapse/core/failure/failure.dart';

/// The booking already has a choice (made on this PC or another): change it instead.
class AlreadyDecidedFailure extends Failure {
  const AlreadyDecidedFailure()
    : super(errorMessage: 'already_decided', messageKey: 'doctors.absence.error.already_decided');
}

/// The patient was already told about the choice: it can no longer be changed here (specs/011 R8).
class PatientToldFailure extends Failure {
  const PatientToldFailure()
    : super(errorMessage: 'patient_told', messageKey: 'doctors.absence.error.patient_told');
}

/// A patient sent home cannot be brought back from here.
class NotReversibleFailure extends Failure {
  const NotReversibleFailure()
    : super(errorMessage: 'not_reversible', messageKey: 'doctors.absence.error.not_reversible');
}
