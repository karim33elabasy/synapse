/// Month-end pay orders sent to reception (review C item 20). Money stays in `doctor_money`.
abstract class DoctorPayOrdersCols {
  static const String branchId = 'branch_id';
  static const String doctorId = 'doctor_id';
  static const String kind = 'kind';
  static const String periodFrom = 'period_from';
  static const String periodTo = 'period_to';
  static const String amountMinor = 'amount_minor';
  static const String assignTo = 'assign_to';
  static const String assigneeRoleId = 'assignee_role_id';
  static const String assigneeMemberId = 'assignee_member_id';
  static const String status = 'status';
  static const String moneyId = 'money_id';
  static const String note = 'note';
  static const String doneBy = 'done_by';
  static const String doneAt = 'done_at';
}

/// Money put into the drawer, with its source and reason (review C item 20). Insert-only.
abstract class CashInsCols {
  static const String cashDayId = 'cash_day_id';
  static const String amountMinor = 'amount_minor';
  static const String source = 'source';
  static const String reason = 'reason';
  static const String movedBy = 'moved_by';
  static const String movedAt = 'moved_at';
}

/// The owner's answer to a cash-in: received it (ok) or not. Insert-only.
abstract class CashInConfirmsCols {
  static const String cashInId = 'cash_in_id';
  static const String ok = 'ok';
  static const String note = 'note';
}

/// A bill photo added after the expense was saved (review C item 18). Insert-only.
abstract class ExpenseAttachmentsCols {
  static const String expenseId = 'expense_id';
  static const String path = 'path';
}
