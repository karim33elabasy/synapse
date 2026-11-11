import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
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

  test('defaults to light when nothing is stored', () async {
    expect(await ds.watchThemeMode().first, ThemeModeSetting.light);
  });

  test('theme mode round-trips and is stored once', () async {
    await ds.setThemeMode(mode: ThemeModeSetting.dark);
    await ds.setThemeMode(mode: ThemeModeSetting.dark);
    expect(await ds.watchThemeMode().first, ThemeModeSetting.dark);
    expect(
      (await t.db.getAll('SELECT * FROM ${Tables.deviceSettings}')).length,
      1,
    );
    await ds.setThemeMode(mode: ThemeModeSetting.light);
    expect(await ds.watchThemeMode().first, ThemeModeSetting.light);
  });

  test('an unknown stored value falls back to light', () async {
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceSettings} (id, value) VALUES (?, ?)',
        <Object?>['theme_mode', 'sepia'],
      );
    });
    expect(await ds.watchThemeMode().first, ThemeModeSetting.light);
  });
}
