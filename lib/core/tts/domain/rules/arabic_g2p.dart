import 'package:synapse/core/tts/domain/rules/arabic_text.dart';

/// Diacritized Arabic to the IPA phonemes the Arabic Piper voices were trained on (pure Dart).
///
/// sherpa-onnx 2.x no longer bundles espeak-ng (GPL), so the app phonemizes Arabic itself. With
/// full tashkeel, Arabic spelling maps to sound almost one to one, so a small rule set is enough.
/// It writes the same symbols espeak-ng writes for Arabic (ص as s̪, ط as t̪, ظ as ð, diphthongs
/// as "ai" / "au") so the voice hears what it learnt, and it fixes two espeak mistakes: a shadda
/// typed after its vowel loses the vowel, and the article before a sun letter is not dropped.
///
/// The rules read what is written: a word-final short vowel is spoken when it is written (the
/// pipeline removes case endings beforehand), a bare ة is the pausal "a".
class ArabicG2p {
  const ArabicG2p({this.egyptianJeem = false});

  /// Egyptian "g" for ج (Gamal, Farag, Ragab) instead of the standard "dʒ". Off by default: the
  /// Arabic voices never heard a "g" in training and blur it (docs/tts-research.md).
  final bool egyptianJeem;

  static const String _sun = 'تثدذرزسشصضطظلن';

  String _consonant(String c) => switch (c) {
    'ء' || 'أ' || 'إ' || 'ؤ' || 'ئ' => 'ʔ',
    'ب' => 'b',
    'ت' => 't',
    'ث' => 'θ',
    'ج' => egyptianJeem ? 'ɡ' : 'dʒ',
    'ح' => 'ħ',
    'خ' => 'χ',
    'د' => 'd',
    'ذ' => 'ð',
    'ر' => 'r',
    'ز' => 'z',
    'س' => 's',
    'ش' => 'ʃ',
    'ص' => 's̪',
    'ض' => 'dˤ',
    'ط' => 't̪',
    'ظ' => 'ð',
    'ع' => 'ʕ',
    'غ' => 'ɣ',
    'ف' => 'f',
    'ق' => 'q',
    'ك' => 'k',
    'ل' => 'l',
    'م' => 'm',
    'ن' => 'n',
    'ه' => 'h',
    'و' => 'w',
    'ي' => 'j',
    'ة' => 't',
    _ => '',
  };

  /// Phonemes of a sentence: words separated by spaces, Arabic commas as ",", a full stop at
  /// the end.
  String sentence(String text) {
    final List<String> out = <String>[];
    final RegExp token = RegExp('[ء-ْٰٱ]+|[،,؛;:.!?؟]');
    final List<String> tokens = token
        .allMatches(ArabicText.orderMarks(text))
        .map((RegExpMatch m) => m[0]!)
        .toList();
    for (int i = 0; i < tokens.length; i++) {
      final String t = tokens[i];
      final bool wordFollows = i + 1 < tokens.length && ArabicText.isLetter(tokens[i + 1][0]);
      if (RegExp('^[،,؛;:]\$').hasMatch(t)) {
        if (out.isNotEmpty && out.last != ',') {
          out.add(',');
        }
      } else if (RegExp(r'^[.!?؟]$').hasMatch(t)) {
        if (out.isNotEmpty) {
          out.add('.');
        }
      } else {
        String w = word(t, linked: wordFollows);
        // A phrase never starts on a bare vowel: hamzat al-wasl is said as a glottal stop there.
        if (out.where((String x) => x != ',' && x != '.').isEmpty && RegExp('^ˈ?a').hasMatch(w)) {
          w = 'ʔ$w';
        }
        if (w.isNotEmpty) {
          out.add(w);
        }
      }
    }
    final StringBuffer b = StringBuffer();
    for (final String p in out) {
      if (p == ',' || p == '.') {
        b.write(p);
      } else {
        if (b.isNotEmpty) {
          b.write(' ');
        }
        b.write(p);
      }
    }
    String s = b.toString().trim();
    if (s.isNotEmpty && !s.endsWith('.')) {
      s = s.endsWith(',') ? '${s.substring(0, s.length - 1)}.' : '$s.';
    }
    return s;
  }

