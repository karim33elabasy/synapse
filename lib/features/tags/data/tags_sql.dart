import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/cols/catalog_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/cols/visits_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/tags/domain/entities/computed_tags.dart';
import 'package:synapse/features/tags/domain/entities/tag_filter.dart';

/// A piece of SQL and the values it binds, in order.
class SqlPart {
  const SqlPart(this.sql, [this.params = const <Object?>[]]);

  final String sql;
  final List<Object?> params;
}

/// `YYYY-MM-DD HH:MM:SS` in UTC: what SQLite's `datetime()` gives, so text comparison is time order.
String sqlUtc(DateTime t) {
  final DateTime u = t.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${u.year.toString().padLeft(4, '0')}-${two(u.month)}-${two(u.day)} '
      '${two(u.hour)}:${two(u.minute)}:${two(u.second)}';
}

/// SQL of the catalogue and of the tags on a person. Values are always bound.
abstract final class TagsSql {
  static const String _id = CommonCols.id;
  static const String _del = CommonCols.deletedAt;

  /// An active tag row: a temporary tag past its end has left the person even before the server's
  /// job deletes the row (this PC may be offline). Parameter: now ([sqlUtc]).
  static String activeRow(String x) =>
      '($x.${ContactTagsCols.expiresAt} IS NULL OR datetime($x.${ContactTagsCols.expiresAt}) > ?)';

  static const String _owner =
      "CASE g.${TagsCols.owner} WHEN 'clinic' THEN 0 WHEN 'synapse' THEN 1 ELSE 2 END";

  /// Clinic tags, then Synapse tags, then system tags (FR-035).
  static const String order =
      "$_owner, CASE WHEN g.${TagsCols.kind} = 'system' THEN 1 ELSE 0 END, "
      'g.${TagsCols.sort}, g.${TagsCols.nameEn} COLLATE NOCASE';

  /// The catalogue with how many people carry each tag and when this PC last used it.
  /// Parameters: this PC's device id. [archived] keeps archived tags.
  static String catalogue({required bool archived}) =>
      'SELECT g.*, d.${DepartmentsCols.name} AS dep_name, d.${DepartmentsCols.nameI18n} AS dep_i18n, '
      '(SELECT COUNT(*) FROM ${Tables.contactTags} x WHERE x.${ContactTagsCols.tagId} = g.$_id) '
      'AS people, '
      '(SELECT MAX(x.${ContactTagsCols.addedAt}) FROM ${Tables.contactTags} x '
      'WHERE x.${ContactTagsCols.tagId} = g.$_id AND x.${CommonCols.deviceId} = ?) AS used_here '
      'FROM ${Tables.tags} g LEFT JOIN ${Tables.departments} d ON d.$_id = g.${TagsCols.departmentId} '
      'WHERE g.$_del IS NULL${archived ? '' : ' AND g.${TagsCols.archivedAt} IS NULL'} '
      'ORDER BY $order';

  /// The stored tags on a person, clinic's first. Parameters: contact id, now ([sqlUtc]).
  static String get personTags =>
      'SELECT g.*, ct.${ContactTagsCols.addedByKind} AS ct_by_kind, '
      'ct.${ContactTagsCols.addedBy} AS ct_by, ct.${ContactTagsCols.addedAt} AS ct_at, '
      'ct.${ContactTagsCols.expiresAt} AS ct_expires '
      'FROM ${Tables.contactTags} ct JOIN ${Tables.tags} g ON g.$_id = ct.${ContactTagsCols.tagId} '
      'WHERE ct.${ContactTagsCols.contactId} = ? AND g.$_del IS NULL AND ${activeRow('ct')} '
      'ORDER BY $order';

