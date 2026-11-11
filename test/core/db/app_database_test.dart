import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';

import '../../helpers/test_database.dart';

void main() {
  late TestDatabase t;

  setUp(() async => t = await TestDatabase.open());
  tearDown(() => t.dispose());

  test('database opens and a local table can be written and read', () async {
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceSettings} (id, value) VALUES (?, ?)',
        <Object?>['theme_mode', 'dark'],
      );
    });
    final Map<String, Object?>? row = await t.db.getOptional(
      'SELECT value FROM ${Tables.deviceSettings} WHERE id = ?',
      <Object?>['theme_mode'],
    );
    expect(row?['value'], 'dark');
  });

  test('a failing transaction leaves nothing behind', () async {
    await expectLater(
      t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          'INSERT INTO ${Tables.deviceSettings} (id, value) VALUES (?, ?)',
          <Object?>['x', '1'],
        );
        throw StateError('boom');
      }),
      throwsA(anything),
    );
    expect(
      await t.db.getAll('SELECT * FROM ${Tables.deviceSettings}'),
      isEmpty,
    );
  });

  test(
    'stamper adds every stamp on insert and protects created_* on update',
    () {
      final RowStamper s = RowStamper(identity: _id(), clock: t.clock);
      final Map<String, Object?> row = s.forInsert(<String, Object?>{
        'full_name': 'A',
      });
      expect(row['id'], isNotNull);
      expect(row['org_id'], '00000000-0000-4000-8000-000000000001');
      expect(row['created_by'], row['updated_by']);
      expect(row['device_id'], '00000000-0000-4000-8000-000000000004');
      expect(row['created_at'], '2026-11-11T09:00:00.000Z');
      expect(
        () => s.forUpdate(<String, Object?>{'created_at': 'x'}),
        throwsStateError,
      );
      expect(
        () => s.forUpdate(<String, Object?>{'created_by': 'x'}),
        throwsStateError,
      );
      final Map<String, Object?> upd = s.forUpdate(<String, Object?>{
        'full_name': 'B',
      });
      expect(upd.containsKey('created_at'), isFalse);
      expect(upd['updated_by'], isNotNull);
    },
  );
}

_Id _id() => _Id();

class _Id extends TemporaryIdentity {}
