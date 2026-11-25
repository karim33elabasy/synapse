import 'package:synapse/core/utils/whatsapp_link.dart';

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

  /// The WhatsApp link for a manual message: WhatsApp Web in the browser only (owner decision
  /// 2026-11-25: the desktop app is never assumed to be installed).
  static List<Uri> whatsappLinks(String phone, String text) {
    final Uri? web = WhatsappLink.web(phone, text: text);
    return web == null ? const <Uri>[] : <Uri>[web];
  }

  /// A media preview the server writes when there is no caption: `[image]`, `[audio]`…
  static final RegExp mediaPreview = RegExp(r'^\[(image|audio|video|document|button|other)\]$');
}