  /// Phonemes of one word, with the stress mark before the stressed vowel. [linked]: another word
  /// follows in the same phrase, so a bare ة is said "at" (غُرْفَة رَقَم → ɣurfat raqam), which
  /// keeps the two words apart; before a pause it is the pausal "a".
  String word(String raw, {bool linked = false}) {
    final List<_Letter> ls = _letters(ArabicText.orderMarks(raw));
    if (ls.isEmpty) {
      return '';
    }
    final String bare = ls.map((_Letter l) => l.c).join();
    final String? fixed = _fixedWords[bare];
    if (fixed != null) {
      return fixed;
    }
    final List<_Unit> u = <_Unit>[];
    int i = 0;
    // Prefixes before the article: و ف ب ك + ال.
    if (ls.length > 3 && 'وفبك'.contains(ls[0].c) && ls[1].c == 'ا' && ls[2].c == 'ل') {
      u.add(_Unit.c(_consonant(ls[0].c)));
      u.add(const _Unit.v('a'));
      i = 1;
    } else if (ls.length > 3 && ls[0].c == 'ل' && ls[1].c == 'ل') {
      // لِل = li + al: "lil".
      u
        ..add(const _Unit.c('l'))
        ..add(const _Unit.v('i'));
      ls.insert(1, _Letter('ا', <String>[]));
      i = 1;
    }
    // The article.
    if (ls.length > i + 2 && (ls[i].c == 'ا' || ls[i].c == 'ٱ') && ls[i + 1].c == 'ل') {
      final _Letter next = ls[i + 2];
      if (i == 0) {
        u.add(const _Unit.v('a'));
      }
      if (_sun.contains(next.c) && next.c != 'ل') {
        // The lam is not said; the sun letter doubles.
        next.marks.add(ArabicText.shadda);
        i += 2;
      } else {
        u.add(const _Unit.c('l'));
        i += 2;
      }
    }
    for (; i < ls.length; i++) {
      final _Letter l = ls[i];
      final _Letter? next = i + 1 < ls.length ? ls[i + 1] : null;
      final bool first = u.isEmpty;
      final String c = l.c;
      if (c == 'ا' || c == 'ٱ') {
        if (first) {
          // Hamzat wasl at the start: a glottal stop and the written vowel (i when none).
          u
            ..add(const _Unit.c('ʔ'))
            ..add(_Unit.v(l.vowel ?? 'i'));
          continue;
        }
        if (i == ls.length - 1 && i > 0 && ls[i - 1].c == 'و') {
          continue; // The silent alef after a plural waw.
        }
        _lengthen(u, 'a');
        continue;
      }
      if (c == 'ى') {
        _lengthen(u, 'a');
        continue;
      }
      if (c == 'آ') {
        u
          ..add(const _Unit.c('ʔ'))
          ..add(const _Unit.v('aː'));
        continue;
      }
      if (c == 'ة') {
        if (l.vowel != null) {
          u
            ..add(const _Unit.c('t'))
            ..add(_Unit.v(l.vowel!));
        } else {
          if (u.isEmpty || u.last.vowel != 'a') {
            u.add(const _Unit.v('a'));
          }
          if (linked) {
            u.add(const _Unit.c('t'));
          }
        }
        continue;
      }
      if ((c == 'و' || c == 'ي') && !first && !l.hasShadda && l.vowel == null) {
        final String long = c == 'و' ? 'u' : 'i';
        final _Unit? prev = u.isEmpty ? null : u.last;
        if (prev != null && prev.isVowel && prev.vowel == long) {
          _lengthen(u, long);
          continue;
        }
        if (prev != null && prev.isVowel && prev.vowel == 'a') {
          // Diphthong: "ai" / "au", written the espeak way.
          u.add(_Unit.glide(long));
          continue;
        }
        if (prev != null && !prev.isVowel && !l.hasSukun) {
          // An undiacritized long vowel after a consonant.
          u.add(_Unit.v('$longː'));
          continue;
        }
      }
      if (c == 'أ' && first && l.vowel == null) {
        u
          ..add(const _Unit.c('ʔ'))
          ..add(const _Unit.v('a'));
        continue;
      }
      if (c == 'إ' && l.vowel == null) {
        u
          ..add(const _Unit.c('ʔ'))
          ..add(const _Unit.v('i'));
        continue;
      }
      final String ph = _consonant(c);
      if (ph.isEmpty) {
        continue;
      }
      u.add(_Unit.c(ph));
      if (l.hasShadda) {
        u.add(_Unit.c(ph));
      }
      if (l.vowel != null) {
        u.add(_Unit.v(l.vowel!));
      }
      if (l.superscriptAlef) {
        _lengthen(u, 'a');
      }
      if (l.tanween != null && next == null) {
        // Case tanween is only kept when written on purpose; said as -an / -in / -un.
        u
          ..add(_Unit.v(l.tanween!))
          ..add(const _Unit.c('n'));
      }
    }
    return _stress(u);
  }

