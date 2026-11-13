import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/device_settings_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

/// Reads the setup guide's progress from the local database, live.
class LocalSetupDatasource {
  const LocalSetupDatasource({required this.db});

  final AppDatabase db;

  static const String dismissedKey = 'setup_dismissed';

  static const String _sql =
      '''
SELECT
  (SELECT settings FROM ${Tables.organizations} LIMIT 1) AS settings,
  (SELECT COUNT(*) FROM ${Tables.catalogItems}
     WHERE kind = 'service' AND is_active = 1 AND deleted_at IS NULL) AS services,
  (SELECT COUNT(*) FROM ${Tables.catalogItems}
     WHERE kind = 'service' AND is_active = 1 AND deleted_at IS NULL
       AND default_price_minor IS NULL) AS unpriced,
  (SELECT COUNT(*) FROM ${Tables.doctors} WHERE is_active = 1 AND deleted_at IS NULL) AS doctors,
  (SELECT COUNT(*) FROM ${Tables.doctors} d WHERE d.is_active = 1 AND d.deleted_at IS NULL
     AND NOT EXISTS (SELECT 1 FROM ${Tables.doctorPeriods} p
                     WHERE p.doctor_id = d.id AND p.deleted_at IS NULL)) AS without_hours,
  (SELECT COUNT(*) FROM ${Tables.members} WHERE is_active = 1) AS staff,
  (SELECT COUNT(*) FROM ${Tables.appointments} WHERE deleted_at IS NULL) AS bookings,
  (SELECT ${DeviceSettingsCols.value} FROM ${Tables.deviceSettings}
     WHERE ${CommonCols.id} = '$dismissedKey') AS dismissed
''';

  static int _int(Object? v) => v is int ? v : 0;

  Stream<SetupStatus> watch() => db.watch(_sql).map((List<DbRow> rows) {
    final DbRow r = rows.isEmpty ? const <String, Object?>{} : rows.first;
    Map<String, dynamic> settings = const <String, dynamic>{};
    final Object? raw = r['settings'];
    if (raw is String && raw.isNotEmpty) {
      try {
        final Object? v = jsonDecode(raw);
        if (v is Map<String, dynamic>) {
          settings = v;
        }
      } on FormatException {
        // treated as not saved yet
      }
    }
    return SetupStatus(
      // The clock is set only when the owner saved Region and calendar.
      regionSaved: settings.containsKey('clock'),
      services: _int(r['services']),
      unpriced: _int(r['unpriced']),
      doctors: _int(r['doctors']),
      doctorsWithoutHours: _int(r['without_hours']),
      staff: _int(r['staff']),
      bookings: _int(r['bookings']),
      dismissed: r['dismissed'] == '1',
      moneySaved: settings.containsKey('money'),
    );
  });

  Future<void> setDismissed(bool dismissed) => db.writeTransaction((DbTransaction tx) async {
    await tx.executeLocal(
      'DELETE FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
      <Object?>[dismissedKey],
    );
    await tx.executeLocal(
      'INSERT INTO ${Tables.deviceSettings} (${CommonCols.id}, ${DeviceSettingsCols.value}) VALUES (?, ?)',
      <Object?>[dismissedKey, dismissed ? '1' : '0'],
    );
  });
}
