import 'package:synapse/core/auth/system_member.dart';

/// The cash day arithmetic as SQL, the same on the PC as `v_cash_day` is on the server (specs/006 R3).
abstract class CashSql {
  static const String _cashIn =
      'COALESCE((SELECT SUM(p.amount_minor) FROM payments p JOIN payment_methods m ON m.id = p.payment_method_id '
      "WHERE p.cash_day_id = d.id AND m.kind = 'cash' AND p.amount_minor > 0), 0)";
  static const String _cashOut =
      'COALESCE((SELECT SUM(p.amount_minor) FROM payments p JOIN payment_methods m ON m.id = p.payment_method_id '
      "WHERE p.cash_day_id = d.id AND m.kind = 'cash' AND p.amount_minor < 0), 0)";
  static const String _transfers =
      'COALESCE((SELECT SUM(t.amount_minor) FROM cash_transfers t WHERE t.cash_day_id = d.id), 0)';

  /// Money put into the drawer (review C item 20): change, or cash from the owner, safe or bank.
  static const String _added =
      'COALESCE((SELECT SUM(ci.amount_minor) FROM cash_ins ci WHERE ci.cash_day_id = d.id), 0)';

  /// Drawer expenses of the day, net of reversals (specs/014).
  static const String _expenses =
      'COALESCE((SELECT SUM(e.amount_minor) FROM expenses e WHERE e.cash_day_id = d.id), 0)';

  /// Drawer doctor money of the day (specs/015): payouts and advances, the cash that left the drawer
  /// (amount - withholding; a reversal, negative, brings back amount + withholding). As `v_cash_day`.
  static const String _doctorPayouts =
      'COALESCE((SELECT SUM(CASE WHEN dm.amount_minor > 0 THEN dm.amount_minor - dm.withholding_minor '
      'ELSE dm.amount_minor + dm.withholding_minor END) FROM doctor_money dm WHERE dm.cash_day_id = d.id), 0)';
  static const String _late =
      '(CASE WHEN c.server_received_at IS NULL THEN 0 ELSE '
      '(SELECT COUNT(*) FROM payments p WHERE p.cash_day_id = d.id AND p.server_received_at > c.server_received_at) '
      '+ (SELECT COUNT(*) FROM cash_transfers t WHERE t.cash_day_id = d.id AND t.server_received_at > c.server_received_at) '
      '+ (SELECT COUNT(*) FROM expenses e WHERE e.cash_day_id = d.id AND e.server_received_at > c.server_received_at) '
      '+ (SELECT COUNT(*) FROM doctor_money dm WHERE dm.cash_day_id = d.id AND dm.server_received_at > c.server_received_at) '
      '+ (SELECT COUNT(*) FROM cash_ins ci WHERE ci.cash_day_id = d.id AND ci.server_received_at > c.server_received_at) END)';

  /// One row per day: the day, its device, its closing (when closed) and the three sums.
  static const String dayRows =
      'SELECT d.id, d.branch_id, d.cash_account_id, d.device_id, d.business_date, d.opening_minor, '
      'd.previous_closing_minor, d.opening_difference_reason, d.opened_by, d.opened_at, d.auto_opened, '
      "dev.name AS device_name, dev.code AS device_code, (CASE WHEN COALESCE(mo.is_system, 0) = 1 THEN '${SystemMember.nameMarker}' ELSE mo.display_name END) AS opened_by_name, "
      'c.id AS closing_id, c.counted_minor, c.expected_minor AS closing_expected, c.difference_minor, '
      'c.difference_reason, c.method_totals, c.closed_by, c.closed_at, c.closed_elsewhere, '
      '$_cashIn AS cash_in, $_cashOut AS cash_out, $_transfers AS transfers, $_expenses AS expenses, '
      '$_doctorPayouts AS doctor_payouts, $_added AS cash_added, '
      '$_late AS late_count '
      'FROM cash_days d LEFT JOIN devices dev ON dev.id = d.device_id '
      'LEFT JOIN members mo ON mo.id = d.opened_by '
      'LEFT JOIN cash_day_closings c ON c.cash_day_id = d.id';

  static const String openDayOfDevice =
      '$dayRows WHERE d.device_id = ? AND c.id IS NULL '
      'ORDER BY d.business_date DESC, d.opened_at DESC LIMIT 1';

  static const String dayById = '$dayRows WHERE d.id = ?';

  static const String recentDays =
      '$dayRows ORDER BY d.business_date DESC, d.opened_at DESC LIMIT ?';

  static const String openDays =
      '$dayRows WHERE c.id IS NULL ORDER BY d.business_date DESC, d.opened_at DESC';

  static const String methodsOfDay =
      'SELECT m.id AS method_id, m.kind AS kind, COUNT(*) AS n, SUM(p.amount_minor) AS total '
      'FROM payments p JOIN payment_methods m ON m.id = p.payment_method_id '
      'WHERE p.cash_day_id = ? GROUP BY m.id, m.kind ORDER BY m.sort';

  static const String transfersOfDay =
      'SELECT * FROM cash_transfers WHERE cash_day_id = ? ORDER BY moved_at';

  /// The day's drawer expenses with their category and who recorded them (closing sheet and report).
  static const String expensesOfDay =
      'SELECT e.id, e.amount_minor, e.paid_to, e.reverses_expense_id, e.created_at, c.name_i18n, '
      "(CASE WHEN COALESCE(m.is_system, 0) = 1 THEN '${SystemMember.nameMarker}' ELSE m.display_name END) AS display_name "
      'FROM expenses e LEFT JOIN expense_categories c ON c.id = e.category_id '
      'LEFT JOIN members m ON m.id = e.recorded_by WHERE e.cash_day_id = ? ORDER BY e.created_at';

  static const String lastClosingOfDevice =
      'SELECT c.counted_minor AS counted FROM cash_day_closings c JOIN cash_days d ON d.id = c.cash_day_id '
      'WHERE d.device_id = ? ORDER BY c.closed_at DESC LIMIT 1';

  static const String accounts =
      "SELECT * FROM cash_accounts WHERE deleted_at IS NULL AND kind <> 'drawer' ORDER BY kind, name_i18n";
}
