import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';

import '../../helpers/test_database.dart';

/// T025/T026: shares are written with the payment, in the same transaction, from a real database.
void main() {
  late TestDatabase t;
  late LocalBillingDatasource billing;
  const TemporaryIdentity identity = TemporaryIdentity();
  late String methodId;

  setUp(() async {
    t = await TestDatabase.open();
    billing = LocalBillingDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      numbering: NumberingService(db: t.db, identity: identity),
    );
    methodId = await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO organizations (id, name, currency) VALUES (?, ?, ?)',
        <Object?>['org', 'Clinic', 'EGP'],
      );
      await tx.insert('catalog_items', <String, Object?>{
        'id': 'crown',
        'kind': 'service',
        'name': 'Crown',
        'cost_kind': 'fixed',
        'cost_value': 60000,
      });
      await tx.insert('doctor_pay_plans', <String, Object?>{
        'id': 'plan',
        'doctor_id': 'd',
        'valid_from': '2026-01-01',
        'preset': 'percent_after_lab',
        'basis': 'collection',
        'share_kind': 'percent',
        'share_value': 5000,
        'deduct_external': 1,
        'discount_rule': 'shared',
      });
      return tx.insert('payment_methods', <String, Object?>{
        'code': 'cash',
        'kind': 'cash',
        'name_i18n': '{}',
        'needs_reference': 0,
        'sort': 0,
        'is_active': 1,
      });
    });
  });
  tearDown(() => t.dispose());

  Future<List<DbRow>> earnings() => t.db.getAll(
    'SELECT source, base_minor, cost_minor, share_minor FROM doctor_earnings ORDER BY created_at',
  );

  test('a crown with its lab cost: part payment, then the rest, then a refund', () async {
    await billing.recordVisit(
      RecordVisitParams(
        contactId: 'c',
        doctorId: 'd',
        branchId: 'b',
        roundMinor: 100,
        lines: const <VisitLineParams>[
          VisitLineParams(
            itemId: 'crown',
            description: 'Crown',
            qty: 1,
            unitPriceMinor: 200000,
            listPriceMinor: 200000,
          ),
        ],
        collect: CollectPart(amountMinor: 100000, methodId: methodId),
      ),
    );
    final DbRow line = (await t.db.getOptional('SELECT external_cost_minor FROM invoice_lines'))!;
    expect(line['external_cost_minor'], 60000);
    // Half paid: (100,000 − 30,000 lab part) × 50% = 35,000.
    expect((await earnings()).single['share_minor'], 35000);

    await billing.collect(CollectParams(contactId: 'c', amountMinor: 100000, methodId: methodId));
    final List<DbRow> two = await earnings();
    expect(two.map((DbRow r) => r['share_minor']), <int>[35000, 35000]);

    final DbRow pay = (await t.db.getOptional(
      "SELECT id FROM payments WHERE kind = 'payment' ORDER BY paid_at DESC LIMIT 1",
    ))!;
    await billing.refund(
      RefundParams(
        paymentId: pay['id']! as String,
        amountMinor: 50000,
        reasonCode: 'other',
        reasonText: 'test',
        methodId: methodId,
      ),
    );
    final List<DbRow> three = await earnings();
    expect(three.last['source'], 'refund');
    expect(three.last['share_minor'], -17500);
  });

  test('no plan, no rows: a doctor without pay earns nothing and nothing is written', () async {
    await billing.recordVisit(
      RecordVisitParams(
        contactId: 'c',
        doctorId: 'other',
        branchId: 'b',
        roundMinor: 100,
        lines: const <VisitLineParams>[
          VisitLineParams(itemId: 'crown', description: 'Crown', qty: 1, unitPriceMinor: 1000),
        ],
        collect: CollectPart(amountMinor: 1000, methodId: methodId),
      ),
    );
    expect(await earnings(), isEmpty);
  });
}
