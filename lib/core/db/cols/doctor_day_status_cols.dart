// Column names of doctor_day_status (specs/011, first slice): one doctor's override for one day.

abstract class DoctorDayStatusCols {
  static const String branchId = 'branch_id';
  static const String doctorId = 'doctor_id';
  static const String date = 'date';

  /// `available`, `closed`, `limited`, `leaves_at` or `absent`.
  static const String status = 'status';
  static const String maxBookings = 'max_bookings';

  /// "HH:MM", clinic time.
  static const String leavesAt = 'leaves_at';

  /// `emergency`, `sick` or `other` (absent only).
  static const String reasonCode = 'reason_code';
  static const String reasonText = 'reason_text';

  /// Minutes late today (1–600), beside [status]; null when on time.
  static const String lateMin = 'late_min';

  /// When the day first became closed or absent (UTC ISO); null when it is not blocking. The server
  /// trigger owns it; the booking guard compares an offline booking's time with it.
  static const String blockedSince = 'blocked_since';

  /// The `doctor_absences` row that wrote this day row (specs/011 US1); null for older rows.
  static const String absenceId = 'absence_id';

  /// Part of a day (minutes after the clinic's midnight), only on `absent`. Both null: whole day.
  static const String fromMin = 'from_min';

  /// When reception marked the doctor arrived (the attendance card, phase 2), and who.
  static const String arrivedAt = 'arrived_at';
  static const String arrivedBy = 'arrived_by';
  static const String toMin = 'to_min';

  /// Late: the new start of the shift. Beside [status].
  static const String startMin = 'start_min';

  /// Leaving early: the new end of the shift. Replaces the `leaves_at` status.
  static const String endsMin = 'ends_min';
}
