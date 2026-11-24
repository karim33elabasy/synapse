import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/tags/data/tags_sql.dart';
import 'package:synapse/features/tags/domain/entities/engagement_settings.dart';

/// The clinic's `engagement_settings` row on this PC, and a local preview of what the thresholds
/// do. Throws; the repository maps errors.
class LocalTemperatureSettingsDatasource {
  const LocalTemperatureSettingsDatasource({
    required this.db,
    required this.identity,
    required this.clock,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  static const String _row =
      'SELECT * FROM ${Tables.engagementSettings} WHERE ${CommonCols.deletedAt} IS NULL '
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1';

  /// The server's id of a clinic's row: `_uuid_v5(org || 'engagement_settings')`.
  static String rowId(String orgId) => DeterministicId.global('${orgId}engagement_settings');

  static EngagementSettings fromRow(DbRow? r) => r == null
      ? EngagementSettings.defaults
      : EngagementSettings.fromValues(<EngagementField, int?>{
          for (final EngagementField f in EngagementField.values) f: (r[f.column] as num?)?.toInt(),
        });

  Stream<EngagementSettings> watch() =>
      db.watch(_row).map((List<DbRow> rows) => fromRow(rows.isEmpty ? null : rows.first));

  /// Updates the synced row, or writes it with the server's id when it has not synced yet; either
  /// way it uploads through `merge_row`.
  Future<void> save(EngagementSettings s) => db.writeTransaction((DbTransaction tx) async {
    final DbRow? row = await tx.getOptional(_row);
    if (row != null) {
      await tx.update(Tables.engagementSettings, row[CommonCols.id]! as String, s.toRow());
    } else {
      await tx.insert(Tables.engagementSettings, <String, Object?>{
        CommonCols.id: rowId(identity.orgId),
        ...s.toRow(),
      });
    }
  });

  static const String _i = 'ci';

  static String _identity(String cond) =>
      'EXISTS (SELECT 1 FROM ${Tables.channelIdentities} $_i '
      'WHERE $_i.${ChannelIdentitiesCols.contactId} = c.${CommonCols.id} '
      'AND $_i.${CommonCols.deletedAt} IS NULL AND $cond)';

  /// Hot, warm and cold with [s], the server's rule (`temperature_of`) on this PC's identities, for
  /// the people whose temperature depends on the thresholds (the others stay as they are). With no
  /// identities on this PC (a member who does not see the Inbox) it counts the stored temperatures.
  Future<TemperatureCounts> preview(EngagementSettings s) async {
    final DateTime now = clock.now();
    final DbRow? ids = await db.getOptional(
      'SELECT COUNT(*) AS n FROM ${Tables.channelIdentities} WHERE ${CommonCols.deletedAt} IS NULL',
    );
    const String people =
        'FROM ${Tables.contacts} c WHERE c.${CommonCols.deletedAt} IS NULL '
        'AND c.${ContactsCols.mergedIntoId} IS NULL '
        "AND c.${ContactsCols.temperature} IN ('hot', 'warm', 'cold')";
    if (((ids?['n'] as num?) ?? 0) == 0) {
      final DbRow? r = await db.getOptional(
        "SELECT SUM(CASE WHEN c.${ContactsCols.temperature} = 'hot' THEN 1 ELSE 0 END) AS h, "
        "SUM(CASE WHEN c.${ContactsCols.temperature} = 'warm' THEN 1 ELSE 0 END) AS w, "
        "SUM(CASE WHEN c.${ContactsCols.temperature} = 'cold' THEN 1 ELSE 0 END) AS k $people",
      );
      return _counts(r);
    }
    final String hot = _identity(
      'datetime($_i.${ChannelIdentitiesCols.lastReplyAt}) > ? '
      'AND COALESCE($_i.${ChannelIdentitiesCols.medianReplySecs}, 0) <= ?',
    );
    final String warm = _identity(
      '(datetime($_i.${ChannelIdentitiesCols.lastReplyAt}) > ? '
      'OR datetime($_i.${ChannelIdentitiesCols.lastInboundAt}) > ? '
      "OR $_i.${ChannelIdentitiesCols.engagement} = 'reads_no_reply')",
    );
    final String cold = sqlUtc(now.subtract(Duration(days: s.coldAfterDays)));
    final DbRow? r = await db.getOptional(
      'WITH f AS (SELECT $hot AS h, $warm AS w $people) '
      'SELECT SUM(h) AS h, SUM(CASE WHEN h = 0 AND w = 1 THEN 1 ELSE 0 END) AS w, '
      'SUM(CASE WHEN h = 0 AND w = 0 THEN 1 ELSE 0 END) AS k FROM f',
      <Object?>[
        sqlUtc(now.subtract(Duration(days: s.hotWithinDays))),
        s.hotReplyMinutes * 60,
        cold,
        cold,
      ],
    );
    return _counts(r);
  }

  static TemperatureCounts _counts(DbRow? r) => TemperatureCounts(
    hot: ((r?['h'] as num?) ?? 0).toInt(),
    warm: ((r?['w'] as num?) ?? 0).toInt(),
    cold: ((r?['k'] as num?) ?? 0).toInt(),
  );
}
