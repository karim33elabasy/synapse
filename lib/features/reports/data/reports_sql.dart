import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/tables.dart';

/// The reports' SQL over the local tables (specs/015 R8). A money row's day is its cash day's date,
/// or the date of `paid_at` when it has none (the same as the month page, slice 014).
abstract class ReportsSql {
  static const String _payCols =
      'p.id, p.branch_id, p.amount_minor, '
      'COALESCE(p.payment_method_id, o.payment_method_id) AS method_id, m.kind AS method_kind, '
      'COALESCE(p.invoice_id, o.invoice_id) AS invoice_id ';
  static const String _payJoins =
      'LEFT JOIN ${Tables.payments} o ON o.id = p.reverses_payment_id '
      'LEFT JOIN ${Tables.paymentMethods} m ON m.id = COALESCE(p.payment_method_id, o.payment_method_id) ';

  /// Income: payments, deposits, opening balances and refunds (a refund takes the method and the
  /// invoice of the payment it reverses). Credit moved onto an invoice is not new money. Two parts so
  /// both use an index: rows of the period's cash days (`?`, `?`), and rows with no cash day here
  /// by `paid_at` (`?` from, `?` the day after the last). [branch] adds `AND p.branch_id = ?` to
  /// each part.
  static String payments({required bool branch}) {
    final String b = branch ? ' AND p.branch_id = ?' : '';
    return 'SELECT $_payCols, d.business_date AS day FROM ${Tables.cashDays} d '
        'JOIN ${Tables.payments} p ON p.cash_day_id = d.id $_payJoins'
        "WHERE d.business_date BETWEEN ? AND ? AND p.kind <> 'credit_use'$b "
        'UNION ALL '
        'SELECT $_payCols, substr(p.paid_at, 1, 10) AS day FROM ${Tables.payments} p $_payJoins'
        "WHERE p.paid_at >= ? AND p.paid_at < ? AND p.kind <> 'credit_use'$b "
        'AND NOT EXISTS (SELECT 1 FROM ${Tables.cashDays} d WHERE d.id = p.cash_day_id)';
  }

  /// The lines of the invoices whose ids are in the JSON array `?`.
  static const String linesOf =
      'SELECT l.id, l.invoice_id, l.total_minor, l.qty, l.doctor_id, l.item_id, ci.department_id AS category_id '
      'FROM ${Tables.invoiceLines} l LEFT JOIN ${Tables.catalogItems} ci ON ci.id = l.item_id '
      'WHERE l.invoice_id IN (SELECT value FROM json_each(?))';

  static const String expenses =
      'SELECT e.spent_at AS day, e.branch_id, e.amount_minor, e.category_id, c.name_i18n '
      'FROM ${Tables.expenses} e LEFT JOIN ${Tables.expenseCategories} c ON c.id = e.category_id '
      'WHERE e.spent_at BETWEEN ? AND ?';

  /// What left the drawer for a doctor (amount − withholding; a reversal brings it back), as in
  /// `v_cash_day`.
  static const String _doctorCash =
      'COALESCE((SELECT SUM(CASE WHEN dm.amount_minor > 0 THEN dm.amount_minor - dm.withholding_minor '
      'ELSE dm.amount_minor + dm.withholding_minor END) FROM ${Tables.doctorMoney} dm WHERE dm.cash_day_id = d.id), 0)';

  static const String _expected =
      '(d.opening_minor '
      '+ COALESCE((SELECT SUM(p.amount_minor) FROM ${Tables.payments} p JOIN ${Tables.paymentMethods} m '
      "ON m.id = p.payment_method_id WHERE p.cash_day_id = d.id AND m.kind = 'cash'), 0) "
      '- COALESCE((SELECT SUM(t.amount_minor) FROM ${Tables.cashTransfers} t WHERE t.cash_day_id = d.id), 0) '
      '- COALESCE((SELECT SUM(e.amount_minor) FROM ${Tables.expenses} e WHERE e.cash_day_id = d.id), 0) '
      '- $_doctorCash)';

  static const String _late =
      '(CASE WHEN c.server_received_at IS NULL THEN 0 ELSE '
      '(SELECT COUNT(*) FROM ${Tables.payments} p WHERE p.cash_day_id = d.id AND p.server_received_at > c.server_received_at) '
      '+ (SELECT COUNT(*) FROM ${Tables.cashTransfers} t WHERE t.cash_day_id = d.id '
      'AND t.server_received_at > c.server_received_at) '
      '+ (SELECT COUNT(*) FROM ${Tables.expenses} e WHERE e.cash_day_id = d.id AND e.server_received_at > c.server_received_at) '
      '+ (SELECT COUNT(*) FROM ${Tables.doctorMoney} dm WHERE dm.cash_day_id = d.id '
      'AND dm.server_received_at > c.server_received_at) END)';

