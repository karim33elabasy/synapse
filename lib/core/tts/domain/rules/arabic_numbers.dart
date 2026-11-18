import 'package:synapse/core/tts/domain/rules/arabic_text.dart';

/// Numbers as words for the speaker ("غرفة رقم ٣" → "غرفة رقم ثَلَاثَة"), fully diacritized so
/// the voice reads them right. Counted as a plain number (the masculine form said after "رقم"),
/// 0 to 999,999. [egyptian]: the way Egyptians count (تَلَاتَة، اِتْنِين، حِدَاشَر، خَمْسَة وِعِشْرِين)
/// below 1000; thousands stay standard.
abstract class ArabicNumbers {
  static const List<String> _onesEg = <String>[
    'صِفْر',
    'وَاحِد',
    'اِتْنِين',
    'تَلَاتَة',
    'أَرْبَعَة',
    'خَمْسَة',
    'سِتَّة',
    'سَبْعَة',
    'تَمَانْيَة',
    'تِسْعَة',
    'عَشَرَة',
    'حِدَاشَر',
    'اِتْنَاشَر',
    'تَلَاتَّاشَر',
    'أَرْبَعْتَاشَر',
    'خَمَسْتَاشَر',
    'سِتَّاشَر',
    'سَبَعْتَاشَر',
    'تَمَنْتَاشَر',
    'تِسَعْتَاشَر',
  ];

  static const List<String> _tensEg = <String>[
    '',
    '',
    'عِشْرِين',
    'تَلَاتِين',
    'أَرْبِعِين',
    'خَمْسِين',
    'سِتِّين',
    'سَبْعِين',
    'تَمَانِين',
    'تِسْعِين',
  ];

  static const List<String> _hundredsEg = <String>[
    '',
    'مِيَّة',
    'مِيتِين',
    'تُلْتُمِيَّة',
    'رُبْعُمِيَّة',
    'خُمْسُمِيَّة',
    'سُتُّمِيَّة',
    'سُبْعُمِيَّة',
    'تُمْنُمِيَّة',
    'تُسْعُمِيَّة',
  ];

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
  static String? words(int n, {bool egyptian = false}) {
    if (n < 0 || n > 999999) {
      return null;
    }
    if (n < 1000) {
      return egyptian ? _below1000Eg(n) : _below1000(n);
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

  static String _below1000Eg(int n) {
    if (n < 20) {
      return _onesEg[n];
    }
    if (n < 100) {
      final int t = n ~/ 10;
      final int o = n % 10;
      return o == 0 ? _tensEg[t] : '${_onesEg[o]} وِ${_tensEg[t]}';
    }
    final int h = n ~/ 100;
    final int rest = n % 100;
    return rest == 0 ? _hundredsEg[h] : '${_hundredsEg[h]} وِ${_below1000Eg(rest)}';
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
  static String spellOut(String text, {bool egyptian = false}) {
    final String s = ArabicText.westernDigits(text);
    return s.replaceAllMapped(RegExp(r'\d+'), (Match m) {
      final String digits = m[0]!;
      final int? n = int.tryParse(digits);
      final String? w = n == null || digits.length > 6 ? null : words(n, egyptian: egyptian);
      final List<String> ones = egyptian ? _onesEg : _ones;
      final String spoken = w ?? digits.split('').map((String d) => ones[int.parse(d)]).join(' ');
      final bool before = m.start > 0 && !RegExp(r'\s').hasMatch(s[m.start - 1]);
      final bool after = m.end < s.length && !RegExp(r'\s').hasMatch(s[m.end]);
      return '${before ? ' ' : ''}$spoken${after ? ' ' : ''}';
    });
  }
}
