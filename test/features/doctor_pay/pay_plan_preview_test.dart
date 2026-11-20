import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_repo.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_usecases.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/doctor_pay_calculator.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_lookups_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_plan_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/settings/pay_plan_screen.dart';

import '../../helpers/pump_app.dart';

/// The plan repository as the screen sees it: the doctor's versions and last payout.
class _Repo implements DoctorPayRepo {
  _Repo({this.plans = const <PayPlan>[], this.lastPaid});

  final List<PayPlan> plans;
  final String? lastPaid;
  final List<PayPlan> saved = <PayPlan>[];

  @override
  Stream<Either<Failure, List<PayPlan>>> watchPlans(String doctorId) =>
      Stream<Either<Failure, List<PayPlan>>>.value(Right<Failure, List<PayPlan>>(plans));

  @override
  Stream<Either<Failure, List<PayRule>>> watchRules(String doctorId) =>
      Stream<Either<Failure, List<PayRule>>>.value(
        const Right<Failure, List<PayRule>>(<PayRule>[]),
      );

  @override
  Stream<Either<Failure, String?>> watchLastPayout(String doctorId) =>
      Stream<Either<Failure, String?>>.value(Right<Failure, String?>(lastPaid));

  @override
  Future<Either<Failure, String?>> lastPayout(String doctorId) async =>
      Right<Failure, String?>(lastPaid);

  @override
  Future<Either<Failure, Unit>> savePlan(PayPlan plan) async {
    saved.add(plan);
    return const Right<Failure, Unit>(unit);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester tester, _Repo repo) async {
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (_, _) => Material(
          child: MultiBlocProvider(
            providers: <SingleChildWidget>[
              BlocProvider<PayPlanCubit>(
                create: (_) => PayPlanCubit(
                  doctorId: 'd1',
                  today: '2026-11-20',
                  branchId: 'b1',
                  canEdit: true,
                  watchPlans: WatchPayPlansUsecase(repo: repo),
                  watchRules: WatchPayRulesUsecase(repo: repo),
                  watchLastPayout: WatchLastPayoutUsecase(repo: repo),
                  savePlan: SavePayPlanUsecase(repo: repo),
                  saveRule: SavePayRuleUsecase(repo: repo),
                  removeRule: RemovePayRuleUsecase(repo: repo),
                  calculator: const DoctorPayCalculator(orgId: 'org'),
                )..start(),
              ),
              BlocProvider<PayLookupsCubit>(
                create: (_) => PayLookupsCubit(doctorId: 'd1', languageCode: 'en')..start(),
              ),
            ],
            child: PayPlanScreen(currency: CurrencyCode.of('EGP')),
          ),
        ),
      ),
    ],
  );
  await pumpApp(tester, router: router);
  await tester.pump(const Duration(milliseconds: 200));
}

Finder _input(String key) =>
    find.descendant(of: find.byKey(ValueKey<String>(key)), matching: find.byType(EditableText));

void main() {
  testWidgets('"Percent after lab" 50%: the crown of 2,000 with lab 600 earns 700', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _Repo());

    await tester.tap(find.byKey(const ValueKey<String>('preset_percent_after_lab')));
    await tester.pump();
    await tester.enterText(_input('plan_percent'), '50');
    await tester.pump();

    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('preview_procedure')),
        matching: find.text('700.00'),
      ),
      findsOneWidget,
    );
    final AppButton save = tester.widget<AppButton>(
      find.byKey(const ValueKey<String>('plan_save')),
    );
    expect(save.onPressed, isNotNull);
  });

  testWidgets('a start on or before the last payout disables Save and says why', (
    WidgetTester tester,
  ) async {
    final _Repo repo = _Repo(
      lastPaid: '2026-11-15',
      plans: const <PayPlan>[
        PayPlan(
          id: 'p1',
          doctorId: 'd1',
          validFrom: '2026-10-01',
          preset: PayPreset.percent,
          shareKind: ShareKind.percent,
          shareValue: 4000,
        ),
      ],
    );
    await _pump(tester, repo);

    // The date as the calendar picker gives it.
    final PayPlanCubit cubit = BlocProvider.of<PayPlanCubit>(
      tester.element(find.byType(PayPlanScreen)),
    );
    expect(cubit.state.draft.validFrom, '2026-11-20');
    cubit.setValidFrom('2026-11-10');
    await tester.pump();
    await tester.pump();

    final AppButton save = tester.widget<AppButton>(
      find.byKey(const ValueKey<String>('plan_save')),
    );
    expect(save.onPressed, isNull);
    expect(
      save.disabledReason,
      'Pay is already settled up to the last payout. Choose a later date.',
    );

    expect(
      find.text('Pay is already settled up to the last payout. Choose a later date.'),
      findsWidgets,
    );

    // A day after the payout is fine again.
    cubit.setValidFrom('2026-11-16');
    await tester.pump();
    await tester.pump();
    expect(
      tester.widget<AppButton>(find.byKey(const ValueKey<String>('plan_save'))).onPressed,
      isNotNull,
    );
  });
}
