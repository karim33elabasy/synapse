import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';

import 'statement_fixtures.dart';

void main() {
  test('balances: opening + lines = closing, October carried into November (§7)', () {
    final List<Earning> rows = <Earning>[
      earn('2026-10-10', e(1000)),
      earn('2026-11-02', e(300)),
      earn('2026-11-09', -e(50), source: EarningSource.refund),
    ];
    final Statement s = build(
      '2026-11-01',
      '2026-11-30',
      plans: <PayPlan>[plan(percent: 5000)],
      earnings: rows,
    );
    expect(s.openingMinor, e(1000));
    expect(s.lines.length, 2);
    expect(of(s, StatementLineKind.takeBack).single.amountMinor, -e(50));
    expect(s.closingMinor, e(1250));
    expect(s.sharesMinor, e(250));
  });

  group('fixed parts (§8)', () {
    test('two shifts on one day earn 250 twice; an undone mark earns nothing', () {
      final Statement s = build(
        '2026-11-01',
        '2026-11-30',
        plans: <PayPlan>[plan(fixed: PeriodKind.shift, fixedMinor: e(250))],
        shifts: <ShiftWorked>[
          mark('2026-11-05', 'am'),
          mark('2026-11-05', 'pm'),
          mark('2026-11-06', 'am', undone: true),
        ],
      );
      final StatementLine l = of(s, StatementLineKind.shiftFixed).single;
      expect(l.count, 2);
      expect(l.amountMinor, e(500));
      expect(s.closingMinor, e(500));
    });

    test('a day with no patients but a manual mark earns the day amount', () {
      final Statement s = build(
        '2026-11-01',
        '2026-11-30',
        plans: <PayPlan>[plan(fixed: PeriodKind.day, fixedMinor: e(400))],
        shifts: <ShiftWorked>[
          const ShiftWorked(
            id: 'm',
            doctorId: doc,
            branchId: 'B1',
            date: '2026-11-07',
            how: ShiftHow.manual,
          ),
        ],
      );
      expect(of(s, StatementLineKind.dayFixed).single.amountMinor, e(400));
    });

    test(
      'a salary of 9,000 is pro rata to the period: 1–10 Nov is 3,000; October is in the opening',
      () {
        final List<PayPlan> plans = <PayPlan>[plan(fixed: PeriodKind.month, fixedMinor: e(9000))];
        final Statement part = build('2026-11-01', '2026-11-10', plans: plans);
        expect(part.openingMinor, e(9000));
        final StatementLine l = of(part, StatementLineKind.monthFixed).single;
        expect(l.amountMinor, e(3000));
        expect(l.count, 10);
        expect(l.ofCount, 30);
        expect(build('2026-11-01', '2026-11-30', plans: plans).fixedMinor, e(9000));
        expect(build('2026-11-11', '2026-11-30', plans: plans).fixedMinor, e(6000));
      },
    );
  });

  group('guarantees, the higher of (§9)', () {
    test('per shift: 200 a shift, two shifts, 300 earned: tops up 100', () {
      final Statement s = build(
        '2026-11-01',
        '2026-11-30',
        plans: <PayPlan>[plan(percent: 4000, guarantee: PeriodKind.shift, guaranteeMinor: e(200))],
        earnings: <Earning>[earn('2026-11-05', e(300))],
        shifts: <ShiftWorked>[mark('2026-11-05', 'am'), mark('2026-11-05', 'pm')],
      );
      expect(of(s, StatementLineKind.guaranteeTopUp).single.amountMinor, e(100));
      expect(s.closingMinor, e(400));
    });

    test('per day: 300 a day: 220 → 300, 450 → 450, a day not attended gets nothing', () {
      final Statement s = build(
        '2026-11-01',
        '2026-11-30',
        plans: <PayPlan>[plan(percent: 4000, guarantee: PeriodKind.day, guaranteeMinor: e(300))],
        earnings: <Earning>[
          earn('2026-11-05', e(220)),
          earn('2026-11-06', e(450)),
          earn('2026-11-07', e(100)),
        ],
        shifts: <ShiftWorked>[mark('2026-11-05', 'am'), mark('2026-11-06', 'am')],
      );
      final StatementLine top = of(s, StatementLineKind.guaranteeTopUp).single;
      expect(top.date, '2026-11-05');
      expect(top.amountMinor, e(80));
      expect(s.closingMinor, e(300 + 450 + 100));
    });

    test(
      'per month: 10,000 against 7,000 earned tops up 3,000 on the last day, once the month ended',
      () {
        final List<PayPlan> plans = <PayPlan>[
          plan(
            from: '2026-11-01',
            percent: 4000,
            guarantee: PeriodKind.month,
            guaranteeMinor: e(10000),
          ),
        ];
        final List<Earning> rows = <Earning>[
          earn('2026-11-04', e(4000)),
          earn('2026-11-20', e(3000)),
        ];
        final Statement month = build('2026-11-01', '2026-11-30', plans: plans, earnings: rows);
        final StatementLine top = of(month, StatementLineKind.guaranteeTopUp).single;
        expect(top.date, '2026-11-30');
        expect(top.amountMinor, e(3000));
        expect(month.closingMinor, e(10000));
        expect(
          of(
            build('2026-11-01', '2026-11-15', plans: plans, earnings: rows),
            StatementLineKind.guaranteeTopUp,
          ),
          isEmpty,
        );
      },
    );
  });

  group('money rows (§10)', () {
    final List<PayPlan> plans = <PayPlan>[plan(percent: 5000)];

    test('a payout of 1,450 with 5% withheld: 72.50 withheld, 1,377.50 paid, balance 0', () {
      final DoctorMoney p = money(
        'P1',
        DoctorMoneyKind.payout,
        e(1450),
        '2026-11-10',
        withholding: 7250,
      );
      final Statement s = build(
        '2026-11-01',
        '2026-11-30',
        plans: plans,
        earnings: <Earning>[earn('2026-11-10', e(1450))],
        moneyRows: <DoctorMoney>[p],
      );
      expect(s.closingMinor, 0);
      expect(s.withheldMinor, 7250);
      expect(s.payoutsMinor, e(1450));
      expect(p.netPaidMinor, 137750);
      expect(of(s, StatementLineKind.payout).single.withholdingMinor, 7250);
    });

    test('an advance of 3,000 in 3 instalments; December is short and carries 400 to January', () {
      final List<DoctorMoney> rows = <DoctorMoney>[
        money('A1', DoctorMoneyKind.advance, e(3000), '2026-10-20', instalments: 3),
      ];
      final List<Earning> work = <Earning>[
        earn('2026-11-15', e(5000)),
        earn('2026-12-15', e(600)),
        earn('2027-01-15', e(5000)),
      ];
      final Statement oct = build(
        '2026-10-01',
        '2026-10-31',
        plans: plans,
        earnings: work,
        moneyRows: rows,
      );
      expect(oct.closingMinor, -e(3000));
      expect(oct.advanceLeftMinor, e(3000));
      expect(oct.dueMinor, 0);

      final Statement nov = build(
        '2026-11-01',
        '2026-11-30',
        plans: plans,
        earnings: work,
        moneyRows: rows,
      );
      expect(nov.recoveredMinor, e(1000));
      expect(of(nov, StatementLineKind.advanceRecovery).single.recoveredMinor, e(1000));
      expect(nov.closingMinor, e(2000));
      expect(nov.advanceLeftMinor, e(2000));
      expect(nov.dueMinor, e(4000));

      final Statement dec = build(
        '2026-12-01',
        '2026-12-31',
        plans: plans,
        earnings: work,
        moneyRows: rows,
      );
      expect(dec.advanceLeftOpeningMinor, e(2000));
      expect(dec.recoveredMinor, e(600));
      expect(dec.advanceLeftMinor, e(1400));

      final Statement jan = build(
        '2027-01-01',
        '2027-01-31',
        plans: plans,
        earnings: work,
        moneyRows: rows,
      );
      expect(jan.recoveredMinor, e(1400));
      expect(jan.advanceLeftMinor, 0);
      expect(jan.dueMinor, jan.closingMinor);
    });

    test('an adjustment with a reason, and reversals of an adjustment and a payout', () {
      final Statement s = build(
        '2026-11-01',
        '2026-11-30',
        plans: plans,
        earnings: <Earning>[earn('2026-11-02', e(1000))],
        moneyRows: <DoctorMoney>[
          money('J1', DoctorMoneyKind.adjustment, e(500), '2026-11-05', reason: 'bonus'),
          money(
            'J2',
            DoctorMoneyKind.adjustment,
            -e(500),
            '2026-11-06',
            reverses: 'J1',
            reason: 'typed twice',
          ),
          money('P1', DoctorMoneyKind.payout, e(1000), '2026-11-07', withholding: e(50)),
          money(
            'P2',
            DoctorMoneyKind.payout,
            -e(1000),
            '2026-11-08',
            reverses: 'P1',
            reason: 'not handed over',
          ),
        ],
      );
      expect(of(s, StatementLineKind.adjustment).single.amountMinor, e(500));
      final List<StatementLine> rev = of(s, StatementLineKind.reversal);
      expect(rev.map((StatementLine l) => l.amountMinor), <int>[-e(500), e(1000)]);
      expect(rev[1].withholdingMinor, -e(50));
      expect(s.adjustmentsMinor, 0);
      expect(s.payoutsMinor, 0);
      expect(s.withheldMinor, 0);
      expect(s.closingMinor, e(1000));
    });
  });

  test('a lab bill linked after the payout lands in the next period (§11)', () {
    final List<Earning> rows = <Earning>[
      earn('2026-10-20', e(700)),
      earn('2026-11-03', -e(75), source: EarningSource.costLink),
    ];
    final List<DoctorMoney> paid = <DoctorMoney>[
      money('P1', DoctorMoneyKind.payout, e(700), '2026-10-31'),
    ];
    final List<PayPlan> plans = <PayPlan>[plan(percent: 5000)];
    final Statement oct = build(
      '2026-10-01',
      '2026-10-31',
      plans: plans,
      earnings: rows,
      moneyRows: paid,
    );
    expect(oct.closingMinor, 0);
    final Statement nov = build(
      '2026-11-01',
      '2026-11-30',
      plans: plans,
      earnings: rows,
      moneyRows: paid,
    );
    expect(of(nov, StatementLineKind.costAdjust).single.amountMinor, -e(75));
    expect(nov.closingMinor, -e(75));
  });

  test('still to come: an unpaid 800 on a 50% doctor is 400 (§11)', () {
    const PayLine l = PayLine(
      id: 'L5',
      doctorId: doc,
      qty: 1,
      unitPriceMinor: 80000,
      totalMinor: 80000,
    );
    const PayInvoice inv = PayInvoice(
      id: 'I5',
      branchId: 'B1',
      issuedOn: '2026-11-12',
      lines: <PayLine>[l],
    );
    final Statement s = build(
      '2026-11-01',
      '2026-11-30',
      plans: <PayPlan>[plan(percent: 5000)],
      owed: <OwedLine>[const OwedLine(invoice: inv, line: l, owedMinor: 80000)],
    );
    expect(s.stillToComeMinor, e(400));
  });
}
