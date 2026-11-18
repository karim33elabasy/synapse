import 'package:synapse/core/region/call_settings.dart';

/// The sentence the receptionist reads aloud ("Mr Mohamed Ahmed, please go in to Dr Hala – Room
/// 2"), built from the owner's template (pure).
///
/// Placeholders: `{title}` (Mr / Mrs, empty for a child or when the gender is not set), `{name}`,
/// `{please}` (the verb in the patient's gender: اتفضل / اتفضلي), `{doctor}`, `{room}` and
/// `{ticket}`. A placeholder with nothing to put in is dropped with the comma or dash beside it.
abstract class CallSentence {
  /// Below this age the patient is called by name only, without Mr / Mrs.
  static const int childUnder = 12;

  static const List<String> placeholders = <String>[
    'title',
    'name',
    'please',
    'doctor',
    'room',
    'ticket',
  ];

  static bool isChild(DateTime? birthDate, DateTime today) {
    if (birthDate == null) {
      return false;
    }
    int age = today.year - birthDate.year;
    if (today.month < birthDate.month ||
        (today.month == birthDate.month && today.day < birthDate.day)) {
      age--;
    }
    return age >= 0 && age < childUnder;
  }

  /// The name as the clinic chose to call it: the first name, the first two, or all of it.
  static String name(String full, CallNameStyle style) {
    final List<String> parts = full
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return '';
    }
    return switch (style) {
      CallNameStyle.first => parts.first,
      CallNameStyle.two => parts.take(2).join(' '),
      CallNameStyle.full => parts.join(' '),
    };
  }

  /// A room stored as a bare number reads "Room 2"; anything else ("Clinic B") stays as written.
  static String room(String? room, String Function(String number) numbered) {
    final String r = (room ?? '').trim();
    if (r.isEmpty) {
      return '';
    }
    return RegExp(r'^[0-9٠-٩]+$').hasMatch(r) ? numbered(r) : r;
  }

  static final RegExp _sep = RegExp(r'[,،:–—\-]');

  /// Fills [template] with [values] and tidies what an empty value leaves behind.
  static String fill(String template, Map<String, String> values) {
    String s = template;
    for (final String k in placeholders) {
      s = s.replaceAll('{$k}', (values[k] ?? '').trim());
    }
    s = s.replaceAll(RegExp(r'[ \t]+'), ' ');
    // A separator with nothing after it, or two in a row, or one at the start.
    String before;
    do {
      before = s;
      s = s
          .replaceAllMapped(
            RegExp(r'\s*([,،:–—\-])\s*([,،:–—\-])'),
            (Match m) => _strong(m[1]!, m[2]!),
          )
          .replaceAll(RegExp(r'^\s*[,،:–—\-]\s*'), '')
          .replaceAll(RegExp(r'\s*[,،:–—\-]\s*$'), '');
    } while (s != before);
    // No space before a comma.
    s = s.replaceAllMapped(RegExp(r'\s+([,،])'), (Match m) => m[1]!);
    return s.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }

  /// Of two separators left next to each other, keep the comma (it reads as a pause).
  static String _strong(String a, String b) {
    final String keep = ',،'.contains(a) ? a : (',،'.contains(b) ? b : a);
    return _sep.hasMatch(keep) && ',،'.contains(keep) ? '$keep ' : ' $keep ';
  }
}
