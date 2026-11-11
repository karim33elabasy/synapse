import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/database_opener.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';

import '../../helpers/in_memory_secure_store.dart';

/// Proof that patient data on disk cannot be read outside the app (spec US7).
void main() {
  late Directory dir;
  late String path;
  late InMemorySecureStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('synapse_enc_');
    path = '${dir.path}/synapse.db';
    store = InMemorySecureStore();
  });
  tearDown(() => dir.delete(recursive: true));

  Future<AppDatabase> open() => DatabaseOpener.openAt(
    path: path,
    secureStore: store,
    identity: const TemporaryIdentity(),
    clock: const SystemClockService(),
  );

  bool contains(Uint8List bytes, String needle) {
    final List<int> n = needle.codeUnits;
    for (int i = 0; i <= bytes.length - n.length; i++) {
      int j = 0;
      while (j < n.length && bytes[i + j] == n[j]) {
        j++;
      }
      if (j == n.length) {
        return true;
      }
    }
    return false;
  }

  Future<void> writePatient(AppDatabase db) async {
    await db.writeTransaction((DbTransaction tx) async {
      await tx.insert(Tables.contacts, <String, Object?>{
        'full_name': 'ZZTESTNAME',
        'phone_e164': '+201099887766',
        'code': 'LOC-A-000001',
        'search_text': 'zztestname 201099887766',
      });
    });
  }

  test('the file shows no patient text and no SQLite header', () async {
    final AppDatabase db = await open();
    await writePatient(db);
    await db.close();
    final Uint8List bytes = File(path).readAsBytesSync();
    expect(bytes.length, greaterThan(1000));
    expect(contains(bytes, 'ZZTESTNAME'), isFalse);
    expect(contains(bytes, '201099887766'), isFalse);
    expect(contains(bytes, 'SQLite format 3'), isFalse);
  });

  test('the same key reopens it without asking anything', () async {
    final AppDatabase db = await open();
    await writePatient(db);
    await db.close();
    final AppDatabase again = await open();
    final List<DbRow> rows = await again.getAll('SELECT full_name FROM ${Tables.contacts}');
    expect(rows.single['full_name'], 'ZZTESTNAME');
    await again.close();
  });

  test('a missing key reports locked and never recreates the file', () async {
    final AppDatabase db = await open();
    await writePatient(db);
    await db.close();
    final Uint8List before = File(path).readAsBytesSync();
    store.values.clear();
    await expectLater(open(), throwsA(isA<StorageLockedException>()));
    expect(File(path).readAsBytesSync(), before, reason: 'file untouched');
    expect(store.values, isEmpty, reason: 'no new key was invented');
  });

  test('a wrong key reports locked and leaves the file unchanged', () async {
    final AppDatabase db = await open();
    await writePatient(db);
    await db.close();
    final Uint8List before = File(path).readAsBytesSync();
    store.values[DatabaseOpener.keyName] = 'ab' * 32;
    await expectLater(open(), throwsA(isA<StorageLockedException>()));
    expect(File(path).readAsBytesSync(), before);
  });
}
