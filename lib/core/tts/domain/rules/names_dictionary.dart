import 'dart:convert';

import 'package:synapse/core/tts/domain/rules/announcement_text.dart';
import 'package:synapse/core/tts/domain/rules/arabic_text.dart';

/// One piece of an Arabic sentence after the dictionary pass: a [locked] piece is said exactly as
/// written (it came from the dictionary); the rest still needs the diacritizer.
class DictPiece {
  const DictPiece(this.text, {this.locked = false});

  final String text;
  final bool locked;

  @override
  String toString() => locked ? '[$text]' : text;
}

/// Spoken spellings of names and call words: the shipped Egyptian list plus the corrections
/// staff saved on this PC (which win). Looked up whatever way a word is typed (أحمد / احمد),
/// longest match first ("منة الله" before "منة"), and through a joined و / ل / ب / ف
/// ("لدكتور" → "لِ" + "دُكْتُور").
class NamesDictionary {
  NamesDictionary({
    Map<String, String> base = const <String, String>{},
    Map<String, String> overrides = const <String, String>{},
    Map<String, SpokenGender> genders = const <String, SpokenGender>{},
  }) {
    base.forEach(_put);
    overrides.forEach(_put);
    genders.forEach((String k, SpokenGender g) => _gender[ArabicText.lookupKey(k)] = g);
  }

  /// First names of the shipped list by gender ("male" and "female" groups).
  static Map<String, SpokenGender> parseGenders(String json) {
    final Object? root = jsonDecode(json);
    final Map<String, SpokenGender> out = <String, SpokenGender>{};
    if (root is Map) {
      for (final (String group, SpokenGender g) in <(String, SpokenGender)>[
        ('male', SpokenGender.male),
        ('female', SpokenGender.female),
      ]) {
        final Object? m = root[group];
        if (m is Map) {
          for (final Object? k in m.keys) {
            if (k is String) {
              out[k] = g;
            }
          }
        }
      }
    }
    return out;
  }

  final Map<String, SpokenGender> _gender = <String, SpokenGender>{};

  /// The gender of a full name from its first name (or first two words: "منة الله"), when the
  /// list knows it; unknown otherwise.
  SpokenGender genderOf(String fullName) {
    final List<String> words = ArabicText.lookupKey(fullName)
        .split(' ')
        .where((String w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) {
      return SpokenGender.unknown;
    }
    if (words.length > 1) {
      final SpokenGender? two = _gender['${words[0]} ${words[1]}'];
      if (two != null) {
        return two;
      }
    }
    return _gender[words.first] ?? SpokenGender.unknown;
  }

  /// Reads the shipped JSON: every object under the top level ("male", "female", "family",
  /// "words") maps a typed word to its spoken spelling.
  static Map<String, String> parseAsset(String json) {
    final Object? root = jsonDecode(json);
    final Map<String, String> out = <String, String>{};
    if (root is Map) {
      for (final Object? group in root.values) {
        if (group is Map) {
          group.forEach((Object? k, Object? v) {
            if (k is String && v is String && k.trim().isNotEmpty && v.trim().isNotEmpty) {
              out[k.trim()] = v.trim();
            }
          });
        }
      }
    }
    return out;
  }

  final Map<String, String> _byKey = <String, String>{};
  int _maxWords = 1;

  static const Map<String, String> _proclitics = <String, String>{
    'و': 'وَ',
    'ل': 'لِ',
    'ب': 'بِ',
    'ف': 'فَ',
  };

  void _put(String typed, String spoken) {
    final String key = ArabicText.lookupKey(typed);
    if (key.isEmpty || spoken.trim().isEmpty) {
      return;
    }
    _byKey[key] = ArabicText.orderMarks(spoken.trim());
    final int words = key.split(' ').length;
    if (words > _maxWords) {
      _maxWords = words;
    }
  }

  int get length => _byKey.length;

  /// The spoken spelling of [typed] (one word or a few), or null.
  String? lookup(String typed) {
    final String key = ArabicText.lookupKey(typed);
    final String? hit = _byKey[key];
    if (hit != null) {
      return hit;
    }
    if (!key.contains(' ') && key.length > 2) {
      final String? pre = _proclitics[key[0]];
      final String? rest = pre == null ? null : _byKey[key.substring(1)];
      if (pre != null && rest != null) {
        return '$pre$rest';
      }
    }
    return null;
  }

  /// Splits [text] into dictionary pieces and the rest, keeping spaces and punctuation.
  List<DictPiece> apply(String text) {
    final List<String> tokens = RegExp(r'[ء-ْٰٱـ]+|[^ء-ْٰٱـ]+')
        .allMatches(text)
        .map((Match m) => m[0]!)
        .toList();
    final List<DictPiece> out = <DictPiece>[];
    int i = 0;
    while (i < tokens.length) {
      if (!ArabicText.hasArabic(tokens[i])) {
        out.add(DictPiece(tokens[i]));
        i++;
        continue;
      }
      bool matched = false;
      // Try the longest run of words joined by plain spaces.
      for (int n = _maxWords; n >= 1 && !matched; n--) {
        final int end = i + 2 * (n - 1);
        if (end >= tokens.length) {
          continue;
        }
        bool spaced = true;
        for (int k = i + 1; k < end; k += 2) {
          if (tokens[k].trim().isNotEmpty) {
            spaced = false;
            break;
          }
        }
        if (!spaced) {
          continue;
        }
        final String phrase = tokens.sublist(i, end + 1).join();
        final String? hit = lookup(phrase);
        if (hit != null) {
          out.add(DictPiece(hit, locked: true));
          i = end + 1;
          matched = true;
        }
      }
      if (!matched) {
        out.add(DictPiece(tokens[i]));
        i++;
      }
    }
    return out;
  }
}
