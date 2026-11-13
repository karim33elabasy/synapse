// Column names of the cash day tables (slice 006). Keep in step with the server migrations.

abstract class CashAccountsCols {
  static const String branchId = 'branch_id';
  static const String kind = 'kind';
  static const String nameI18n = 'name_i18n';
  static const String isActive = 'is_active';
}

abstract class CashDaysCols {
  static const String branchId = 'branch_id';
  static const String cashAccountId = 'cash_account_id';
  static const String businessDate = 'business_date';
  static const String openingMinor = 'opening_minor';
  static const String previousClosingMinor = 'previous_closing_minor';
  static const String openingDifferenceReason = 'opening_difference_reason';
  static const String countDetails = 'count_details';
  static const String openedBy = 'opened_by';
  static const String openedAt = 'opened_at';
  static const String autoOpened = 'auto_opened';
}

abstract class CashDayClosingsCols {
  static const String cashDayId = 'cash_day_id';
  static const String countedMinor = 'counted_minor';
  static const String expectedMinor = 'expected_minor';
  static const String differenceMinor = 'difference_minor';
  static const String differenceReason = 'difference_reason';
  static const String methodTotals = 'method_totals';
  static const String countDetails = 'count_details';
  static const String closedBy = 'closed_by';
  static const String closedAt = 'closed_at';
  static const String closedElsewhere = 'closed_elsewhere';
}

abstract class CashTransfersCols {
  static const String cashDayId = 'cash_day_id';
  static const String fromAccountId = 'from_account_id';
  static const String toAccountId = 'to_account_id';
  static const String amountMinor = 'amount_minor';
  static const String note = 'note';
  static const String reversesTransferId = 'reverses_transfer_id';
  static const String reason = 'reason';
  static const String movedBy = 'moved_by';
  static const String movedAt = 'moved_at';
}

abstract class GuidedStepsCols {
  static const String state = 'state';
  static const String at = 'at';
}
