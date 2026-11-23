import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/tables.dart';

/// The queue queries (specs/004 T038).
abstract class QueueSql {
  /// Today's booked patients of a branch who have not arrived yet.
  static const String arrivals =
      '''
SELECT a.id, a.branch_id, a.doctor_id, a.contact_id, a.item_id, a.kind, a.source, a.date, a.starts,
       a.ends, a.status, a.cancel_reason_code, a.cancel_reason_text, a.confirm_state, a.notes,
       a.device_id, a.covered_for_doctor_id, cf.name AS covered_for_name,
       c.full_name AS patient_name, c.phone_e164 AS patient_phone,
       d.name AS doctor_name, i.name AS service_name
FROM ${Tables.appointments} a
LEFT JOIN ${Tables.contacts} c ON c.id = a.contact_id
LEFT JOIN ${Tables.doctors} d ON d.id = a.doctor_id
LEFT JOIN ${Tables.doctors} cf ON cf.id = a.covered_for_doctor_id
LEFT JOIN ${Tables.catalogItems} i ON i.id = a.item_id
WHERE a.branch_id = ? AND a.date = ? AND a.status IN ('booked', 'confirmed') AND a.deleted_at IS NULL
ORDER BY a.starts, c.full_name
''';

  static const String _tickets =
      '''
SELECT t.id, t.appointment_id, t.branch_id, t.doctor_id, t.contact_id, t.date, t.ticket_no,
       t.due_key, t.urgent, t.booked_on_time, t.pinned, t.status, t.arrived_at, t.called_at,
       t.in_room_at, t.done_at, t.booking_no, t.late_reason, t.miss_count, c.full_name AS patient_name, c.alert_kinds AS alert_kinds,
       a.starts AS booked_starts, t.covered_for_doctor_id, cf.name AS covered_for_name
FROM ${Tables.queueTickets} t
LEFT JOIN ${Tables.contacts} c ON c.id = t.contact_id
LEFT JOIN ${Tables.appointments} a ON a.id = t.appointment_id
LEFT JOIN ${Tables.doctors} cf ON cf.id = t.covered_for_doctor_id
''';

  /// A branch's tickets of a day (every stage), for the queue screen.
  static const String tickets =
      "$_tickets WHERE t.branch_id = ? AND t.date = ? AND t.deleted_at IS NULL AND t.status <> 'undone' "
      'ORDER BY t.due_key';

  /// One doctor's live tickets of a day (inside a transaction).
  static const String doctorTickets =
      "$_tickets WHERE t.doctor_id = ? AND t.date = ? AND t.deleted_at IS NULL AND t.status <> 'undone'";

  /// One ticket (every stage), for a correction.
  static const String ticket = '$_tickets WHERE t.id = ?';

  /// Today's changes to the queue, without the routine steps (called, went in, done): moves,
  /// urgent, not here, left, doctor changes and corrections.
  static const String moves =
      '''
SELECT m.id, m.ticket_id, m.action, m.reason_code, m.reason_text, m.moved_by, m.at, m.undoes,
       t.ticket_no, c.full_name AS patient_name, (CASE WHEN COALESCE(mem.is_system, 0) = 1 THEN '${SystemMember.nameMarker}' ELSE mem.display_name END) AS moved_by_name
FROM ${Tables.queueMoves} m
JOIN ${Tables.queueTickets} t ON t.id = m.ticket_id
LEFT JOIN ${Tables.contacts} c ON c.id = t.contact_id
LEFT JOIN ${Tables.members} mem ON mem.id = m.moved_by
WHERE t.branch_id = ? AND t.date = ? AND m.action NOT IN ('called', 'went_in', 'done')
ORDER BY m.at DESC
''';
}
