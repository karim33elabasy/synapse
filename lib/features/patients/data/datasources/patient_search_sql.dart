import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/patient_query.dart';

/// The text part of a patient search (specs/031 F-01). What reception types is split into words and every
/// word must be found, in any order: "محمد علي" finds "محمد أحمد علي", "عبدالله" finds "عبد الله", and a
/// phone typed with spaces, dashes or `+20` ("010 0123 4567") is matched as digits. Always bound parameters.
class PatientSearchSql {
  PatientSearchSql(String normalizedQuery) : words = wordsOf(normalizedQuery);

  /// At most this many words are matched (a pasted sentence stays cheap).
  static const int maxWords = 6;

  /// A word at least this long is also looked for across spaces ("عبدالله" in "عبد الله").
  static const int joinedFrom = 5;

  final List<String> words;

  bool get isEmpty => words.isEmpty;

  /// The words of a normalised query: the name's words, then the phone as bare digits (an international
  /// `00` prefix dropped, since the stored text holds `2010…` and `010…`).
  static List<String> wordsOf(String normalizedQuery) {
    final PatientQuery q = PatientQuery.of(normalizedQuery);
    final List<String> out = <String>[
      for (final String w in (q.name ?? '').split(' '))
        if (w.trim().isNotEmpty) w.trim(),
    ];
    String digits = (q.phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00') && digits.length > 6) {
      digits = digits.substring(2);
    }
    if (digits.isNotEmpty) {
      out.add(digits);
    }
    return out.length > maxWords ? out.sublist(0, maxWords) : out;
  }

  static String _escape(String term) =>
      term.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_');

  static bool _joined(String word) => word.length >= joinedFrom && !RegExp(r'^\d+$').hasMatch(word);

  String _all(String alias) => <String>[
    for (final String w in words)
      _joined(w)
          ? "($alias.${ContactsCols.searchText} LIKE ? ESCAPE '\\' "
                "OR REPLACE($alias.${ContactsCols.searchText}, ' ', '') LIKE ? ESCAPE '\\')"
          : "$alias.${ContactsCols.searchText} LIKE ? ESCAPE '\\'",
  ].join(' AND ');

  List<Object?> get _allParams => <Object?>[
    for (final String w in words) ...<Object?>[
      '%${_escape(w)}%',
      if (_joined(w)) '%${_escape(w)}%',
    ],
  ];

  /// True for a row of [alias] that holds every word, itself or in a record merged into it (a merged-away
  /// row is hidden, but its text still finds the record it went into).
  String where(String alias) =>
      '((${_all(alias)}) OR EXISTS (SELECT 1 FROM ${Tables.contacts} m '
      'WHERE m.${ContactsCols.mergedIntoId} = $alias.${CommonCols.id} AND ${_all('m')}))';

  List<Object?> get whereParams => <Object?>[..._allParams, ..._allParams];

  /// A phone was typed (a word of digits only).
  bool get hasPhone => words.any((String w) => RegExp(r'^\d{4,}$').hasMatch(w));

  /// Best match first: the text starts with the first word, then one of its words does, then the rest. When a
  /// number is searched (specs/031 F-10), the number's primary owner comes first, then people who hold it
  /// themselves, then people reached through it (a child on the mother's number).
  String rank(String alias) =>
      "${hasPhone ? '${_ownerRank(alias)}, ' : ''}"
      "CASE WHEN $alias.${ContactsCols.searchText} LIKE ? ESCAPE '\\' THEN 0 "
      "WHEN $alias.${ContactsCols.searchText} LIKE ? ESCAPE '\\' THEN 1 ELSE 2 END";

  static String _ownerRank(String alias) =>
      'CASE WHEN EXISTS (SELECT 1 FROM ${Tables.phoneOwners} o '
      'WHERE o.${PhoneOwnersCols.contactId} = $alias.${CommonCols.id} AND o.${CommonCols.deletedAt} IS NULL) '
      'THEN 0 WHEN $alias.${ContactsCols.phoneRelation} IS NULL THEN 1 ELSE 2 END';

  List<Object?> get rankParams {
    final String t = _escape(words.first);
    return <Object?>['$t%', '% $t%'];
  }
}
