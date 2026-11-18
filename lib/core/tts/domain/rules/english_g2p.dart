/// English text to the IPA phonemes the English Piper voices were trained on (pure Dart).
///
/// Words come from the CMU Pronouncing Dictionary (BSD licence, shipped as an asset) and are
/// turned from ARPAbet into the espeak-ng style IPA the voices know. Numbers become words first.
/// A word the dictionary lacks (a name typed in Latin letters) is read by simple spelling rules.
class EnglishG2p {
  EnglishG2p(this.lexicon);

  /// Lower-case word → ARPAbet ("patient" → "P EY1 SH AH0 N T").
  final Map<String, String> lexicon;

  /// Parses the dictionary text: one "word PH ON EMES" per line.
  static Map<String, String> parseLexicon(String text) {
    final Map<String, String> m = <String, String>{};
    for (final String line in text.split('\n')) {
      final int sp = line.indexOf(' ');
      if (sp > 0) {
        m.putIfAbsent(line.substring(0, sp), () => line.substring(sp + 1).trim());
      }
    }
    return m;
  }

  static const Map<String, String> _arpa = <String, String>{
    'AA': 'ɑː',
    'AE': 'æ',
    'AH': 'ʌ',
    'AO': 'ɔː',
    'AW': 'aʊ',
    'AY': 'aɪ',
    'B': 'b',
    'CH': 'tʃ',
    'D': 'd',
    'DH': 'ð',
    'EH': 'ɛ',
    'ER': 'ɜː',
    'EY': 'eɪ',
    'F': 'f',
    'G': 'ɡ',
    'HH': 'h',
    'IH': 'ɪ',
    'IY': 'iː',
    'JH': 'dʒ',
    'K': 'k',
    'L': 'l',
    'M': 'm',
    'N': 'n',
    'NG': 'ŋ',
    'OW': 'oʊ',
    'OY': 'ɔɪ',
    'P': 'p',
    'R': 'ɹ',
    'S': 's',
    'SH': 'ʃ',
    'T': 't',
    'TH': 'θ',
    'UH': 'ʊ',
    'UW': 'uː',
    'V': 'v',
    'W': 'w',
    'Y': 'j',
    'Z': 'z',
    'ZH': 'ʒ',
  };

