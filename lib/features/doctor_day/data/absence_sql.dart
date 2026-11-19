import 'package:synapse/core/db/cols/absence_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// The reads of the absence record and its affected list (specs/011 US1).
abstract class AbsenceSql {
  static const String _cols =
      'id, ${DoctorAbsencesCols.doctorId}, ${DoctorAbsencesCols.branchIds}, '
      '${DoctorAbsencesCols.fromDate}, ${DoctorAbsencesCols.toDate}, '
      '${DoctorAbsencesCols.fromMin}, ${DoctorAbsencesCols.toMin}, ${DoctorAbsencesCols.periodId}, '
      '${DoctorAbsencesCols.reasonCode}, ${DoctorAbsencesCols.reasonText}, '
      '${DoctorAbsencesCols.defaultSubstituteId}, ${DoctorAbsencesCols.state}, '
      '${DoctorAbsencesCols.endedAt}, ${DoctorAbsencesCols.endedReason}, ${CommonCols.createdAt}';

  /// One absence (`[id]`).
  static const String one =
      'SELECT $_cols FROM ${Tables.doctorAbsences} WHERE id = ? AND ${CommonCols.deletedAt} IS NULL';

  /// A doctor's absences that end today or later, the nearest first (`[doctorId, today]`).
  static const String ofDoctor =
      'SELECT $_cols FROM ${Tables.doctorAbsences} '
      'WHERE ${DoctorAbsencesCols.doctorId} = ? AND ${DoctorAbsencesCols.toDate} >= ? '
      'AND ${CommonCols.deletedAt} IS NULL '
      'ORDER BY ${DoctorAbsencesCols.fromDate}, ${DoctorAbsencesCols.fromMin} LIMIT 50';

  /// Every booking of a doctor from a day to a day that is still to be seen or here now, with the
  /// patient, phones, service, branch, ticket and what was paid, net of refunds, on bills that are
  /// not voided (`[doctorId, from, to]`).
  static const String candidates =
      '''
SELECT a.id, a.doctor_id, a.branch_id, a.date, a.starts, a.ends, a.period_id, a.booking_no,
       a.status, a.booking_mode, a.contact_id,
       c.full_name, c.phone_e164, c.phone2,
       i.name AS service_name, b.name AS branch_name,
       t.id AS ticket_id, t.status AS ticket_status, t.ticket_no,
       (SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p
        JOIN ${Tables.invoices} v ON v.id = p.invoice_id
        WHERE v.appointment_id = a.id AND p.kind = 'payment'
          AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} x WHERE x.invoice_id = v.id))
     + (SELECT COALESCE(SUM(r.amount_minor), 0) FROM ${Tables.payments} r
        JOIN ${Tables.payments} p ON p.id = r.reverses_payment_id
        JOIN ${Tables.invoices} v ON v.id = p.invoice_id
        WHERE v.appointment_id = a.id
          AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} x WHERE x.invoice_id = v.id)) AS paid,
       (SELECT v.currency FROM ${Tables.invoices} v WHERE v.appointment_id = a.id LIMIT 1) AS currency
FROM ${Tables.appointments} a
LEFT JOIN ${Tables.contacts} c ON c.id = a.contact_id
LEFT JOIN ${Tables.catalogItems} i ON i.id = a.item_id
LEFT JOIN ${Tables.branches} b ON b.id = a.branch_id
LEFT JOIN ${Tables.queueTickets} t ON t.appointment_id = a.id AND t.deleted_at IS NULL
WHERE a.doctor_id = ? AND a.date >= ? AND a.date <= ? AND a.deleted_at IS NULL
  AND a.status IN ('booked', 'confirmed', 'arrived', 'in_room')
ORDER BY a.date, a.starts
LIMIT 2000
''';

  /// A doctor's live periods, for the windows of period bookings (`[doctorId]`).
  static const String periods =
      'SELECT id, starts, ends FROM ${Tables.doctorPeriods} '
      'WHERE doctor_id = ? AND ${CommonCols.deletedAt} IS NULL';

  /// A doctor's branch list (JSON text; null = every branch) (`[doctorId]`).
  static const String doctorBranches = 'SELECT branch_ids FROM ${Tables.doctors} WHERE id = ?';

  /// Every active branch of the clinic.
  static const String allBranches = 'SELECT id FROM ${Tables.branches} WHERE is_active = 1';
}
