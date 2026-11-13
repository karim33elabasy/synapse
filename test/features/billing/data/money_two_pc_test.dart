import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/rules/money_rules.dart';

import '../../../helpers/test_database.dart';

class _Pc implements CurrentIdentity {
  const _Pc(this.deviceCode);

  @override
  final String deviceCode;

  @override
  String get orgId => '00000000-0000-4000-8000-000000000001';

  @override
  String get branchId => '00000000-0000-4000-8000-000000000002';

  @override
  String get branchCode => 'LOC';

  @override
  String get memberId => '00000000-0000-4000-8000-000000000003';

  @override
  String get deviceId => '00000000-0000-4000-8000-000000000004';
}

/// Two PCs working offline on one clinic's money, then "syncing" by exchanging rows (money rows are
/// only ever added, so the exchange cannot conflict). The real two-PC run is the quickstart's
/// scenario 16 against the dev project.
void main() {
  late TestDatabase a;
  late TestDatabase b;
  late LocalBillingDatasource billA;
  late LocalBillingDatasource billB;

  setUp(() async {
    a = await TestDatabase.open();
    b = await TestDatabase.open();
    billA = LocalBillingDatasource(
      db: a.db,
      identity: const _Pc('A'),
      clock: a.clock,
      numbering: NumberingService(db: a.db, identity: const _Pc('A')),
    );
    billB = LocalBillingDatasource(
      db: b.db,
      identity: const _Pc('B'),
      clock: b.clock,
      numbering: NumberingService(db: b.db, identity: const _Pc('B')),
    );
    for (final TestDatabase t in <TestDatabase>[a, b]) {
      await t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          'INSERT INTO organizations (id, name, currency) VALUES (?, ?, ?)',
          <Object?>['org', 'Clinic', 'EGP'],
        );
        await tx.executeLocal(
          'INSERT INTO payment_methods (id, org_id, code, kind, name_i18n, needs_reference, sort, is_active) '
          "VALUES ('cash-id', 'org', 'cash', 'cash', '{}', 0, 0, 1)",
        );
      });
    }
  });

  tearDown(() async {
    await a.dispose();
    await b.dispose();
  });

  /// Copies every row of the money tables from [from] into [to], skipping what is already there.
  Future<void> exchange(TestDatabase from, TestDatabase to) async {
    for (final String table in <String>[
      'invoices',
      'invoice_lines',
      'invoice_voids',
      'payments',
      'visits',
      'visit_items',
    ]) {
      final List<DbRow> rows = await from.db.getAll('SELECT * FROM $table');
      await to.db.writeTransaction((DbTransaction tx) async {
        for (final DbRow r in rows) {
          final List<String> cols = r.keys.toList();
          await tx.executeLocal(
            'INSERT OR IGNORE INTO $table (${cols.join(', ')}) VALUES (${List<String>.filled(cols.length, '?').join(', ')})',
            <Object?>[for (final String c in cols) r[c]],
          );
        }
      });
    }
  }

  RecordVisitParams visit(String contact) => RecordVisitParams(
    contactId: contact,
    doctorId: 'd',
    branchId: 'b',
    roundMinor: 100,
    lines: const <VisitLineParams>[
      VisitLineParams(
        itemId: 'i1',
        description: 'Consultation',
        qty: 1,
        unitPriceMinor: 50000,
        listPriceMinor: 50000,
      ),
    ],
  );

  test(
    'both PCs collect the same invoice: both rows kept, overpaid, credit, distinct receipts',
    () async {
      final RecordVisitResult made = await billA.recordVisit(visit('c1'));
      await exchange(a, b);
      final String invoiceId = made.invoiceIds.single;
      final ({String receiptNo, int paid}) fromA = await billA.collect(
        CollectParams(
          contactId: 'c1',
          invoiceId: invoiceId,
          amountMinor: 50000,
          methodId: 'cash-id',
        ),
      );
      final ({String receiptNo, int paid}) fromB = await billB.collect(
        CollectParams(
          contactId: 'c1',
          invoiceId: invoiceId,
          amountMinor: 50000,
          methodId: 'cash-id',
        ),
      );
      await exchange(a, b);
      await exchange(b, a);

      expect(fromA.receiptNo, isNot(fromB.receiptNo));
      for (final TestDatabase t in <TestDatabase>[a, b]) {
        final LocalBillingDatasource bill = identical(t, a) ? billA : billB;
        final PatientBalance balance = await bill.watchBalance('c1').first;
        expect(balance.creditMinor, 50000);
        final InvoiceEntity inv = (await bill.watchMoney('c1').first).invoices.single;
        expect(inv.status, InvoiceStatus.overpaid);
        expect(await t.db.getAll("SELECT 1 FROM payments WHERE kind = 'payment'"), hasLength(2));
      }
    },
  );

  test('invoice numbers made on two PCs never repeat', () async {
    for (int i = 0; i < 15; i++) {
      await billA.recordVisit(visit('a$i'));
      await billB.recordVisit(visit('b$i'));
    }
    await exchange(a, b);
    await exchange(b, a);
    final List<DbRow> rows = await a.db.getAll('SELECT number FROM invoices');
    expect(rows, hasLength(30));
    expect(rows.map((DbRow r) => r['number']).toSet(), hasLength(30));
  });
}
