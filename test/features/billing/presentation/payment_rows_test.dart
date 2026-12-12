import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_repo.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/repo/billing_repo.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/billing/presentation/manager/patient_money_cubit.dart';
import 'package:synapse/features/billing/presentation/widgets/patient_money_section.dart';

import '../../../helpers/parked_sync.dart';
import '../../../helpers/pump_app.dart';

class _Repo implements BillingRepo {
  _Repo(this.money);
  final PatientMoney money;

  @override
  Stream<Either<Failure, PatientMoney>> watchMoney(String contactId) =>
      Stream<Either<Failure, PatientMoney>>.value(Right<Failure, PatientMoney>(money));

  @override
  Stream<Either<Failure, List<PaymentMethodEntity>>> watchMethods() =>
      Stream<Either<Failure, List<PaymentMethodEntity>>>.value(
        const Right<Failure, List<PaymentMethodEntity>>(<PaymentMethodEntity>[_cash]),
      );

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}

class _NoRulesRepo implements ClinicRulesRepo {
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}

class _Rules extends WatchClinicRulesUsecase {
  _Rules() : super(repo: _NoRulesRepo());

  @override
  Stream<Either<Failure, ClinicRules>> call({required NoParams params}) =>
      const Stream<Either<Failure, ClinicRules>>.empty();
}

const PaymentMethodEntity _cash = PaymentMethodEntity(
  id: 'cash',
  code: 'cash',
  kind: PaymentMethodKind.cash,
  nameAr: '',
  nameEn: 'Cash',
  needsReference: false,
  sort: 0,
  isActive: true,
);

PaymentEntity _pay(
  String id,
  PaymentKind kind,
  int amount, {
  String? invoice,
  String? reverses,
  String receipt = 'R1',
}) => PaymentEntity(
  id: id,
  receiptNo: receipt,
  groupId: 'g',
  kind: kind,
  contactId: 'c',
  invoiceId: invoice,
  methodId: 'cash',
  reversesPaymentId: reverses,
  amountMinor: amount,
  currency: 'EGP',
  reference: null,
  reasonText: null,
  receivedBy: 'm',
  paidAt: DateTime.utc(2026, 12, 11, 3, 35),
);

/// QA2 F64 (no Refund on a fully refunded payment), F62 (signed amounts read LTR in Arabic) and F56 (a deposit row
/// opens its receipt) on the patient's money card, with the real cubit over fake data.
void main() {
  Future<void> open(WidgetTester tester, Locale locale) async {
    final PatientMoney money = PatientMoney(
      balance: const PatientBalance(-200000),
      invoices: <InvoiceEntity>[
        InvoiceEntity(
          id: 'i1',
          number: 'QUBA-L-I000002',
          contactId: 'c',
          branchId: 'b',
          doctorId: null,
          visitId: null,
          appointmentId: null,
          currency: 'EGP',
          subtotalMinor: 30000,
          lineDiscountMinor: 0,
          invoiceDiscountMinor: 0,
          invoiceDiscountReasonText: null,
          totalMinor: 30000,
          issuedAt: DateTime.utc(2026, 12, 10),
          paidNetMinor: 0,
          voided: false,
        ),
      ],
      payments: <PaymentEntity>[
        _pay('p1', PaymentKind.payment, 30000, invoice: 'i1', receipt: 'QUBA-N-R000003'),
        _pay('r1', PaymentKind.refund, -30000, invoice: 'i1', reverses: 'p1', receipt: 'QUBA-O-R1'),
        _pay('d1', PaymentKind.deposit, 200000, receipt: 'QUBA-N-R000001'),
      ],
    );
    final BillingFactory f = BillingFactory(
      createRecordVisitCubit: (_, _) => throw UnimplementedError(),
      createPatientMoneyCubit: (String contact, String currency) => PatientMoneyCubit(
        contactId: contact,
        member: null,
        watchMoney: WatchPatientMoneyUsecase(repo: _Repo(money)),
        watchMethods: WatchPaymentMethodsUsecase(repo: _Repo(money)),
        watchRules: _Rules(),
        collectUsecase: CollectUsecase(repo: _Repo(money)),
        depositUsecase: TakeDepositUsecase(repo: _Repo(money)),
        voidUsecase: VoidInvoiceUsecase(repo: _Repo(money)),
        refundUsecase: RefundUsecase(repo: _Repo(money)),
        currency: currency,
      ),
      loadMoneySettings: () => throw UnimplementedError(),
      loadCurrency: () async => 'EGP',
      loadBookedItem: (_) async => null,
      printReceipt: (_, {copy = false}) async => true,
      printSlip: (_) async => true,
      canRefund: true,
      canCollect: true,
    );
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: RepositoryProvider<BillingFactory>.value(
              value: f,
              child: const SingleChildScrollView(child: PatientMoneySection(contactId: 'c')),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, locale: locale);
  }

  testWidgets('a fully refunded payment shows "Refunded in full", not Refund; amounts read LTR', (
    WidgetTester tester,
  ) async {
    await open(tester, const Locale('ar'));
    await tester.tap(find.byKey(const ValueKey<String>('invoice_i1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('refund_p1')), findsNothing);
    expect(find.byKey(const ValueKey<String>('refunded_p1')), findsOneWidget);
    final Text refund = tester.widget<Text>(find.text('-300.00'));
    expect(refund.textDirection, TextDirection.ltr);
  });

  testWidgets('a deposit row opens its receipt: number, amount, Print again', (
    WidgetTester tester,
  ) async {
    await open(tester, const Locale('en'));
    await tester.tap(find.byKey(const ValueKey<String>('payment_d1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('receipt_detail')), findsOneWidget);
    expect(find.text('QUBA-N-R000001'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('receipt_print')), findsOneWidget);
  });

  testWidgets('F26: an invoice whose change the server refused says it is not saved', (
    WidgetTester tester,
  ) async {
    registerParkedChange(<String>{'p1'});
    addTearDown(getIt.reset);
    await open(tester, const Locale('en'));
    await tester.tap(find.byKey(const ValueKey<String>('invoice_i1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('record_not_saved')), findsOneWidget);
  });

  testWidgets('F26: an invoice nothing is parked for shows no banner', (WidgetTester tester) async {
    registerParkedChange(<String>{'other'});
    addTearDown(getIt.reset);
    await open(tester, const Locale('en'));
    await tester.tap(find.byKey(const ValueKey<String>('invoice_i1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('record_not_saved')), findsNothing);
  });
}
