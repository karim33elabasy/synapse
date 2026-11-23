import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/inbox_strings.dart';

/// The server has no such action yet (`wa-send` answered 404): said in plain words, not as an error.
class NotAvailableYetFailure extends Failure {
  const NotAvailableYetFailure()
    : super(errorMessage: 'not_available_yet', messageKey: InboxStrings.settingsNotAvailable);
}
