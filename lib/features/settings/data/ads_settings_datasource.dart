import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/ad_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/settings/domain/entities/ads_settings.dart';

/// The clinic's `ad_settings` row and its connected `ad_accounts` on this PC (specs/018 T016). Both are made by the
/// server and reach every member; a PC writes only `send_outcomes`, which uploads through `merge_row`
/// (reports.money_ads). No money and no token is in either table. Throws; the repository maps errors.
class LocalAdsSettingsDatasource {
  const LocalAdsSettingsDatasource({required this.db});

  final AppDatabase db;

  static const String _accountsJson = 'accounts_json';

  static const String _row =
      'SELECT s.*, (SELECT json_group_array(json_object('
      "'id', a.${AdAccountsCols.metaAccountId}, 'name', a.${AdAccountsCols.name}, "
      "'currency', a.${AdAccountsCols.currency}, 'zone', a.${AdAccountsCols.timezoneName})) "
      'FROM (SELECT * FROM ${Tables.adAccounts} '
      "WHERE ${AdAccountsCols.state} = 'connected' ORDER BY ${AdAccountsCols.connectedAt}) a) AS $_accountsJson "
      'FROM ${Tables.adSettings} s WHERE s.${CommonCols.deletedAt} IS NULL '
      'ORDER BY s.${CommonCols.updatedAt} DESC LIMIT 1';

  static bool _bool(Object? v, {bool fallback = false}) =>
      v == null ? fallback : (v == 1 || v == true || v == '1' || v == 'true');

  static String? _text(Object? v) {
    final String s = (v as String?)?.trim() ?? '';
    return s.isEmpty ? null : s;
  }

  static List<AdsAccount> _accounts(Object? raw) {
    if (raw is! String || raw.isEmpty) {
      return const <AdsAccount>[];
    }
    final Object? list = jsonDecode(raw);
    if (list is! List) {
      return const <AdsAccount>[];
    }
    return <AdsAccount>[
      for (final Object? e in list)
        if (e is Map && e['id'] is String)
          AdsAccount(
            metaAccountId: e['id'] as String,
            name: (e['name'] as String?) ?? '',
            currency: (e['currency'] as String?) ?? '',
            timezoneName: (e['zone'] as String?) ?? '',
          ),
    ];
  }

  static AdsSettings fromRow(DbRow r) => AdsSettings(
    id: r[CommonCols.id]! as String,
    mode: _text(r[AdSettingsCols.mode]) ?? 'off',
    state: _text(r[AdSettingsCols.state]) ?? 'not_connected',
    brokenReason: _text(r[AdSettingsCols.brokenReason]),
    datasetName: _text(r[AdSettingsCols.datasetName]),
    datasetId: _text(r[AdSettingsCols.datasetId]),
    sendOutcomes: _bool(r[AdSettingsCols.sendOutcomes], fallback: true),
    sendOutcomesChanged: _text(r[AdSettingsCols.sendOutcomesAt]) != null,
    testMode: _bool(r[AdSettingsCols.testMode]),
    lastPullAt: DateTime.tryParse((r[AdSettingsCols.lastPullAt] as String?) ?? '')?.toUtc(),
    accounts: _accounts(r[_accountsJson]),
  );

  Stream<AdsSettings?> watch() =>
      db.watch(_row).map((List<DbRow> rows) => rows.isEmpty ? null : fromRow(rows.first));

  /// The owner's switch: only `send_outcomes` (and the stamps the database adds) is written, so the upload is the
  /// one PATCH the connector sends to `merge_row`.
  Future<void> setSendOutcomes(String id, {required bool on}) =>
      db.writeTransaction((DbTransaction tx) async {
        await tx.update(Tables.adSettings, id, <String, Object?>{
          AdSettingsCols.sendOutcomes: on ? 1 : 0,
        });
      });
}
