import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/cols/organizations_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/features/settings/domain/entities/messages_settings.dart';

/// Settings › Messages on this PC: the synced connection row and the member's own notices switch.
class LocalMessagesSettingsDatasource {
  const LocalMessagesSettingsDatasource({required this.db, required this.settings});

  final AppDatabase db;
  final LocalDeviceSettingsDatasource settings;

  /// The device setting that holds [memberId]'s "Tell me about new messages" switch (`1` or `0`;
  /// missing means on). The inbox notices read the same key.
  static String noticesKey(String memberId) => 'inbox.notices.$memberId';

  /// The clinic's own name beside each row, to compare it with the name Meta shows (F32).
  static const String _clinicName =
      '(SELECT ${OrganizationsCols.name} FROM ${Tables.organizations} LIMIT 1) AS clinic_name';

  static const String _sql =
      'SELECT *, $_clinicName FROM ${Tables.channelConnections} '
      "WHERE ${ChannelConnectionsCols.channel} = 'whatsapp' AND ${CommonCols.deletedAt} IS NULL "
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1';

  static const String _metaSql =
      'SELECT *, $_clinicName FROM ${Tables.channelConnections} '
      "WHERE ${ChannelConnectionsCols.channel} IN ('messenger', 'instagram') "
      'AND ${CommonCols.deletedAt} IS NULL ORDER BY ${ChannelConnectionsCols.channel}';

  /// The clinic's Messenger and Instagram rows (none until the owner connects them).
  Stream<List<MetaChannel>> watchMeta() => db
      .watch(_metaSql)
      .map(
        (List<DbRow> rows) => <MetaChannel>[
          for (final DbRow r in rows)
            MetaChannel(
              channel: (r[ChannelConnectionsCols.channel] as String?) ?? '',
              connected:
                  r[ChannelConnectionsCols.status] == MessagesConnectionState.connected.value,
              name: r[ChannelConnectionsCols.displayPhone] as String?,
              error: r[ChannelConnectionsCols.setupError] as String?,
              clinicName: r['clinic_name'] as String?,
            ),
        ],
      );

  Stream<MessagesConnection?> watchConnection() =>
      db.watch(_sql).map((List<DbRow> rows) => rows.isEmpty ? null : _connection(rows.first));

  static MessagesConnection _connection(DbRow r) => MessagesConnection(
    id: r[CommonCols.id]! as String,
    state: MessagesConnectionState.fromValue(r[ChannelConnectionsCols.status] as String?),
    displayPhone: r[ChannelConnectionsCols.displayPhone] as String?,
    quality: MessagesQuality.fromValue(r[ChannelConnectionsCols.quality] as String?),
    messagingLimit: r[ChannelConnectionsCols.messagingLimit] as String?,
    tokenExpiresAt: DateTime.tryParse((r[ChannelConnectionsCols.tokenExpiresAt] as String?) ?? ''),
    freeServiceUsed: (r[ChannelConnectionsCols.freeServiceUsed] as num?)?.toInt(),
    replyLimitMinutes:
        (r[ChannelConnectionsCols.replyLimitMinutes] as num?)?.toInt() ??
        MessagesLimits.replyDefault,
    manualDailyLimit:
        (r[ChannelConnectionsCols.manualDailyLimit] as num?)?.toInt() ??
        MessagesLimits.manualDefault,
    verifiedName: r[ChannelConnectionsCols.verifiedName] as String?,
    clinicName: r['clinic_name'] as String?,
  );

  /// Writes the two limits; the change uploads through `merge_row`.
  Future<void> saveLimits(
    String connectionId, {
    required int replyLimit,
    required int manualLimit,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.update(Tables.channelConnections, connectionId, <String, Object?>{
        ChannelConnectionsCols.replyLimitMinutes: replyLimit,
        ChannelConnectionsCols.manualDailyLimit: manualLimit,
      });
    });
  }

  Stream<bool> watchNotices(String memberId) =>
      settings.watchValue(noticesKey(memberId)).map((String? v) => v != '0');

  Future<void> setNotices(String memberId, {required bool on}) =>
      settings.writeValue(noticesKey(memberId), on ? '1' : '0');
}
