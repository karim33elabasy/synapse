import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/device_settings_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';

abstract class MainDeviceSettingsDatasource {
  Stream<ThemeModeSetting> watchThemeMode();
  Future<void> setThemeMode({required ThemeModeSetting mode});
}

class LocalDeviceSettingsDatasource implements MainDeviceSettingsDatasource {
  const LocalDeviceSettingsDatasource({required this.db});

  final AppDatabase db;

  static const String themeKey = 'theme_mode';

  @override
  Stream<ThemeModeSetting> watchThemeMode() {
    return db
        .watch(
          'SELECT ${DeviceSettingsCols.value} FROM ${Tables.deviceSettings} '
          'WHERE ${CommonCols.id} = ?',
          parameters: <Object?>[themeKey],
        )
        .map(
          (List<DbRow> rows) => ThemeModeSetting.fromValue(
            rows.isEmpty ? null : rows.first[DeviceSettingsCols.value] as String?,
          ),
        );
  }

  @override
  Future<void> setThemeMode({required ThemeModeSetting mode}) => writeValue(themeKey, mode.value);

  /// One value of this PC's own settings (never synced); null when it was never written.
  Future<String?> readValue(String key) async {
    final DbRow? row = await db.getOptional(
      'SELECT ${DeviceSettingsCols.value} FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
      <Object?>[key],
    );
    return row?[DeviceSettingsCols.value] as String?;
  }

  /// Live value of one of this PC's settings; null while it was never written.
  Stream<String?> watchValue(String key) {
    return db
        .watch(
          'SELECT ${DeviceSettingsCols.value} FROM ${Tables.deviceSettings} '
          'WHERE ${CommonCols.id} = ?',
          parameters: <Object?>[key],
        )
        .map(
          (List<DbRow> rows) =>
              rows.isEmpty ? null : rows.first[DeviceSettingsCols.value] as String?,
        );
  }

  Future<void> writeValue(String key, String value) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'DELETE FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
        <Object?>[key],
      );
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceSettings} (${CommonCols.id}, ${DeviceSettingsCols.value}) VALUES (?, ?)',
        <Object?>[key, value],
      );
    });
  }
}
