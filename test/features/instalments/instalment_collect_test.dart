import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/billing/domain/failures/billing_failures.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/instalments/data/instalments_datasource.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';

import '../../helpers/test_database.dart';

/// QA2 F53: collecting an instalment pays THAT instalment (a real local database, no network).
void main() {
  late TestDatabase t;
  late LocalBillingDatasource billing;
  late InstalmentsDatasource inst;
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
    inst = InstalmentsDatasource(db: t.db, identity: identity, clock: t.clock);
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

  // A 12,000.00 plan: 2,000.00 down (due 10 Nov, so overdue on the test's 11 Nov), then 2,000.00 monthly.
  Future<String> schedule({String? invoiceId, String contact = 'c1'}) => t.db.writeTransaction(
    (DbTransaction tx) => tx.insert('payment_schedules', <String, Object?>{
      'contact_id': contact,
      'branch_id': 'b',
      'invoice_id': invoiceId,
      'treatment_plan_id': invoiceId == null ? 'plan1' : null,
      'total_minor': 1000000,
      'currency': 'EGP',
      'status': 'active',
      'instalments': jsonEncode(<Map<String, Object?>>[
        <String, Object?>{'seq': 0, 'due_on': '2026-11-10', 'amount_minor': 200000},
        <String, Object?>{'seq': 1, 'due_on': '2026-12-10', 'amount_minor': 200000},
        <String, Object?>{'seq': 2, 'due_on': '2027-01-10', 'amount_minor': 600000},
      ]),
    }),
  );

  RecordVisitParams visit(String contact, int unit) => RecordVisitParams(
    contactId: contact,
    doctorId: 'd',
    branchId: 'b',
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
  );

  Future<List<DbRow>> payments() =>
      t.db.getAll('SELECT * FROM payments ORDER BY paid_at, amount_minor');

  test('a plan with no invoice: the collection pays the instalment, the schedule advances, a '
      'second press takes nothing, and no unrelated invoice is touched', () async {
    // The 11 Dec bug: an unrelated open invoice of the same person.
    await billing.recordVisit(visit('c1', 30000));
    final String id = await schedule();
    InstalmentPlan plan = (await inst.find(planId: 'plan1'))!;
    expect(plan.next!.instalment.seq, 0);
    expect(plan.collectNowMinor, 200000);

    final ({String receiptNo, int paid}) r = await billing.collect(
      CollectParams(
        contactId: 'c1',
        amountMinor: 200000,
        methodId: methodId,
        scheduleId: id,
        scheduleSeq: 0,
      ),
    );
    expect(r.paid, 200000);

    final List<DbRow> rows = await payments();
    expect(rows.length, 1, reason: 'one linked row; nothing split over the unrelated invoice');
    expect(rows.single['kind'], 'deposit');
    expect(rows.single['invoice_id'], isNull);
    expect(rows.single['schedule_id'], id);
    expect(rows.single['schedule_seq'], 0);
    expect(rows.single['amount_minor'], 200000);
    // The unrelated invoice has no payment on it: it still owes everything.
    expect(
      (await t.db.getAll('SELECT 1 FROM payments WHERE invoice_id IS NOT NULL')).isEmpty,
      isTrue,
    );

    plan = (await inst.find(planId: 'plan1'))!;
    expect(plan.paidMinor, 200000);
    expect(plan.lines.first.state, InstalmentState.paid);
    expect(plan.lines.first.receiptNo, r.receiptNo);
    expect(plan.lines.first.collectedOn, isNotNull);
    expect(plan.next!.instalment.seq, 1, reason: 'the next instalment is now the one to collect');

    // A second press on the same instalment (the dialog was opened twice) takes nothing.
    await expectLater(
      billing.collect(
        CollectParams(
          contactId: 'c1',
          amountMinor: 200000,
          methodId: methodId,
          scheduleId: id,
          scheduleSeq: 0,
        ),
      ),
      throwsA(isA<InstalmentCollectedFailure>()),
    );
    expect((await payments()).length, 1);
    expect((await inst.find(planId: 'plan1'))!.paidMinor, 200000);
  });

  test(
    'more than the open instalments: the rest is an ordinary deposit, never an invoice',
    () async {
      await billing.recordVisit(visit('c1', 30000));
      final String id = await schedule();
      await billing.collect(
        CollectParams(
          contactId: 'c1',
          amountMinor: 1050000,
          methodId: methodId,
          scheduleId: id,
          scheduleSeq: 0,
        ),
      );
      final List<DbRow> rows = await payments();
      expect(rows.every((DbRow p) => p['invoice_id'] == null), isTrue);
      expect(
        rows
            .where((DbRow p) => p['schedule_id'] != null)
            .map((DbRow p) => p['schedule_seq'])
            .toSet(),
        <int>{0, 1, 2},
      );
      expect(rows.firstWhere((DbRow p) => p['schedule_id'] == null)['amount_minor'], 50000);
      expect((await inst.find(planId: 'plan1'))!.paidMinor, 1000000);
    },
  );

  test(
    'a plan on an invoice: the money is a payment on that invoice, linked to the instalment',
    () async {
      await billing.recordVisit(visit('c1', 30000)); // unrelated
      await billing.recordVisit(visit('c1', 1000000)); // the plan's invoice
      final DbRow inv = (await t.db.getAll(
        'SELECT id FROM invoices WHERE total_minor = 1000000',
      )).single;
      final String id = await schedule(invoiceId: inv['id'] as String);
      await billing.collect(
        CollectParams(
          contactId: 'c1',
          invoiceId: inv['id'] as String,
          amountMinor: 200000,
          methodId: methodId,
          scheduleId: id,
          scheduleSeq: 0,
        ),
      );
      final List<DbRow> rows = await payments();
      expect(rows.single['kind'], 'payment');
      expect(rows.single['invoice_id'], inv['id']);
      expect(rows.single['schedule_seq'], 0);
      final InstalmentPlan plan = (await inst.find(invoiceId: inv['id'] as String))!;
      expect(plan.lines.first.state, InstalmentState.paid);
      expect(plan.lines.first.receiptNo, isNotNull);
      await expectLater(
        billing.collect(
          CollectParams(
            contactId: 'c1',
            invoiceId: inv['id'] as String,
            amountMinor: 200000,
            methodId: methodId,
            scheduleId: id,
            scheduleSeq: 0,
          ),
        ),
        throwsA(isA<InstalmentCollectedFailure>()),
      );
    },
  );
}
