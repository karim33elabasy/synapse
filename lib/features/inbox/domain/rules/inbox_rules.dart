import 'package:synapse/core/utils/deterministic_id.dart';

/// Small rules of the Inbox, shared by the screen and the data layer (pure Dart).
abstract final class InboxRules {
  /// WhatsApp's longest text.
  static const int maxText = 4096;

  /// The counter appears past this many characters.
  static const int counterFrom = 3500;

  /// A trimmed reply that can be sent: 1 to [maxText] characters.
  static bool canSend(String text) {
    final int n = text.trim().length;
    return n >= 1 && n <= maxText;
  }

  /// The id of a person's tag, the same on every PC and on the server:
  /// `_uuid_v5(org || 'contact_tag|' || contact || '|' || tag)`.
  static String contactTagId(String orgId, String contactId, String tagId) =>
      DeterministicId.global('${orgId}contact_tag|$contactId|$tagId');

  /// The WhatsApp links for a manual message, in the order to try: the desktop app first, then
  /// the web link (which opens the app or WhatsApp Web).
  static List<Uri> whatsappLinks(String phone, String text) {
    final String digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return const <Uri>[];
    }
    return <Uri>[
      Uri(
        scheme: 'whatsapp',
        host: 'send',
        queryParameters: <String, String>{'phone': digits, 'text': text},
      ),
      Uri.https('wa.me', '/$digits', <String, String>{'text': text}),
    ];
  }

  /// A media preview the server writes when there is no caption: `[image]`, `[audio]`…
  static final RegExp mediaPreview = RegExp(r'^\[(image|audio|video|document|button|other)\]$');
}
