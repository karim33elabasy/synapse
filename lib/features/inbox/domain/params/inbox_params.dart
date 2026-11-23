/// A reply typed in the composer. [clientId] is made once per tap of Send, so trying the same
/// message again is the same row on the server.
class ReplyParams {
  const ReplyParams({required this.conversationId, required this.clientId, required this.text});

  final String conversationId;
  final String clientId;
  final String text;
}

/// A failed message sent again; [clientId] is new.
class ResendParams {
  const ResendParams({required this.messageId, required this.clientId});

  final String messageId;
  final String clientId;
}

class TagParams {
  const TagParams({required this.contactId, required this.tagId, this.days});

  final String contactId;
  final String tagId;

  /// A temporary tag's days; null keeps the tag's own default.
  final int? days;
}

class DoNotMessageParams {
  const DoNotMessageParams({required this.contactId, required this.value});

  final String contactId;
  final bool value;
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
  final String conversationId;
  final String contactId;

  /// E.164.
  final String phone;
  final String text;
}

class FinishManualParams {
  const FinishManualParams({required this.messageId, required this.sent});

  final String messageId;

  /// False: the number has no WhatsApp.
  final bool sent;
}
