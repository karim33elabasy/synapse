import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/data/device_datasource.dart';
import 'package:synapse/core/auth/data/device_registration_model.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';

import '../../helpers/test_database.dart';

DeviceRegistrationModel _reg(String code) => DeviceRegistrationModel(
  orgId: 'org-1',
  branchId: 'branch-1',
  branchCode: 'MN',
  deviceId: 'device-$code',
  deviceCode: code,
  deviceName: 'Reception $code',
  registeredAt: DateTime.utc(2026, 11, 12),
);

void main() {
  late TestDatabase t;
  late LocalDeviceDatasource ds;

  setUp(() async {
    t = await TestDatabase.open();
    ds = LocalDeviceDatasource(db: t.db);
  });
  tearDown(() => t.dispose());

  test('practice data is detected, then cleared with its counters and upload queue', () async {
    expect(await ds.hasPracticeData(), isFalse);
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.insert(Tables.contacts, <String, Object?>{
        'full_name': 'Practice One',
        'code': 'LOC-A-000001',
      });
      await tx.executeLocal(
        'INSERT INTO ${Tables.localCounters} (id, value) VALUES (?, ?)',
        <Object?>['contact:LOC-A', 1],
      );
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceSettings} (id, value) VALUES (?, ?)',
        <Object?>['theme_mode', 'dark'],
      );
    });
    expect(await ds.hasPracticeData(), isTrue);
    expect(await t.db.getAll('SELECT 1 FROM ps_crud'), isNotEmpty);

    await ds.clearPracticeData();

    expect(await ds.hasPracticeData(), isFalse);
    expect(await t.db.getAll('SELECT 1 FROM ${Tables.localCounters}'), isEmpty);
    expect(await t.db.getAll('SELECT 1 FROM ps_crud'), isEmpty, reason: 'nothing may be uploaded');
    final DbRow? setting = await t.db.getOptional(
      'SELECT value FROM ${Tables.deviceSettings} WHERE id = ?',
      <Object?>['theme_mode'],
    );
    expect(setting?['value'], 'dark', reason: 'device settings survive');
  });

  test('storeRegistration keeps exactly one row and the stream follows it', () async {
    expect(await ds.watchRegistration().first, isNull);
    await ds.storeRegistration(_reg('A'));
    await ds.storeRegistration(_reg('B'));
    final DeviceRegistrationModel? now = await ds.watchRegistration().first;
    expect(now?.deviceCode, 'B');
    expect(await t.db.getAll('SELECT 1 FROM ${Tables.deviceRegistration}'), hasLength(1));
  });
}
