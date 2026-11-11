/// Makes text comparable for search (research R4). The same function is used when a
/// patient is saved and on what the user types, so spelling variants still match.
abstract class SearchNormalizer {
  static final RegExp _diacritics = RegExp('[ً-ٰٟـ]');
  static final RegExp _spaces = RegExp(r'\s+');

  static const Map<String, String> _letters = <String, String>{
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ٱ': 'ا',
    'ة': 'ه',
    'ى': 'ي',
    'ؤ': 'و',
    'ئ': 'ي',
  };

  /// Arabic-Indic (٠-٩) and Persian (۰-۹) digits to Western digits.
  static String westernDigits(String input) {
    final StringBuffer out = StringBuffer();
    for (final int rune in input.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        out.writeCharCode(0x30 + rune - 0x0660);
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        out.writeCharCode(0x30 + rune - 0x06F0);
      } else {
        out.writeCharCode(rune);
      }
    }
    return out.toString();
  }

  static String normalize(String input) {
    String s = westernDigits(input).toLowerCase().replaceAll(_diacritics, '');
    _letters.forEach((String from, String to) => s = s.replaceAll(from, to));
    return s.replaceAll(_spaces, ' ').trim();
  }

  /// The stored search column: name, phone digits (international and national) and code.
  static String buildSearchText({
    required String fullName,
    required String code,
    required Iterable<String?> phones,
  }) {
    final List<String> parts = <String>[normalize(fullName)];
    for (final String? p in phones) {
      if (p == null || p.isEmpty) {
        continue;
      }
      final String digits = p.replaceAll(RegExp(r'\D'), '');
      parts.add(digits);
      // Egyptian numbers are also typed in national form: 20101... -> 0101...
      if (digits.startsWith('20') && digits.length > 10) {
        parts.add('0${digits.substring(2)}');
      }
    }
    parts.add(code.toLowerCase());
    return parts.join(' ');
  }
}
