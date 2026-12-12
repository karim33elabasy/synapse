import 'package:synapse/core/db/appointment_states.dart';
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
       (SELECT MIN(p.starts) FROM ${Tables.doctorPeriods} p
         WHERE p.doctor_id = d.id AND p.branch_id = ? AND p.weekday = ? AND p.deleted_at IS NULL) AS first_start,
       (SELECT MAX(p.ends) FROM ${Tables.doctorPeriods} p
         WHERE p.doctor_id = d.id AND p.branch_id = ? AND p.weekday = ? AND p.deleted_at IS NULL) AS last_end,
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
-- A website request (status `requested`) is not a booking: the Desk shows it as its request line (specs/024).
WHERE a.branch_id = ? AND a.date IN (?, ?) AND a.status NOT IN ('cancelled', '${ApptStates.requested}')
  AND a.deleted_at IS NULL
ORDER BY a.date, COALESCE(a.starts, p.starts), a.booking_no
''';

  /// A non-void invoice of the ticket's appointment (the arrival fee) or of its visit.
  static const String _billed =
      '(i.appointment_id = t.appointment_id OR i.visit_id = v.id) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} x WHERE x.invoice_id = i.id)';

  /// Everyone who left the room in the last 7 days (a visit left unbilled yesterday is a leak), with the visit (when one is recorded), its service total,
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
WHERE t.branch_id = ?1 AND t.date > date(?2, '-7 day') AND t.date <= ?2
  AND t.status = 'done' AND t.deleted_at IS NULL
  AND (v.id IS NOT NULL OR NOT EXISTS (SELECT 1 FROM ${Tables.visits} cv
                                        WHERE cv.appointment_id = t.appointment_id AND cv.deleted_at IS NOT NULL))
ORDER BY t.date, t.done_at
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

  /// Bookings a reminder call may be due for, between two days (cancelled, no-shows and website requests left out).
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
WHERE a.branch_id = ? AND a.date BETWEEN ? AND ? AND a.status NOT IN (${ApptStates.notLive})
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

  /// specs/011 R16: per open absence at the branch, the bookings still without a choice
  /// (`[today, branchId, today]`). The same rule as `AffectedFinder`, read from the day rows: the
  /// doctor (or the doctor a substitute covers for) is absent that day, inside the window (a clock
  /// time in it, or a period that overlaps it), booked or confirmed (here now only today).
  static const String absenceNeeds =
      '''
SELECT ds.absence_id AS absence_id, ab.doctor_id AS doctor_id, d.name AS doctor_name,
       COUNT(DISTINCT a.id) AS n
FROM ${Tables.doctorDayStatus} ds
JOIN ${Tables.doctorAbsences} ab ON ab.id = ds.absence_id AND ab.state = 'open' AND ab.deleted_at IS NULL
JOIN ${Tables.appointments} a ON a.branch_id = ds.branch_id AND a.date = ds.date
  AND COALESCE(a.covered_for_doctor_id, a.doctor_id) = ds.doctor_id AND a.deleted_at IS NULL
  AND (a.status IN ('booked', 'confirmed') OR (a.status = 'arrived' AND a.date = ?))
LEFT JOIN ${Tables.doctorPeriods} p ON p.id = a.period_id
LEFT JOIN ${Tables.doctors} d ON d.id = ab.doctor_id
WHERE ds.branch_id = ? AND ds.date >= ? AND ds.status = 'absent' AND ds.deleted_at IS NULL
  AND (ds.from_min IS NULL OR ds.to_min IS NULL
       OR (a.starts IS NOT NULL
           AND CAST(substr(a.starts, 1, 2) AS INTEGER) * 60 + CAST(substr(a.starts, 4, 2) AS INTEGER) >= ds.from_min
           AND CAST(substr(a.starts, 1, 2) AS INTEGER) * 60 + CAST(substr(a.starts, 4, 2) AS INTEGER) < ds.to_min)
       OR (a.starts IS NULL AND (p.id IS NULL
           OR (CAST(substr(p.starts, 1, 2) AS INTEGER) * 60 + CAST(substr(p.starts, 4, 2) AS INTEGER) < ds.to_min
               AND CAST(substr(p.ends, 1, 2) AS INTEGER) * 60 + CAST(substr(p.ends, 4, 2) AS INTEGER) > ds.from_min))))
  AND NOT EXISTS (
    SELECT 1 FROM ${Tables.absenceDecisions} x
    WHERE x.absence_id = ds.absence_id AND x.appointment_id = a.id AND x.kind <> 'keep'
      AND NOT EXISTS (SELECT 1 FROM ${Tables.absenceDecisions} r WHERE r.reverses_id = x.id))
GROUP BY ds.absence_id, ab.doctor_id, d.name
''';

  static const String ticketById =
      'SELECT id, status, appointment_id, contact_id, doctor_id, date FROM ${Tables.queueTickets} WHERE id = ?';
}
