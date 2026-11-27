import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/billing/domain/failures/billing_failures.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/rules/discount_math.dart';

import '../../../helpers/test_database.dart';

/// The offline test for money (specs/005 T029): a real local database, no network.
void main() {
  late TestDatabase t;
  late LocalBillingDatasource billing;
  late NumberingService numbering;
  const TemporaryIdentity identity = TemporaryIdentity();
  late String methodId;

  setUp(() async {
    t = await TestDatabase.open();
    numbering = NumberingService(db: t.db, identity: identity);
    billing = LocalBillingDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      numbering: numbering,
    );
    methodId = await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO organizations (id, name, currency) VALUES (?, ?, ?)',
        <Object?>['org', 'Clinic', 'EGP'],
      );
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

  RecordVisitParams visit(String contact, int unit, {int? paid, String? appointment}) =>
      RecordVisitParams(
        contactId: contact,
        doctorId: 'd',
        branchId: 'b',
        appointmentId: appointment,
        roundMinor: 100,
        lines: <VisitLineParams>[
          VisitLineParams(
            itemId: 'i1',
            description: 'Consultation',
            qty: 1,
            unitPriceMinor: unit,
            listPriceMinor: unit,
          ),
        ],
        collect: paid == null ? null : CollectPart(amountMinor: paid, methodId: methodId),
      );

  Future<int> owed(String contact) async => (await billing.watchBalance(contact).first).owedMinor;

  test(
    'a visit, its invoice and a part payment save together and leave the right balance',
    () async {
      final RecordVisitResult r = await billing.recordVisit(visit('c1', 80000, paid: 50000));
      expect(r.totalMinor, 80000);
      expect(r.paidMinor, 50000);
      expect(r.receiptNo, 'LOC-A-R000001');
      expect(await owed('c1'), 30000);
      final List<DbRow> crud = await t.db.getAll('SELECT data FROM ps_crud');
      final String all = crud.map((DbRow r) => r['data']).join();
      for (final String table in <String>[
        'visits',
        'visit_items',
        'invoices',
        'invoice_lines',
        'payments',
      ]) {
        expect(all, contains('"type":"$table"'));
      }
    },
  );

  test('T043: an approval stands in for the discount limit and is written on the line', () async {
    RecordVisitParams over({String? approval, String? invoice}) => RecordVisitParams(
      contactId: 'c9',
      doctorId: 'd',
      branchId: 'b',
      roundMinor: 100,
      maxDiscountPct: 10,
      invoiceId: invoice,
      approvalId: approval,
      lines: const <VisitLineParams>[
        VisitLineParams(
          itemId: 'i1',
          description: 'Consultation',
          qty: 1,
          unitPriceMinor: 10000,
          listPriceMinor: 10000,
          discount: DiscountSpec.percent(2000),
          discountReasonCode: 'family',
        ),
      ],
    );
    await expectLater(billing.recordVisit(over()), throwsA(isA<OverDiscountLimitFailure>()));

    final RecordVisitResult r = await billing.recordVisit(
      over(approval: 'ap1', invoice: 'inv-approved'),
    );
    expect(r.invoiceIds, <String>['inv-approved']);
    final List<DbRow> lines = await t.db.getAll(
      'SELECT approval_id FROM invoice_lines WHERE invoice_id = ?',
      <Object?>['inv-approved'],
    );
    expect(lines.single['approval_id'], 'ap1');
  });

  test('a payment of 400 from the profile settles the oldest invoice first', () async {
    await billing.recordVisit(visit('c2', 30000));
    t.clock.current = t.clock.current.add(const Duration(minutes: 5));
    await billing.recordVisit(visit('c2', 20000));
    expect(await owed('c2'), 50000);
    await billing.collect(CollectParams(contactId: 'c2', amountMinor: 40000, methodId: methodId));
    expect(await owed('c2'), 10000);
    final List<DbRow> rows = await t.db.getAll(
      'SELECT i.number, i.total_minor, (SELECT SUM(amount_minor) FROM payments p WHERE p.invoice_id = i.id) AS paid '
      'FROM invoices i ORDER BY i.issued_at',
    );
    expect(rows.first['paid'], 30000);
    expect(rows.last['paid'], 10000);
  });

  test('invoice and receipt numbers never repeat, even after a lost counter', () async {
    final Set<String> numbers = <String>{};
    for (int i = 0; i < 10; i++) {
      await billing.recordVisit(visit('c3', 1000, paid: 1000));
    }
    await t.db.writeTransaction(
      (DbTransaction tx) => tx.executeLocal('DELETE FROM local_counters'),
    );
    await numbering.reconcileMoney();
    await billing.recordVisit(visit('c3', 1000, paid: 1000));
    final List<DbRow> inv = await t.db.getAll('SELECT number FROM invoices');
    final List<DbRow> rec = await t.db.getAll('SELECT DISTINCT receipt_no FROM payments');
    numbers.addAll(inv.map((DbRow r) => r['number'] as String));
    expect(inv, hasLength(11));
    expect(numbers, hasLength(11));
    expect(rec, hasLength(11));
  });

  test('fee on arrival: an invoice at check-in; a changed service voids the unpaid one', () async {
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('UPDATE organizations SET settings = ? WHERE id = ?', <Object?>[
        '{"money":{"fee_due":"on_arrival"}}',
        'org',
      ]);
      await tx.insert('catalog_items', <String, Object?>{
        'id': 'consult',
        'name': 'Consultation',
        'name_i18n': '{}',
        'kind': 'service',
        'service_type': 'consultation',
        'duration_min': 30,
        'default_price_minor': 30000,
        'is_active': 1,
      });
      await tx.insert('catalog_items', <String, Object?>{
        'id': 'xray',
        'name': 'X-ray',
        'name_i18n': '{}',
        'kind': 'service',
        'service_type': 'procedure',
        'duration_min': 15,
        'default_price_minor': 20000,
        'is_active': 1,
      });
      await tx.insert('appointments', <String, Object?>{
        'id': 'ap1',
        'branch_id': 'b',
        'doctor_id': 'd',
        'contact_id': 'c4',
        'item_id': 'consult',
        'kind': 'new',
        'source': 'desk',
        'date': '2026-11-11',
        'starts': '10:00',
        'ends': '10:30',
        'status': 'arrived',
        'confirm_state': 'none',
      });
      await billing.arrived(tx, 'ap1');
    });
    expect(await owed('c4'), 30000);
    final RecordVisitResult r = await billing.recordVisit(
      const RecordVisitParams(
        contactId: 'c4',
        doctorId: 'd',
        branchId: 'b',
        appointmentId: 'ap1',
        roundMinor: 100,
        lines: <VisitLineParams>[
          VisitLineParams(
            itemId: 'xray',
            description: 'X-ray',
            qty: 1,
            unitPriceMinor: 20000,
            listPriceMinor: 20000,
          ),
        ],
      ),
    );
    expect(r.invoiceIds, hasLength(1));
    expect(await owed('c4'), 20000);
    final List<DbRow> voids = await t.db.getAll('SELECT reason_code FROM invoice_voids');
    expect(voids.single['reason_code'], 'services_changed');
  });

  test(
    'fee on arrival: the specialty\'s automatic «open a file» joins the consultation on the first visit only',
    () async {
      Future<void> seedAndArrive(
        String appointment,
        String contact, {
        bool visitedBefore = false,
      }) => t.db.writeTransaction((DbTransaction tx) async {
        if (visitedBefore) {
          await tx.insert('visits', <String, Object?>{
            'contact_id': contact,
            'branch_id': 'b',
            'doctor_id': 'd',
            'department_id': 'dep',
            'visited_at': '2026-10-01T10:00:00Z',
          });
        }
        await tx.insert('appointments', <String, Object?>{
          'id': appointment,
          'branch_id': 'b',
          'doctor_id': 'd',
          'contact_id': contact,
          'item_id': 'consult',
          'kind': 'new',
          'source': 'desk',
          'date': '2026-11-11',
          'starts': '10:00',
          'ends': '10:30',
          'status': 'arrived',
          'confirm_state': 'none',
        });
        await billing.arrived(tx, appointment);
      });
      await t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal('UPDATE organizations SET settings = ? WHERE id = ?', <Object?>[
          '{"money":{"fee_due":"on_arrival"}}',
          'org',
        ]);
        await tx.insert('doctors', <String, Object?>{
          'id': 'd',
          'name': 'Dr D',
          'department_id': 'dep',
          'offers_all_of_specialty': 1,
          'is_active': 1,
        });
        for (final (String id, String type, int price) in <(String, String, int)>[
          ('consult', 'consultation', 30000),
          ('file', 'procedure', 5000),
        ]) {
          await tx.insert('catalog_items', <String, Object?>{
            'id': id,
            'department_id': 'dep',
            'name': id,
            'name_i18n': '{}',
            'kind': 'service',
            'service_type': type,
            'duration_min': 15,
            'default_price_minor': price,
            'is_active': 1,
          });
        }
        await tx.insert('visit_charge_rules', <String, Object?>{
          'department_id': 'dep',
          'item_id': 'file',
          'applies_on': 'first_visit',
          'is_active': 1,
          'sort': 0,
        });
      });
      await seedAndArrive('ap-new', 'p-new');
      await seedAndArrive('ap-old', 'p-old', visitedBefore: true);
      expect(await owed('p-new'), 35000, reason: 'consultation + open a file');
      expect(await owed('p-old'), 30000, reason: 'the file was opened on an earlier visit');
      final List<DbRow> lines = await t.db.getAll(
        'SELECT l.item_id FROM invoice_lines l JOIN invoices i ON i.id = l.invoice_id '
        "WHERE i.appointment_id = 'ap-new' ORDER BY l.sort",
      );
      expect(lines.map((DbRow r) => r['item_id']), <String>['consult', 'file']);
    },
  );
}
