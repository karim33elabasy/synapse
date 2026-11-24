import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';

/// A refusal of `wa-templates` (or of Meta through it), in plain words; [code] is the server's short code.
class AutomationRemoteFailure extends Failure {
  const AutomationRemoteFailure({required this.code, required super.messageKey})
    : super(errorMessage: 'wa_templates');

  factory AutomationRemoteFailure.of(String code) =>
      AutomationRemoteFailure(code: code, messageKey: keyOf(code));

  final String code;

  /// This PC's last changes have not reached the server yet.
  static const String notUploaded = 'not_uploaded';

  static String keyOf(String code) {
    if (code.startsWith('meta_')) {
      return AutomationStrings.msgErrMeta;
    }
    return switch (code) {
      'not_connected' => AutomationStrings.msgErrNotConnected,
      'token_expired' => AutomationStrings.msgErrTokenExpired,
      'in_use' => AutomationStrings.msgErrInUse,
      'no_test_number' => AutomationStrings.msgErrNoTestNumber,
      'invalid_input' => AutomationStrings.msgErrInvalid,
      'reason_required' => AutomationStrings.ruleEnterManyReasonNeeded,
      'too_many' => AutomationStrings.ruleEnterManyCount,
      notUploaded => AutomationStrings.msgErrNotUploaded,
      _ => AutomationStrings.msgErrServer,
    };
  }

  @override
  List<Object?> get props => <Object?>[code, messageKey];
}
