import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_share.dart';

/// The one place shares are worked out (research.md R1, R4, R5, R12, R13). Pure: the payment hook,
/// the preview and the backfill all call it, so the preview equals the statement.
///
/// Per line paid (data-model.md "The calculation"):
/// 1. a payment is spread over the invoice's lines by what each still owes (largest remainder);
///    a refund gives back the parts of the payment it reverses;
/// 2. the lab cost share `cost × part ÷ total` comes off when the plan deducts it;
/// 3. the card fee `part × fee` comes off a card payment;
/// 4. the discount: shared (base = the part), clinic (base grossed up to the price before the
///    discount), doctor (grossed up, then the discount part comes off the share);
/// 5. percent: `(base − cost − fee) × rate ÷ 10000`; amount: `amount × qty × part ÷ total`;
///    rounded half up once per line, on the size, so a take-back is the exact negative.
class DoctorPayCalculator {
  const DoctorPayCalculator({required this.orgId});

  final String orgId;

  /// uuid v5 of `org + 'earning|' + source + '|' + line + '|' + role`.
  String earningId(String sourceId, String? lineId, EarnerRole role) =>
      DeterministicId.global('${orgId}earning|$sourceId|${lineId ?? ''}|${role.wire}');

  /// The version of [doctorId]'s plan in force on [day] (the latest `valid_from` on or before it).
  static PayPlan? planInForce(Iterable<PayPlan> plans, String doctorId, String day) =>
      PayShare.planInForce(plans, doctorId, day);

  /// The doctor's rate for [line] under [plan]: service, then category, then branch, then plan.
  static PayRate? rateFor(PayPlan plan, Iterable<PayRule> rules, PayLine line, String branchId) =>
      PayShare.rateFor(plan, rules, line, branchId);

  /// The earning rows of one payment, credit use or refund on the collection basis (R4), one per
  /// line and earner whose plan in force on the invoice date is on that basis and earns per line.
  List<Earning> earningsFor({
    required PayPayment payment,
    required PayInvoice invoice,
    required List<PayPlan> plans,
    List<PayPayment> earlier = const <PayPayment>[],
    List<PayRule> rules = const <PayRule>[],
    bool backfill = false,
  }) {
    final Map<String, int> parts = PayShare.partsOf(invoice, payment, earlier);
    bool card = payment.isCard;
    if (payment.kind == PayEventKind.refund) {
      for (final PayPayment p in earlier) {
        if (p.id == payment.reversesId) {
          card = card || p.isCard;
        }
      }
    }
    final EarningSource source = switch (payment.kind) {
      PayEventKind.refund => EarningSource.refund,
      PayEventKind.creditUse => EarningSource.creditUse,
      PayEventKind.payment => backfill ? EarningSource.backfill : EarningSource.payment,
    };
    return _rows(
      invoice: invoice,
      plans: plans,
      rules: rules,
      basis: PayBasis.collection,
      partOf: (PayLine l) => parts[l.id] ?? 0,
      isCard: card,
      source: source,
      sourceId: payment.id,
      on: payment.paidOn,
    );
  }

  /// Production basis (R4): the whole of each line is earned on the invoice date, and taken back
  /// on the void's date when [voidId] is given.
  List<Earning> productionEarnings({
    required PayInvoice invoice,
    required List<PayPlan> plans,
    List<PayRule> rules = const <PayRule>[],
    String? voidId,
    String? voidedOn,
  }) {
    final bool isVoid = voidId != null;
    return _rows(
      invoice: invoice,
      plans: plans,
      rules: rules,
      basis: PayBasis.production,
      partOf: (PayLine l) => isVoid ? -l.totalMinor : l.totalMinor,
      isCard: false,
      source: isVoid ? EarningSource.voidBill : EarningSource.invoice,
      sourceId: voidId ?? invoice.id,
      on: isVoid ? (voidedOn ?? invoice.issuedOn) : invoice.issuedOn,
    );
  }

