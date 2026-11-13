// Column names of the visit tables (slice 005). Keep in step with the server migrations.

abstract class VisitsCols {
  static const String contactId = 'contact_id';
  static const String branchId = 'branch_id';
  static const String doctorId = 'doctor_id';
  static const String departmentId = 'department_id';
  static const String appointmentId = 'appointment_id';
  static const String visitedAt = 'visited_at';
  static const String notes = 'notes';
}

abstract class VisitItemsCols {
  static const String visitId = 'visit_id';
  static const String itemId = 'item_id';
  static const String kind = 'kind';
  static const String qty = 'qty';
  static const String site = 'site';
  static const String notes = 'notes';
}
