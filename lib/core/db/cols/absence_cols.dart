// Column names of the doctor absence tables (specs/011).

/// `doctor_absences`: one record per absence above its `doctor_day_status` rows.
abstract class DoctorAbsencesCols {
  static const String doctorId = 'doctor_id';

  /// jsonb array of branch ids, stored as JSON text on the PC; null means all of the doctor's
  /// branches.
  static const String branchIds = 'branch_ids';
  static const String fromDate = 'from_date';
  static const String toDate = 'to_date';

  /// Part of a day (minutes after the clinic's midnight), only when from = to.
  static const String fromMin = 'from_min';
  static const String toMin = 'to_min';

  /// The doctor's period the window was chosen from (for display).
  static const String periodId = 'period_id';

  /// `sick`, `travel`, `conference`, `personal`, `emergency` or `other`.
  static const String reasonCode = 'reason_code';
  static const String reasonText = 'reason_text';
  static const String defaultSubstituteId = 'default_substitute_id';

  /// `open` or `ended`.
  static const String state = 'state';
  static const String endedAt = 'ended_at';
  static const String endedReason = 'ended_reason';

  /// `absence` (the doctor is away) or `shift` (late or leaving early on one day, specs/011 US4:
  /// the record the listed bookings' choices and the "starts later" calls hang off).
  static const String kind = 'kind';
}

/// `absence_decisions` (US2): the insert-only ledger of choices per affected booking.
abstract class AbsenceDecisionsCols {
  static const String absenceId = 'absence_id';
  static const String branchId = 'branch_id';
  static const String appointmentId = 'appointment_id';
  static const String ticketId = 'ticket_id';
  static const String contactId = 'contact_id';
  static const String kind = 'kind';
  static const String substituteDoctorId = 'substitute_doctor_id';
  static const String newAppointmentId = 'new_appointment_id';
  static const String newDoctorId = 'new_doctor_id';
  static const String newDate = 'new_date';
  static const String newStartsMin = 'new_starts_min';
  static const String newPeriodId = 'new_period_id';
  static const String newBookingNo = 'new_booking_no';
  static const String oldPriceMinor = 'old_price_minor';
  static const String newPriceMinor = 'new_price_minor';

  /// Where the booking was before the choice (so "Change choice" can put it back).
  static const String wasDoctorId = 'was_doctor_id';
  static const String wasDate = 'was_date';
  static const String wasStartsMin = 'was_starts_min';
  static const String wasStatus = 'was_status';

  /// `old_time_taken` on a reversal whose old place was gone.
  static const String note = 'note';
  static const String reversesId = 'reverses_id';
  static const String round = 'round';
  static const String decidedBy = 'decided_by';
  static const String decidedAt = 'decided_at';
}

/// The column a covered booking or ticket keeps its absent doctor in (US2).
abstract class CoveredForCols {
  static const String coveredForDoctorId = 'covered_for_doctor_id';
}