  /// Refreshes a person's tags whenever anything a tag (stored or computed) reads changes.
  /// Parameters: contact id ×5.
  static const String personProbe =
      'SELECT (SELECT COUNT(*) FROM ${Tables.contactTags} '
      'WHERE ${ContactTagsCols.contactId} = ?) AS t, '
      '(SELECT MAX(${CommonCols.updatedAt}) FROM ${Tables.tags}) AS g, '
      '(SELECT MAX(${CommonCols.updatedAt}) FROM ${Tables.contacts} WHERE $_id = ?) AS c, '
      '(SELECT MAX(${CommonCols.updatedAt}) FROM ${Tables.channelIdentities} '
      'WHERE ${ChannelIdentitiesCols.contactId} = ?) AS i, '
      '(SELECT COUNT(*) FROM ${Tables.visits} WHERE ${VisitsCols.contactId} = ?) AS v, '
      '(SELECT MAX(${ConversationsCols.lastMessageAt}) || COUNT(${ConversationsCols.waitingSince}) '
      "|| COALESCE(MAX(${ConversationsCols.ratingAt}), '') || SUM(COALESCE(${ConversationsCols.needsRating}, 0)) "
      '|| SUM(COALESCE(${ConversationsCols.ratingChecked}, 0)) '
      'FROM ${Tables.conversations} WHERE ${ConversationsCols.contactId} = ?) AS w';

  /// Rows of one person's tags (the 100 limit). Parameters: contact id.
  static const String countOf =
      'SELECT COUNT(*) AS n FROM ${Tables.contactTags} WHERE ${ContactTagsCols.contactId} = ?';

  static const String byId = 'SELECT * FROM ${Tables.tags} WHERE $_id = ? AND $_del IS NULL';

  static const String contactTagById = 'SELECT $_id FROM ${Tables.contactTags} WHERE $_id = ?';

  /// A person's tags of one exclusive group other than the one being added.
  static const String sameGroupOn =
      'SELECT ct.$_id AS id FROM ${Tables.contactTags} ct '
      'JOIN ${Tables.tags} g ON g.$_id = ct.${ContactTagsCols.tagId} '
      'WHERE ct.${ContactTagsCols.contactId} = ? AND g.${TagsCols.exclusiveGroup} = ? '
      'AND ct.${ContactTagsCols.tagId} <> ?';

  /// Another live tag with this English name. Parameters: name, id to skip.
  static const String sameName =
      'SELECT $_id FROM ${Tables.tags} WHERE $_del IS NULL '
      'AND TRIM(${TagsCols.nameEn}) = TRIM(?) COLLATE NOCASE AND $_id != ? LIMIT 1';

  static const String maxSort =
      "SELECT MAX(${TagsCols.sort}) AS s FROM ${Tables.tags} WHERE ${TagsCols.owner} = 'clinic'";

  static const String departments =
      'SELECT $_id AS id, ${DepartmentsCols.name} AS name, ${DepartmentsCols.nameI18n} AS name_i18n '
      'FROM ${Tables.departments} WHERE $_del IS NULL '
      'ORDER BY ${DepartmentsCols.isActive} DESC, ${DepartmentsCols.name}';
}

/// The local SQL condition of each shipped computed tag (data-model.md), on the person row
/// `<c>` of `contacts`. Nothing is stored per person (FR-032).
abstract final class ComputedTagSql {
  static const String _id = CommonCols.id;
  static const String _del = CommonCols.deletedAt;

  static String _identity(String c, String cond) =>
      'EXISTS (SELECT 1 FROM ${Tables.channelIdentities} ci '
      'WHERE ci.${ChannelIdentitiesCols.contactId} = $c.$_id AND ci.$_del IS NULL '
      "AND ci.${ChannelIdentitiesCols.channel} = 'whatsapp' AND $cond)";

  static String _wrote(String c) =>
      _identity(c, 'ci.${ChannelIdentitiesCols.lastInboundAt} IS NOT NULL');

  static String _noWhatsapp(String c) =>
      '(${_identity(c, "ci.${ChannelIdentitiesCols.waState} = 'none'")} AND NOT '
      '${_identity(c, "ci.${ChannelIdentitiesCols.waState} = 'confirmed'")})';