  /// Makes the last vowel long, or adds the long vowel after a bare consonant.
  void _lengthen(List<_Unit> u, String v) {
    if (u.isNotEmpty && u.last.isVowel && !u.last.isGlide) {
      final String last = u.last.vowel!;
      if (!last.endsWith('ː')) {
        u[u.length - 1] = _Unit.v('$lastː');
      }
      return;
    }
    u.add(_Unit.v('$vː'));
  }

  /// Stress (Cairene-leaning): a final superheavy syllable, else a heavy penult (or the first of
  /// two), else the antepenult.
  String _stress(List<_Unit> u) {
    // Nuclei positions.
    final List<int> nuclei = <int>[
      for (int i = 0; i < u.length; i++)
        if (u[i].isVowel && !u[i].isGlide) i,
    ];
    int stressAt = -1;
    if (nuclei.length == 1) {
      stressAt = nuclei.first;
    } else if (nuclei.length > 1) {
      bool heavy(int k) {
        final int n = nuclei[k];
        if (u[n].vowel!.endsWith('ː')) {
          return true;
        }
        final int end = k + 1 < nuclei.length ? nuclei[k + 1] : u.length;
        // Closed: two or more units before the next nucleus (coda + onset), or a glide.
        int count = 0;
        for (int j = n + 1; j < end; j++) {
          count++;
        }
        return k + 1 < nuclei.length ? count >= 2 : count >= 1;
      }

      bool superheavyFinal() {
        final int n = nuclei.last;
        final int tail = u.length - n - 1;
        return (u[n].vowel!.endsWith('ː') && tail >= 1) ||
            tail >= 2 ||
            (tail >= 1 && u[n + 1].isGlide && tail >= 2);
      }

      final int k = nuclei.length;
      if (superheavyFinal()) {
        stressAt = nuclei[k - 1];
      } else if (k == 2 || heavy(k - 2)) {
        stressAt = nuclei[k - 2];
      } else if (k == 3 && heavy(0)) {
        // Cairene: a light penult after a heavy first syllable takes the stress (madˈrasa,
        // musˈtafa, arˈbaʕa).
        stressAt = nuclei[1];
      } else {
        stressAt = nuclei[k - 3];
      }
    }
    final StringBuffer b = StringBuffer();
    for (int i = 0; i < u.length; i++) {
      if (i == stressAt) {
        b.write('ˈ');
      }
      b.write(u[i].text);
    }
    return b.toString();
  }

  static List<_Letter> _letters(String s) {
    final List<_Letter> out = <_Letter>[];
    for (final int r in s.runes) {
      final String c = String.fromCharCode(r);
      if (ArabicText.isMark(c)) {
        if (out.isNotEmpty) {
          out.last.marks.add(c);
        }
      } else if (ArabicText.isLetter(c) || c == 'آ') {
        out.add(_Letter(c, <String>[]));
      }
    }
    return out;
  }

  /// Words whose spelling does not say how they sound.
  static const Map<String, String> _fixedWords = <String, String>{
    'الله': 'alˈlaːh',
    'لله': 'lilˈlaːh',
    'بالله': 'bilˈlaːh',
    'والله': 'walˈlaːh',
    'عبدالله': 'ʕabdulˈlaːh',
    'هذا': 'ˈhaːða',
    'هذه': 'ˈhaːðihi',
    'لكن': 'ˈlaːkin',
  };
}

class _Letter {
  _Letter(this.c, this.marks);

  final String c;
  final List<String> marks;

  bool get hasShadda => marks.contains(ArabicText.shadda);
  bool get hasSukun => marks.contains(ArabicText.sukun);
  bool get superscriptAlef => marks.contains(ArabicText.superscriptAlef);

  String? get vowel {
    if (marks.contains(ArabicText.fatha)) {
      return 'a';
    }
    if (marks.contains(ArabicText.kasra)) {
      return 'i';
    }
    if (marks.contains(ArabicText.damma)) {
      return 'u';
    }
    return null;
  }

  String? get tanween {
    if (marks.contains(ArabicText.fathatan)) {
      return 'a';
    }
    if (marks.contains(ArabicText.kasratan)) {
      return 'i';
    }
    if (marks.contains(ArabicText.dammatan)) {
      return 'u';
    }
    return null;
  }
}

class _Unit {
  const _Unit.c(this.text) : vowel = null, isGlide = false;
  const _Unit.v(String v) : text = v, vowel = v, isGlide = false;
  const _Unit.glide(String g) : text = g, vowel = g, isGlide = true;

  final String text;
  final String? vowel;
  final bool isGlide;

  bool get isVowel => vowel != null;
}
