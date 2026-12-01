import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/patients/domain/entities/ready_list.dart';
import 'package:synapse/features/tags/data/tags_sql.dart';

/// SQL of leads and their links (specs/016 US2). Values are always bound.
abstract final class LeadsSql {
  static const String _c = 'c';

  /// When the lead last wrote: its latest conversation (members who see the Inbox), else when it
  /// was made (the server makes a lead with the first message).
  static const String _wroteAt =
      'COALESCE((SELECT MAX(datetime(cv.${ConversationsCols.lastMessageAt})) '
      'FROM ${Tables.conversations} cv WHERE cv.${ConversationsCols.contactId} = $_c.${CommonCols.id}), '
      'datetime($_c.${CommonCols.createdAt}))';

  static const String _openLead =
      '$_c.${CommonCols.deletedAt} IS NULL AND $_c.${ContactsCols.mergedIntoId} IS NULL '
      "AND $_c.${ContactsCols.lifecycle} = 'lead' "
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.leadLinks} l '
      'WHERE l.${LeadLinksCols.leadId} = $_c.${CommonCols.id})';

  static const String _cols =
      '$_c.${CommonCols.id} AS id, $_c.${ContactsCols.fullName} AS name, '
      '$_c.${ContactsCols.phoneE164} AS phone, $_wroteAt AS wrote_at';

  /// The newest open lead on one phone. Parameters: E.164 phone.
  static const String onPhone =
      'SELECT $_cols FROM ${Tables.contacts} $_c WHERE $_openLead '
      'AND $_c.${ContactsCols.phoneE164} = ? ORDER BY wrote_at DESC LIMIT 1';

  /// Open leads who wrote since a time. Parameters: since (`YYYY-MM-DD HH:MM:SS`, UTC).
  static const String recent =
      'SELECT * FROM (SELECT $_cols FROM ${Tables.contacts} $_c WHERE $_openLead) '
      'WHERE wrote_at >= ? ORDER BY wrote_at DESC LIMIT 5000';

  /// Leads on this PC.
  static const String count =
      'SELECT COUNT(*) AS n FROM ${Tables.contacts} $_c WHERE $_c.${CommonCols.deletedAt} IS NULL '
      "AND $_c.${ContactsCols.mergedIntoId} IS NULL AND $_c.${ContactsCols.lifecycle} = 'lead'";

  /// Links naming a person (lead or patient) whose lead is not merged yet. Parameters: id, id.
  static const String waiting =
      'SELECT COUNT(*) AS n FROM ${Tables.leadLinks} l '
      'JOIN ${Tables.contacts} $_c ON $_c.${CommonCols.id} = l.${LeadLinksCols.leadId} '
      'WHERE (l.${LeadLinksCols.leadId} = ? OR l.${LeadLinksCols.patientId} = ?) '
      'AND $_c.${ContactsCols.mergedIntoId} IS NULL '
      "AND COALESCE($_c.${ContactsCols.lifecycle}, '') != 'merged'";

  /// Where a person came from. Parameters: id.
  static const String cameFrom =
      'SELECT $_c.${ContactsCols.firstTouchId} AS touch_id, $_c.${ContactsCols.source} AS source, '
      't.${AdTouchesCols.adId} AS ad_id, t.${AdTouchesCols.headline} AS headline, '
      't.${AdTouchesCols.touchedAt} AS touched_at, t.${AdTouchesCols.channel} AS channel, '
      't.${AdTouchesCols.sourceUrl} AS source_url '
      'FROM ${Tables.contacts} $_c LEFT JOIN ${Tables.adTouches} t '
      'ON t.${CommonCols.id} = $_c.${ContactsCols.firstTouchId} '
      'WHERE $_c.${CommonCols.id} = ?';

  /// How many people each ready list holds, one column `r<i>` per [ReadyList] (in order).
  static SqlPart readyCounts(DateTime now) {
    final List<String> cols = <String>[];
    final List<Object?> params = <Object?>[];
    for (int i = 0; i < ReadyList.values.length; i++) {
      final SqlPart? p = ComputedTagSql.condition(ReadyList.values[i].ruleKey, c: _c, now: now);
      cols.add('COALESCE(SUM(CASE WHEN ${p?.sql ?? '0'} THEN 1 ELSE 0 END), 0) AS r$i');
      params.addAll(p?.params ?? const <Object?>[]);
    }
    return SqlPart(
      'SELECT ${cols.join(', ')} FROM ${Tables.contacts} $_c '
      'WHERE $_c.${CommonCols.deletedAt} IS NULL AND $_c.${ContactsCols.mergedIntoId} IS NULL',
      params,
    );
  }
}
