import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_datasource.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/test_database.dart';

/// Branch prices offline (specs/003 T112): one row per branch and service, one history row per change.
void main() {
  late TestDatabase t;
  late LocalCatalogDatasource ds;
  const TemporaryIdentity identity = TemporaryIdentity();
  const String itemId = 'item-1';
  const String branchId = 'branch-1';

  setUp(() async {
    t = await TestDatabase.open();
    ds = LocalCatalogDatasource(
      db: t.db,
      identity: identity,
      clock: FakeClockService(DateTime.utc(2026, 11, 12, 9)),
    );
  });
  tearDown(() => t.dispose());

  test('a branch price set twice keeps one row and writes two history rows', () async {
    await ds.setBranchPrice(itemId: itemId, branchId: branchId, newMinor: 12000);
    await ds.setBranchPrice(itemId: itemId, branchId: branchId, newMinor: 13000);
    final List<Map<String, Object?>> prices = await t.db.getAll(
      'SELECT id, price_minor FROM item_prices WHERE item_id = ? AND branch_id = ? AND deleted_at IS NULL',
      <Object?>[itemId, branchId],
    );
    expect(prices, hasLength(1));
    expect(prices.single['id'], DeterministicId.of(identity.orgId, 'branch:$itemId:$branchId'));
    expect(prices.single['price_minor'], 13000);
    final List<Map<String, Object?>> history = await t.db.getAll(
      "SELECT id FROM price_changes WHERE item_id = ? AND scope = 'branch' AND branch_id = ?",
      <Object?>[itemId, branchId],
    );
    expect(history, hasLength(2));
  });

  test('removing a branch price keeps the history and the overrides no longer show it', () async {
    await ds.setBranchPrice(itemId: itemId, branchId: branchId, newMinor: 12000);
    await ds.setBranchPrice(itemId: itemId, branchId: branchId, newMinor: null);
    final overrides = await ds.watchItemPrices(itemId).first;
    expect(overrides.branchMinor, isEmpty);
    final List<Map<String, Object?>> history = await t.db.getAll(
      "SELECT id FROM price_changes WHERE item_id = ? AND scope = 'branch'",
      <Object?>[itemId],
    );
    expect(history, hasLength(2));
  });
}
