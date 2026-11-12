import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/data/idle_lock_repo_impl.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';

import '../../helpers/test_database.dart';

void main() {
  test('parse reads 1 to 30 and falls back to 5 for anything else', () {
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
      expect(IdleLockRepoImpl.parse(bad), 5, reason: '$bad');
    }
  });

  test('watch gives 5 before any clinic arrives, then follows the synced setting', () async {
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    final IdleLockRepoImpl repo = IdleLockRepoImpl(db: t.db);
    final List<int> seen = <int>[];
    final sub = repo.watchIdleLockMinutes().listen(
      (Either<Failure, int> e) => e.fold((_) {}, seen.add),
    );
    addTearDown(sub.cancel);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO organizations (id, name, settings) VALUES (?, ?, ?)',
        <Object?>['o1', 'Clinic', '{"idle_lock_minutes": 12}'],
      );
    });
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(seen.first, 5);
    expect(seen.last, 12);
  });
}