  /// The person and the files merged into them (two hops; review A item 15), for visit history.
  static String _mine(String c, String col) =>
      '($col = $c.$_id OR $col IN (SELECT m1.$_id FROM ${Tables.contacts} m1 '
      'WHERE m1.${ContactsCols.mergedIntoId} = $c.$_id UNION SELECT m2.$_id FROM ${Tables.contacts} m2 '
      'JOIN ${Tables.contacts} m1 ON m2.${ContactsCols.mergedIntoId} = m1.$_id '
      'WHERE m1.${ContactsCols.mergedIntoId} = $c.$_id))';

  static String _temperature(String c, String value) => "$c.${ContactsCols.temperature} = '$value'";

  static String _engagement(String c, String value) =>
      _identity(c, "ci.${ChannelIdentitiesCols.engagement} = '$value'");

  static SqlPart _noVisitSince(String c, DateTime cutoff) => SqlPart(
    'EXISTS (SELECT 1 FROM ${Tables.visits} vv WHERE ${_mine(c, 'vv.${VisitsCols.contactId}')} '
    'AND vv.$_del IS NULL) AND NOT EXISTS (SELECT 1 FROM ${Tables.visits} vv '
    'WHERE ${_mine(c, 'vv.${VisitsCols.contactId}')} AND vv.$_del IS NULL '
    'AND datetime(vv.${VisitsCols.visitedAt}) >= ?)',
    <Object?>[sqlUtc(cutoff)],
  );

  /// A value of the person's latest conversation rated by the AI or by hand (specs/017 computed tags).
  static String _rated(String c, String col) =>
      '(SELECT cr.$col FROM ${Tables.conversations} cr WHERE cr.${ConversationsCols.contactId} = $c.$_id '
      "AND cr.$_del IS NULL AND cr.${ConversationsCols.ratingSource} IN ('ai', 'manual') "
      'ORDER BY datetime(cr.${ConversationsCols.lastMessageAt}) DESC LIMIT 1)';

  static String _conversation(String c, String cond) =>
      'EXISTS (SELECT 1 FROM ${Tables.conversations} cq '
      'WHERE cq.${ConversationsCols.contactId} = $c.$_id AND cq.$_del IS NULL AND $cond)';

  /// A live run of the person: the runs where this PC has them (`automation.view`), else the server's count.
  static String _inFlow(String c, String? kind) {
    final String runs =
        'EXISTS (SELECT 1 FROM ${Tables.flowRuns} fr WHERE fr.${FlowRunsCols.contactId} = $c.$_id '
        "AND fr.${FlowRunsCols.status} IN ('active', 'waiting') AND COALESCE(fr.${FlowRunsCols.isTest}, 0) = 0"
        "${kind == null ? '' : " AND fr.${FlowRunsCols.kind} = '$kind'"})";
    return kind == null ? '(COALESCE($c.${ContactsCols.liveFlows}, 0) > 0 OR $runs)' : runs;
  }

  /// A service recorded in the last 90 days with no booking after it and no live run (station 4's report).
  static SqlPart _serviceNoNextStep(String c, DateTime now) => SqlPart(
    'EXISTS (SELECT 1 FROM ${Tables.visitItems} sv JOIN ${Tables.visits} vs '
    'ON vs.$_id = sv.${VisitItemsCols.visitId} WHERE vs.${VisitsCols.contactId} = $c.$_id '
    "AND vs.$_del IS NULL AND sv.$_del IS NULL AND sv.${VisitItemsCols.kind} = 'service' "
    'AND datetime(vs.${VisitsCols.visitedAt}) >= datetime(?) '
    'AND NOT EXISTS (SELECT 1 FROM ${Tables.appointments} sa WHERE sa.${AppointmentsCols.contactId} = $c.$_id '
    'AND sa.$_del IS NULL AND sa.${AppointmentsCols.status} NOT IN (${ApptStates.notLive}) '
    'AND (sa.${AppointmentsCols.date} > date(vs.${VisitsCols.visitedAt}) '
    'OR datetime(sa.${CommonCols.createdAt}) > datetime(vs.${VisitsCols.visitedAt})))) '
    'AND NOT ${_inFlow(c, null)}',
    <Object?>[sqlUtc(now.subtract(const Duration(days: 90)))],
  );

