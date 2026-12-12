import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/open_cash_day.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/billing/domain/failures/billing_failures.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';

import '../../../helpers/test_database.dart';

class _Day implements OpenCashDay {
  _Day(this.expected);
  int? expected;

  @override
  Future<int?> expectedMinor(DbTransaction tx) async => expected;

  @override
  Future<String?> openDayId(DbTransaction tx) async => 'day1';

  @override
  Future<bool> requireOpenDay(DbTransaction tx) async => true;
}

/// QA2 F58: a cash refund above the open day's expected cash is refused (the write backs up the sheet); another account
/// pays it.
void main() {
  late TestDatabase t;
  late LocalBillingDatasource billing;
  late _Day day;
  late String cash;
  late String card;
  const TemporaryIdentity identity = TemporaryIdentity();

  setUp(() async {
    t = await TestDatabase.open();
    day = _Day(100000);
    billing = LocalBillingDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      numbering: NumberingService(db: t.db, identity: identity),
      cashDay: day,
    );
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO organizations (id, name, currency) VALUES (?, ?, ?)',
        <Object?>['org', 'Clinic', 'EGP'],
      );
    });
    Future<String> method(String kind) => t.db.writeTransaction(
      (DbTransaction tx) => tx.insert('payment_methods', <String, Object?>{
        'code': kind,
        'kind': kind,
        'name_i18n': '{}',
        'needs_reference': 0,
        'sort': 0,
        'is_active': 1,
      }),
    );
    cash = await method('cash');
    card = await method('card');
  });
  tearDown(() => t.dispose());

  test(
    'a cash refund above the drawer is refused; below it, or from the card, it goes through',
    () async {
      final String receipt = await billing.deposit(
        DepositParams(contactId: 'c', amountMinor: 200000, methodId: cash),
      );
      expect(receipt, isNotEmpty);
      final String payment = (await t.db.getAll('SELECT id FROM payments')).single['id']! as String;
      await expectLater(
        billing.refund(
          RefundParams(paymentId: payment, amountMinor: 150000, reasonCode: 'x', methodId: cash),
        ),
        throwsA(isA<RefundAboveDrawerFailure>()),
      );
      await billing.refund(
        RefundParams(paymentId: payment, amountMinor: 150000, reasonCode: 'x', methodId: card),
      );
      await billing.refund(
        RefundParams(paymentId: payment, amountMinor: 50000, reasonCode: 'x', methodId: cash),
      );
      expect((await t.db.getAll("SELECT 1 FROM payments WHERE kind = 'refund'")).length, 2);
    },
  );
}
