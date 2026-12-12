import 'package:synapse/features/patients/domain/rules/name_similarity.dart';

/// QA round F32: does the name of a connected WhatsApp number or Facebook Page look like the clinic's own name?
/// A Page with another name is probably not the clinic's, and the patients who message the clinic would not
/// reach this app. Fuzzy and Arabic-normalised (through [NameSimilarity]); it only WARNS.
abstract final class ChannelNameCheck {
  /// Words that say what a place is, not which place: they never make two names the same.
  static const Set<String> _generic = <String>{
    'clinic',
    'clinics',
    'center',
    'centre',
    'medical',
    'dental',
    'dentistry',
    'hospital',
    'group',
    'al',
    'el',
    'dr',
    'doctor',
    'عياده',
    'عيادات',
    'مركز',
    'مجمع',
    'طبي',
    'الطبي',
    'طبيه',
    'دكتور',
    'دكتوره',
    'د',
    'اسنان',
    'مستشفي',
    'مستشفى',
  };

  static List<String> _distinct(String name) => <String>[
    for (final String t in NameSimilarity.tokens(name))
      if (!_generic.contains(t) && t.length > 1) _bare(t),
  ];

  /// "alnoor" and "noor", "elmagd" and "magd" are one word: the Latin article is dropped.
  static String _bare(String t) =>
      RegExp(r'^[a-z]+$').hasMatch(t) && t.length >= 5 && (t.startsWith('al') || t.startsWith('el'))
      ? t.substring(2)
      : t;

  /// True when both names are known and have no distinctive word in common (a spelling variant, a dropped or an
  /// added word such as "Clinic" or «عيادة», or one typo still counts as the same name).
  static bool looksDifferent(String? clinicName, String? channelName) {
    final List<String> a = _distinct(clinicName ?? '');
    final List<String> b = _distinct(channelName ?? '');
    if (a.isEmpty || b.isEmpty) {
      return false;
    }
    for (final String x in a) {
      for (final String y in b) {
        if (_close(x, y)) {
          return false;
        }
      }
    }
    return true;
  }

  static bool _close(String x, String y) {
    if (x == y) {
      return true;
    }
    final String s = x.length <= y.length ? x : y;
    final String l = x.length <= y.length ? y : x;
    if (s.length >= 4 && l.startsWith(s)) {
      return true;
    }
    return s.length >= 5 && _within1(s, l);
  }

  /// At most one letter added, dropped or changed.
  static bool _within1(String a, String b) {
    if ((a.length - b.length).abs() > 1) {
      return false;
    }
    int i = 0;
    int j = 0;
    int edits = 0;
    while (i < a.length && j < b.length) {
      if (a[i] == b[j]) {
        i++;
        j++;
        continue;
      }
      edits++;
      if (edits > 1) {
        return false;
      }
      if (a.length > b.length) {
        i++;
      } else if (a.length < b.length) {
        j++;
      } else {
        i++;
        j++;
      }
    }
    return edits + (a.length - i) + (b.length - j) <= 1;
  }
}