  List<Earning> _rows({
    required PayInvoice invoice,
    required List<PayPlan> plans,
    required List<PayRule> rules,
    required PayBasis basis,
    required int Function(PayLine) partOf,
    required bool isCard,
    required EarningSource source,
    required String sourceId,
    required String on,
  }) {
    final List<Earning> out = <Earning>[];
    for (final PayLine l in invoice.lines) {
      final int part = partOf(l);
      if (part == 0) {
        continue;
      }
      for (final EarnerRole role in EarnerRole.values) {
        final String? who = role == EarnerRole.doctor ? l.doctorId : l.assistantId;
        if (who == null) {
          continue;
        }
        final PayPlan? plan = PayShare.planInForce(plans, who, invoice.issuedOn);
        if (plan == null || plan.basis != basis) {
          continue;
        }
        final PayRate? rate = role == EarnerRole.doctor
            ? PayShare.rateFor(plan, rules, l, invoice.branchId)
            : (plan.assistKind == ShareKind.none
                  ? null
                  : PayRate(plan.assistKind, plan.assistValue, RuleSource.plan));
        if (rate == null) {
          continue;
        }
        final PreviewLine s = PayShare.lineShare(
          plan: plan,
          rate: rate,
          line: l,
          part: part,
          isCard: isCard,
        );
        out.add(
          Earning(
            id: earningId(sourceId, l.id, role),
            doctorId: who,
            branchId: invoice.branchId,
            earnedOn: on,
            source: source,
            sourceId: sourceId,
            invoiceLineId: l.id,
            role: role,
            baseMinor: part,
            costMinor: s.costMinor,
            feeMinor: s.feeMinor,
            discountMinor: s.discountMinor,
            ruleSource: rate.source,
            rateKind: rate.kind,
            rateValue: rate.value,
            planId: plan.id,
            shareMinor: s.shareMinor,
          ),
        );
      }
    }
    return out;
  }

  /// A lab bill linked to [line] after its share was worked out (R5): `−(bill − estimate) × rate`,
  /// dated on the bill's day. Uses the rate of the line's doctor earning when there is one, else
  /// the plan in force. Null when the doctor's share does not take the lab off, or nothing changes.
  Earning? costLinkAdjustment({
    required PayInvoice invoice,
    required PayLine line,
    required LabBill bill,
    required List<Earning> earnings,
    required List<PayPlan> plans,
    List<PayRule> rules = const <PayRule>[],
  }) {
    final String? doctor = line.doctorId;
    if (doctor == null) {
      return null;
    }
    Earning? before;
    for (final Earning x in earnings) {
      if (x.invoiceLineId == line.id &&
          x.role == EarnerRole.doctor &&
          x.source != EarningSource.costLink) {
        before = x;
      }
    }
    PayPlan? plan;
    PayRate? rate;
    if (before != null) {
      for (final PayPlan p in plans) {
        if (p.id == before.planId) {
          plan = p;
        }
      }
      rate = PayRate(before.rateKind, before.rateValue, before.ruleSource);
    }
    plan ??= PayShare.planInForce(plans, doctor, invoice.issuedOn);
    if (plan == null) {
      return null;
    }
    rate ??= PayShare.rateFor(plan, rules, line, invoice.branchId);
    if (rate == null || rate.kind != ShareKind.percent || !plan.deductExternal) {
      return null;
    }
    final int diff = bill.amountMinor - line.externalCostMinor;
    if (diff == 0) {
      return null;
    }
    return Earning(
      id: earningId(bill.id, line.id, EarnerRole.doctor),
      doctorId: doctor,
      branchId: invoice.branchId,
      earnedOn: bill.spentOn,
      source: EarningSource.costLink,
      sourceId: bill.id,
      invoiceLineId: line.id,
      role: EarnerRole.doctor,
      baseMinor: -diff,
      costMinor: bill.amountMinor,
      ruleSource: rate.source,
      rateKind: rate.kind,
      rateValue: rate.value,
      planId: plan.id,
      shareMinor: PayMath.ratio(-diff * rate.value, 10000),
    );
  }