  /// Each drawer's day with its latest closing.
  static const String cashDays =
      'SELECT d.id, d.business_date AS day, d.branch_id, d.opening_minor, dev.name AS device_name, '
      'dev.code AS device_code, c.closed_at, c.counted_minor, c.expected_minor AS closing_expected, '
      'c.difference_minor, $_expected AS live_expected, $_late AS late_count '
      'FROM ${Tables.cashDays} d LEFT JOIN ${Tables.devices} dev ON dev.id = d.device_id '
      'LEFT JOIN ${Tables.cashDayClosings} c ON c.id = (SELECT c2.id FROM ${Tables.cashDayClosings} c2 '
      'WHERE c2.cash_day_id = d.id ORDER BY c2.closed_at DESC LIMIT 1) '
      'WHERE d.business_date BETWEEN ? AND ?';

  /// Branch days from a date on, with how many drawers there were and how many are closed.
  static const String daysClosed =
      'SELECT d.branch_id, d.business_date AS day, COUNT(*) AS n, '
      'SUM(CASE WHEN EXISTS (SELECT 1 FROM ${Tables.cashDayClosings} c WHERE c.cash_day_id = d.id) '
      'THEN 1 ELSE 0 END) AS closed '
      'FROM ${Tables.cashDays} d WHERE d.business_date >= ? GROUP BY d.branch_id, d.business_date';

  static const String debts =
      'SELECT i.id, i.contact_id, substr(i.issued_at, 1, 10) AS day, i.total_minor, '
      '(SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.invoice_id = i.id) AS paid, '
      'ct.full_name, ct.phone_e164 '
      'FROM ${Tables.invoices} i LEFT JOIN ${Tables.contacts} ct ON ct.id = i.contact_id '
      'WHERE i.issued_at < ? '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id)';

  static const String visits =
      'SELECT v.contact_id, substr(v.visited_at, 1, 10) AS day, v.branch_id, v.doctor_id, ct.source, '
      '(SELECT MIN(substr(v2.visited_at, 1, 10)) FROM ${Tables.visits} v2 '
      'WHERE v2.contact_id = v.contact_id AND v2.deleted_at IS NULL) AS first_day '
      'FROM ${Tables.visits} v LEFT JOIN ${Tables.contacts} ct ON ct.id = v.contact_id '
      'WHERE v.deleted_at IS NULL AND v.visited_at >= ? AND v.visited_at < ?';

  static const String appointments =
      'SELECT a.date, a.starts, a.status, a.doctor_id, a.branch_id FROM ${Tables.appointments} a '
      // A website request (specs/024) is not a booking until confirmed; a declined or expired one never was.
      'WHERE a.deleted_at IS NULL AND ${ApptStates.isBookingA} AND a.date BETWEEN ? AND ?';

  static const String serviceLines =
      'SELECT l.qty, l.total_minor, l.item_id, ci.department_id AS category_id, l.doctor_id '
      'FROM ${Tables.invoiceLines} l JOIN ${Tables.invoices} i ON i.id = l.invoice_id '
      'LEFT JOIN ${Tables.catalogItems} ci ON ci.id = l.item_id '
      'WHERE i.issued_at >= ? AND i.issued_at < ? '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id)';

  static const String audit =
      'SELECT a.at, a.entity, a.action, a.actor_member_id, a.reason FROM ${Tables.auditLog} a '
      'WHERE a.at >= ? AND a.at < ?';

  /// Reads one row of every table the reports read, so a change to any of them works them out again.
  static const String changes =
      'SELECT (SELECT 1 FROM ${Tables.payments} LIMIT 1) AS a, (SELECT 1 FROM ${Tables.invoices} LIMIT 1) AS b, '
      '(SELECT 1 FROM ${Tables.invoiceLines} LIMIT 1) AS c, (SELECT 1 FROM ${Tables.invoiceVoids} LIMIT 1) AS d, '
      '(SELECT 1 FROM ${Tables.expenses} LIMIT 1) AS e, (SELECT 1 FROM ${Tables.cashDays} LIMIT 1) AS f, '
      '(SELECT 1 FROM ${Tables.cashDayClosings} LIMIT 1) AS g, (SELECT 1 FROM ${Tables.cashTransfers} LIMIT 1) AS h, '
      '(SELECT 1 FROM ${Tables.visits} LIMIT 1) AS i, (SELECT 1 FROM ${Tables.appointments} LIMIT 1) AS j, '
      '(SELECT 1 FROM ${Tables.auditLog} LIMIT 1) AS k, (SELECT 1 FROM ${Tables.doctorEarnings} LIMIT 1) AS l, '
      '(SELECT 1 FROM ${Tables.doctorMoney} LIMIT 1) AS m, (SELECT 1 FROM ${Tables.doctorShiftsWorked} LIMIT 1) AS n, '
      '(SELECT 1 FROM ${Tables.doctorPayPlans} LIMIT 1) AS o';
}
