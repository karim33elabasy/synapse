import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/money_number.dart';
import 'package:synapse/features/billing/domain/rules/discount_math.dart';
import 'package:synapse/features/billing/domain/rules/money_rules.dart';

BilledInvoice _inv(String id, List<BilledLine> lines, {int paid = 0}) =>
    BilledInvoice(id: id, lines: lines, paidNetMinor: paid, voided: false);

void main() {
  test('the invoice discount is spread over the lines and adds up exactly', () {
    final InvoiceResult r = DiscountMath.apply(
      const <LineInput>[
        LineInput(qty: 1, unitMinor: 10000),
        LineInput(qty: 1, unitMinor: 10000),
        LineInput(qty: 1, unitMinor: 10000),
      ],
      const DiscountSpec.amount(1000),
      roundMinor: 1,
    );
    expect(r.lines.map((LineResult l) => l.shareMinor).reduce((int a, int b) => a + b), 1000);
    expect(r.lines.map((LineResult l) => l.shareMinor), <int>[334, 333, 333]);
    expect(r.totalMinor, 29000);
    expect(
      r.lines.map((LineResult l) => l.totalMinor).reduce((int a, int b) => a + b),
      r.totalMinor,
    );
  });

  test('a percent discount leaves a total rounded down to the clinic step', () {
    // 7% off 350.00: 24.50 raw, so 325.50 left, which rounds down to 325.00: a 25.00 discount.
    expect(DiscountMath.discountOn(35000, const DiscountSpec.percent(700), 100), 2500);
    // An amount is never rounded; more than the base is cut to the base.
    expect(DiscountMath.discountOn(35000, const DiscountSpec.amount(1234), 100), 1234);
    expect(DiscountMath.discountOn(35000, const DiscountSpec.amount(99999), 100), 35000);
  });

  test('the limit is checked in integers: exactly 10% passes, a hair over does not', () {
    expect(
      DiscountMath.withinLimit(subtotalMinor: 80000, totalDiscountMinor: 8000, maxPct: 10),
      isTrue,
    );
    expect(
      DiscountMath.withinLimit(subtotalMinor: 80000, totalDiscountMinor: 8001, maxPct: 10),
      isFalse,
    );
    expect(
      DiscountMath.withinLimit(subtotalMinor: 80000, totalDiscountMinor: 80000, maxPct: null),
      isTrue,
    );
  });

  test('a discount never makes a total negative', () {
    final InvoiceResult r = DiscountMath.apply(
      const <LineInput>[LineInput(qty: 1, unitMinor: 5000, discount: DiscountSpec.amount(9000))],
      const DiscountSpec.percent(10000),
      roundMinor: 100,
    );
    expect(r.totalMinor, 0);
    expect(r.lines.single.totalMinor, 0);
  });

  test('status: a free invoice is paid, extra is overpaid, a void wins', () {
    expect(InvoiceStates.of(totalMinor: 0, paidNetMinor: 0, voided: false), InvoiceStatus.paid);
    expect(
      InvoiceStates.of(totalMinor: 500, paidNetMinor: 700, voided: false),
      InvoiceStatus.overpaid,
    );
    expect(
      InvoiceStates.of(totalMinor: 500, paidNetMinor: 200, voided: false),
      InvoiceStatus.partlyPaid,
    );
    expect(InvoiceStates.of(totalMinor: 500, paidNetMinor: 0, voided: false), InvoiceStatus.open);
    expect(
      InvoiceStates.of(totalMinor: 500, paidNetMinor: 500, voided: true),
      InvoiceStatus.voided,
    );
  });

  test('a payment settles the oldest invoice first and the extra becomes credit', () {
    final List<OpenInvoice> open = <OpenInvoice>[
      OpenInvoice(id: 'b', number: 'N2', issuedAt: DateTime.utc(2026, 11, 2), owedMinor: 20000),
      OpenInvoice(id: 'a', number: 'N1', issuedAt: DateTime.utc(2026, 11, 1), owedMinor: 30000),
    ];
    final SplitResult s = PaymentSplit.oldestFirst(open, 40000);
    expect(s.parts, <(String, int)>[('a', 30000), ('b', 10000)]);
    expect(s.extraToCreditMinor, 0);
    expect(PaymentSplit.oldestFirst(open, 60000).extraToCreditMinor, 10000);
  });

  test('a refund is limited to what is left of the payment', () {
    expect(RefundRules.maxRefund(paymentMinor: 50000, earlierRefundsMinor: 20000), 30000);
    expect(RefundRules.maxRefund(paymentMinor: 50000, earlierRefundsMinor: 60000), 0);
  });

  test('numbers carry branch, PC and kind, and read back', () {
    expect(MoneyNumber.invoice('CAI', 'A', 123), 'CAI-A-I000123');
    expect(MoneyNumber.receipt('CAI', 'B', 7), 'CAI-B-R000007');
    expect(MoneyNumber.parseSerial('CAI-A-I000123', 'CAI', 'A', 'I'), 123);
    expect(MoneyNumber.parseSerial('CAI-B-I000123', 'CAI', 'A', 'I'), isNull);
  });

  test('changing services of an unpaid invoice voids it and issues a new one', () {
    final BillingDiff d = VisitBillingDiff.of(
      invoices: <BilledInvoice>[
        _inv('i1', const <BilledLine>[BilledLine('consult', 1)]),
      ],
      ticked: const <BilledLine>[BilledLine('xray', 1)],
    );
    expect(d, isA<BillReplace>());
    expect((d as BillReplace).voidInvoiceIds, <String>['i1']);
  });

  test('adding to a paid invoice bills the extra only; removing a paid service needs a refund', () {
    final List<BilledInvoice> paid = <BilledInvoice>[
      _inv('i1', const <BilledLine>[BilledLine('consult', 1)], paid: 30000),
    ];
    final BillingDiff extra = VisitBillingDiff.of(
      invoices: paid,
      ticked: const <BilledLine>[BilledLine('consult', 1), BilledLine('xray', 1)],
    );
    expect(extra, const BillExtra(<BilledLine>[BilledLine('xray', 1)]));
    final BillingDiff refund = VisitBillingDiff.of(
      invoices: paid,
      ticked: const <BilledLine>[BilledLine('xray', 1)],
    );
    expect(refund, const BillNeedsRefund(<String>['consult']));
  });
}
