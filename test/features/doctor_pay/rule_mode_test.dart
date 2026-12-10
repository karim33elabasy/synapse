import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_lookups_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/settings/rule_dialog.dart';

import '../../helpers/pump_app.dart';

void main() {
  group('the service rule sits between the plan and the doctor (specs/032 §E)', () {
    test('a service rule beats the doctor and the clinic', () {
      expect(
        EarningModes.resolve(
          rule: EarningMode.onStep,
          doctor: EarningMode.onInvoice,
          clinic: EarningMode.onCollection,
        ),
        const EffectiveEarningMode(EarningMode.onStep, EarningModeLevel.rule),
      );
    });
    test('the plan and the agreement beat the service rule', () {
      expect(
        EarningModes.resolve(rule: EarningMode.onStep, plan: EarningMode.onInvoice).level,
        EarningModeLevel.plan,
      );
      expect(
        EarningModes.resolve(
          rule: EarningMode.onStep,
          plan: EarningMode.onInvoice,
          agreement: EarningMode.onCollection,
        ),
        const EffectiveEarningMode(EarningMode.onCollection, EarningModeLevel.agreement),
      );
    });
    test('a rule with no mode falls through to the doctor, then the clinic', () {
      expect(
        EarningModes.resolve(doctor: EarningMode.onInvoice, clinic: EarningMode.onStep).level,
        EarningModeLevel.doctor,
      );
      expect(EarningModes.resolve(clinic: EarningMode.onStep).level, EarningModeLevel.clinic);
    });
    test('a rule keeps its mode through copyWith and compares by it', () {
      const PayRule r = PayRule(
        id: 'r1',
        planId: 'p1',
        scope: RuleScope.service,
        targetId: 's1',
        shareKind: ShareKind.percent,
        shareValue: 4000,
        earningMode: EarningMode.onStep,
      );
      expect(r.copyWith(shareValue: 3000).earningMode, EarningMode.onStep);
      expect(r.copyWith(earningMode: () => null).earningMode, isNull);
      expect(r == r.copyWith(earningMode: () => null), isFalse);
    });
  });

  testWidgets('the rule dialog picks the mode of a service and says where it comes from', (
    WidgetTester tester,
  ) async {
    RuleEdit? result;
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Material(
            child: Builder(
              builder: (BuildContext context) => TextButton(
                onPressed: () async {
                  result = await showRuleDialog(
                    context,
                    lookups: const PayLookups(
                      doctorName: 'Dr Ahmed',
                      services: <String, String>{'s1': 'Braces'},
                    ),
                    currency: const CurrencyCode('EGP', 2),
                    existing: const PayRule(
                      id: 'r1',
                      planId: 'p1',
                      scope: RuleScope.service,
                      targetId: 's1',
                      shareKind: ShareKind.percent,
                      shareValue: 4000,
                    ),
                    inherited: const EffectiveEarningMode(
                      EarningMode.onCollection,
                      EarningModeLevel.doctor,
                    ),
                    doctorName: 'Dr Ahmed',
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final Finder mode = find.byKey(const ValueKey<String>('rule_mode'));
    expect(mode, findsOneWidget);
    // Nothing chosen here: the doctor's mode is in force, and the sentence names the doctor and 40%.
    expect(find.text('From: the doctor\'s setting'), findsOneWidget);
    final Text sentence = tester.widget<Text>(
      find.byKey(const ValueKey<String>('earning_mode_explanation')),
    );
    expect(sentence.data, contains('Dr Ahmed'));
    expect(sentence.data, contains('40%'));

    await tester.tap(
      find.descendant(of: mode, matching: find.byKey(const ValueKey<String>('app_select'))),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('As the doctor\'s setting (From each payment the patient makes)'),
      findsWidgets,
    );
    await tester.tap(find.text('A fixed fee per case or per step (an outside doctor)').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('rule_mode_fee_note')), findsOneWidget);
    expect(find.text('From: set for this service'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('rule_save')));
    await tester.pumpAndSettle();
    expect(result?.earningMode, EarningMode.fixedFee);
    expect(result?.targetId, 's1');
  });
}
