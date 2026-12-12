import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';

/// A refusal of `wa-send` the Inbox words plainly ([code] is the server's short code).
class InboxSendFailure extends Failure {
  const InboxSendFailure({required this.code, required super.messageKey})
    : super(errorMessage: 'wa_send');

  final String code;

  /// A reply that did not go for a reason other than Meta's (the bubble offers **Send again**).
  static const String sendFailed = 'send_failed';

  /// The plain words for a `wa-send` or Meta code.
  factory InboxSendFailure.of(String code) => InboxSendFailure(code: code, messageKey: keyOf(code));

  /// Whether trying the SAME message again can work. A closed window, a number that cannot get
  /// messages, a refused value or a held-back message will fail the same way (or worse, hurt the
  /// number's quality), so they offer a template or nothing instead of **Send again**.
  static bool retryable(String? code) => switch (code) {
    null || '' => true,
    'send_failed' ||
    'needs_internet' ||
    'rate_limited' ||
    'meta_130429' ||
    'meta_131056' ||
    'meta_131000' ||
    'meta_131016' ||
    'meta_131008' ||
    'meta_1' ||
    'meta_2' => true,
    _ => false,
  };

  /// The message could only go as an approved template (window closed).
  static bool needsTemplate(String? code) =>
      code == 'window_closed' || code == 'meta_131047' || code == 'meta_470';

  static String keyOf(String code) => switch (code) {
    'window_closed' || 'meta_131047' || 'meta_470' => InboxStrings.messageReasonWindow,
    'meta_131030' || 'meta_131031' => InboxStrings.messageReasonTestNumber,
    'meta_132000' ||
    'meta_132001' ||
    'meta_132005' ||
    'meta_132007' ||
    'meta_132012' ||
    'meta_132015' ||
    'meta_132016' => InboxStrings.messageReasonTemplateValues,
    'meta_131048' || 'meta_131049' => InboxStrings.messageReasonQuality,
    'meta_131051' || 'meta_131053' => InboxStrings.messageReasonUnsupported,
    'rate_limited' || 'meta_130429' || 'meta_131056' => InboxStrings.messageReasonRate,
    'do_not_message' || 'opted_out' => InboxStrings.messageReasonDoNotMessage,
    'no_whatsapp' ||
    'meta_131026' ||
    InboxFailureCodes.manualNoWhatsapp => InboxStrings.messageReasonNoWhatsapp,
    InboxFailureCodes.manualNotSent => InboxStrings.messageReasonNotSent,
    'token_expired' => InboxStrings.messageReasonTokenExpired,
    'not_connected' || 'broken' => InboxStrings.composerNotConnected,
    'needs_internet' => InboxStrings.messageReasonOffline,
    'not_ready' => InboxStrings.templateNotReady,
    'marketing_limit' => InboxStrings.templateMarketingLimit,
    'invalid_input' => InboxStrings.templateMissingValue,
    'use_template_send' => InboxStrings.templateSendAgain,
    _ => InboxStrings.messageReasonOther,
  };

  @override
  List<Object?> get props => <Object?>[code, messageKey];
}

/// Meta no longer has the file (it keeps media 7 days).
class MediaGoneFailure extends Failure {
  const MediaGoneFailure()
    : super(errorMessage: 'media_gone', messageKey: InboxStrings.messageMediaGone);
}

/// Today's manual messages are used up.
class ManualLimitFailure extends Failure {
  const ManualLimitFailure()
    : super(errorMessage: 'manual_limit', messageKey: InboxStrings.manualLimitReached);
}

abstract final class InboxFailureCodes {
  static const String manualNoWhatsapp = 'manual_no_whatsapp';
  static const String manualNotSent = 'manual_not_sent';
}

/// A refusal of **Rate now** (`ai-rate`), in plain words ([code] is the server's short code).
class RateNowFailure extends Failure {
  const RateNowFailure({required this.code, required super.messageKey})
    : super(errorMessage: 'rate_now');

  final String code;

  factory RateNowFailure.of(String code) => RateNowFailure(
    code: code,
    messageKey: switch (code) {
      'limit_reached' => AutomationStrings.ratingLimit,
      'nothing_to_rate' => AutomationStrings.ratingNothing,
      'ai_off' || 'no_key' => AutomationStrings.ratingAiOff,
      _ => InboxStrings.messageReasonOther,
    },
  );

  @override
  List<Object?> get props => <Object?>[code, messageKey];
}
