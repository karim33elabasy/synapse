import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/queue/data/datasources/queue_sql.dart';

/// The Desk queries (slice 010 T069). Tickets reuse [QueueSql.tickets].
abstract class DeskSql {
  static const String tickets = QueueSql.tickets;

  /// Doctors of a branch working today (a period today) or with a ticket / booking today.
  static const String doctors =
      '''
SELECT d.id, d.name, d.branch_ids,
       (SELECT p.room FROM ${Tables.doctorPeriods} p
         WHERE p.doctor_id = d.id AND p.branch_id = ? AND p.weekday = ? AND p.deleted_at IS NULL
         ORDER BY p.starts LIMIT 1) AS room,
       (SELECT COUNT(*) FROM ${Tables.doctorPeriods} p
         WHERE p.doctor_id = d.id AND p.branch_id = ? AND p.weekday = ? AND p.deleted_at IS NULL) AS periods_today,
       (SELECT COUNT(*) FROM ${Tables.queueTickets} t
         WHERE t.doctor_id = d.id AND t.branch_id = ? AND t.date = ? AND t.deleted_at IS NULL) AS tickets_today
FROM ${Tables.doctors} d
WHERE d.deleted_at IS NULL AND d.is_active = 1
ORDER BY d.name
''';

  static const String appointments =
      '''
SELECT a.id, a.branch_id, a.doctor_id, a.contact_id, a.item_id, a.kind, a.source, a.date, a.starts,
       a.ends, a.status, a.cancel_reason_code, a.cancel_reason_text, a.confirm_state, a.notes,
       a.device_id, c.full_name AS patient_name, c.phone_e164 AS patient_phone,
       d.name AS doctor_name, i.name AS service_name
FROM ${Tables.appointments} a
LEFT JOIN ${Tables.contacts} c ON c.id = a.contact_id
LEFT JOIN ${Tables.doctors} d ON d.id = a.doctor_id
LEFT JOIN ${Tables.catalogItems} i ON i.id = a.item_id
WHERE a.branch_id = ? AND a.date IN (?, ?) AND a.status NOT IN ('cancelled') AND a.deleted_at IS NULL
ORDER BY a.date, a.starts
''';

  /// Finished visits of the day with their service total, invoice and signed payments.
  static const String unpaid =
      '''
SELECT v.id AS visit_id, v.contact_id, v.doctor_id, v.visited_at, c.full_name AS patient_name,
       COALESCE((SELECT SUM(vi.qty * COALESCE(ci.default_price_minor, 0))
                   FROM ${Tables.visitItems} vi
                   LEFT JOIN ${Tables.catalogItems} ci ON ci.id = vi.item_id
                  WHERE vi.visit_id = v.id AND vi.deleted_at IS NULL), 0) AS items_total,
       inv.id AS invoice_id, inv.total_minor AS invoice_total,
       COALESCE((SELECT SUM(p.amount_minor) FROM ${Tables.payments} p
                  WHERE p.invoice_id = inv.id), 0) AS paid
FROM ${Tables.visits} v
LEFT JOIN ${Tables.appointments} a ON a.id = v.appointment_id
JOIN ${Tables.queueTickets} t ON t.appointment_id = v.appointment_id AND t.status = 'done' AND t.deleted_at IS NULL
LEFT JOIN ${Tables.contacts} c ON c.id = v.contact_id
LEFT JOIN ${Tables.invoices} inv ON inv.visit_id = v.id
WHERE v.branch_id = ? AND v.deleted_at IS NULL
  AND COALESCE(a.date, substr(v.visited_at, 1, 10)) = ?
''';

  static const String signals =
      'SELECT doctor_id, ready_at, cleared_at FROM ${Tables.roomSignals} '
      'WHERE branch_id = ? AND date = ? AND deleted_at IS NULL';

  static const String conflicts =
      "SELECT id, kind, doctor_id, branch_id, date, period_id, appointment_ids, detail "
      "FROM ${Tables.bookingConflicts} WHERE branch_id = ? AND date = ? AND status = 'open' AND deleted_at IS NULL";

  static const String approvals =
      "SELECT id, created_at, kind FROM ${Tables.approvals} WHERE branch_id = ? AND status = 'pending' AND deleted_at IS NULL "
      'ORDER BY created_at';

  static const String needsCompletion =
      'SELECT id FROM ${Tables.contacts} WHERE needs_completion = 1 AND deleted_at IS NULL';

  static const String syncIssues = "SELECT id FROM ${Tables.syncIssues} WHERE status = 'open'";

  static const String ticketById =
      'SELECT id, status, appointment_id, contact_id, doctor_id, date FROM ${Tables.queueTickets} WHERE id = ?';
}
