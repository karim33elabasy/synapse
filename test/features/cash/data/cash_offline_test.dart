import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/data/server_time_service.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/cash/data/datasources/local_cash_datasource.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';

import '../../../helpers/test_database.dart';

/// The offline test for the cash day (specs/006 T023): a real local database, no network.
void main() {
  late TestDatabase t;
  late LocalBillingDatasource billing;
  late LocalCashDatasource cash;
  const TemporaryIdentity identity = TemporaryIdentity();
  late String cashId;
  late String cardId;
  late String ownerAccount;

  setUp(() async {
    t = await TestDatabase.open();
    cash = LocalCashDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      serverTime: ServerTimeService(db: t.db),
    );
    billing = LocalBillingDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      numbering: NumberingService(db: t.db, identity: identity),
      cashDay: cash,
    );
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO organizations (id, name, currency) VALUES (?, ?, ?)',
        <Object?>['org', 'Clinic', 'EGP'],
      );
      cashId = await tx.insert('payment_methods', <String, Object?>{
        'code': 'cash',
        'kind': 'cash',
        'name_i18n': '{}',
        'needs_reference': 0,
        'sort': 0,
        'is_active': 1,
      });
      cardId = await tx.insert('payment_methods', <String, Object?>{
        'code': 'card',
        'kind': 'card',
        'name_i18n': '{}',
        'needs_reference': 0,
        'sort': 1,
        'is_active': 1,
      });
      ownerAccount = await tx.insert('cash_accounts', <String, Object?>{
        'branch_id': 'b',
        'kind': 'owner',
        'name_i18n': '{}',
        'is_active': 1,
      });
    });
  });
  tearDown(() => t.dispose());

  Future<void> deposit(String method, int amount) =>
      billing.deposit(DepositParams(contactId: 'c1', amountMinor: amount, methodId: method));

  test(
    'open 500, take 300 cash + 200 card, refund 50 cash: expected is 750, card is 200',
    () async {
      await cash.openDay(const OpenDayParams(businessDate: '2026-11-14', countedMinor: 50000));
      await deposit(cashId, 30000);
      await deposit(cardId, 20000);
      final String payId =
          (await t.db.getOptional(
                "SELECT id FROM payments WHERE payment_method_id = '$cashId'",
              ))!['id']
              as String;
      await billing.refund(
        RefundParams(paymentId: payId, amountMinor: 5000, reasonCode: 'overcharged'),
      );
      final CashDayView after = (await cash.watchOpenDay().first)!;
      expect(after.expectedMinor, 75000);
      expect(after.methods.firstWhere((MethodTotal m) => m.kind == 'card').totalMinor, 20000);
    },
  );

  test(
    'close with 740 against 750: the difference is kept, the day is closed, new cash is refused',
    () async {
      await cash.openDay(const OpenDayParams(businessDate: '2026-11-14', countedMinor: 50000));
      await deposit(cashId, 30000);
      final CashDayView open = (await cash.watchOpenDay().first)!;
      await cash.closeDay(
        CloseDayParams(
          dayId: open.day.id,
          countedMinor: open.expectedMinor - 1000,
          differenceReason: 'counting',
        ),
      );
      final CashDayView closed = (await cash.loadView(open.day.id))!;
      expect(closed.day.isOpen, isFalse);
      expect(closed.day.closing!.differenceMinor, -1000);
      await expectLater(deposit(cashId, 100), throwsA(isA<CashDayNotOpenFailure>()));
    },
  );

  test('a transfer of 500 lowers expected cash by 500', () async {
    await cash.openDay(const OpenDayParams(businessDate: '2026-11-14', countedMinor: 100000));
    await cash.transfer(TransferParams(toAccountId: ownerAccount, amountMinor: 50000));
    expect((await cash.watchOpenDay().first)!.expectedMinor, 50000);
    await expectLater(
      cash.transfer(TransferParams(toAccountId: ownerAccount, amountMinor: 60000)),
      throwsA(isA<Failure>()),
    );
  });

  test(
    'a second receptionist opens a new vault on the same date after the first is closed',
    () async {
      await cash.openDay(const OpenDayParams(businessDate: '2026-11-14', countedMinor: 50000));
      await deposit(cashId, 30000);
      final CashDayView first = (await cash.watchOpenDay().first)!;
      await cash.closeDay(CloseDayParams(dayId: first.day.id, countedMinor: first.expectedMinor));

      await cash.openDay(const OpenDayParams(businessDate: '2026-11-14', countedMinor: 80000));
      final CashDayView second = (await cash.watchOpenDay().first)!;
      expect(second.day.id, isNot(first.day.id));
      expect(second.day.businessDate, '2026-11-14');
      expect(second.day.previousClosingMinor, 80000);
      expect(second.expectedMinor, 80000);
      final List<Map<String, Object?>> rows = await t.db.getAll(
        "SELECT id FROM cash_days WHERE business_date = '2026-11-14'",
      );
      expect(rows, hasLength(2));
      // Cash now goes to the second vault.
      await deposit(cashId, 10000);
      expect((await cash.watchOpenDay().first)!.expectedMinor, 90000);
    },
  );

  test('a second vault cannot open while the first is still open', () async {
    await cash.openDay(const OpenDayParams(businessDate: '2026-11-14', countedMinor: 50000));
    await expectLater(
      cash.openDay(const OpenDayParams(businessDate: '2026-11-14', countedMinor: 50000)),
      throwsA(isA<Failure>()),
    );
  });
}
