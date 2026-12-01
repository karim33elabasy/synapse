import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/config/app_config.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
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

  /// The clinic's AI rating switch and the platform side: the row's two columns and the two `app_config` rows.
  static const String _ai =
      'SELECT (SELECT ${EngagementSettingsCols.aiRating} FROM ${Tables.engagementSettings} '
      'WHERE ${CommonCols.deletedAt} IS NULL ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1) AS clinic, '
      '(SELECT ${EngagementSettingsCols.aiPlatformOn} FROM ${Tables.engagementSettings} '
      'WHERE ${CommonCols.deletedAt} IS NULL ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1) AS platform, '
      '(SELECT ${AppConfigCols.switches} FROM ${Tables.appConfig} WHERE ${CommonCols.orgId} IS NULL LIMIT 1) AS g, '
      '(SELECT ${AppConfigCols.switches} FROM ${Tables.appConfig} WHERE ${CommonCols.orgId} IS NOT NULL LIMIT 1) AS c';

  static bool _on(Object? v) => <Object?>[1, '1', true, 'true'].contains(v);

  /// The switch from one row of [_ai]: the clinic's choice is on until a row says otherwise; the platform side is
  /// off until the server has said it is on (and the "ai" switch of `app_config` is not off).
  static AiRatingSwitch aiFromRow(DbRow? r) {
    final AppConfig config = AppConfig.fromRows(<DbRow>[
      <String, Object?>{CommonCols.orgId: null, AppConfigCols.switches: r?['g']},
      <String, Object?>{CommonCols.orgId: 'clinic', AppConfigCols.switches: r?['c']},
    ]);
    return AiRatingSwitch(
      clinicOn: r?['clinic'] == null || _on(r?['clinic']),
      platformOn: _on(r?['platform']) && config.isOn(AppConfig.ai),
    );
  }

  Stream<AiRatingSwitch> watchAi() =>
      db.watch(_ai).map((List<DbRow> rows) => aiFromRow(rows.isEmpty ? null : rows.first));

  /// Writes the clinic's own switch on its row (or the row with the server's id), uploaded through `merge_row`.
  Future<void> saveAi({required bool on}) => db.writeTransaction((DbTransaction tx) async {
    final DbRow? row = await tx.getOptional(_row);
    if (row != null) {
      await tx.update(Tables.engagementSettings, row[CommonCols.id]! as String, <String, Object?>{
        EngagementSettingsCols.aiRating: on ? 1 : 0,
      });
    } else {
      await tx.insert(Tables.engagementSettings, <String, Object?>{
        CommonCols.id: rowId(identity.orgId),
        EngagementSettingsCols.aiRating: on ? 1 : 0,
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
    final DateTime today = DateTime(now.toLocal().year, now.toLocal().month, now.toLocal().day);
    // What the person does as points (Ready 90, Interested 60, Quiet 20), joined with the intent by the weight
    // (specs/017 R30); a booking or a visit in the last 7 days is Ready whatever the numbers.
    const String eng = '(CASE WHEN h = 1 THEN 90 WHEN w = 1 THEN 60 ELSE 20 END)';
    const String joined = 'ROUND(($eng * (100 - ?) + it * ?) / 100.0)';
    const String word =
        "CASE WHEN b = 1 THEN 'hot' WHEN ? = 0 OR it IS NULL THEN "
        "(CASE WHEN h = 1 THEN 'hot' WHEN w = 1 THEN 'warm' ELSE 'cold' END) "
        "WHEN $joined >= ? THEN 'hot' WHEN $joined >= ? THEN 'warm' ELSE 'cold' END";
    final DbRow? r = await db.getOptional(
      'WITH f AS (SELECT $hot AS h, $warm AS w, $_intent AS it, $_booked AS b $people), '
      'g AS (SELECT $word AS t FROM f) '
      "SELECT SUM(CASE WHEN t = 'hot' THEN 1 ELSE 0 END) AS h, "
      "SUM(CASE WHEN t = 'warm' THEN 1 ELSE 0 END) AS w, "
      "SUM(CASE WHEN t = 'cold' THEN 1 ELSE 0 END) AS k FROM g",
      <Object?>[
        sqlUtc(now.subtract(Duration(days: s.hotWithinDays))),
        s.hotReplyMinutes * 60,
        cold,
        cold,
        sqlUtc(now.subtract(const Duration(days: 7))),
        _day(today.subtract(const Duration(days: 7))),
        _day(today),
        s.intentWeight,
        s.intentWeight,
        s.intentWeight,
        s.hotMin,
        s.intentWeight,
        s.intentWeight,
        s.warmMin,
      ],
    );
    return _counts(r);
  }

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// The person's intent: the latest AI score (a low-confidence one only once checked) or hand grade as points;
  /// null when there is none (`temperature_of`, research R30).
  static const String _intent =
      '(SELECT CASE WHEN cv.${ConversationsCols.ratingSource} = \'ai\' '
      "AND cv.${ConversationsCols.aiConfidence} = 'low' AND COALESCE(cv.${ConversationsCols.ratingChecked}, 0) = 0 "
      'THEN NULL '
      "WHEN cv.${ConversationsCols.ratingSource} = 'ai' AND cv.${ConversationsCols.aiScore} IS NOT NULL "
      'THEN cv.${ConversationsCols.aiScore} '
      "ELSE CASE cv.${ConversationsCols.rating} WHEN 'hot' THEN 90 WHEN 'warm' THEN 60 WHEN 'cold' THEN 20 END END "
      'FROM ${Tables.conversations} cv WHERE cv.${ConversationsCols.contactId} = c.${CommonCols.id} '
      'AND cv.${CommonCols.deletedAt} IS NULL '
      "AND cv.${ConversationsCols.ratingSource} IN ('ai', 'manual') AND cv.${ConversationsCols.rating} IS NOT NULL "
      'ORDER BY datetime(cv.${ConversationsCols.ratingAt}) DESC LIMIT 1)';

  /// Booked in the last 7 days (not cancelled or missed), or arrived in the last 7 days. Parameters: the UTC time
  /// 7 days ago, the first and last local day.
  static const String _booked =
      'EXISTS (SELECT 1 FROM ${Tables.appointments} a WHERE a.${AppointmentsCols.contactId} = c.${CommonCols.id} '
      'AND a.${CommonCols.deletedAt} IS NULL AND ((datetime(a.${CommonCols.createdAt}) > datetime(?) '
      'AND a.${AppointmentsCols.status} NOT IN (${ApptStates.notLive})) '
      "OR (a.${AppointmentsCols.status} IN ('arrived', 'in_room', 'done') "
      'AND a.${AppointmentsCols.date} BETWEEN ? AND ?)))';

  static TemperatureCounts _counts(DbRow? r) => TemperatureCounts(
    hot: ((r?['h'] as num?) ?? 0).toInt(),
    warm: ((r?['w'] as num?) ?? 0).toInt(),
    cold: ((r?['k'] as num?) ?? 0).toInt(),
  );
}
