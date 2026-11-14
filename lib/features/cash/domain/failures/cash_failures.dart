import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/cash_strings.dart';

export 'package:synapse/core/failure/failure.dart' show CashDayNotOpenFailure;

/// Cash day refusals. Each carries its own message key; nothing was written.
class ClockBehindFailure extends Failure {
  const ClockBehindFailure()
    : super(errorMessage: 'clock_behind', messageKey: CashStrings.errClockBehind);
}

class AlreadyOpenFailure extends Failure {
  const AlreadyOpenFailure()
    : super(errorMessage: 'already_open', messageKey: CashStrings.errAlreadyOpen);
}

class PreviousDayOpenFailure extends Failure {
  const PreviousDayOpenFailure(this.date)
    : super(errorMessage: 'previous_day_open', messageKey: CashStrings.errPreviousOpen);

  final String date;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey, date];
}

class OverExpectedFailure extends Failure {
  const OverExpectedFailure(this.expectedMinor)
    : super(errorMessage: 'over_expected', messageKey: CashStrings.errOverExpected);

  final int expectedMinor;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey, expectedMinor];
}

class DayAlreadyClosedFailure extends Failure {
  const DayAlreadyClosedFailure()
    : super(errorMessage: 'day_closed', messageKey: CashStrings.errDayClosed);
}

class TransferAlreadyReversedFailure extends Failure {
  const TransferAlreadyReversedFailure()
    : super(errorMessage: 'already_reversed', messageKey: CashStrings.errAlreadyReversed);
}

class CashNoPermissionFailure extends Failure {
  const CashNoPermissionFailure()
    : super(errorMessage: 'no_permission', messageKey: CashStrings.errNoPermission);
}
