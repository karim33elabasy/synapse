// Column names of booking_conflicts (slice 010). Written by the server only; downloaded.

abstract class BookingConflictsCols {
  static const String kind = 'kind';
  static const String branchId = 'branch_id';
  static const String doctorId = 'doctor_id';
  static const String date = 'date';
  static const String periodId = 'period_id';

  /// JSON text: a list of appointment ids.
  static const String appointmentIds = 'appointment_ids';
  static const String detail = 'detail';
  static const String status = 'status';
  static const String openedAt = 'opened_at';
  static const String closedAt = 'closed_at';
  static const String closedReason = 'closed_reason';
  static const String resolvedBy = 'resolved_by';
}
