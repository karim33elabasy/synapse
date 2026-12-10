import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';
import 'package:synapse/features/doctor_pay/domain/rules/plan_presets.dart';

import 'calculator_fixtures.dart';

void main() {
  group('presets on the sample day (sheet §1)', () {
    test('A per shift 250: two shifts = 500', () {
      final PayPreview r = calc.preview(
        preset(PayPreset.perShift, 'A'),
        const <PayRule>[],
        sampleDay,
      );
      expect(r.sharesMinor, 0);
      expect(r.fixedMinor, e(500));
      expect(r.totalMinor, e(500));
    });

    test('B percent 50%: 900 + 1,000 + 250 + 50 = 2,200', () {
      final PayPreview r = calc.preview(
        preset(PayPreset.percent, 'B'),
        const <PayRule>[],
        sampleDay,
      );
      expect(r.lines.map((PreviewLine l) => l.shareMinor), <int>[e(900), e(1000), e(250), e(50)]);
      expect(r.totalMinor, e(2200));
    });

    test('C percent after lab 50%: the crown earns 700, the day 1,900', () {
      final PayPreview r = calc.preview(
        preset(PayPreset.percentAfterLab, 'C'),
        const <PayRule>[],
        sampleDay,
      );
      expect(r.lines[1].shareMinor, e(700));
      expect(r.lines[1].costMinor, e(600));
      expect(r.totalMinor, e(1900));
    });

    test('D per check-up 100, follow-ups 0 by category rule: 800', () {
      final PayPlan p = preset(PayPreset.perVisit, 'D');
      final List<PayRule> rules = <PayRule>[
        PayRule(
          id: 'r1',
          planId: p.id,
          scope: RuleScope.category,
          targetId: 'FU',
          shareKind: ShareKind.amount,
          shareValue: 0,
        ),
      ];
      final PayPreview r = calc.preview(p, rules, sampleDay);
      expect(r.lines.map((PreviewLine l) => l.shareMinor), <int>[e(600), e(100), e(100), 0]);
      expect(r.lines[3].rate!.source, RuleSource.category);
      expect(r.totalMinor, e(800));
    });

    test('E salary 8,000 + 20%: the day earns 880, the salary is shown beside it', () {
      final PayPreview r = calc.preview(
        preset(PayPreset.salaryPercent, 'E'),
        const <PayRule>[],
        sampleDay,
      );
      expect(r.sharesMinor, e(880));
      expect(r.monthlyMinor, e(8000));
      expect(r.totalMinor, e(880));
    });

    test('F the higher of 300 a day or 40%: 1,760; a 220 day earns 300; a 450 day earns 450', () {
      final PayPlan p = preset(PayPreset.guaranteePercent, 'F');
      expect(calc.preview(p, const <PayRule>[], sampleDay).totalMinor, e(1760));
      const SampleDay small = SampleDay(lines: <SampleLine>[SampleLine(unitPriceMinor: 55000)]);
      final PayPreview low = calc.preview(p, const <PayRule>[], small);
      expect(low.sharesMinor, e(220));
      expect(low.topUpMinor, e(80));
      expect(low.totalMinor, e(300));
      const SampleDay big = SampleDay(lines: <SampleLine>[SampleLine(unitPriceMinor: 112500)]);
      expect(calc.preview(p, const <PayRule>[], big).totalMinor, e(450));
    });

    test('G no pay: 0', () {
      expect(calc.preview(preset(PayPreset.none, 'G'), const <PayRule>[], sampleDay).totalMinor, 0);
    });
  });

  group('payments (sheet §2)', () {
    final PayPlan b = PlanPresets.of(PayPreset.percent).apply(plan('B'));
    final PayInvoice inv = invoice(<PayLine>[line('L1', e(1000), doctor: 'B')]);
    final PayPayment p1 = pay('P1', e(400));
    final PayPayment p2 = pay('P2', e(600), on: '2026-11-10');

    test('a part payment: 400 then 600 on 1,000 at 50% earn 200 and 300', () {
      final List<Earning> first = calc.earningsFor(payment: p1, invoice: inv, plans: <PayPlan>[b]);
      expect(first.single.shareMinor, e(200));
      expect(first.single.baseMinor, e(400));
      expect(first.single.earnedOn, '2026-11-03');
      final List<Earning> second = calc.earningsFor(
        payment: p2,
        invoice: inv,
        earlier: <PayPayment>[p1],
        plans: <PayPlan>[b],
      );
      expect(second.single.shareMinor, e(300));
      expect(second.single.earnedOn, '2026-11-10');
      expect(second.single.source, EarningSource.payment);
      expect(second.single.rateKind, ShareKind.percent);
      expect(second.single.rateValue, 5000);
      expect(second.single.planId, b.id);
      expect(second.single.ruleSource, RuleSource.plan);
    });

    test('one payment over two doctors spreads by what each line owes (largest remainder)', () {
      final PayPlan b2 = PlanPresets.of(PayPreset.percent).apply(plan('B2'));
      final PayInvoice two = invoice(<PayLine>[
        line('L1', e(1000), doctor: 'B'),
        line('L2', e(2000), doctor: 'B2'),
      ]);
      final List<Earning> rows = calc.earningsFor(
        payment: pay('P', e(1000)),
        invoice: two,
        plans: <PayPlan>[b, b2],
      );
      expect(rows.map((Earning r) => r.baseMinor), <int>[33333, 66667]);
      expect(rows.map((Earning r) => r.shareMinor), <int>[16667, 33334]);
      expect(rows.map((Earning r) => r.doctorId), <String>['B', 'B2']);
    });

    test('a refund takes the share back on the refund day', () {
      final PayPayment refund = PayPayment(
        id: 'R1',
        kind: PayEventKind.refund,
        amountMinor: e(200),
        paidOn: '2026-11-12',
        reversesId: 'P2',
      );
      final List<Earning> rows = calc.earningsFor(
        payment: refund,
        invoice: inv,
        earlier: <PayPayment>[p1, p2],
        plans: <PayPlan>[b],
      );
      expect(rows.single.shareMinor, -e(100));
      expect(rows.single.baseMinor, -e(200));
      expect(rows.single.source, EarningSource.refund);
      expect(rows.single.earnedOn, '2026-11-12');
    });

    test('a credit use counts as a payment on its day', () {
      final PayPayment use = PayPayment(
        id: 'C1',
        kind: PayEventKind.creditUse,
        amountMinor: e(400),
        paidOn: '2026-11-04',
      );
      final Earning r = calc.earningsFor(payment: use, invoice: inv, plans: <PayPlan>[b]).single;
      expect(r.shareMinor, e(200));
      expect(r.source, EarningSource.creditUse);
    });

    test('production basis: earned on the invoice, taken back by a void, nothing on payment', () {
      final PayPlan p = PlanPresets.of(PayPreset.percent)
          .apply(plan('P'))
          .copyWith(basis: PayBasis.production);
      final PayInvoice pi = invoice(
        <PayLine>[line('L9', e(800), doctor: 'P')],
        id: 'inv-p',
        on: '2026-11-05',
      );
      final Earning issued = calc.productionEarnings(invoice: pi, plans: <PayPlan>[p]).single;
      expect(issued.shareMinor, e(400));
      expect(issued.source, EarningSource.invoice);
      expect(issued.earnedOn, '2026-11-05');
      final Earning voided = calc
          .productionEarnings(
            invoice: pi,
            plans: <PayPlan>[p],
            voidId: 'V1',
            voidedOn: '2026-11-07',
          )
          .single;
      expect(voided.shareMinor, -e(400));
      expect(voided.source, EarningSource.voidBill);
      expect(voided.earnedOn, '2026-11-07');
      expect(
        calc.earningsFor(payment: pay('PP', e(800)), invoice: pi, plans: <PayPlan>[p]),
        isEmpty,
      );
    });
  });

  group('discounts (sheet §3)', () {
    final PayInvoice inv = invoice(<PayLine>[line('L1', e(1000), doctor: 'B', discount: e(100))]);
    int shareWith(DiscountRule rule) {
      final PayPlan b = PlanPresets.of(PayPreset.percent)
          .apply(plan('B'))
          .copyWith(discountRule: rule);
      return calc
          .earningsFor(payment: pay('P', e(900)), invoice: inv, plans: <PayPlan>[b])
          .single
          .shareMinor;
    }

    test('shared: 50% of 900 = 450', () => expect(shareWith(DiscountRule.shared), e(450)));
    test('clinic: 50% of 1,000 = 500', () => expect(shareWith(DiscountRule.clinic), e(500)));
    test(
      'doctor: 500 − the 100 discount = 400',
      () => expect(shareWith(DiscountRule.doctor), e(400)),
    );
  });

  group('deductions (sheet §4)', () {
    test('lab: a crown of 2,000 with lab 600 at 50% after lab earns 700', () {
      final PayPlan c = PlanPresets.of(PayPreset.percentAfterLab).apply(plan('C'));
      final PayInvoice inv = invoice(<PayLine>[line('L1', e(2000), doctor: 'C', lab: e(600))]);
      final Earning r = calc
          .earningsFor(payment: pay('P', e(2000)), invoice: inv, plans: <PayPlan>[c])
          .single;
      expect(r.shareMinor, e(700));
      expect(r.costMinor, e(600));
    });

    test('card fee 2% on a card payment: (1,000 − 20) × 50% = 490; cash earns 500', () {
      final PayPlan b = PlanPresets.of(PayPreset.percent).apply(plan('B')).copyWith(cardFeeBp: 200);
      final PayInvoice inv = invoice(<PayLine>[line('L1', e(1000), doctor: 'B')]);
      final Earning card = calc
          .earningsFor(payment: pay('P', e(1000), card: true), invoice: inv, plans: <PayPlan>[b])
          .single;
      expect(card.shareMinor, e(490));
      expect(card.feeMinor, e(20));
      final Earning cash = calc
          .earningsFor(payment: pay('Q', e(1000)), invoice: inv, plans: <PayPlan>[b])
          .single;
      expect(cash.shareMinor, e(500));
    });

    test('a lab bill of 750 linked after payout: −75 on the bill day', () {
      final PayPlan c = PlanPresets.of(PayPreset.percentAfterLab).apply(plan('C'));
      final PayLine crown = line('L1', e(2000), doctor: 'C', lab: e(600));
      final PayInvoice inv = invoice(<PayLine>[crown]);
      final List<Earning> paid = calc.earningsFor(
        payment: pay('P', e(2000)),
        invoice: inv,
        plans: <PayPlan>[c],
      );
      final Earning? adj = calc.costLinkAdjustment(
        invoice: inv,
        line: crown,
        bill: const LabBill(id: 'X1', amountMinor: 75000, spentOn: '2026-11-20'),
        earnings: paid,
        plans: <PayPlan>[c],
      );
      expect(adj!.shareMinor, -e(75));
      expect(adj.source, EarningSource.costLink);
      expect(adj.sourceId, 'X1');
      expect(adj.earnedOn, '2026-11-20');
      expect(adj.costMinor, e(750));
    });
  });

  group('rules (sheet §5): service over category over branch over plan', () {
    final PayPlan p = PlanPresets.of(PayPreset.percent).apply(plan('R')).copyWith(shareValue: 4000);
    final List<PayRule> rules = <PayRule>[
      PayRule(
        id: 'r1',
        planId: p.id,
        scope: RuleScope.branch,
        targetId: 'B1',
        shareKind: ShareKind.percent,
        shareValue: 4500,
      ),
      PayRule(
        id: 'r2',
        planId: p.id,
        scope: RuleScope.category,
        targetId: 'CHK',
        shareKind: ShareKind.percent,
        shareValue: 6000,
      ),
      PayRule(
        id: 'r3',
        planId: p.id,
        scope: RuleScope.service,
        targetId: 'crown',
        shareKind: ShareKind.percent,
        shareValue: 3000,
      ),
    ];
    final PayInvoice inv = invoice(<PayLine>[
      line('L1', e(300), doctor: 'R', item: 'checkup', category: 'CHK'),
      line('L2', e(2000), doctor: 'R', item: 'crown', category: 'PRO'),
      line('L3', e(500), doctor: 'R', item: 'scaling', category: 'PRO'),
    ]);

    test('at branch B1', () {
      final List<Earning> rows = calc.earningsFor(
        payment: pay('P', e(2800)),
        invoice: inv,
        plans: <PayPlan>[p],
        rules: rules,
      );
      expect(rows.map((Earning r) => r.ruleSource), <RuleSource>[
        RuleSource.category,
        RuleSource.service,
        RuleSource.branch,
      ]);
      expect(rows.map((Earning r) => r.shareMinor), <int>[e(180), e(600), e(225)]);
    });

    test('at another branch the plan gives the scaling 40%', () {
      final PayInvoice b2 = invoice(inv.lines, branch: 'B2');
      final List<Earning> rows = calc.earningsFor(
        payment: pay('P', e(2800)),
        invoice: b2,
        plans: <PayPlan>[p],
        rules: rules,
      );
      expect(rows[2].ruleSource, RuleSource.plan);
      expect(rows[2].shareMinor, e(200));
    });
  });

  group('assistant and rounding (sheet §6)', () {
    test('an assisted crown pays the doctor 700 and the assistant a fixed 50', () {
      final PayPlan c = PlanPresets.of(PayPreset.percentAfterLab).apply(plan('C'));
      final PayPlan a = plan('A2').copyWith(assistKind: ShareKind.amount, assistValue: e(50));
      final PayInvoice inv = invoice(<PayLine>[
        line('L1', e(2000), doctor: 'C', assistant: 'A2', lab: e(600)),
      ]);
      final List<Earning> rows = calc.earningsFor(
        payment: pay('P', e(2000)),
        invoice: inv,
        plans: <PayPlan>[c, a],
      );
      expect(rows.length, 2);
      expect(rows[0].role, EarnerRole.doctor);
      expect(rows[0].shareMinor, e(700));
      expect(rows[1].role, EarnerRole.assistant);
      expect(rows[1].doctorId, 'A2');
      expect(rows[1].shareMinor, e(50));
      expect(rows[1].id, isNot(rows[0].id));
    });

    test('half up to the unit: 3.33 at 50% is 1.67, and its refund is −1.67', () {
      final PayPlan b = PlanPresets.of(PayPreset.percent).apply(plan('B'));
      final PayInvoice inv = invoice(<PayLine>[line('L1', 333, doctor: 'B')]);
      final PayPayment p = pay('P', 333);
      final Earning r = calc.earningsFor(payment: p, invoice: inv, plans: <PayPlan>[b]).single;
      expect(r.shareMinor, 167);
      const PayPayment back = PayPayment(
        id: 'R',
        kind: PayEventKind.refund,
        amountMinor: 333,
        paidOn: '2026-11-04',
        reversesId: 'P',
      );
      expect(
        calc
            .earningsFor(payment: back, invoice: inv, earlier: <PayPayment>[p], plans: <PayPlan>[b])
            .single
            .shareMinor,
        -167,
      );
    });

    test('the id is uuid v5 of org + earning|source|line|role, so two PCs write one row', () {
      final PayPlan b = PlanPresets.of(PayPreset.percent).apply(plan('B'));
      final PayInvoice inv = invoice(<PayLine>[line('L1', e(1000), doctor: 'B')]);
      final Earning r = calc
          .earningsFor(payment: pay('P1', e(400)), invoice: inv, plans: <PayPlan>[b])
          .single;
      expect(r.id, DeterministicId.global('org-1earning|P1|L1|doctor'));
    });

    test('the plan in force on the service date decides, not the payment date', () {
      final PayPlan oct = PlanPresets.of(PayPreset.percent).apply(plan('B', id: 'oct'));
      final PayPlan nov = oct.copyWith(id: 'nov', validFrom: '2026-11-01', shareValue: 4000);
      final PayInvoice inv = invoice(<PayLine>[line('L1', e(1000), doctor: 'B')], on: '2026-10-30');
      final Earning r = calc
          .earningsFor(
            payment: pay('P', e(1000), on: '2026-11-02'),
            invoice: inv,
            plans: <PayPlan>[nov, oct],
          )
          .single;
      expect(r.planId, 'oct');
      expect(r.shareMinor, e(500));
    });
  });
}
