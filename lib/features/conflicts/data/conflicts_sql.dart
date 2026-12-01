import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/tables.dart';

abstract class ConflictsSql {
  static const String openByBranch =
      "SELECT id, kind, doctor_id, branch_id, date, period_id, appointment_ids, detail "
      "FROM ${Tables.bookingConflicts} WHERE branch_id = ? AND status = 'open' AND deleted_at IS NULL "
      "ORDER BY date, opened_at";

  /// Bookings of the branch from a day on, reduced to what detection needs.
  static const String apptsFrom =
      "SELECT id, doctor_id, covered_for_doctor_id, branch_id, date, status, hold_counts, period_id, booking_mode, "
      "booking_no, contact_id, starts, ends, is_extra FROM ${Tables.appointments} "
      "WHERE branch_id = ? AND date >= ? AND deleted_at IS NULL";

  static const String periods =
      "SELECT id, doctor_id, branch_id, deleted_at FROM ${Tables.doctorPeriods} WHERE branch_id = ?";

  static const String origins =
      "SELECT id, created_by, device_id, created_at FROM ${Tables.appointments} WHERE id IN ";

  static const String one =
      "SELECT id, doctor_id, branch_id, date, period_id, booking_mode, booking_no, status "
      "FROM ${Tables.appointments} WHERE id = ?";

  static const String maxNo =
      "SELECT MAX(booking_no) AS n FROM ${Tables.appointments} "
      "WHERE COALESCE(covered_for_doctor_id, doctor_id) = ? AND branch_id = ? AND date = ? "
      "AND period_id = ?";

  static const String doctorPeriods =
      "SELECT id, weekday, starts, ends, label FROM ${Tables.doctorPeriods} "
      "WHERE doctor_id = ? AND branch_id = ? AND deleted_at IS NULL";

  static const String periodCount =
      "SELECT COUNT(*) AS n FROM ${Tables.appointments} WHERE COALESCE(covered_for_doctor_id, doctor_id) = ? "
      "AND branch_id = ? AND date = ? "
      'AND period_id = ? AND deleted_at IS NULL AND ${ApptStates.takesPlaceBare}';
}
