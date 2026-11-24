/// Event type keys written by this app (Master Plan section 8.7).
abstract class EventKeys {
  static const String contactCreated = 'contact_created';
  static const String contactUpdated = 'contact_updated';
  static const String familyLeft = 'family_left';
  static const String balanceReminded = 'balance_reminded';

  // Doctor absence (specs/011): written per affected contact.
  static const String doctorAbsenceSet = 'doctor_absence_set';
  static const String doctorAbsenceChanged = 'doctor_absence_changed';
  static const String doctorAbsenceEnded = 'doctor_absence_ended';
  static const String absenceDecision = 'absence_decision';
  static const String absenceDecisionReversed = 'absence_decision_reversed';
  static const String absenceCallOutcome = 'absence_call_outcome';

  /// specs/011 US4: the doctor starts late or leaves early that day (one per patient touched).
  static const String doctorShiftChanged = 'doctor_shift_changed';

  /// specs/016 US5: what came of a "Do now" message task (a call to a hot lead...): `data` holds
  /// `outcome` (booked, reached, no_answer, not_interested, wrong_number), `task` and `note`.
  static const String messageTaskOutcome = 'message_task_outcome';
}