  /// The condition of [ruleKey] on the contact alias [c]; null for a key this app does not know
  /// (a newer app's tag): it then matches no one.
  static SqlPart? condition(String ruleKey, {required String c, required DateTime now}) {
    final DateTime local = now.toLocal();
    return switch (ruleKey) {
      ComputedTags.isLead => SqlPart("$c.${ContactsCols.lifecycle} = 'lead'"),
      ComputedTags.isPatient => SqlPart(
        "COALESCE($c.${ContactsCols.lifecycle}, 'active') NOT IN ('lead', 'merged')",
      ),
      // "Wrote on WhatsApp" and "No WhatsApp" never show together (review A item 14): a number
      // confirmed to have none wins over the history.
      ComputedTags.wroteOnWhatsapp => SqlPart('${_wrote(c)} AND NOT ${_noWhatsapp(c)}'),
      ComputedTags.cameFromAd => SqlPart('$c.${ContactsCols.firstTouchId} IS NOT NULL'),
      ComputedTags.directMessage => SqlPart(
        '$c.${ContactsCols.firstTouchId} IS NULL AND ${_wrote(c)}',
      ),
      ComputedTags.tempHot => SqlPart(_temperature(c, 'hot')),
      ComputedTags.tempWarm => SqlPart(_temperature(c, 'warm')),
      ComputedTags.tempCold => SqlPart(_temperature(c, 'cold')),
      ComputedTags.tempUnreachable => SqlPart(_temperature(c, 'unreachable')),
      ComputedTags.tempNotInterested => SqlPart(_temperature(c, 'not_interested')),
      ComputedTags.engEngaged => SqlPart(_engagement(c, 'engaged')),
      ComputedTags.engReadsNoReply => SqlPart(_engagement(c, 'reads_no_reply')),
      ComputedTags.engDoesNotRead => SqlPart(_engagement(c, 'does_not_read')),
      ComputedTags.hasWhatsapp => SqlPart(
        _identity(c, "ci.${ChannelIdentitiesCols.waState} = 'confirmed'"),
      ),
      ComputedTags.noWhatsapp => SqlPart(_noWhatsapp(c)),
      ComputedTags.noVisit6m => _noVisitSince(c, DateTime(local.year, local.month - 6, local.day)),
      ComputedTags.noVisit12m => _noVisitSince(c, DateTime(local.year - 1, local.month, local.day)),
      ComputedTags.waitingForReply => SqlPart(
        'EXISTS (SELECT 1 FROM ${Tables.conversations} cw '
        'WHERE cw.${ConversationsCols.contactId} = $c.$_id AND cw.$_del IS NULL '
        'AND cw.${ConversationsCols.waitingSince} IS NOT NULL)',
      ),
      ComputedTags.aiHot => SqlPart("${_rated(c, ConversationsCols.rating)} = 'hot'"),
      ComputedTags.aiWarm => SqlPart("${_rated(c, ConversationsCols.rating)} = 'warm'"),
      ComputedTags.aiCold => SqlPart("${_rated(c, ConversationsCols.rating)} = 'cold'"),
      ComputedTags.aiConcernPrice ||
      ComputedTags.aiConcernClean ||
      ComputedTags.aiConcernFear ||
      ComputedTags.aiConcernPlace ||
      ComputedTags.aiConcernDoctor ||
      ComputedTags.aiConcernLength => SqlPart(
        '(COALESCE(${_rated(c, ConversationsCols.aiConcerns)}, 0) & ${ComputedTags.concernBits[ruleKey]}) > 0',
      ),
      ComputedTags.aiUnrated => SqlPart(
        _conversation(c, 'COALESCE(cq.${ConversationsCols.needsRating}, 0) = 1'),
      ),
      ComputedTags.aiLowConfidence => SqlPart(
        _conversation(
          c,
          "cq.${ConversationsCols.ratingSource} = 'ai' AND cq.${ConversationsCols.aiConfidence} = 'low' "
          'AND COALESCE(cq.${ConversationsCols.ratingChecked}, 0) = 0',
        ),
      ),
      ComputedTags.inAnyFlow => SqlPart(_inFlow(c, null)),
      ComputedTags.inCareFlow => SqlPart(_inFlow(c, 'care')),
      ComputedTags.inSalesFlow => SqlPart(_inFlow(c, 'sales')),
      ComputedTags.serviceNoNextStep => _serviceNoNextStep(c, now),
      _ => null,
    };
  }

