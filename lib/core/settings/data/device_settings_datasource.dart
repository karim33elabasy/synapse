import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/device_settings_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/settings/domain/display_size.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';

abstract class MainDeviceSettingsDatasource {
  Stream<ThemeModeSetting> watchThemeMode();
  Future<void> setThemeMode({required ThemeModeSetting mode});

  /// This PC's display size in percent; null while none was chosen.
  Stream<int?> watchDisplaySize();

  /// Keeps [percent] as this PC's display size; null removes the choice.
  Future<void> setDisplaySize({required int? percent});

  Stream<EffectsSetting> watchEffectsSetting();
  Future<void> setEffectsSetting({required EffectsSetting setting});

  Stream<bool> watchReduceMotion();
  Future<void> setReduceMotion({required bool value});

  /// What Automatic learned about this PC; null while nothing (valid) is stored.
  Stream<AutoEffects?> watchAutoEffects();
  Future<void> saveAutoEffects({required AutoEffects auto});
}

class LocalDeviceSettingsDatasource implements MainDeviceSettingsDatasource {
  const LocalDeviceSettingsDatasource({required this.db});

  final AppDatabase db;

  static const String themeKey = 'theme_mode';

  /// The display size chosen on this PC ('80' … '125'); missing means this PC's default.
  static const String displaySizeKey = 'display_size';

  /// Visual effects: 'auto', 'full', 'light' or 'off'; missing or unknown reads as 'auto'.
  static const String effectsKey = 'effects_level';

  /// What the Automatic level learned: JSON {level, reason, at}; written by the governor only.
  static const String effectsAutoKey = 'effects_auto';

  /// Reduce motion: '0' or '1'; missing reads as '0'.
  static const String reduceMotionKey = 'reduce_motion';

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

  @override
  Stream<int?> watchDisplaySize() => watchValue(displaySizeKey).map(DisplaySize.parse);

  @override
  Future<void> setDisplaySize({required int? percent}) {
    if (percent == null) {
      return db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          'DELETE FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
          <Object?>[displaySizeKey],
        );
      });
    }
    return writeValue(displaySizeKey, '$percent');
  }

  @override
  Stream<EffectsSetting> watchEffectsSetting() =>
      watchValue(effectsKey).map(EffectsSetting.fromValue);

  @override
  Future<void> setEffectsSetting({required EffectsSetting setting}) =>
      writeValue(effectsKey, setting.value);

  @override
  Stream<bool> watchReduceMotion() => watchValue(reduceMotionKey).map((String? v) => v == '1');

  @override
  Future<void> setReduceMotion({required bool value}) =>
      writeValue(reduceMotionKey, value ? '1' : '0');

  @override
  Stream<AutoEffects?> watchAutoEffects() => watchValue(effectsAutoKey).map(_parseAuto);

  @override
  Future<void> saveAutoEffects({required AutoEffects auto}) =>
      writeValue(effectsAutoKey, jsonEncode(auto.toJson()));

  static AutoEffects? _parseAuto(String? raw) {
    if (raw == null) {
      return null;
    }
    try {
      final Object? json = jsonDecode(raw);
      return json is Map<String, Object?> ? AutoEffects.tryParse(json) : null;
    } on FormatException {
      return null;
    }
  }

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

  /// Removes one of this PC's settings (it follows the default again).
  Future<void> clearValue(String key) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'DELETE FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
        <Object?>[key],
      );
    });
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
