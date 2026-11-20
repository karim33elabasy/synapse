import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/payout_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/payout_sheet.dart';

import '../../helpers/pump_app.dart';

const String _today = '2026-11-20';

CashDayView _day() => CashDayView(
  day: CashDay(
    id: 'day1',
    branchId: 'b1',
    cashAccountId: 'drawer1',
    deviceId: 'pc1',
    businessDate: _today,
    openingMinor: 50000,
    previousClosingMinor: null,
    openingDifferenceReason: null,
    openedBy: 'm',
    openedAt: DateTime.utc(2026, 11, 20, 8),
    autoOpened: false,
  ),
  deviceName: 'PC A',
  cashInMinor: 300000,
  cashOutMinor: 0,
  transfersMinor: 0,
  methods: const <MethodTotal>[],
  transfers: const <CashTransfer>[],
  lateCount: 0,
);

/// Dr Hany: 1,450 due today, 5% withheld on payouts.
PayoutCubit _cubit(List<DoctorMoney> written) => PayoutCubit(
  doctorId: 'd1',
  branchId: 'b1',
  today: _today,
  sources: PayoutSources(
    statement: (String upTo) => Stream<Statement?>.value(
      Statement(
        doctorId: 'd1',
        fromDay: upTo,
        toDay: upTo,
        openingMinor: 145000,
        closingMinor: 145000,
        lines: const <StatementLine>[],
      ),
    ),
    plans: Stream<List<PayPlan>>.value(const <PayPlan>[
      PayPlan(
        id: 'p1',
        doctorId: 'd1',
        validFrom: '2026-01-01',
        preset: PayPreset.percent,
        shareKind: ShareKind.percent,
        shareValue: 5000,
        withholdingBp: 500,
      ),
    ]),
    openDay: Stream<CashDayView?>.value(_day()),
    accounts: Stream<List<CashAccount>>.value(const <CashAccount>[]),
    record: (DoctorMoney m) async {
      written.add(m);
      return Right<Failure, String>(m.id);
    },
  ),
);

Future<void> _open(WidgetTester tester, PayoutCubit cubit, {List<int>? asked}) async {
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, _) => Scaffold(
          body: Center(
            child: TextButton(
              key: const ValueKey<String>('open'),
              onPressed: () => showAppSideSheet<PayoutSaved>(
                context,
                builder: (_) => BlocProvider<PayoutCubit>(
                  create: (_) => cubit..start(),
                  child: PayoutSheet(
                    doctorName: 'Dr Hany',
                    currency: CurrencyCode.of('EGP'),
                    askApproval:
                        (
                          BuildContext context, {
                          required String advanceId,
                          required String branchId,
                          required int amountMinor,
                          required String summary,
                        }) async {
                          asked?.add(amountMinor);
                          return 'approval1';
                        },
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ],
  );
  await pumpApp(tester, router: router, settle: false);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.byKey(const ValueKey<String>('open')));
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Finder _field(String key) =>
    find.descendant(of: find.byKey(ValueKey<String>(key)), matching: find.byType(TextField));

void main() {
  testWidgets('withholding 5% on 1,450 due shows 72.50 withheld and 1,377.50 paid', (
    WidgetTester tester,
  ) async {
    await _open(tester, _cubit(<DoctorMoney>[]));
    expect(find.textContaining('1,450.00'), findsWidgets);
    final Text line = tester.widget<Text>(find.byKey(const ValueKey<String>('payout_withholding')));
    expect(line.data, contains('5%'));
    expect(line.data, contains('72.50'));
    expect(line.data, contains('1,377.50'));
    expect(find.byKey(const ValueKey<String>('payout_advance_part')), findsNothing);
  });

  testWidgets('paying 2,000 against 1,450 due makes a 550 advance and asks for approval', (
    WidgetTester tester,
  ) async {
    final List<DoctorMoney> written = <DoctorMoney>[];
    final List<int> asked = <int>[];
    await _open(tester, _cubit(written), asked: asked);

    await tester.enterText(_field('payout_amount_${_today}_145000'), '2000');
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey<String>('payout_advance_part')), findsOneWidget);
    expect(find.textContaining('550.00'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('payout_needs_approval')), findsOneWidget);
    final AppButton save = tester.widget<AppButton>(
      find.byKey(const ValueKey<String>('payout_save')),
    );
    expect(save.label, 'Ask for approval and pay');

    await tester.tap(find.byKey(const ValueKey<String>('payout_save')));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(asked, <int>[55000]);
    expect(written.map((DoctorMoney m) => (m.kind, m.amountMinor, m.withholdingMinor)), <Object>[
      (DoctorMoneyKind.payout, 145000, 7250),
      (DoctorMoneyKind.advance, 55000, 0),
    ]);
    expect(written.last.approvalId, 'approval1');
    expect(written.first.cashDayId, 'day1');
    expect(written.first.accountId, 'drawer1');
    expect(written.first.periodTo, _today);
  });
}
