import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/database_opener.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/patients/data/datasources/local_merge_datasource.dart';
import 'package:synapse/features/patients/domain/entities/merge_preview.dart';
import 'package:synapse/features/patients/domain/entities/merge_request.dart';

import '../../helpers/in_memory_secure_store.dart';

/// F70: the merge wizard's step 2 counted rows with `deleted_at IS NULL` on `invoices` and `payments`,
/// which have no such column locally, so it failed with "no such column" and the wizard never opened.
void main() {
  late Directory dir;
  late AppDatabase db;
  late LocalMergeDatasource ds;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('synapse_merge_');
    db = await DatabaseOpener.openAt(
      path: '${dir.path}/synapse.db',
      secureStore: InMemorySecureStore(),
      identity: const TemporaryIdentity(),
      clock: const SystemClockService(),
    );
    ds = LocalMergeDatasource(
      db: db,
      identity: const TemporaryIdentity(),
      clock: const SystemClockService(),
    );
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<void> put(String table, Map<String, Object?> row) => db.writeTransaction(
    (DbTransaction tx) => tx.executeLocal(
      'INSERT INTO $table (${row.keys.join(', ')}) VALUES (${row.keys.map((_) => '?').join(', ')})',
      row.values.toList(),
    ),
  );

  test('the preview counts visits, invoices, payments and appointments of both records', () async {
    await put(Tables.contacts, <String, Object?>{
      'id': 'A',
      'full_name': 'Amal Hassan',
      'created_at': '2026-01-01T00:00:00Z',
    });
    await put(Tables.contacts, <String, Object?>{
      'id': 'B',
      'full_name': 'Amal Hasan',
      'created_at': '2026-02-01T00:00:00Z',
    });
    await put(Tables.visits, <String, Object?>{'id': 'v1', 'contact_id': 'A'});
    await put(Tables.invoices, <String, Object?>{'id': 'i1', 'contact_id': 'A'});
    await put(Tables.invoices, <String, Object?>{'id': 'i2', 'contact_id': 'B'});
    await put(Tables.payments, <String, Object?>{'id': 'p1', 'contact_id': 'B'});
    await put(Tables.payments, <String, Object?>{'id': 'p2', 'contact_id': 'B'});
    await put(Tables.appointments, <String, Object?>{'id': 'ap1', 'contact_id': 'B'});

    final MergePreview p = await ds.preview(a: 'A', b: 'B');
    expect(p.survivor.id, 'A');
    expect(p.survivorCounts.visits, 1);
    expect(p.survivorCounts.invoices, 1);
    expect(p.mergedCounts.invoices, 1);
    expect(p.mergedCounts.payments, 2);
    expect(p.mergedCounts.appointments, 1);
    expect(p.canMerge, isTrue);
  });

  test('with real rows on both records the merge itself goes through', () async {
    await put(Tables.contacts, <String, Object?>{
      'id': 'A',
      'full_name': 'Amal Hassan',
      'created_at': '2026-01-01T00:00:00Z',
    });
    await put(Tables.contacts, <String, Object?>{
      'id': 'B',
      'full_name': 'Amal Hasan',
      'created_at': '2026-02-01T00:00:00Z',
    });
    await put(Tables.invoices, <String, Object?>{'id': 'i1', 'contact_id': 'B'});
    await put(Tables.payments, <String, Object?>{'id': 'p1', 'contact_id': 'B'});
    await ds.merge(
      request: MergeRequest(
        id: 'm1',
        a: 'A',
        b: 'B',
        choices: const <String, MergeSide>{},
        reason: 'same person',
        deviceTs: DateTime.utc(2026, 12, 10),
      ),
    );
    final row = await db.getOptional(
      'SELECT merged_into_id, lifecycle FROM contacts WHERE id = ?',
      <Object?>['B'],
    );
    expect(row?['merged_into_id'], 'A');
    expect(row?['lifecycle'], 'merged');
  });
}
