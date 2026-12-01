import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/tables.dart';

/// The Today board's counts (specs/011, first slice).
abstract class DoctorDaySql {
  /// Each doctor's places taken on a day at a branch: live bookings and website requests that hold a real
  /// place (`[branchId, date]`, specs/024 FR-034a).
  static const String booked =
      'SELECT doctor_id, COUNT(*) AS n FROM ${Tables.appointments} '
      'WHERE branch_id = ? AND date = ? AND ${ApptStates.takesPlaceBare} '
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

  /// Whether a row already exists, with its status and first blocking time (`[id]`).
  static const String statusRow =
      'SELECT id, status, blocked_since, deleted_at FROM ${Tables.doctorDayStatus} WHERE id = ?';

  /// The payments of a booking's bills that are not voided, with what was already given back
  /// (`[appointmentId]`).
  static const String paidOfAppointment =
      '''
SELECT p.id, p.invoice_id, p.amount_minor, p.payment_method_id, p.currency,
       (SELECT COALESCE(-SUM(r.amount_minor), 0) FROM ${Tables.payments} r
        WHERE r.reverses_payment_id = p.id) AS refunded
FROM ${Tables.payments} p
JOIN ${Tables.invoices} i ON i.id = p.invoice_id
WHERE i.appointment_id = ? AND p.kind = 'payment'
  AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id)
ORDER BY p.paid_at
''';

  /// The bills of a booking that are not voided (`[appointmentId]`).
  static const String liveInvoicesOfAppointment =
      'SELECT i.id, i.currency, i.contact_id FROM ${Tables.invoices} i WHERE i.appointment_id = ? '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id) '
      'ORDER BY i.issued_at';

  /// The credit rows written with one receipt (`[receiptNo]`), with what was already given back.
  static const String depositsOfReceipt =
      '''
SELECT p.id, p.amount_minor, p.payment_method_id,
       (SELECT COALESCE(-SUM(r.amount_minor), 0) FROM ${Tables.payments} r
        WHERE r.reverses_payment_id = p.id) AS refunded
FROM ${Tables.payments} p WHERE p.receipt_no = ? AND p.kind = 'deposit'
''';
}