  /// Which computed tags apply to one person: one row with a 0/1 column `k<i>` per key of
  /// [keys]. Parameters are in the result.
  static SqlPart forPerson(List<String> keys, {required String contactId, required DateTime now}) {
    final List<String> cols = <String>[];
    final List<Object?> params = <Object?>[];
    for (int i = 0; i < keys.length; i++) {
      final SqlPart? p = condition(keys[i], c: 'c', now: now);
      cols.add('CASE WHEN ${p?.sql ?? '0'} THEN 1 ELSE 0 END AS k$i');
      params.addAll(p?.params ?? const <Object?>[]);
    }
    params.add(contactId);
    return SqlPart('SELECT ${cols.join(', ')} FROM ${Tables.contacts} c WHERE c.$_id = ?', params);
  }
}

/// "Has all / has any / has none" as chained `EXISTS` / `NOT EXISTS` on the person row `<c>`,
/// each answered by the `contact_tags (tag_id, contact_id)` index (FR-036, SC-006).
abstract final class TagFilterSql {
  static String _has(String c, String idTest) =>
      'EXISTS (SELECT 1 FROM ${Tables.contactTags} x WHERE $idTest '
      'AND x.${ContactTagsCols.contactId} = $c.${CommonCols.id} AND ${TagsSql.activeRow('x')})';

  static String _marks(int n) => List<String>.filled(n, '?').join(', ');

  /// One condition for one tag id (stored or computed).
  static SqlPart one(String id, {required String c, required DateTime now}) {
    final String? key = ComputedTags.keyOf(id);
    if (key != null) {
      final SqlPart? p = ComputedTagSql.condition(key, c: c, now: now);
      return p == null ? const SqlPart('0') : SqlPart('(${p.sql})', p.params);
    }
    return SqlPart(_has(c, 'x.${ContactTagsCols.tagId} = ?'), <Object?>[id, sqlUtc(now)]);
  }

  /// The WHERE parts of [f] (joined with AND by the caller). Empty for an empty filter.
  static List<SqlPart> conditions(TagFilter f, {required String c, required DateTime now}) {
    final List<SqlPart> out = <SqlPart>[];
    for (final String id in (f.all.toList()..sort())) {
      out.add(one(id, c: c, now: now));
    }
    if (f.any.isNotEmpty) {
      final List<String> ids = f.any.toList()..sort();
      final List<String> stored = ids.where((String i) => !ComputedTags.isComputedId(i)).toList();
      final List<SqlPart> ors = <SqlPart>[
        if (stored.isNotEmpty)
          SqlPart(_has(c, 'x.${ContactTagsCols.tagId} IN (${_marks(stored.length)})'), <Object?>[
            ...stored,
            sqlUtc(now),
          ]),
        for (final String id in ids.where(ComputedTags.isComputedId)) one(id, c: c, now: now),
      ];
      out.add(
        SqlPart('(${ors.map((SqlPart p) => p.sql).join(' OR ')})', <Object?>[
          for (final SqlPart p in ors) ...p.params,
        ]),
      );
    }
    for (final String id in (f.none.toList()..sort())) {
      final SqlPart p = one(id, c: c, now: now);
      out.add(SqlPart('NOT ${p.sql}', p.params));
    }
    return out;
  }
}
