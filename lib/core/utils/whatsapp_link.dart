/// The one link the app uses to open a WhatsApp chat: WhatsApp Web in the browser.
///
/// The owner's decision (2026-11-25): never rely on the WhatsApp desktop app being installed; every
/// "Open in WhatsApp" opens https://web.whatsapp.com/send with the number and the prepared text.
abstract final class WhatsappLink {
  /// `https://web.whatsapp.com/send?phone=<digits>&text=<text>`, or null when [phone] has no digits.
  /// [phone] may hold `+`, spaces or dashes; only its digits are kept (country code included).
  static Uri? web(String phone, {String text = ''}) {
    final String digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return null;
    }
    return Uri.https('web.whatsapp.com', '/send', <String, String>{
      'phone': digits,
      if (text.isNotEmpty) 'text': text,
    });
  }
}
