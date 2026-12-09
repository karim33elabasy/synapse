import 'package:equatable/equatable.dart';

/// Which reply to a website booking request (specs/031 C).
enum WebReplyKind { confirmed, declined }

/// The clinic's two WhatsApp replies to website booking requests (`settings.web_replies`), Arabic and English,
/// and the links they may carry. Reception sees the message ready to send after Confirm / Decline on the Desk;
/// nothing is ever sent by itself.
class WebReplies extends Equatable {
  const WebReplies({
    this.confirm = const <String, String>{},
    this.decline = const <String, String>{},
    this.bookingLink,
    this.mapLink,
  });

  factory WebReplies.fromMap(Object? raw) {
    if (raw is! Map) {
      return const WebReplies();
    }
    Map<String, String> texts(Object? v) => <String, String>{
      if (v is Map)
        for (final MapEntry<Object?, Object?> e in v.entries)
          if ((e.key == 'ar' || e.key == 'en') &&
              e.value is String &&
              (e.value! as String).isNotEmpty)
            e.key! as String: e.value! as String,
    };
    String? link(Object? v) => v is String && linkPattern.hasMatch(v.trim()) ? v.trim() : null;
    return WebReplies(
      confirm: texts(raw['confirm']),
      decline: texts(raw['decline']),
      bookingLink: link(raw['booking_link']),
      mapLink: link(raw['map_link']),
    );
  }

  /// What `set_clinic_rules` accepts as a link.
  static final RegExp linkPattern = RegExp(r'^https://\S+$');

  /// The words reception may use in a message; each is replaced, and a line whose word has no value is left out.
  static const List<String> placeholders = <String>[
    'name',
    'patient',
    'day',
    'time',
    'doctor',
    'branch',
    'map',
    'booking',
    'reason',
    'clinic',
  ];

  static const Map<String, String> defaultConfirm = <String, String>{
    'ar':
        'أهلاً {name}،\n'
        'تم تأكيد الحجز لـ{patient} يوم {day} الساعة {time} مع {doctor}.\n'
        'المكان: {branch}\n'
        'العنوان على الخريطة: {map}\n'
        'لو حابب تغيّر الميعاد رد على الرسالة دي.\n'
        '{clinic}',
    'en':
        'Hello {name},\n'
        'The visit for {patient} is confirmed on {day} at {time} with {doctor}.\n'
        'Where: {branch}\n'
        'Map: {map}\n'
        'To change the time, just reply to this message.\n'
        '{clinic}',
  };

  static const Map<String, String> defaultDecline = <String, String>{
    'ar':
        'أهلاً {name}،\n'
        'شكرًا لطلب الحجز لـ{patient}. للأسف مش هنقدر في الميعاد ده: {reason}\n'
        'تقدر تختار ميعاد تاني من هنا: {booking}\n'
        '{clinic}',
    'en':
        'Hello {name},\n'
        'Thank you for asking to book for {patient}. Sorry, we cannot make that time: {reason}\n'
        'Please pick another time here: {booking}\n'
        '{clinic}',
  };

  final Map<String, String> confirm;
  final Map<String, String> decline;
  final String? bookingLink;
  final String? mapLink;

  /// The message of [kind] in [lang] (`ar` / `en`): the clinic's own, else the default.
  String template(WebReplyKind kind, String lang) {
    final String l = lang == 'en' ? 'en' : 'ar';
    final Map<String, String> own = kind == WebReplyKind.confirmed ? confirm : decline;
    final Map<String, String> def = kind == WebReplyKind.confirmed
        ? defaultConfirm
        : defaultDecline;
    return own[l] ?? def[l]!;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'confirm': confirm,
    'decline': decline,
    'booking_link': bookingLink,
    'map_link': mapLink,
  };

  /// [template] with each `{word}` replaced. A line holding a word without a value is left out (no map link: no
  /// "Map:" line), so the message never shows an empty slot; blank lines are squeezed.
  static String render(String template, Map<String, String?> values) {
    final RegExp word = RegExp(r'\{([a-z_]+)\}');
    final List<String> out = <String>[];
    for (final String line in template.split('\n')) {
      bool missing = false;
      final String filled = line.replaceAllMapped(word, (Match m) {
        final String key = m.group(1)!;
        if (!placeholders.contains(key)) {
          return m.group(0)!;
        }
        final String v = (values[key] ?? '').trim();
        if (v.isEmpty) {
          missing = true;
        }
        return v;
      });
      if (missing) {
        continue;
      }
      if (filled.trim().isEmpty && (out.isEmpty || out.last.trim().isEmpty)) {
        continue;
      }
      out.add(filled.trimRight());
    }
    return out.join('\n').trim();
  }

  @override
  List<Object?> get props => <Object?>[confirm, decline, bookingLink, mapLink];
}
