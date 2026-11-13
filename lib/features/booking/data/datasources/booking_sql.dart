import 'package:synapse/core/db/tables.dart';

/// The booking queries (specs/004 T029).
abstract class BookingSql {
  static const String _select =
      '''
SELECT a.id, a.branch_id, a.doctor_id, a.contact_id, a.item_id, a.kind, a.source, a.date, a.starts,
       a.ends, a.status, a.cancel_reason_code, a.cancel_reason_text, a.confirm_state, a.notes,
       a.device_id, c.full_name AS patient_name, c.phone_e164 AS patient_phone,
       d.name AS doctor_name, i.name AS service_name
FROM ${Tables.appointments} a
LEFT JOIN ${Tables.contacts} c ON c.id = a.contact_id
LEFT JOIN ${Tables.doctors} d ON d.id = a.doctor_id
LEFT JOIN ${Tables.catalogItems} i ON i.id = a.item_id
''';

  /// One branch's day, by doctor and time.
  static const String day =
      '$_select WHERE a.branch_id = ? AND a.date = ? AND a.deleted_at IS NULL '
      'ORDER BY d.name, a.starts';

  /// One doctor's appointments on one day (every branch: a doctor is in one place at a time).
  static const String doctorDay =
      '$_select WHERE a.doctor_id = ? AND a.date = ? AND a.deleted_at IS NULL ORDER BY a.starts';

  /// One doctor's appointments between two days, inclusive.
  static const String doctorRange =
      '$_select WHERE a.doctor_id = ? AND a.date >= ? AND a.date <= ? AND a.deleted_at IS NULL '
      'ORDER BY a.date, a.starts';

  /// One patient's appointments, newest first.
  static const String patient =
      '$_select WHERE a.contact_id = ? AND a.deleted_at IS NULL ORDER BY a.date DESC, a.starts DESC';

  /// A branch's appointments from a day on (the confirm list and its next working day).
  static const String branchFrom =
      '$_select WHERE a.branch_id = ? AND a.date > ? AND a.date <= ? AND a.deleted_at IS NULL '
      'ORDER BY a.date, a.starts';

  static const String settings =
      'SELECT id, doctor_id, mode, queue_rule, default_minutes, max_per_period, allow_over, '
      'late_after_min, follow_up_days, deleted_at FROM ${Tables.doctorBookingSettings} '
      'WHERE doctor_id = ? LIMIT 1';

  static const String schedules =
      'SELECT id, doctor_id, kind, valid_from, valid_to, label FROM ${Tables.doctorSchedules} '
      'WHERE doctor_id = ? AND deleted_at IS NULL';

  static const String periods =
      'SELECT id, schedule_id, doctor_id, branch_id, weekday, starts, ends, room, label '
      'FROM ${Tables.doctorPeriods} WHERE doctor_id = ? AND deleted_at IS NULL';

  /// The patient's last finished visit with a doctor (for follow-up).
  static const String lastDone =
      'SELECT MAX(date) AS d FROM ${Tables.appointments} '
      "WHERE contact_id = ? AND doctor_id = ? AND status = 'done' AND deleted_at IS NULL";
}
