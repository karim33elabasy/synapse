/// Keys for the cash day, closing, transfers and cash settings (`cash.*`). Placeholders: `{}` takes one value.
abstract class CashStrings {
  static const String errDayNotOpen = 'cash.errors.day_not_open';
  static const String errClockBehind = 'cash.errors.clock_behind';
  static const String errAlreadyOpen = 'cash.errors.already_open';
  static const String errPreviousOpen = 'cash.errors.previous_open';
  static const String errOverExpected = 'cash.errors.over_expected';
  static const String errDayClosed = 'cash.errors.day_closed';
  static const String errAlreadyReversed = 'cash.errors.already_reversed';
  static const String errNeedsReason = 'cash.errors.needs_reason';
  static const String errNoDay = 'cash.errors.no_day';
  static const String errBadAmount = 'cash.errors.bad_amount';
  static const String errBadAccount = 'cash.errors.bad_account';
  static const String errNoPermission = 'cash.errors.no_permission';
}
