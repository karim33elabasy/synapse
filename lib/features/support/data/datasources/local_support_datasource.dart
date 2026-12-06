import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/platform_settings_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/support/domain/support_info.dart';

/// Reads `platform_settings.support_contact` from the local database (synced by the `platform` stream,
/// download only), so the screen works offline from the last synced copy.
class LocalSupportDatasource {
  const LocalSupportDatasource({required this.db});

  final AppDatabase db;

  static const String supportKey = 'support_contact';

  Stream<SupportInfo> watchSupport() {
    return db
        .watch(
          'SELECT ${PlatformSettingsCols.value} FROM ${Tables.platformSettings} WHERE id = ?',
          parameters: <Object?>[supportKey],
        )
        .map(fromRows);
  }

  /// No row or an unreadable one gives [SupportInfo.empty].
  static SupportInfo fromRows(List<DbRow> rows) {
    if (rows.isEmpty) {
      return SupportInfo.empty;
    }
    final Object? raw = rows.first[PlatformSettingsCols.value];
    try {
      return SupportInfo.fromJson(raw is String ? jsonDecode(raw) : raw);
    } on FormatException {
      return SupportInfo.empty;
    }
  }
}
