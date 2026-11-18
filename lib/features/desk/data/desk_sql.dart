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
       a.device_id, a.booking_mode, a.period_id, a.booking_no, a.is_extra,
       c.full_name AS patient_name, c.phone_e164 AS patient_phone,
       d.name AS doctor_name, i.name AS service_name, p.starts AS period_starts
FROM ${Tables.appointments} a
LEFT JOIN ${Tables.doctorPeriods} p ON p.id = a.period_id
LEFT JOIN ${Tables.contacts} c ON c.id = a.contact_id
LEFT JOIN ${Tables.doctors} d ON d.id = a.doctor_id
LEFT JOIN ${Tables.catalogItems} i ON i.id = a.item_id
WHERE a.branch_id = ? AND a.date IN (?, ?) AND a.status NOT IN ('cancelled') AND a.deleted_at IS NULL
ORDER BY a.date, COALESCE(a.starts, p.starts), a.booking_no
''';

  /// A non-void invoice of the ticket's appointment (the arrival fee) or of its visit.
  static const String _billed =
      '(i.appointment_id = t.appointment_id OR i.visit_id = v.id) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} x WHERE x.invoice_id = i.id)';

  /// Everyone who left the room today, with the visit (when one is recorded), its service total,
  /// what was billed and what was paid. The patient is listed from the moment of "Out", before
  /// anything is recorded, so reception never forgets a checkout.
  static const String unpaid =
      '''
SELECT t.appointment_id, t.contact_id, t.doctor_id, t.done_at, c.full_name AS patient_name,
       v.id AS visit_id, v.visited_at,
       COALESCE((SELECT SUM(vi.qty * COALESCE(ci.default_price_minor, 0))
                   FROM ${Tables.visitItems} vi
                   LEFT JOIN ${Tables.catalogItems} ci ON ci.id = vi.item_id
                  WHERE vi.visit_id = v.id AND vi.deleted_at IS NULL), 0) AS items_total,
       (SELECT COUNT(*) FROM ${Tables.invoices} i WHERE $_billed) AS invoice_count,
       COALESCE((SELECT SUM(i.total_minor) FROM ${Tables.invoices} i WHERE $_billed), 0) AS invoice_total,
       COALESCE((SELECT SUM(p.amount_minor) FROM ${Tables.payments} p
                   JOIN ${Tables.invoices} i ON i.id = p.invoice_id
                  WHERE $_billed), 0) AS paid
FROM ${Tables.queueTickets} t
LEFT JOIN ${Tables.visits} v ON v.appointment_id = t.appointment_id AND v.deleted_at IS NULL
LEFT JOIN ${Tables.contacts} c ON c.id = t.contact_id
WHERE t.branch_id = ? AND t.date = ? AND t.status = 'done' AND t.deleted_at IS NULL
ORDER BY t.done_at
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

  /// Bookings a reminder call may be due for, between two days (cancelled and no-shows left out).
  static const String reminderAppointments =
      '''
SELECT a.id, a.branch_id, a.doctor_id, a.contact_id, a.item_id, a.kind, a.source, a.date, a.starts,
       a.ends, a.status, a.cancel_reason_code, a.cancel_reason_text, a.confirm_state, a.notes,
       a.device_id, a.booking_mode, a.period_id, a.booking_no, a.is_extra,
       c.full_name AS patient_name, c.phone_e164 AS patient_phone,
       d.name AS doctor_name, i.name AS service_name, p.starts AS period_starts
FROM ${Tables.appointments} a
LEFT JOIN ${Tables.doctorPeriods} p ON p.id = a.period_id
LEFT JOIN ${Tables.contacts} c ON c.id = a.contact_id
LEFT JOIN ${Tables.doctors} d ON d.id = a.doctor_id
LEFT JOIN ${Tables.catalogItems} i ON i.id = a.item_id
WHERE a.branch_id = ? AND a.date BETWEEN ? AND ? AND a.status NOT IN ('cancelled', 'no_show')
  AND a.deleted_at IS NULL
ORDER BY a.date, COALESCE(a.starts, p.starts)
''';

  /// The calls already made for those bookings.
  static const String reminderCalls =
      'SELECT appointment_id, rule_key, outcome, called_at FROM ${Tables.reminderCalls} '
      'WHERE branch_id = ? AND deleted_at IS NULL AND appointment_id IN '
      '(SELECT id FROM ${Tables.appointments} WHERE branch_id = ? AND date BETWEEN ? AND ?)';

  static const String orgSettings = 'SELECT settings FROM ${Tables.organizations} LIMIT 1';

  static const String myRole = 'SELECT role_id FROM ${Tables.members} WHERE id = ?';

  static const String routines =
      'SELECT * FROM ${Tables.taskRoutines} WHERE deleted_at IS NULL AND is_active = 1';

  /// Open one-off tasks up to today, and the routine days marked today.
  static const String tasks =
      'SELECT * FROM ${Tables.staffTasks} WHERE deleted_at IS NULL AND '
      "((status = 'open' AND routine_id IS NULL AND due_date <= ?) "
      'OR (routine_id IS NOT NULL AND due_date = ?))';

  static const String ticketById =
      'SELECT id, status, appointment_id, contact_id, doctor_id, date FROM ${Tables.queueTickets} WHERE id = ?';
}
