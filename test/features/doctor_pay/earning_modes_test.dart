import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/statement_builder.dart';

import 'statement_fixtures.dart';

// specs/032 §E: when the doctor earns on long treatments. The server books the case rows
// (accrual case / step / step_fee / case_fee); the statement shows them apart, and what is still
// to come per mode.
int _n = 0;
Earning _row(String on, int share, EarningAccrual accrual, {String? line = 'L1'}) => Earning(
  id: 'm${_n++}',
  doctorId: doc,
  branchId: 'B1',
  earnedOn: on,
  source: EarningSource.invoice,
  sourceId: 'case${_n++}',
  invoiceLineId: line,
  role: EarnerRole.doctor,
  baseMinor: 0,
  ruleSource: RuleSource.plan,
  rateKind: ShareKind.percent,
  rateValue: 4000,
  planId: 'plan-2026-10-01',
  shareMinor: share,
  accrual: accrual,
);

void main() {
  group('EarningModes.resolve: the most specific level wins', () {
    test('nothing set: on_collection (owner decision)', () {
      expect(
        EarningModes.resolve(),
        const EffectiveEarningMode(EarningMode.onCollection, EarningModeLevel.builtIn),
      );
    });
    test('clinic, then doctor, then rule, then plan, then agreement', () {
      expect(EarningModes.resolve(clinic: EarningMode.onInvoice).level, EarningModeLevel.clinic);
      expect(
        EarningModes.resolve(clinic: EarningMode.onInvoice, doctor: EarningMode.onStep),
        const EffectiveEarningMode(EarningMode.onStep, EarningModeLevel.doctor),
      );
      expect(
        EarningModes.resolve(
          clinic: EarningMode.onInvoice,
          doctor: EarningMode.onStep,
          rule: EarningMode.onCollection,
          plan: EarningMode.onInvoice,
          agreement: EarningMode.onCollection,
        ),
        const EffectiveEarningMode(EarningMode.onCollection, EarningModeLevel.agreement),
      );
    });
    test('a fixed fee on one of the doctor\'s steps makes him an outside doctor in that case', () {
      expect(
        EarningModes.resolve(hasStepFee: true, agreement: EarningMode.onCollection),
        const EffectiveEarningMode(EarningMode.fixedFee, EarningModeLevel.stepFee),
      );
    });
  });

  group('EarningModes.earnedOnCase (the preview the screens show)', () {
    test('ortho 12 x 1,000: 40% share 4,800 earns 1,200 after three instalments', () {
      expect(
        EarningModes.earnedOnCase(
          mode: EarningMode.onCollection,
          shareMinor: e(4800),
          totalMinor: e(12000),
          paidMinor: e(3000),
        ),
        e(1200),
      );
    });
    test('rounded half up to the piastre, never above the share', () {
      expect(
        EarningModes.earnedOnCase(
          mode: EarningMode.onCollection,
          shareMinor: 100,
          totalMinor: 300,
          paidMinor: 150,
        ),
        50,
      );
      expect(
        EarningModes.earnedOnCase(
          mode: EarningMode.onCollection,
          shareMinor: 100,
          totalMinor: 300,
          paidMinor: 1000,
        ),
        100,
      );
    });
    test('on_invoice earns it all at once; on_step and fixed_fee nothing on the invoice', () {
      for (final (EarningMode m, int want) in <(EarningMode, int)>[
        (EarningMode.onInvoice, e(4800)),
        (EarningMode.onStep, 0),
        (EarningMode.fixedFee, 0),
      ]) {
        expect(
          EarningModes.earnedOnCase(
            mode: m,
            shareMinor: e(4800),
            totalMinor: e(12000),
            paidMinor: 0,
          ),
          want,
        );
      }
    });
  });

  test(
    'the statement shows instalment shares, steps and fixed fees apart; still to come per mode',
    () {
      final Statement s = builder.build(
        StatementInputs(
          doctorId: doc,
          fromDay: '2026-11-01',
          toDay: '2026-11-30',
          plans: <PayPlan>[plan(percent: 4000)],
          earnings: <Earning>[
            // Ortho on_collection: three instalments then a refund of one (the server's corrections).
            _row('2026-11-03', e(400), EarningAccrual.caseShare),
            _row('2026-11-10', e(400), EarningAccrual.caseShare),
            _row('2026-11-17', -e(400), EarningAccrual.caseShare),
            // Implant on_step: placement done, then the crown, then the crown undone.
            _row('2026-11-05', 333333, EarningAccrual.step, line: null),
            _row('2026-11-20', 166667, EarningAccrual.step, line: null),
            _row('2026-11-21', -166667, EarningAccrual.step, line: null),
            // An outside surgeon's fee for one step, and a fee per case.
            _row('2026-11-12', e(1500), EarningAccrual.stepFee, line: null),
            _row('2026-11-28', e(500), EarningAccrual.caseFee, line: null),
            // An ordinary visit paid on the day (a PC row).
            earn('2026-11-02', e(100)),
          ],
          money: const [],
          shifts: const [],
          caseDues: CaseDues(
            toComeMinor: e(4000),
            stepsToComeMinor: 166667,
            feesToComeMinor: e(250),
          ),
        ),
      );
      expect(
        s.sharesMinor,
        e(100) + e(400),
        reason: 'visits + instalment shares (net of the refund)',
      );
      expect(s.stepsMinor, 333333);
      expect(s.feesMinor, e(2000));
      expect(s.closingMinor, s.sharesMinor + s.stepsMinor + s.feesMinor);
      expect(s.instalmentsToComeMinor, e(4000));
      expect(s.stillToComeMinor, e(4000), reason: 'no ordinary unpaid lines here');
      expect(s.stepsToComeMinor, 166667);
      expect(s.feesToComeMinor, e(250));
      final Iterable<StatementLineKind> kinds = s.lines.map((StatementLine l) => l.kind);
      expect(kinds.where((StatementLineKind k) => k == StatementLineKind.stepPay).length, 3);
      expect(kinds.where((StatementLineKind k) => k == StatementLineKind.fixedFee).length, 2);
      expect(kinds.where((StatementLineKind k) => k == StatementLineKind.takeBack).length, 1);
    },
  );

  test('CaseDues reads the server answer; missing figures are zero', () {
    expect(
      CaseDues.fromJson(<String, Object?>{'to_come_minor': 400000, 'steps_to_come_minor': '5'}),
      const CaseDues(toComeMinor: 400000, stepsToComeMinor: 5),
    );
    expect(CaseDues.fromJson(const <String, Object?>{}), CaseDues.none);
  });
}
