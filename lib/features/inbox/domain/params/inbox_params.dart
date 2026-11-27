import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';

/// A reply typed in the composer. [clientId] is made once per tap of Send, so trying the same
/// message again is the same row on the server.
class ReplyParams {
  const ReplyParams({
    required this.conversationId,
    required this.clientId,
    required this.text,
    this.templateId,
  });

  final String conversationId;
  final String clientId;
  final String text;

  /// A conversation message with reply buttons sent as [text] (specs/017 R5); null for plain text.
  final String? templateId;
}

/// An approved template sent when the reply window is closed (specs/017 FR-023), with the values the member saw.
class SendTemplateParams {
  const SendTemplateParams({
    required this.conversationId,
    required this.clientId,
    required this.templateId,
    required this.values,
    required this.preview,
  });

  final String conversationId;
  final String clientId;
  final String templateId;

  /// Variable → value.
  final Map<String, String> values;

  /// The text as the person will read it (the local copy shown until sync brings the real row).
  final String preview;
}

/// A failed message sent again; [clientId] is new.
class ResendParams {
  const ResendParams({required this.messageId, required this.clientId});

  final String messageId;
  final String clientId;
}

class DoNotMessageParams {
  const DoNotMessageParams({required this.contactId, required this.value, this.reason});

  final String contactId;
  final bool value;

  /// Why messages stop (asked when switching on; kept in the audit trail).
  final String? reason;
}

/// "WhatsApp on this number", set by hand on the profile (or "Has no WhatsApp" from Do now).
class WaStateParams {
  const WaStateParams({required this.contactId, required this.state});

  final String contactId;
  final WaState state;
}

class PendingPhoneParams {
  const PendingPhoneParams({required this.conversationId, required this.yes});

  final String conversationId;
  final bool yes;
}

class AttachParams {
  const AttachParams({required this.conversationId, this.contactId});

  final String conversationId;

  /// Null: someone new (a new lead).
  final String? contactId;
}

/// A message sent by hand from WhatsApp, written on this PC first.
class ManualParams {
  const ManualParams({
    required this.messageId,
    required this.conversationId,
    required this.contactId,
    required this.phone,
    required this.text,
  });

  final String messageId;

  /// Null from the profile when the person has no conversation yet: the clinic opens one when
  /// the message arrives (`record_manual_message`).
  final String? conversationId;
  final String contactId;

  /// E.164.
  final String phone;
  final String text;
}

class FinishManualParams {
  const FinishManualParams({required this.messageId, required this.sent, this.notSent = false});

  final String messageId;

  /// False: the number has no WhatsApp (unless [notSent]).
  final bool sent;

  /// "Couldn't send" (review A item 14): the message did not go, and nothing is said about the
  /// number. Only read when [sent] is false.
  final bool notSent;
}
