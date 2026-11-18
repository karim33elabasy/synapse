import 'package:synapse/core/db/tables.dart';

/// The Today board's counts (specs/011, first slice).
abstract class DoctorDaySql {
  /// Each doctor's patients of a day at a branch, not cancelled (`[branchId, date]`).
  static const String booked =
      'SELECT doctor_id, COUNT(*) AS n FROM ${Tables.appointments} '
      "WHERE branch_id = ? AND date = ? AND status NOT IN ('cancelled', 'no_show') "
      'AND deleted_at IS NULL GROUP BY doctor_id';

  /// Each doctor's queue of a day at a branch: how many wait and who is in the room
  /// (`[branchId, date]`).
  static const String queue =
      '''
SELECT t.doctor_id AS doctor_id,
       SUM(CASE WHEN t.status IN ('waiting', 'called') THEN 1 ELSE 0 END) AS waiting,
       MAX(CASE WHEN t.status = 'in_room' THEN c.full_name END) AS in_room
FROM ${Tables.queueTickets} t
LEFT JOIN ${Tables.contacts} c ON c.id = t.contact_id
WHERE t.branch_id = ? AND t.date = ? AND t.deleted_at IS NULL
GROUP BY t.doctor_id
''';

  /// One ticket's stored stage (inside a transaction).
  static const String ticketStatus = 'SELECT status FROM ${Tables.queueTickets} WHERE id = ?';

  /// Whether a row already exists (`[id]`).
  static const String statusRow = 'SELECT id FROM ${Tables.doctorDayStatus} WHERE id = ?';
}
