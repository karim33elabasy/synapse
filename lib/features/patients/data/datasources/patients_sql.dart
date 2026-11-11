import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/events_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// SQL of the patients feature. Always bound parameters; never string-built values.
abstract class PatientsSql {
  static const String _summaryCols =
      '${CommonCols.id}, ${ContactsCols.code}, '
      '${ContactsCols.fullName}, ${ContactsCols.phoneE164}, ${ContactsCols.birthDate}, '
      '${CommonCols.updatedAt}';

  static const String _alive = '${CommonCols.deletedAt} IS NULL';

  /// Most recently changed first. Parameters: limit.
  static const String recent =
      'SELECT $_summaryCols FROM ${Tables.contacts} WHERE $_alive '
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT ?';

  /// Ranked search on the normalised column: starts-with, then a word starts-with, then
  /// contains; ties by most recently changed.
  /// Parameters: contains, startsWith, wordStartsWith, limit.
  static const String search =
      'SELECT $_summaryCols FROM ${Tables.contacts} '
      "WHERE $_alive AND ${ContactsCols.searchText} LIKE ? ESCAPE '\\' "
      'ORDER BY CASE '
      "WHEN ${ContactsCols.searchText} LIKE ? ESCAPE '\\' THEN 0 "
      "WHEN ${ContactsCols.searchText} LIKE ? ESCAPE '\\' THEN 1 "
      'ELSE 2 END, ${CommonCols.updatedAt} DESC LIMIT ?';

  static String _escape(String term) {
    return term
        .replaceAll('\\', '\\\\')
        .replaceAll('%', '\\%')
        .replaceAll('_', '\\_');
  }

  static List<Object?> searchParams(String normalizedQuery, int limit) {
    final String t = _escape(normalizedQuery);
    return <Object?>['%$t%', '$t%', '% $t%', limit];
  }

  static const String byId =
      'SELECT * FROM ${Tables.contacts} WHERE ${CommonCols.id} = ? AND $_alive';

  static const String byPhone =
      'SELECT $_summaryCols FROM ${Tables.contacts} '
      'WHERE $_alive AND ${ContactsCols.phoneE164} = ? '
      'ORDER BY ${CommonCols.createdAt}';

  static const String familyOf =
      'SELECT ${ContactsCols.familyId} FROM ${Tables.contacts} '
      'WHERE ${CommonCols.id} = ?';

  /// Other members of the family of patient ?1.
  static const String familyMembers =
      'SELECT $_summaryCols FROM ${Tables.contacts} '
      'WHERE $_alive AND ${CommonCols.id} != ? AND ${ContactsCols.familyId} IS NOT NULL '
      'AND ${ContactsCols.familyId} = '
      '(SELECT ${ContactsCols.familyId} FROM ${Tables.contacts} WHERE ${CommonCols.id} = ?) '
      'ORDER BY ${CommonCols.createdAt}';

  static const String history =
      'SELECT * FROM ${Tables.events} '
      'WHERE ${EventsCols.contactId} = ? ORDER BY ${EventsCols.occurredAt} DESC, ${CommonCols.createdAt} DESC';
}
