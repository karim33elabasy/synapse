import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/data/idle_lock_repo_impl.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';

import '../../helpers/test_database.dart';

void main() {
  test('parse reads 1 to 30 and falls back to 15 for anything else', () {
    expect(IdleLockRepoImpl.parse('{"idle_lock_minutes": 12}'), 12);
    expect(IdleLockRepoImpl.parse('{"idle_lock_minutes": 1}'), 1);
    expect(IdleLockRepoImpl.parse('{"idle_lock_minutes": 30}'), 30);
    for (final String? bad in <String?>[
      null,
      '',
      '{}',
      '{"idle_lock_minutes": 0}',
      '{"idle_lock_minutes": 31}',
      '{"idle_lock_minutes": 2.5}',
      '{"idle_lock_minutes": "7"}',
      'not json',
    ]) {
      expect(IdleLockRepoImpl.parse(bad), 15, reason: '$bad');
    }
  });

  test('a PC\'s own value is 1 to 30, anything else follows the clinic', () {
    expect(IdleLockRepoImpl.parseDevice('3'), 3);
    expect(IdleLockRepoImpl.parseDevice('0'), isNull);
    expect(IdleLockRepoImpl.parseDevice('31'), isNull);
    expect(IdleLockRepoImpl.parseDevice(null), isNull);
    expect(IdleLockRepoImpl.parseDevice('x'), isNull);
  });

  test('watch gives 15 before any clinic arrives, then follows the synced setting', () async {
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    final IdleLockRepoImpl repo = IdleLockRepoImpl(db: t.db);
    final List<int> seen = <int>[];
    final sub = repo.watchIdleLockMinutes().listen(
      (Either<Failure, int> e) => e.fold((_) {}, seen.add),
    );
    addTearDown(sub.cancel);
    // Wait for the first emission (the default) before the clinic arrives; a fixed delay was flaky under load.
    for (int i = 0; i < 100 && seen.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO organizations (id, name, settings) VALUES (?, ?, ?)',
        <Object?>['o1', 'Clinic', '{"idle_lock_minutes": 12}'],
      );
    });
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(seen.first, 15);
    expect(seen.last, 12);

    // This PC's own choice wins over the clinic's; removing it follows the clinic again.
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('INSERT INTO device_settings (id, value) VALUES (?, ?)', <Object?>[
        IdleLockRepoImpl.deviceKey,
        '3',
      ]);
    });
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(seen.last, 3);
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM device_settings WHERE id = ?', <Object?>[
        IdleLockRepoImpl.deviceKey,
      ]);
    });
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(seen.last, 12);
  });

  test('a PC choice of 5 or 10 follows the clinic again once; other choices stay', () async {
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    Future<void> put(String value) => t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM device_settings WHERE id = ?', <Object?>[
        IdleLockRepoImpl.deviceKey,
      ]);
      await tx.executeLocal('INSERT INTO device_settings (id, value) VALUES (?, ?)', <Object?>[
        IdleLockRepoImpl.deviceKey,
        value,
      ]);
    });
    Future<String?> own() async {
      final DbRow? r = await t.db.getOptional(
        'SELECT value FROM device_settings WHERE id = ?',
        <Object?>[IdleLockRepoImpl.deviceKey],
      );
      return r?['value'] as String?;
    }

    await put('10');
    await IdleLockRepoImpl.resetOldDefaultChoice(t.db);
    expect(await own(), isNull);
    // After the one-time reset a deliberate 10 is kept.
    await put('10');
    await IdleLockRepoImpl.resetOldDefaultChoice(t.db);
    expect(await own(), '10');
  });

  test('a PC choice other than the old defaults survives the reset', () async {
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('INSERT INTO device_settings (id, value) VALUES (?, ?)', <Object?>[
        IdleLockRepoImpl.deviceKey,
        '3',
      ]);
    });
    await IdleLockRepoImpl.resetOldDefaultChoice(t.db);
    final DbRow? r = await t.db.getOptional(
      'SELECT value FROM device_settings WHERE id = ?',
      <Object?>[IdleLockRepoImpl.deviceKey],
    );
    expect(r?['value'], '3');
  });
}
