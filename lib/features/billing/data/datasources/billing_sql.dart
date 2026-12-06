import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/patients/data/datasources/contact_roots_sql.dart';

/// SQL for the money screens. Balances and invoice states are worked out here, never stored.
abstract class BillingSql {
  static const String methods =
      'SELECT * FROM ${Tables.paymentMethods} WHERE deleted_at IS NULL ORDER BY sort, code';

  /// Invoices with what was paid on them (payments and credit used, minus refunds) and the void row.
  static const String invoicesOf =
      'SELECT i.*, '
      '(SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.invoice_id = i.id) AS paid_net, '
      '(SELECT v.reason_text FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id) AS void_reason, '
      'EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id) AS voided '
      'FROM ${Tables.invoices} i WHERE i.contact_id IN (${ContactRoot.ids}) ORDER BY i.issued_at DESC, i.number DESC';

  static const String linesOfContact =
      'SELECT l.* FROM ${Tables.invoiceLines} l '
      'JOIN ${Tables.invoices} i ON i.id = l.invoice_id WHERE i.contact_id IN (${ContactRoot.ids}) ORDER BY l.sort';

  static const String paymentsOf =
      'SELECT * FROM ${Tables.payments} WHERE contact_id IN (${ContactRoot.ids}) ORDER BY paid_at DESC, receipt_no DESC';

  /// Positive = the patient owes; negative = in credit.
  static const String balance =
      'SELECT '
      '(SELECT COALESCE(SUM(i.total_minor), 0) FROM ${Tables.invoices} i WHERE i.contact_id IN (${ContactRoot.ids}) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id)) '
      '- (SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.contact_id IN (${ContactRoot.ids})) '
      'AS owed';

  /// Unpaid invoices of a patient, oldest first, with what is still owed.
  static const String openInvoices =
      'SELECT i.id, i.number, i.issued_at, '
      'i.total_minor - (SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.invoice_id = i.id) AS owed '
      'FROM ${Tables.invoices} i WHERE i.contact_id IN (${ContactRoot.ids}) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id) '
      'AND i.total_minor > (SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.invoice_id = i.id) '
      'ORDER BY i.issued_at, i.number';

  /// Invoices made for one appointment, with paid-net, void flag and lines for the visit diff.
  static const String invoicesOfAppointment =
      'SELECT i.id, i.number, i.issued_at, i.total_minor, '
      '(SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.invoice_id = i.id) AS paid_net, '
      'EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id) AS voided '
      'FROM ${Tables.invoices} i WHERE i.appointment_id = ? ORDER BY i.issued_at';

  // A held row (readiness D2) is not on this PC: its number and amount come from the flag.
  static const String reviewFlags =
      'SELECT f.*, '
      "COALESCE(CASE f.entity WHEN 'invoices' THEN (SELECT number FROM ${Tables.invoices} WHERE id = f.entity_id) "
      "WHEN 'payments' THEN (SELECT receipt_no FROM ${Tables.payments} WHERE id = f.entity_id) "
      "WHEN 'invoice_voids' THEN (SELECT i.number FROM ${Tables.invoices} i JOIN ${Tables.invoiceVoids} v ON v.invoice_id = i.id WHERE v.id = f.entity_id) "
      "WHEN 'cash_days' THEN (SELECT business_date FROM ${Tables.cashDays} WHERE id = f.entity_id) "
      "WHEN 'cash_day_closings' THEN (SELECT d.business_date FROM ${Tables.cashDays} d JOIN ${Tables.cashDayClosings} c ON c.cash_day_id = d.id WHERE c.id = f.entity_id) "
      "WHEN 'cash_transfers' THEN (SELECT d.business_date FROM ${Tables.cashDays} d JOIN ${Tables.cashTransfers} t ON t.cash_day_id = d.id WHERE t.id = f.entity_id) "
      "ELSE NULL END, json_extract(f.details, '\$.label'), '') AS label, "
      "COALESCE(CASE f.entity WHEN 'invoices' THEN (SELECT total_minor FROM ${Tables.invoices} WHERE id = f.entity_id) "
      "WHEN 'payments' THEN (SELECT amount_minor FROM ${Tables.payments} WHERE id = f.entity_id) "
      "WHEN 'cash_day_closings' THEN (SELECT difference_minor FROM ${Tables.cashDayClosings} WHERE id = f.entity_id) "
      "WHEN 'cash_transfers' THEN (SELECT amount_minor FROM ${Tables.cashTransfers} WHERE id = f.entity_id) ELSE NULL END, "
      "json_extract(f.details, '\$.amount_minor'), 0) AS amount_minor, "
      "(SELECT (CASE WHEN COALESCE(bm.is_system, 0) = 1 THEN '${SystemMember.nameMarker}' ELSE bm.display_name END) FROM ${Tables.members} bm WHERE bm.id = json_extract(f.details, '\$.member_id')) AS by_name "
      'FROM ${Tables.reviewFlags} f ORDER BY (f.status = \'open\') DESC, f.created_at DESC';
}
