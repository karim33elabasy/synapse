import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/power_sync_app_database.dart';
import 'package:synapse/core/db/schema.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/data/licence_write_guard.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/secure_store.dart';

/// Opens the encrypted patient database for this device.
///
/// First launch: makes a random 256-bit key, stores it in the credential store, then creates
/// the file. If the file exists but the key is missing, throws [StorageLockedException];
/// the file is never recreated or overwritten.
abstract class DatabaseOpener {
  static const String keyName = 'db_key_v1';
  static const String fileName = 'synapse.db';

  static Future<AppDatabase> openDefault({
    required SecureStore secureStore,
    required CurrentIdentity identity,
    required ClockService clock,
    String? directoryPath,
    LicenceWriteGuard? writeGuard,
    String file = fileName,
  }) async {
    if (kIsWeb) {
      // Test-only web build: browser storage (no file system), unencrypted, no key to keep.
      return PowerSyncAppDatabase.open(
        path: file,
        schema: appSchema,
        identity: identity,
        clock: clock,
        writeGuard: writeGuard,
      );
    }
    final String dir = directoryPath ?? (await getApplicationSupportDirectory()).path;
    final String path = p.join(dir, file);
    return openAt(
      path: path,
      secureStore: secureStore,
      identity: identity,
      clock: clock,
      writeGuard: writeGuard,
    );
  }

  static Future<AppDatabase> openAt({
    required String path,
    required SecureStore secureStore,
    required CurrentIdentity identity,
    required ClockService clock,
    LicenceWriteGuard? writeGuard,
  }) async {
    await Directory(p.dirname(path)).create(recursive: true);
    String? key = await secureStore.read(keyName);
    if (key == null) {
      if (File(path).existsSync()) {
        throw const StorageLockedException();
      }
      key = _newKey();
      await secureStore.write(keyName, key);
    }
    return PowerSyncAppDatabase.open(
      path: path,
      schema: appSchema,
      identity: identity,
      clock: clock,
      encryptionKey: key,
      writeGuard: writeGuard,
    );
  }

  static String _newKey() {
    final Random random = Random.secure();
    final List<int> bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return bytes.map((int b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
