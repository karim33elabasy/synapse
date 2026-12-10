import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_datasource.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/rules/bulk_plan.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/test_database.dart';

/// Speed of the bulk price change (specs/003 T119): 500 services, +10 %, under 300 ms in one transaction (batched statements).
void main() {
  late TestDatabase t;
  late LocalCatalogDatasource ds;

  setUp(() async {
    t = await TestDatabase.open();
    ds = LocalCatalogDatasource(
      db: t.db,
      identity: const TemporaryIdentity(),
      clock: FakeClockService(DateTime.utc(2026, 11, 12, 9)),
    );
  });
  tearDown(() => t.dispose());

  test('500 services, +10 percent, applied in under 300 ms', () async {
    await t.db.writeTransaction((DbTransaction tx) async {
      final String deptId = await tx.insert(Tables.departments, <String, Object?>{
        'name': 'Dental',
        'name_i18n': '{}',
        'color_index': 0,
        'is_active': 1,
      });
      for (int i = 0; i < 500; i++) {
        await tx.insert(Tables.catalogItems, <String, Object?>{
          'department_id': deptId,
          'kind': 'service',
          'service_type': 'procedure',
          'name': 'Service $i',
          'name_i18n': '{}',
          'duration_min': 30,
          'search_text': 'service $i',
          'default_price_minor': 10000 + i,
          'is_active': 1,
        });
      }
    });

    final List<ServiceEntity> services = await ds.watchServices().first;
    expect(services, hasLength(500));
    final Either<ValidationFailure, List<BulkRow>> plan = BulkChangePlan.build(
      services: services,
      percent: 10,
      step: RoundingStep.one,
    );
    final List<BulkRow> rows = plan.getOrElse(() => const <BulkRow>[]);
    expect(rows, hasLength(500));

    // Best of three (like the growth speed test): one slow run on a busy machine is not a slow write.
    int best = 1 << 30;
    int runs = 0;
    while (runs < 3 && best >= 300) {
      final Stopwatch watch = Stopwatch()..start();
      await ds.applyBulkChange(rows: rows, note: 'speed test');
      watch.stop();
      runs++;
      if (watch.elapsedMilliseconds < best) {
        best = watch.elapsedMilliseconds;
      }
    }

    // ignore: avoid_print
    print('BULK_SPEED_MS=$best for 500 services (best of $runs)');
    expect(best, lessThan(300));

    final List<Map<String, Object?>> history = await t.db.getAll(
      "SELECT id FROM price_changes WHERE scope = 'clinic' AND bulk_id IS NOT NULL",
    );
    expect(history.length, greaterThanOrEqualTo(500));
    expect(history.length % 500, 0);
  });
}
