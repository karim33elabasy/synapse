import 'dart:math' as math;

import 'package:synapse/core/utils/search_normalizer.dart';

/// One searchable setting with every text it answers to: its label in each app language and its
/// keywords. Pure data, so the matching can be tested without a widget.
class SettingsSearchDoc<T> {
  SettingsSearchDoc({required this.value, required Iterable<String> terms})
    : _terms = <String>{
        for (final String t in terms)
          if (SearchNormalizer.normalize(t).isNotEmpty) SearchNormalizer.normalize(t),
      }.toList(),
      _words = <String>{for (final String t in terms) ...SettingsSearchMatcher.words(t)}.toList();

  final T value;
  final List<String> _terms;
  final List<String> _words;
}

/// Forgiving matching for the settings search, like a phone's settings search: whole words, the
/// start of a word, a piece of a word, Arabic spelling variants (أ/إ/آ, ة/ه, ى/ي, diacritics,
/// tatweel, a leading "ال") and close spellings (one or two letters off).
abstract class SettingsSearchMatcher {
  static final RegExp _split = RegExp(r'[\s\-/·،,.:;()«»"]+');

  /// The comparable words of [text].
  static Iterable<String> words(String text) sync* {
    for (final String w in SearchNormalizer.normalize(text).split(_split)) {
      if (w.isNotEmpty) {
        yield w;
        final String bare = _bare(w);
        if (bare != w) {
          yield bare;
        }
      }
    }
  }

  /// "الصوت" and "صوت" are the same word for search.
  static String _bare(String w) => w.length > 3 && w.startsWith('ال') ? w.substring(2) : w;

  /// The matches for [query], best first (ties keep the order of [docs]). Empty for an empty query.
  static List<T> search<T>(String query, List<SettingsSearchDoc<T>> docs, {int limit = 8}) {
    final String q = SearchNormalizer.normalize(query);
    if (q.isEmpty) {
      return <T>[];
    }
    final List<String> tokens = <String>[
      for (final String t in q.split(_split))
        if (t.isNotEmpty) t,
    ];
    final List<(int, int, T)> hits = <(int, int, T)>[];
    for (int i = 0; i < docs.length; i++) {
      final int s = _score(q, tokens, docs[i]);
      if (s > 0) {
        hits.add((s, i, docs[i].value));
      }
    }
    hits.sort(((int, int, T) a, (int, int, T) b) => a.$1 != b.$1 ? b.$1 - a.$1 : a.$2 - b.$2);
    return <T>[for (final (int, int, T) h in hits.take(limit)) h.$3];
  }

  /// 0 when a word of the query matches nothing; otherwise higher is better.
  static int _score(String q, List<String> tokens, SettingsSearchDoc<Object?> doc) {
    int total = 0;
    for (final String t in tokens) {
      final int best = _token(t, doc);
      if (best == 0) {
        return 0;
      }
      total += best;
    }
    // The whole phrase as typed: a label that is (or starts with) it ranks first.
    int phrase = 0;
    for (final String term in doc._terms) {
      if (term == q) {
        phrase = math.max(phrase, 100);
      } else if (term.startsWith(q)) {
        phrase = math.max(phrase, 70);
      } else if (term.contains(q)) {
        phrase = math.max(phrase, 40);
      }
    }
    return total + phrase;
  }

  static int _token(String raw, SettingsSearchDoc<Object?> doc) {
    final String t = _bare(raw);
    int best = 0;
    for (final String w in doc._words) {
      if (w == t || w == raw) {
        return 100;
      }
      if (w.startsWith(t)) {
        best = math.max(best, 80);
      } else if (t.length >= 2 && w.contains(t)) {
        best = math.max(best, 55);
      } else if (t.length >= 4) {
        // A close spelling of the word, or of how the word starts (still typing).
        final int allowed = t.length >= 7 ? 2 : 1;
        final int d = math.min(
          distance(t, w),
          w.length > t.length ? distance(t, w.substring(0, t.length)) : allowed + 1,
        );
        if (d <= allowed) {
          best = math.max(best, 45 - 10 * d);
        }
      }
    }
    if (best == 0 && t.length >= 3) {
      // Across words, for example a query without its space.
      for (final String term in doc._terms) {
        if (term.replaceAll(' ', '').contains(t)) {
          return 40;
        }
      }
    }
    return best;
  }

  /// Edit distance (insert, delete, replace, swap of two neighbours).
  static int distance(String a, String b) {
    if (a == b) {
      return 0;
    }
    if (a.isEmpty || b.isEmpty) {
      return math.max(a.length, b.length);
    }
    List<int> prev2 = List<int>.filled(b.length + 1, 0);
    List<int> prev = List<int>.generate(b.length + 1, (int j) => j);
    List<int> cur = List<int>.filled(b.length + 1, 0);
    for (int i = 1; i <= a.length; i++) {
      cur[0] = i;
      for (int j = 1; j <= b.length; j++) {
        final int cost = a[i - 1] == b[j - 1] ? 0 : 1;
        int v = math.min(math.min(prev[j] + 1, cur[j - 1] + 1), prev[j - 1] + cost);
        if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
          v = math.min(v, prev2[j - 2] + 1);
        }
        cur[j] = v;
      }
      final List<int> t = prev2;
      prev2 = prev;
      prev = cur;
      cur = t;
    }
    return prev[b.length];
  }
}
