import 'package:synapse/core/utils/search_normalizer.dart';

/// "Is this the same person?" by name (QA round F3): token based and Arabic-normalised, so spelling variants of
/// one name meet: alef / ya / ta-marbuta forms, «عبد الله» and «عبدالله», a dropped middle name, another word
/// order. Phone stays the hard key; this only WARNS at registration ("Open existing" / "Create anyway").
abstract final class NameSimilarity {
  /// The tokens of [name]: normalised, digits and punctuation dropped, «عبد ال…» joined, a leading «ال» dropped
  /// and «ابن / بن / بنت» left out.
  static List<String> tokens(String name) {
    final String clean = SearchNormalizer.normalize(name)
        .replaceAll(RegExp(r'[^a-z\u0621-\u064A\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (clean.isEmpty) {
      return const <String>[];
    }
    final List<String> raw = clean.split(' ');
    final List<String> out = <String>[];
    for (int i = 0; i < raw.length; i++) {
      String t = raw[i];
      // «عبد الله» / «عبد الرحمن» / «عبد العزيز»: the servant-of names are one token however they are spaced.
      if ((t == 'عبد' || t == 'abd' || t == 'abdel' || t == 'abdul') && i + 1 < raw.length) {
        t = '$t${raw[i + 1].startsWith('ال') ? raw[i + 1].substring(2) : raw[i + 1]}';
        t = t.startsWith('عبد') ? 'عبد${t.substring(3)}' : t;
        i++;
      } else if (t.startsWith('عبدال') && t.length > 5) {
        t = 'عبد${t.substring(5)}';
      }
      if (t.length > 2 && t.startsWith('ال')) {
        t = t.substring(2);
      }
      if (t == 'ابن' || t == 'بن' || t == 'بنت' || t == 'ابو' || t == 'ام') {
        if (t == 'ابو' || t == 'ام') {
          out.add(t);
        }
        continue;
      }
      if (t.isNotEmpty) {
        out.add(t);
      }
    }
    return out;
  }

  /// 0 to 1: how much of the shorter name the longer one has (a middle name left out still scores 1).
  static double score(String a, String b) {
    final List<String> ta = tokens(a);
    final List<String> tb = tokens(b);
    if (ta.isEmpty || tb.isEmpty) {
      return 0;
    }
    final List<String> shorter = ta.length <= tb.length ? ta : tb;
    final List<String> longer = ta.length <= tb.length ? tb : ta;
    final List<String> pool = List<String>.of(longer);
    int shared = 0;
    for (final String t in shorter) {
      final int at = pool.indexWhere((String u) => u == t);
      if (at >= 0) {
        shared++;
        pool.removeAt(at);
      }
    }
    return shared / shorter.length;
  }

  /// Likely the same person: two or more names in common covering the shorter name (a single-word name only
  /// matches an identical single word), and, when both dates of birth are known, the same date.
  static bool likely(String typed, String other, {DateTime? typedBirth, DateTime? otherBirth}) {
    final List<String> ta = tokens(typed);
    final List<String> tb = tokens(other);
    if (ta.isEmpty || tb.isEmpty) {
      return false;
    }
    if (typedBirth != null && otherBirth != null && !_sameDay(typedBirth, otherBirth)) {
      return false;
    }
    final double s = score(typed, other);
    final int shorter = ta.length < tb.length ? ta.length : tb.length;
    if (shorter == 1) {
      return ta.length == tb.length && s == 1;
    }
    return s >= 0.99 || (shorter >= 3 && s >= 0.66);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
