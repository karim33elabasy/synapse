import 'package:synapse/core/db/tables.dart';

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
      'FROM ${Tables.invoices} i WHERE i.contact_id = ? ORDER BY i.issued_at DESC, i.number DESC';

  static const String linesOfContact =
      'SELECT l.* FROM ${Tables.invoiceLines} l '
      'JOIN ${Tables.invoices} i ON i.id = l.invoice_id WHERE i.contact_id = ? ORDER BY l.sort';

  static const String paymentsOf =
      'SELECT * FROM ${Tables.payments} WHERE contact_id = ? ORDER BY paid_at DESC, receipt_no DESC';

  /// Positive = the patient owes; negative = in credit.
  static const String balance =
      'SELECT '
      '(SELECT COALESCE(SUM(i.total_minor), 0) FROM ${Tables.invoices} i WHERE i.contact_id = ? '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id)) '
      '- (SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.contact_id = ?) '
      'AS owed';

  /// Unpaid invoices of a patient, oldest first, with what is still owed.
  static const String openInvoices =
      'SELECT i.id, i.number, i.issued_at, '
      'i.total_minor - (SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.invoice_id = i.id) AS owed '
      'FROM ${Tables.invoices} i WHERE i.contact_id = ? '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id) '
      'AND i.total_minor > (SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.invoice_id = i.id) '
      'ORDER BY i.issued_at, i.number';

  /// Invoices made for one appointment, with paid-net, void flag and lines for the visit diff.
  static const String invoicesOfAppointment =
      'SELECT i.id, i.number, i.issued_at, i.total_minor, '
      '(SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.invoice_id = i.id) AS paid_net, '
      'EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id) AS voided '
      'FROM ${Tables.invoices} i WHERE i.appointment_id = ? ORDER BY i.issued_at';

  static const String reviewFlags =
      'SELECT * FROM ${Tables.reviewFlags} ORDER BY (status = \'open\') DESC, created_at DESC';
}
