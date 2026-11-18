import 'package:synapse/core/tts/domain/rules/arabic_text.dart';

/// Numbers as words for the speaker ("غرفة رقم ٣" → "غرفة رقم ثَلَاثَة"), fully diacritized so
/// the voice reads them right. Counted as a plain number (the masculine form said after "رقم"),
/// 0 to 999,999.
abstract class ArabicNumbers {
  static const List<String> _ones = <String>[
    'صِفْر',
    'وَاحِد',
    'اِثْنَيْن',
    'ثَلَاثَة',
    'أَرْبَعَة',
    'خَمْسَة',
    'سِتَّة',
    'سَبْعَة',
    'ثَمَانِيَة',
    'تِسْعَة',
    'عَشَرَة',
    'أَحَدَ عَشَر',
    'اِثْنَا عَشَر',
    'ثَلَاثَةَ عَشَر',
    'أَرْبَعَةَ عَشَر',
    'خَمْسَةَ عَشَر',
    'سِتَّةَ عَشَر',
    'سَبْعَةَ عَشَر',
    'ثَمَانِيَةَ عَشَر',
    'تِسْعَةَ عَشَر',
  ];

  static const List<String> _tens = <String>[
    '',
    '',
    'عِشْرِين',
    'ثَلَاثِين',
    'أَرْبَعِين',
    'خَمْسِين',
    'سِتِّين',
    'سَبْعِين',
    'ثَمَانِين',
    'تِسْعِين',
  ];

  static const List<String> _hundreds = <String>[
    '',
    'مِئَة',
    'مِئَتَيْن',
    'ثَلَاثُمِئَة',
    'أَرْبَعُمِئَة',
    'خَمْسُمِئَة',
    'سِتُّمِئَة',
    'سَبْعُمِئَة',
    'ثَمَانِمِئَة',
    'تِسْعُمِئَة',
  ];

  static const String _and = 'وَ';

  /// The words for [n] (0 ≤ n ≤ 999,999); null when out of range.
  static String? words(int n) {
    if (n < 0 || n > 999999) {
      return null;
    }
    if (n < 1000) {
      return _below1000(n);
    }
    final int th = n ~/ 1000;
    final int rest = n % 1000;
    final String thousands = switch (th) {
      1 => 'أَلْف',
      2 => 'أَلْفَيْن',
      >= 3 && <= 10 => '${_ones[th]} آلَاف',
      _ => '${_below1000(th)} أَلْف',
    };
    return rest == 0 ? thousands : '$thousands $_and${_below1000(rest)}';
  }

  static String _below1000(int n) {
    if (n < 20) {
      return _ones[n];
    }
    if (n < 100) {
      final int t = n ~/ 10;
      final int o = n % 10;
      return o == 0 ? _tens[t] : '${_ones[o]} $_and${_tens[t]}';
    }
    final int h = n ~/ 100;
    final int rest = n % 100;
    return rest == 0 ? _hundreds[h] : '${_hundreds[h]} $_and${_below1000(rest)}';
  }

  /// Replaces every run of digits (western or Arabic-Indic) in [text] with its words. A number
  /// joined to letters ("A12") is split from them first.
  static String spellOut(String text) {
    final String s = ArabicText.westernDigits(text);
    return s.replaceAllMapped(RegExp(r'\d+'), (Match m) {
      final String digits = m[0]!;
      final int? n = int.tryParse(digits);
      final String? w = n == null || digits.length > 6 ? null : words(n);
      final String spoken = w ?? digits.split('').map((String d) => _ones[int.parse(d)]).join(' ');
      final bool before = m.start > 0 && !RegExp(r'\s').hasMatch(s[m.start - 1]);
      final bool after = m.end < s.length && !RegExp(r'\s').hasMatch(s[m.end]);
      return '${before ? ' ' : ''}$spoken${after ? ' ' : ''}';
    });
  }
}
