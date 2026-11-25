import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';

import '../../helpers/test_database.dart';

void main() {
  late TestDatabase t;
  late LocalDeviceSettingsDatasource ds;

  setUp(() async {
    t = await TestDatabase.open();
    ds = LocalDeviceSettingsDatasource(db: t.db);
  });
  tearDown(() => t.dispose());

  test('defaults to dark when nothing is stored', () async {
    expect(await ds.watchThemeMode().first, ThemeModeSetting.dark);
  });

  test('theme mode round-trips and is stored once', () async {
    await ds.setThemeMode(mode: ThemeModeSetting.dark);
    await ds.setThemeMode(mode: ThemeModeSetting.dark);
    expect(await ds.watchThemeMode().first, ThemeModeSetting.dark);
    expect((await t.db.getAll('SELECT * FROM ${Tables.deviceSettings}')).length, 1);
    await ds.setThemeMode(mode: ThemeModeSetting.light);
    expect(await ds.watchThemeMode().first, ThemeModeSetting.light);
  });

  test('an unknown stored value falls back to dark', () async {
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceSettings} (id, value) VALUES (?, ?)',
        <Object?>['theme_mode', 'sepia'],
      );
    });
    expect(await ds.watchThemeMode().first, ThemeModeSetting.dark);
  });

  test('a stored light choice stays light', () async {
    await ds.setThemeMode(mode: ThemeModeSetting.light);
    expect(await ds.watchThemeMode().first, ThemeModeSetting.light);
  });

  group('effects and motion', () {
    test('default to Automatic, motion on, nothing learned', () async {
      expect(await ds.watchEffectsSetting().first, EffectsSetting.auto);
      expect(await ds.watchReduceMotion().first, isFalse);
      expect(await ds.watchAutoEffects().first, isNull);
    });

    test('round-trip as local rows', () async {
      await ds.setEffectsSetting(setting: EffectsSetting.light);
      await ds.setReduceMotion(value: true);
      final AutoEffects auto = AutoEffects(
        level: EffectsLevel.off,
        reason: AutoEffectsReason.p90Raster,
        at: DateTime.utc(2026, 11, 25, 9),
      );
      await ds.saveAutoEffects(auto: auto);
      expect(await ds.watchEffectsSetting().first, EffectsSetting.light);
      expect(await ds.watchReduceMotion().first, isTrue);
      expect(await ds.watchAutoEffects().first, auto);
      await ds.setReduceMotion(value: false);
      expect(await ds.watchReduceMotion().first, isFalse);
    });

    test('unknown or broken stored values read as the defaults', () async {
      Future<void> put(String key, String value) {
        return t.db.writeTransaction((DbTransaction tx) async {
          await tx.executeLocal(
            'INSERT INTO ${Tables.deviceSettings} (id, value) VALUES (?, ?)',
            <Object?>[key, value],
          );
        });
      }

      await put('effects_level', 'ultra');
      await put('reduce_motion', 'maybe');
      await put('effects_auto', '{not json');
      expect(await ds.watchEffectsSetting().first, EffectsSetting.auto);
      expect(await ds.watchReduceMotion().first, isFalse);
      expect(await ds.watchAutoEffects().first, isNull);
    });
  });
}
