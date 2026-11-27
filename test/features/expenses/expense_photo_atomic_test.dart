import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/expenses/data/local_expenses_datasource.dart';

import '../../helpers/test_database.dart';

/// Review C item 18: the expense that names a bill photo and the photo's place in the upload line are
/// saved in one local transaction: both or neither.
void main() {
  late TestDatabase t;
  late LocalExpensesDatasource ds;

  setUp(() async {
    t = await TestDatabase.open();
    ds = LocalExpensesDatasource(db: t.db, identity: const TemporaryIdentity());
  });
  tearDown(() => t.dispose());

  Future<String> save({String? photo}) => ds.insertExpense(
    id: 'e1',
    branchId: 'b',
    categoryId: 'cat',
    amountMinor: 5000,
    currency: 'EGP',
    accountId: 'drawer',
    spentAt: '2026-11-11',
    photoPath: photo == null ? null : 'org/expenses/e1.jpg',
    photoLocalPath: photo,
  );

  test('a photo is queued with the expense, in the same save', () async {
    await save(photo: '/tmp/x.jpg');
    final List<DbRow> q = await t.db.getAll(
      'SELECT path, local_path, entity, entity_id FROM upload_queue',
    );
    expect(q, hasLength(1));
    expect(q.single['path'], 'org/expenses/e1.jpg');
    expect(q.single['entity_id'], 'e1');
  });

  test('no photo, no queue row', () async {
    await save();
    expect(await t.db.getAll('SELECT id FROM upload_queue'), isEmpty);
  });

  test('when the expense fails, the photo is not queued either', () async {
    await save();
    // The same id again: the insert fails, and nothing of the second save stays.
    await expectLater(save(photo: '/tmp/y.jpg'), throwsA(anything));
    expect(await t.db.getAll('SELECT id FROM upload_queue'), isEmpty);
  });
}
