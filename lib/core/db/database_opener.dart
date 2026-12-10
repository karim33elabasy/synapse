import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/power_sync_app_database.dart';
import 'package:synapse/core/db/schema.dart';
import 'package:synapse/core/db/web_db_cleanup.dart';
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

  /// The browser build's database: encrypted (SQLite3MultipleCiphers, a separate 256-bit key kept in the browser's
  /// secure storage). The first web builds wrote a plain [fileName]; it is deleted when this one is opened.
  static const String webFileName = 'synapse_web.db';
  static const String webKeyName = 'db_key_web_v1';

  static Future<AppDatabase> openDefault({
    required SecureStore secureStore,
    required CurrentIdentity identity,
    required ClockService clock,
    String? directoryPath,
    LicenceWriteGuard? writeGuard,
    String file = fileName,
  }) async {
    if (kIsWeb) {
      return _openWeb(
        secureStore: secureStore,
        identity: identity,
        clock: clock,
        writeGuard: writeGuard,
        file: file == fileName ? webFileName : file,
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

  /// Browser: the same encryption as the desktop build, with the key in the browser's secure storage. A key that
  /// is gone (site data cleared) cannot open the old file, so that file is removed and the clinic's data is
  /// downloaded again after sign-in; a key that is there but does not open the file is reported, never replaced.
  static Future<AppDatabase> _openWeb({
    required SecureStore secureStore,
    required CurrentIdentity identity,
    required ClockService clock,
    required String file,
    LicenceWriteGuard? writeGuard,
  }) async {
    await deleteWebDatabase(fileName);
    String? key = await secureStore.read(webKeyName);
    if (key == null) {
      await deleteWebDatabase(file);
      key = _newKey();
      await secureStore.write(webKeyName, key);
    }
    return PowerSyncAppDatabase.open(
      path: file,
      schema: appSchema,
      identity: identity,
      clock: clock,
      encryptionKey: key,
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
