/// Small helpers over Arabic script used by the speech pipeline (pure Dart).
abstract class ArabicText {
  static const String fatha = 'َ';
  static const String damma = 'ُ';
  static const String kasra = 'ِ';
  static const String fathatan = 'ً';
  static const String dammatan = 'ٌ';
  static const String kasratan = 'ٍ';
  static const String shadda = 'ّ';
  static const String sukun = 'ْ';
  static const String superscriptAlef = 'ٰ';
  static const String tatweel = 'ـ';

  /// The eight tashkeel marks (short vowels, tanween, shadda, sukun) plus the superscript alef.
  static bool isMark(String c) {
    if (c.isEmpty) {
      return false;
    }
    final int u = c.codeUnitAt(0);
    return (u >= 0x064B && u <= 0x0652) || u == 0x0670;
  }

  /// An Arabic letter (hamza to ya, plus the alef forms), not a mark or a digit.
  static bool isLetter(String c) {
    if (c.isEmpty) {
      return false;
    }
    final int u = c.codeUnitAt(0);
    return (u >= 0x0621 && u <= 0x063A) || (u >= 0x0641 && u <= 0x064A) || u == 0x0671;
  }

  static final RegExp _arabicLetter = RegExp('[ء-غف-يٱ]');
  static final RegExp _latinLetter = RegExp('[A-Za-z]');

  static bool hasArabic(String s) => _arabicLetter.hasMatch(s);
  static bool hasLatin(String s) => _latinLetter.hasMatch(s);

  /// Removes tashkeel and tatweel.
  static String stripMarks(String s) {
    final StringBuffer b = StringBuffer();
    for (final int r in s.runes) {
      final String c = String.fromCharCode(r);
      if (!isMark(c) && c != tatweel) {
        b.write(c);
      }
    }
    return b.toString();
  }

  /// Key used to look a word up whatever way it was typed: no marks, one alef form, ى as ي, ة as
  /// ه, and no tatweel. "أحمد", "احمد" and "أَحْمَد" share one key.
  static String lookupKey(String s) {
    final String bare = stripMarks(s.trim());
    final StringBuffer b = StringBuffer();
    for (final int r in bare.runes) {
      final String c = String.fromCharCode(r);
      b.write(switch (c) {
        'أ' || 'إ' || 'آ' || 'ٱ' => 'ا',
        'ى' => 'ي',
        'ة' => 'ه',
        _ => c,
      });
    }
    return b.toString().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Arabic-Indic (٠-٩) and Persian (۰-۹) digits to ASCII.
  static String westernDigits(String s) {
    final StringBuffer b = StringBuffer();
    for (final int r in s.runes) {
      if (r >= 0x0660 && r <= 0x0669) {
        b.writeCharCode(0x30 + r - 0x0660);
      } else if (r >= 0x06F0 && r <= 0x06F9) {
        b.writeCharCode(0x30 + r - 0x06F0);
      } else {
        b.writeCharCode(r);
      }
    }
    return b.toString();
  }

  /// Puts shadda before a short vowel on the same letter (input methods and Unicode NFC order
  /// them differently), so every later step sees one order.
  static String orderMarks(String s) {
    final List<String> out = <String>[];
    final List<String> marks = <String>[];
    void flush() {
      if (marks.isEmpty) {
        return;
      }
      if (marks.remove(shadda)) {
        out.add(shadda);
      }
      out.addAll(marks);
      marks.clear();
    }

    for (final int r in s.runes) {
      final String c = String.fromCharCode(r);
      if (isMark(c) && c != superscriptAlef) {
        marks.add(c);
      } else {
        flush();
        out.add(c);
      }
    }
    flush();
    return out.join();
  }
}
