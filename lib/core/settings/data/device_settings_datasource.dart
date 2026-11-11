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
            rows.isEmpty
                ? null
                : rows.first[DeviceSettingsCols.value] as String?,
          ),
        );
  }

  @override
  Future<void> setThemeMode({required ThemeModeSetting mode}) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'DELETE FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
        <Object?>[themeKey],
      );
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceSettings} (${CommonCols.id}, ${DeviceSettingsCols.value}) VALUES (?, ?)',
        <Object?>[themeKey, mode.value],
      );
    });
  }
}