  /// What [plan] earns on [day], every line paid in full in cash unless marked card (FR-007).
  PayPreview preview(PayPlan plan, List<PayRule> rules, SampleDay day) {
    final List<PreviewLine> lines = <PreviewLine>[];
    for (int i = 0; i < day.lines.length; i++) {
      final SampleLine s = day.lines[i];
      final PayLine l = PayLine(
        id: 'sample$i',
        doctorId: plan.doctorId,
        itemId: s.itemId,
        categoryId: s.categoryId,
        qty: s.qty,
        unitPriceMinor: s.unitPriceMinor,
        discountMinor: s.discountMinor,
        totalMinor: s.qty * s.unitPriceMinor - s.discountMinor,
        externalCostMinor: s.externalCostMinor,
      );
      final PayRate? rate = PayShare.rateFor(plan, rules, l, day.branchId);
      lines.add(
        rate == null
            ? const PreviewLine(shareMinor: 0)
            : PayShare.lineShare(
                plan: plan,
                rate: rate,
                line: l,
                part: l.totalMinor,
                isCard: s.isCard,
              ),
      );
    }
    final int shares = lines.fold<int>(0, (int a, PreviewLine l) => a + l.shareMinor);
    final int shifts = day.shifts < 0 ? 0 : day.shifts;
    final int fixed = switch (plan.fixedKind) {
      PeriodKind.shift => plan.fixedMinor * shifts,
      PeriodKind.day => shifts > 0 ? plan.fixedMinor : 0,
      _ => 0,
    };
    final int guarantee = switch (plan.guaranteeKind) {
      PeriodKind.shift => plan.guaranteeMinor * shifts,
      PeriodKind.day => shifts > 0 ? plan.guaranteeMinor : 0,
      _ => 0,
    };
    final int topUp = guarantee > shares + fixed ? guarantee - shares - fixed : 0;
    return PayPreview(
      lines: lines,
      sharesMinor: shares,
      fixedMinor: fixed,
      topUpMinor: topUp,
      monthlyMinor: plan.fixedKind == PeriodKind.month ? plan.fixedMinor : 0,
      target: plan.hasTarget,
    );
  }

  /// [day] over [workDays] working days: the salary, a month guarantee and a target's percent
  /// worked out the way the statement does at the month's end.
  PayMonthPreview month(PayPlan plan, SampleDay sample, PayPreview day, int workDays) {
    final int days = workDays < 0 ? 0 : workDays;
    int base = 0;
    for (int i = 0; i < sample.lines.length && i < day.lines.length; i++) {
      final SampleLine s = sample.lines[i];
      final PreviewLine l = day.lines[i];
      if (l.rate != null) {
        base += s.qty * s.unitPriceMinor - s.discountMinor - l.costMinor - l.feeMinor;
      }
    }
    base *= days;
    final int salary = plan.fixedKind == PeriodKind.month ? plan.fixedMinor : 0;
    int commission = 0;
    if (plan.hasTarget) {
      final int over =
          day.sharesMinor * days - PayMath.ratio(plan.targetMinor * plan.shareValue, 10000);
      commission = over > 0 ? over : 0;
    }
    final int earned = day.totalMinor * days + salary + commission;
    final int guarantee = plan.guaranteeKind == PeriodKind.month ? plan.guaranteeMinor : 0;
    return PayMonthPreview(
      days: days,
      dayMinor: day.totalMinor,
      salaryMinor: salary,
      baseMinor: base,
      targetMinor: plan.targetMinor,
      commissionMinor: commission,
      topUpMinor: guarantee > earned ? guarantee - earned : 0,
      guaranteeMinor: guarantee,
    );
  }

  /// What [doctorId] would earn if patients paid what they still owe on [owed] (the doctor's or
  /// assistant's share at the plan rate, in cash). Production-basis shares are already earned.
  static int stillToCome({
    required String doctorId,
    required List<OwedLine> owed,
    required List<PayPlan> plans,
    List<PayRule> rules = const <PayRule>[],
  }) {
    int sum = 0;
    for (final OwedLine o in owed) {
      final PayLine l = o.line;
      for (final EarnerRole role in EarnerRole.values) {
        final String? who = role == EarnerRole.doctor ? l.doctorId : l.assistantId;
        if (who != doctorId) {
          continue;
        }
        final PayPlan? plan = PayShare.planInForce(plans, who!, o.invoice.issuedOn);
        if (plan == null || plan.basis != PayBasis.collection) {
          continue;
        }
        final PayRate? rate = role == EarnerRole.doctor
            ? PayShare.rateFor(plan, rules, l, o.invoice.branchId)
            : (plan.assistKind == ShareKind.none
                  ? null
                  : PayRate(plan.assistKind, plan.assistValue, RuleSource.plan));
        if (rate != null) {
          sum += PayShare.lineShare(
            plan: plan,
            rate: rate,
            line: l,
            part: o.owedMinor,
            isCard: false,
          ).shareMinor;
        }
      }
    }
    return sum;
  }
}
