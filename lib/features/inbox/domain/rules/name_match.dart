import 'dart:math' as math;

import 'package:synapse/core/utils/search_normalizer.dart';

/// One person who might be the same as the name typed at the desk (specs/016 research R18).
class NameCandidate {
  const NameCandidate({required this.id, required this.name});

  final String id;
  final String name;
}

/// A candidate with its score; [sharedTokens] ranks first, then [similarity].
class NameMatch {
  const NameMatch({required this.candidate, required this.sharedTokens, required this.similarity});

  final NameCandidate candidate;
  final int sharedTokens;
  final double similarity;
}

/// "Is this the same person?" on the device, so it works offline. Only ever a suggestion.
abstract final class NameMatcher {
  /// Lowest Jaro-Winkler similarity of the whole names to offer a candidate.
  static const double threshold = 0.88;

  /// At most this many candidates are offered.
  static const int maxResults = 3;

  /// The same normalisation as the stored search text (alef forms, ة, ى, no tashkeel or tatweel,
  /// one space, Western digits, lower case).
  static String normalise(String name) => SearchNormalizer.normalize(name);

  /// Up to [maxResults] candidates whose whole name is at least [threshold] similar to [name],
  /// ranked by shared name words, then by similarity. Ties keep the input order.
  static List<NameMatch> rank(String name, Iterable<NameCandidate> candidates) {
    final String a = normalise(name);
    if (a.isEmpty) {
      return const <NameMatch>[];
    }
    final Set<String> aTokens = a.split(' ').toSet();
    final List<(int, NameMatch)> found = <(int, NameMatch)>[];
    int i = 0;
    for (final NameCandidate c in candidates) {
      final String b = normalise(c.name);
      final double sim = jaroWinkler(a, b);
      if (b.isNotEmpty && sim >= threshold) {
        final int shared = b.split(' ').toSet().intersection(aTokens).length;
        found.add((i, NameMatch(candidate: c, sharedTokens: shared, similarity: sim)));
      }
      i++;
    }
    found.sort(((int, NameMatch) x, (int, NameMatch) y) {
      final int byTokens = y.$2.sharedTokens.compareTo(x.$2.sharedTokens);
      if (byTokens != 0) return byTokens;
      final int bySim = y.$2.similarity.compareTo(x.$2.similarity);
      if (bySim != 0) return bySim;
      return x.$1.compareTo(y.$1);
    });
    return <NameMatch>[for (final (int, NameMatch) f in found.take(maxResults)) f.$2];
  }

  /// Jaro-Winkler similarity in 0..1 (prefix scale 0.1, at most four prefix characters).
  static double jaroWinkler(String s1, String s2) {
    if (s1 == s2) return s1.isEmpty ? 0 : 1;
    final List<int> a = s1.runes.toList();
    final List<int> b = s2.runes.toList();
    if (a.isEmpty || b.isEmpty) return 0;
    final int range = math.max(0, math.max(a.length, b.length) ~/ 2 - 1);
    final List<bool> aHit = List<bool>.filled(a.length, false);
    final List<bool> bHit = List<bool>.filled(b.length, false);
    int matches = 0;
    for (int i = 0; i < a.length; i++) {
      final int lo = math.max(0, i - range);
      final int hi = math.min(i + range + 1, b.length);
      for (int j = lo; j < hi; j++) {
        if (!bHit[j] && a[i] == b[j]) {
          aHit[i] = true;
          bHit[j] = true;
          matches++;
          break;
        }
      }
    }
    if (matches == 0) return 0;
    int k = 0;
    int halfTranspositions = 0;
    for (int i = 0; i < a.length; i++) {
      if (!aHit[i]) continue;
      while (!bHit[k]) {
        k++;
      }
      if (a[i] != b[k]) halfTranspositions++;
      k++;
    }
    final double m = matches.toDouble();
    final double jaro = (m / a.length + m / b.length + (m - halfTranspositions / 2) / m) / 3;
    int prefix = 0;
    while (prefix < math.min(4, math.min(a.length, b.length)) && a[prefix] == b[prefix]) {
      prefix++;
    }
    return jaro + prefix * 0.1 * (1 - jaro);
  }
}
