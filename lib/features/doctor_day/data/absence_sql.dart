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
      '${DoctorAbsencesCols.endedAt}, ${DoctorAbsencesCols.endedReason}, ${DoctorAbsencesCols.kind}, '
      '${CommonCols.createdAt}';

  /// One absence (`[id]`).
  static const String one =
      'SELECT $_cols FROM ${Tables.doctorAbsences} WHERE id = ? AND ${CommonCols.deletedAt} IS NULL';

  /// A doctor's absences that end today or later, the nearest first (`[doctorId, today]`).
  static const String ofDoctor =
      'SELECT $_cols FROM ${Tables.doctorAbsences} '
      'WHERE ${DoctorAbsencesCols.doctorId} = ? AND ${DoctorAbsencesCols.toDate} >= ? '
      "AND ${CommonCols.deletedAt} IS NULL AND COALESCE(${DoctorAbsencesCols.kind}, 'absence') = 'absence' "
      'ORDER BY ${DoctorAbsencesCols.fromDate}, ${DoctorAbsencesCols.fromMin} LIMIT 50';

  /// The columns of a candidate booking: the patient, phones, service, branch, ticket and what was
  /// paid, net of refunds, on bills that are not voided.
  static const String _candidate =
      '''
SELECT a.id, a.doctor_id, a.covered_for_doctor_id, a.branch_id, a.date, a.starts, a.ends,
       a.period_id, a.booking_no, a.status, a.booking_mode, a.contact_id, a.item_id,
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
''';

  /// Every booking of a doctor from a day to a day that is still to be seen or here now: his own,
  /// and those a substitute covers for him (`[doctorId, doctorId, from, to]`).
  static const String candidates =
      '''
$_candidate
WHERE (a.doctor_id = ? OR a.covered_for_doctor_id = ?) AND a.date >= ? AND a.date <= ?
  AND a.deleted_at IS NULL AND a.status IN ('booked', 'confirmed', 'arrived', 'in_room')
ORDER BY a.date, a.starts
LIMIT 2000
''';

  /// The bookings an absence has choices for, whatever their status now (`[absenceId]`).
  static const String decided =
      '''
$_candidate
WHERE a.id IN (SELECT appointment_id FROM ${Tables.absenceDecisions} WHERE absence_id = ?)
LIMIT 2000
''';

  static const String _decisionCols =
      'id, absence_id, branch_id, appointment_id, ticket_id, contact_id, kind, '
      'substitute_doctor_id, new_appointment_id, new_doctor_id, new_date, new_starts_min, '
      'new_period_id, new_booking_no, old_price_minor, new_price_minor, was_doctor_id, was_date, '
      'was_starts_min, was_status, note, reverses_id, round, decided_at';

  /// Every choice of an absence, oldest first (`[absenceId]`).
  static const String decisions =
      'SELECT $_decisionCols FROM ${Tables.absenceDecisions} WHERE absence_id = ? '
      'ORDER BY round, decided_at LIMIT 5000';

  /// The choices of one booking in an absence (`[absenceId, appointmentId]`).
  static const String decisionsOfBooking =
      'SELECT $_decisionCols FROM ${Tables.absenceDecisions} '
      'WHERE absence_id = ? AND appointment_id = ? ORDER BY round';

  /// The bookings of an absence whose patient was told on the phone after their choice: a told
  /// call on a call item of the booking, after the booking's first choice (`[absenceId]`).
  static const String toldOfAbsence =
      '''
SELECT DISTINCT ci.appointment_id AS id FROM ${Tables.callItems} ci
JOIN ${Tables.reminderCalls} rc ON rc.call_item_id = ci.id
WHERE rc.outcome = 'reached' AND rc.deleted_at IS NULL AND ci.deleted_at IS NULL
  AND ci.appointment_id IN (SELECT appointment_id FROM ${Tables.absenceDecisions} WHERE absence_id = ?)
  AND rc.called_at >= (SELECT MIN(d.decided_at) FROM ${Tables.absenceDecisions} d
                       WHERE d.appointment_id = ci.appointment_id)
''';

  /// A told call about a booking since a time (`[appointmentId, since]`).
  static const String toldSince =
      'SELECT 1 FROM ${Tables.callItems} ci JOIN ${Tables.reminderCalls} rc ON rc.call_item_id = ci.id '
      "WHERE ci.appointment_id = ? AND rc.outcome = 'reached' AND rc.deleted_at IS NULL "
      'AND rc.called_at >= ? LIMIT 1';

  /// The live ticket of a booking (`[appointmentId]`).
  static const String ticketOf =
      'SELECT id FROM ${Tables.queueTickets} WHERE appointment_id = ? AND deleted_at IS NULL LIMIT 1';

  /// The number a booking holds (`[appointmentId]`).
  static const String bookingNoOf = 'SELECT booking_no FROM ${Tables.appointments} WHERE id = ?';

  /// A doctor's live periods, for the windows of period bookings (`[doctorId]`).
  static const String periods =
      'SELECT id, starts, ends FROM ${Tables.doctorPeriods} '
      'WHERE doctor_id = ? AND ${CommonCols.deletedAt} IS NULL';

  /// A doctor's branch list (JSON text; null = every branch) (`[doctorId]`).
  static const String doctorBranches = 'SELECT branch_ids FROM ${Tables.doctors} WHERE id = ?';

  /// Every active branch of the clinic.
  static const String allBranches = 'SELECT id FROM ${Tables.branches} WHERE is_active = 1';

  /// The open calls of an absence (`[absenceId]`).
  static const String openCallsOf =
      'SELECT id FROM ${Tables.callItems} WHERE absence_id = ? '
      "AND status = 'open' AND deleted_at IS NULL";

  /// The open calls of an absence about a day outside a new range, from today on
  /// (`[absenceId, from, to, today]`).
  static const String openCallsOutside =
      'SELECT id FROM ${Tables.callItems} WHERE absence_id = ? '
      "AND status = 'open' AND deleted_at IS NULL AND (date < ? OR date > ?) AND date >= ?";

  /// The time each booking had before a shift change pushed it, newest call first so the oldest
  /// wins when read in order (`[shiftId]`).
  static const String wasStartsOf =
      'SELECT appointment_id, was_starts_min FROM ${Tables.callItems} '
      "WHERE absence_id = ? AND change = 'later' AND deleted_at IS NULL ORDER BY created_at DESC";
}
