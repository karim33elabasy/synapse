/// How a support detail is opened.
enum SupportChannel { call, whatsapp, email, link }

/// One support detail to open: a phone to call, a WhatsApp number, an email or a link.
class OpenSupportParams {
  const OpenSupportParams({required this.channel, required this.value, this.message = ''});

  final SupportChannel channel;

  /// The number, the email address or the https link.
  final String value;

  /// A ready WhatsApp text in the user's language (WhatsApp only; may be empty).
  final String message;
}
