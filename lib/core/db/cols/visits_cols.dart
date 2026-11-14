// Column names of the visit tables (slice 005). Keep in step with the server migrations.

abstract class VisitsCols {
  static const String contactId = 'contact_id';
  static const String branchId = 'branch_id';
  static const String doctorId = 'doctor_id';
  static const String departmentId = 'department_id';
  static const String appointmentId = 'appointment_id';
  static const String visitedAt = 'visited_at';
  static const String notes = 'notes';

  /// The doctor's follow-up grant: until when, and free or paid.
  static const String followUpUntil = 'follow_up_until';
  static const String followUpFee = 'follow_up_fee';
}

abstract class VisitItemsCols {
  static const String visitId = 'visit_id';
  static const String itemId = 'item_id';
  static const String kind = 'kind';
  static const String qty = 'qty';
  static const String site = 'site';
  static const String notes = 'notes';
}
