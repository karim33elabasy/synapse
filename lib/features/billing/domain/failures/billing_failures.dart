import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/billing_strings.dart';

/// Visit and money refusals. Each carries its own message key; nothing was written.
class NoServiceFailure extends Failure {
  const NoServiceFailure()
    : super(errorMessage: 'no_service', messageKey: BillingStrings.errNoService);
}

class PriceMissingFailure extends Failure {
  const PriceMissingFailure(this.itemId)
    : super(errorMessage: 'price_missing', messageKey: BillingStrings.errPriceMissing);

  final String itemId;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey, itemId];
}

class OverDiscountLimitFailure extends Failure {
  const OverDiscountLimitFailure(this.maxPct)
    : super(errorMessage: 'over_discount_limit', messageKey: BillingStrings.errOverLimit);

  final int maxPct;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey, maxPct];
}

class NeedsRefundFailure extends Failure {
  const NeedsRefundFailure(this.itemIds)
    : super(errorMessage: 'needs_refund', messageKey: BillingStrings.errNeedsRefund);

  final List<String> itemIds;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey, itemIds];
}

class ReferenceRequiredFailure extends Failure {
  const ReferenceRequiredFailure()
    : super(errorMessage: 'reference_required', messageKey: BillingStrings.errReferenceRequired);
}

class MethodOffFailure extends Failure {
  const MethodOffFailure()
    : super(errorMessage: 'method_off', messageKey: BillingStrings.errMethodOff);
}

class NothingOwedFailure extends Failure {
  const NothingOwedFailure()
    : super(errorMessage: 'nothing_owed', messageKey: BillingStrings.errNothingOwed);
}

/// The instalment a collection was meant for is already collected (a second press, or another PC got there).
class InstalmentCollectedFailure extends Failure {
  const InstalmentCollectedFailure()
    : super(
        errorMessage: 'instalment_collected',
        messageKey: BillingStrings.errInstalmentCollected,
      );
}

/// A cash refund above what the open day's drawer should hold (QA2 F58): pay it from another account instead.
class RefundAboveDrawerFailure extends Failure {
  const RefundAboveDrawerFailure(this.drawerMinor)
    : super(errorMessage: 'refund_above_drawer', messageKey: BillingStrings.errRefundAboveDrawer);

  final int drawerMinor;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey, drawerMinor];
}

class HasPaymentsFailure extends Failure {
  const HasPaymentsFailure()
    : super(errorMessage: 'has_payments', messageKey: BillingStrings.errHasPayments);
}

class AlreadyVoidFailure extends Failure {
  const AlreadyVoidFailure()
    : super(errorMessage: 'already_void', messageKey: BillingStrings.errAlreadyVoid);
}

class RefundTooLargeFailure extends Failure {
  const RefundTooLargeFailure(this.maxMinor)
    : super(errorMessage: 'refund_too_large', messageKey: BillingStrings.errRefundTooLarge);

  final int maxMinor;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey, maxMinor];
}

class NoPermissionFailure extends Failure {
  const NoPermissionFailure()
    : super(errorMessage: 'no_permission', messageKey: BillingStrings.errNoPermission);
}

class LastCashMethodFailure extends Failure {
  const LastCashMethodFailure()
    : super(errorMessage: 'last_cash_method', messageKey: BillingStrings.errLastCashMethod);
}

class PrintFailedFailure extends Failure {
  const PrintFailedFailure()
    : super(errorMessage: 'print_failed', messageKey: BillingStrings.errPrintFailed);
}

class CannotReverseFailure extends Failure {
  const CannotReverseFailure()
    : super(errorMessage: 'cannot_reverse', messageKey: BillingStrings.errReversingFailed);
}
