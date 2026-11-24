import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/settings/domain/entities/messaging_rules.dart';

/// The clinic's `messaging_settings` row on this PC (specs/017 T031). The row is made by the server for every
/// clinic; a PC only updates it, and the change uploads through `merge_row`. Throws; the repository maps errors.
class LocalMessagingRulesDatasource {
  const LocalMessagingRulesDatasource({required this.db});

  final AppDatabase db;

  static const String _row =
      'SELECT * FROM ${Tables.messagingSettings} WHERE ${CommonCols.deletedAt} IS NULL '
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1';

  static int _int(Object? v, int fallback) => (v as num?)?.toInt() ?? fallback;

  static MessagingRules fromRow(DbRow r) => MessagingRules(
    id: r[CommonCols.id]! as String,
    quietFrom: _int(r[MessagingSettingsCols.quietFrom], MessagingRules.defaultQuietFrom),
    quietTo: _int(r[MessagingSettingsCols.quietTo], MessagingRules.defaultQuietTo),
    weeklyCap: _int(r[MessagingSettingsCols.weeklyCap], MessagingRules.defaultWeekly),
    weeklyMarketingCap: _int(
      r[MessagingSettingsCols.weeklyMarketingCap],
      MessagingRules.defaultWeeklyMarketing,
    ),
    dailySpendCapUsdMicro: _int(
      r[MessagingSettingsCols.dailySpendCapUsdMicro],
      MessagingRules.defaultSpendCapUsdMicro,
    ),
    spendTodayUsdMicro: _int(r[MessagingSettingsCols.spendTodayUsdMicro], 0),
    spendMonthUsdMicro: _int(r[MessagingSettingsCols.spendMonthUsdMicro], 0),
    testNumbers: (r[MessagingSettingsCols.testNumbers] as String?) ?? '',
    paused: <Object?>[1, '1', true, 'true'].contains(r[MessagingSettingsCols.enginePaused]),
    pausedReason: r[MessagingSettingsCols.enginePausedReason] as String?,
  );

  Stream<MessagingRules?> watch() =>
      db.watch(_row).map((List<DbRow> rows) => rows.isEmpty ? null : fromRow(rows.first));

  /// Only the columns a PC may write (never the cap or the spend lines).
  Future<void> save(MessagingRules r) => db.writeTransaction((DbTransaction tx) async {
    await tx.update(Tables.messagingSettings, r.id, <String, Object?>{
      MessagingSettingsCols.quietFrom: r.quietFrom,
      MessagingSettingsCols.quietTo: r.quietTo,
      MessagingSettingsCols.weeklyCap: r.weeklyCap,
      MessagingSettingsCols.weeklyMarketingCap: r.weeklyMarketingCap,
      MessagingSettingsCols.testNumbers: MessagingRules.cleanTestNumbers(r.testNumbers) ?? '',
    });
  });

  Future<void> setPaused(String id, {required bool paused, String? reason}) =>
      db.writeTransaction((DbTransaction tx) async {
        await tx.update(Tables.messagingSettings, id, <String, Object?>{
          MessagingSettingsCols.enginePaused: paused ? 1 : 0,
          MessagingSettingsCols.enginePausedReason: paused ? reason : null,
        });
      });
}
