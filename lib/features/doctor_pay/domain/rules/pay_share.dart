import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';

/// The share steps of `DoctorPayCalculator` (data-model.md "The calculation, per line paid"):
/// which plan and rate apply, how a payment is spread over lines, and one line's share.
abstract final class PayShare {
  static final BigInt _e4 = BigInt.from(10000);
  static final BigInt _e8 = BigInt.from(100000000);

  /// The version of [doctorId]'s plan in force on [day] (the latest `valid_from` on or before it).
  static PayPlan? planInForce(Iterable<PayPlan> plans, String doctorId, String day) {
    PayPlan? best;
    for (final PayPlan p in plans) {
      if (p.doctorId == doctorId &&
          p.validFrom.compareTo(day) <= 0 &&
          (best == null || p.validFrom.compareTo(best.validFrom) > 0)) {
        best = p;
      }
    }
    return best;
  }

  /// The doctor's rate for [line] under [plan]: service, then category, then branch rule, then the
  /// plan's share. Null when nothing is earned per line.
  static PayRate? rateFor(PayPlan plan, Iterable<PayRule> rules, PayLine line, String branchId) {
    PayRule? pick(RuleScope scope, String? target) {
      if (target == null) {
        return null;
      }
      for (final PayRule r in rules) {
        if (r.planId == plan.id && r.scope == scope && r.targetId == target) {
          return r;
        }
      }
      return null;
    }

    final List<(PayRule?, RuleSource)> order = <(PayRule?, RuleSource)>[
      (pick(RuleScope.service, line.itemId), RuleSource.service),
      (pick(RuleScope.category, line.categoryId), RuleSource.category),
      (pick(RuleScope.branch, branchId), RuleSource.branch),
    ];
    for (final (PayRule? r, RuleSource source) in order) {
      if (r != null) {
        return r.shareKind == ShareKind.none ? null : PayRate(r.shareKind, r.shareValue, source);
      }
    }
    return plan.shareKind == ShareKind.none
        ? null
        : PayRate(plan.shareKind, plan.shareValue, RuleSource.plan);
  }

  /// The parts of [payment] on each line of [invoice], replaying [earlier] (in order) to know what
  /// each line still owes. Signed: a refund's parts are negative.
  static Map<String, int> partsOf(
    PayInvoice invoice,
    PayPayment payment, [
    List<PayPayment> earlier = const <PayPayment>[],
  ]) {
    final List<String> ids = <String>[for (final PayLine l in invoice.lines) l.id];
    final Map<String, int> owed = <String, int>{
      for (final PayLine l in invoice.lines) l.id: l.totalMinor,
    };
    final Map<String, Map<String, int>> byPayment = <String, Map<String, int>>{};
    Map<String, int> parts = <String, int>{};
    for (final PayPayment p in <PayPayment>[...earlier, payment]) {
      List<int> weights;
      int amount;
      if (p.kind == PayEventKind.refund) {
        final Map<String, int>? orig = byPayment[p.reversesId];
        weights = <int>[
          for (final String id in ids) orig?[id] ?? ((_lineTotal(invoice, id)) - owed[id]!),
        ];
        final int paid = weights.fold<int>(0, (int a, int b) => a + (b > 0 ? b : 0));
        amount = -(p.amountMinor < paid ? p.amountMinor : paid);
      } else {
        weights = <int>[for (final String id in ids) owed[id]!];
        final int due = weights.fold<int>(0, (int a, int b) => a + (b > 0 ? b : 0));
        amount = p.amountMinor < due ? p.amountMinor : due;
      }
      final List<int> split = PayMath.spread(amount, weights);
      parts = <String, int>{for (int i = 0; i < ids.length; i++) ids[i]: split[i]};
      for (final String id in ids) {
        owed[id] = owed[id]! - parts[id]!;
      }
      final Map<String, int>? orig = p.kind == PayEventKind.refund ? byPayment[p.reversesId] : null;
      if (orig != null) {
        for (final String id in ids) {
          orig[id] = orig[id]! + parts[id]!;
        }
      }
      byPayment[p.id] = Map<String, int>.of(parts);
    }
    return parts;
  }

  static int _lineTotal(PayInvoice inv, String id) =>
      inv.lines.firstWhere((PayLine l) => l.id == id).totalMinor;

  /// The share of one signed [part] of [line] at [rate] (steps 2–5). Worked out on the size and
  /// given back with the part's sign; never below zero on the size.
  static PreviewLine lineShare({
    required PayPlan plan,
    required PayRate rate,
    required PayLine line,
    required int part,
    required bool isCard,
  }) {
    final int t = line.totalMinor;
    if (part == 0 || t <= 0) {
      return PreviewLine(shareMinor: 0, rate: rate);
    }
    final int sign = part < 0 ? -1 : 1;
    final BigInt a = BigInt.from(part.abs());
    final BigInt bt = BigInt.from(t);
    if (rate.kind == ShareKind.amount) {
      final int share = PayMath.roundHalfUp(
        BigInt.from(rate.value) * BigInt.from(line.qty) * a,
        bt,
      );
      return PreviewLine(shareMinor: sign * share, rate: rate);
    }
    final BigInt gross = BigInt.from(line.grossMinor < t ? t : line.grossMinor);
    final BigInt discount = gross - bt;
    final BigInt cost = plan.deductExternal
        ? BigInt.from(line.externalCostMinor) * a
        : BigInt.zero; // / t
    final BigInt fee = isCard ? a * BigInt.from(plan.cardFeeBp) : BigInt.zero; // / 10000
    final BigInt base = plan.discountRule == DiscountRule.shared ? a * bt : a * gross; // / t
    BigInt x = base * _e4 - cost * _e4 - fee * bt; // / (t × 10000)
    if (x.isNegative) {
      x = BigInt.zero;
    }
    BigInt n = x * BigInt.from(rate.value); // / (t × 10^8)
    if (plan.discountRule == DiscountRule.doctor) {
      n -= discount * a * _e8;
    }
    int share = PayMath.roundHalfUp(n, bt * _e8);
    if (share < 0) {
      share = 0;
    }
    return PreviewLine(
      shareMinor: sign * share,
      rate: rate,
      costMinor: plan.deductExternal ? PayMath.roundHalfUp(cost, bt) : 0,
      feeMinor: isCard ? PayMath.roundHalfUp(fee, _e4) : 0,
      discountMinor: plan.discountRule == DiscountRule.shared
          ? 0
          : PayMath.roundHalfUp(discount * a, bt),
    );
  }
}
