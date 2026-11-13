/// Keys for invoices, payments, balances, receipts and "To review" (`billing.*`). Placeholders: `{}` takes one value.
abstract class BillingStrings {
  static const String errNoService = 'billing.errors.no_service';
  static const String errPriceMissing = 'billing.errors.price_missing';
  static const String errOverLimit = 'billing.errors.over_limit';
  static const String errReasonRequired = 'billing.errors.reason_required';
  static const String errNeedsRefund = 'billing.errors.needs_refund';
  static const String errReferenceRequired = 'billing.errors.reference_required';
  static const String errMethodOff = 'billing.errors.method_off';
  static const String errNothingOwed = 'billing.errors.nothing_owed';
  static const String errHasPayments = 'billing.errors.has_payments';
  static const String errAlreadyVoid = 'billing.errors.already_void';
  static const String errRefundTooLarge = 'billing.errors.refund_too_large';
  static const String errNoPermission = 'billing.errors.no_permission';
  static const String errLastCashMethod = 'billing.errors.last_cash_method';
  static const String errPrintFailed = 'billing.errors.print_failed';
}