  /// Phonemes of an English sentence: words by spaces, commas kept, a full stop at the end.
  String sentence(String text) {
    final String spelled = EnglishNumbers.spellOut(text);
    final List<String> parts = <String>[];
    for (final RegExpMatch m in RegExp(
      r"[A-Za-z]+(?:'[A-Za-z]+)?|[,;:]|[.!?]",
    ).allMatches(spelled)) {
      final String t = m[0]!;
      if (RegExp(r'^[,;:]$').hasMatch(t)) {
        if (parts.isNotEmpty && parts.last != ',') {
          parts.add(',');
        }
      } else if (RegExp(r'^[.!?]$').hasMatch(t)) {
        if (parts.isNotEmpty) {
          parts.add('.');
        }
      } else {
        parts.add(word(t));
      }
    }
    final StringBuffer b = StringBuffer();
    for (final String p in parts) {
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

  /// One word, from the dictionary when it is there, else by spelling rules.
  String word(String w) {
    final String key = w.toLowerCase();
    final String? arpa = _egyptianNames[key] ?? lexicon[key] ?? _fixes[key];
    if (arpa != null) {
      return fromArpabet(arpa);
    }
    if (key.length == 1) {
      return _letterNames[key] ?? '';
    }
    return _guess(key);
  }

  /// "P EY1 SH AH0 N T" → "pˈeɪʃənt".
  static String fromArpabet(String arpa) {
    final StringBuffer b = StringBuffer();
    final List<String> ph = arpa.split(' ').where((String p) => p.isNotEmpty).toList();
    for (int i = 0; i < ph.length; i++) {
      final String p = ph[i];
      final String base = p.replaceAll(RegExp(r'\d'), '');
      final String stress = p.length > base.length ? p.substring(base.length) : '';
      String ipa = _arpa[base] ?? '';
      if (base == 'AH' && stress == '0') {
        ipa = 'ə';
      } else if (base == 'ER' && stress == '0') {
        ipa = 'ɚ';
      } else if (base == 'IH' && stress == '0' && i == ph.length - 1) {
        ipa = 'i';
      }
      if (stress == '1') {
        b.write('ˈ');
      } else if (stress == '2') {
        b.write('ˌ');
      }
      b.write(ipa);
    }
    return b.toString();
  }

  /// Words missing from the dictionary that announcements use.
  static const Map<String, String> _fixes = <String, String>{
    'dr': 'D AA1 K T ER0',
    'mr': 'M IH1 S T ER0',
    'mrs': 'M IH1 S IH0 Z',
    'ms': 'M IH1 Z',
  };

  /// Egyptian names typed in Latin letters, the way they are said in Egypt (they win over the
  /// dictionary, which reads "Karim" as "cream").
  static const Map<String, String> _egyptianNames = <String, String>{
    'mohamed': 'M OW0 HH AE1 M EH0 D',
    'mohammed': 'M OW0 HH AE1 M EH0 D',
    'muhammad': 'M OW0 HH AE1 M EH0 D',
    'ahmed': 'AA1 HH M EH0 D',
    'ahmad': 'AA1 HH M AE0 D',
    'mahmoud': 'M AA0 HH M UW1 D',
    'mostafa': 'M OW0 S T AA1 F AA0',
    'mustafa': 'M UH0 S T AA1 F AA0',
    'karim': 'K AA0 R IY1 M',
    'kareem': 'K AA0 R IY1 M',
    'sherif': 'SH AH0 R IY1 F',
    'farag': 'F AA1 R AA0 G',
    'hala': 'HH AA1 L AA0',
    'mona': 'M OW1 N AA0',
    'menna': 'M EH1 N AA0',
    'fatma': 'F AA1 T M AA0',
    'fatima': 'F AA1 T IY0 M AA0',
    'heba': 'HH IH1 B AA0',
    'nour': 'N UW1 R',
    'noor': 'N UW1 R',
    'aya': 'AA1 Y AA0',
    'yasmin': 'Y AA0 S M IY1 N',
    'yasmine': 'Y AA0 S M IY1 N',
    'omar': 'OW1 M AA0 R',
    'amr': 'AA1 M R',
    'youssef': 'Y UW1 S EH0 F',
    'yousef': 'Y UW1 S EH0 F',
    'khaled': 'K AA1 L EH0 D',
    'tarek': 'T AA1 R EH0 K',
    'hesham': 'HH IH0 SH AA1 M',
    'mina': 'M IY1 N AA0',
    'mariam': 'M AA1 R Y AE0 M',
    'hassan': 'HH AH0 S AA1 N',
    'hussein': 'HH UH0 S EY1 N',
    'ali': 'AA1 L IY0',
    'ibrahim': 'IH0 B R AA0 HH IY1 M',
    'islam': 'IH0 S L AA1 M',
    'eman': 'IY0 M AA1 N',
    'iman': 'IY0 M AA1 N',
    'rania': 'R AA1 N Y AA0',
    'nadia': 'N AA1 D Y AA0',
    'gamal': 'G AA0 M AA1 L',
    'samy': 'S AA1 M IY0',
    'sameh': 'S AA1 M EH0 HH',
    'walid': 'W AA0 L IY1 D',
    'waleed': 'W AA0 L IY1 D',
    'abdallah': 'AA0 B D AA1 L AH0',
    'abdullah': 'AA0 B D UH1 L AH0',
  };

  static const Map<String, String> _letterNames = <String, String>{
    'a': 'ˈeɪ',
    'b': 'bˈiː',
    'c': 'sˈiː',
    'd': 'dˈiː',
    'e': 'ˈiː',
    'f': 'ˈɛf',
    'g': 'dʒˈiː',
    'h': 'ˈeɪtʃ',
    'i': 'ˈaɪ',
    'j': 'dʒˈeɪ',
    'k': 'kˈeɪ',
    'l': 'ˈɛl',
    'm': 'ˈɛm',
    'n': 'ˈɛn',
    'o': 'ˈoʊ',
    'p': 'pˈiː',
    'q': 'kjˈuː',
    'r': 'ˈɑːɹ',
    's': 'ˈɛs',
    't': 'tˈiː',
    'u': 'jˈuː',
    'v': 'vˈiː',
    'w': 'dˈʌbəljuː',
    'x': 'ˈɛks',
    'y': 'wˈaɪ',
    'z': 'zˈiː',
  };

  static const List<(String, String)> _rules = <(String, String)>[
    ('sh', 'ʃ'),
    ('ch', 'tʃ'),
    ('th', 'θ'),
    ('kh', 'x'),
    ('gh', 'ɣ'),
    ('ph', 'f'),
    ('ee', 'iː'),
    ('ea', 'iː'),
    ('oo', 'uː'),
    ('ou', 'uː'),
    ('ai', 'aɪ'),
    ('ei', 'eɪ'),
    ('ay', 'eɪ'),
    ('aa', 'ɑː'),
    ('a', 'a'),
    ('e', 'ɛ'),
    ('i', 'ɪ'),
    ('o', 'o'),
    ('u', 'uː'),
    ('y', 'j'),
    ('j', 'dʒ'),
    ('c', 'k'),
    ('q', 'k'),
    ('x', 'ks'),
    ('r', 'ɹ'),
    ('g', 'ɡ'),
  ];

  static const String _vowels = 'aɛɪouiː';

  /// A Latin-spelt name ("Sherif", "Farag") read letter group by letter group, stressed on its
  /// first vowel.
  static String _guess(String w) {
    final StringBuffer b = StringBuffer();
    bool stressed = false;
    int i = 0;
    while (i < w.length) {
      String? ipa;
      int len = 1;
      for (final (String g, String p) in _rules) {
        if (w.startsWith(g, i)) {
          ipa = p;
          len = g.length;
          break;
        }
      }
      ipa ??= w[i];
      if (!stressed && _vowels.contains(ipa[0])) {
        b.write('ˈ');
        stressed = true;
      }
      b.write(ipa);
      i += len;
    }
    return b.toString();
  }
}

/// Numbers as English words ("Room 3" → "Room three"), 0 to 999,999.
abstract class EnglishNumbers {
  static const List<String> _ones = <String>[
    'zero',
    'one',
    'two',
    'three',
    'four',
    'five',
    'six',
    'seven',
    'eight',
    'nine',
    'ten',
    'eleven',
    'twelve',
    'thirteen',
    'fourteen',
    'fifteen',
    'sixteen',
    'seventeen',
    'eighteen',
    'nineteen',
  ];
  static const List<String> _tens = <String>[
    '',
    '',
    'twenty',
    'thirty',
    'forty',
    'fifty',
    'sixty',
    'seventy',
    'eighty',
    'ninety',
  ];

  static String? words(int n) {
    if (n < 0 || n > 999999) {
      return null;
    }
    if (n >= 1000) {
      final int rest = n % 1000;
      final String head = '${_below1000(n ~/ 1000)} thousand';
      return rest == 0 ? head : '$head ${_below1000(rest)}';
    }
    return _below1000(n);
  }

  static String _below1000(int n) {
    if (n < 20) {
      return _ones[n];
    }
    if (n < 100) {
      return n % 10 == 0 ? _tens[n ~/ 10] : '${_tens[n ~/ 10]} ${_ones[n % 10]}';
    }
    final int rest = n % 100;
    final String head = '${_ones[n ~/ 100]} hundred';
    return rest == 0 ? head : '$head ${_below1000(rest)}';
  }

  static String spellOut(String text) {
    String s = text;
    final StringBuffer b = StringBuffer();
    for (final int r in s.runes) {
      if (r >= 0x0660 && r <= 0x0669) {
        b.writeCharCode(0x30 + r - 0x0660);
      } else {
        b.writeCharCode(r);
      }
    }
    s = b.toString();
    return s.replaceAllMapped(RegExp(r'\d+'), (Match m) {
      final String d = m[0]!;
      final int? n = d.length > 6 ? null : int.tryParse(d);
      final String w =
          (n == null ? null : words(n)) ??
          d.split('').map((String x) => _ones[int.parse(x)]).join(' ');
      return ' $w ';
    });
  }
}
