import 'dart:io';

import 'package:powersync/powersync.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/power_sync_app_database.dart';
import 'package:synapse/core/db/schema.dart';

import 'fake_clock.dart';

/// A real database in a temporary folder, for data source and widget tests.
class TestDatabase {
  TestDatabase._(this.db, this.dir, this.clock);

  final AppDatabase db;
  final Directory dir;
  final FakeClockService clock;

  static Future<TestDatabase> open({
    Schema? schema,
    String? encryptionKey,
    Directory? existingDir,
  }) async {
    final Directory dir =
        existingDir ?? await Directory.systemTemp.createTemp('synapse_test_');
    final FakeClockService clock = FakeClockService(
      DateTime.utc(2026, 11, 11, 9),
    );
    final AppDatabase db = await PowerSyncAppDatabase.open(
      path: '${dir.path}/test.db',
      schema: schema ?? appSchema,
      identity: const TemporaryIdentity(),
      clock: clock,
      encryptionKey: encryptionKey,
    );
    return TestDatabase._(db, dir, clock);
  }

  Future<void> dispose() async {
    await db.close();
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  }
}
