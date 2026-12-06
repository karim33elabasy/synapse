import 'dart:convert';

import 'package:equatable/equatable.dart';

/// A discount asked for: a fixed amount, or a percent in basis points (1% = 100, so 7.5% = 750).
/// Integers only: money is never a double (constitution III).
class DiscountSpec extends Equatable {
  const DiscountSpec.amount(int minor) : amountMinor = minor, percentBp = null;

  const DiscountSpec.percent(int bp) : percentBp = bp, amountMinor = null;

  final int? amountMinor;
  final int? percentBp;

  @override
  List<Object?> get props => <Object?>[amountMinor, percentBp];
}

/// One service line before discounts.
class LineInput extends Equatable {
  const LineInput({required this.qty, required this.unitMinor, this.discount});

  final int qty;
  final int unitMinor;
  final DiscountSpec? discount;

  int get baseMinor => qty * unitMinor;

  @override
  List<Object?> get props => <Object?>[qty, unitMinor, discount];
}

/// One line after discounts: its own discount, its share of the invoice discount, and its net total.
class LineResult extends Equatable {
  const LineResult({
    required this.discountMinor,
    required this.shareMinor,
    required this.totalMinor,
  });

  final int discountMinor;
  final int shareMinor;
  final int totalMinor;

  @override
  List<Object?> get props => <Object?>[discountMinor, shareMinor, totalMinor];
}

class InvoiceResult extends Equatable {
  const InvoiceResult({
    required this.lines,
    required this.subtotalMinor,
    required this.lineDiscountMinor,
    required this.invoiceDiscountMinor,
    required this.totalMinor,
  });

  final List<LineResult> lines;
  final int subtotalMinor;
  final int lineDiscountMinor;
  final int invoiceDiscountMinor;
  final int totalMinor;

  @override
  List<Object?> get props => <Object?>[
    lines,
    subtotalMinor,
    lineDiscountMinor,
    invoiceDiscountMinor,
    totalMinor,
  ];
}

/// Exact money maths for discounts (specs/005 research R5).
abstract class DiscountMath {
  /// The discount for [spec] on [base]. A percent is rounded so that the amount left rounds **down**
  /// to a multiple of [roundMinor] (in the patient's favour); an amount is never rounded. Never more
  /// than [base].
  static int discountOn(int base, DiscountSpec? spec, int roundMinor) {
    if (spec == null || base <= 0) {
      return 0;
    }
    final int? amount = spec.amountMinor;
    if (amount != null) {
      return amount.clamp(0, base);
    }
    final int bp = (spec.percentBp ?? 0).clamp(0, 10000);
    // Exact in integers: the discount in hundredths of a minor unit is base * bp / 100.
    final int leftTimes100 =
        base * 10000 - base * bp; // base * (10000 - bp), in 1/10000 of a minor unit
    final int step = roundMinor < 1 ? 1 : roundMinor;
    final int leftFloored = (leftTimes100 ~/ 10000 ~/ step) * step;
    return (base - leftFloored).clamp(0, base);
  }

  /// Splits [total] over [weights] so the parts add up exactly (largest remainder; ties go to the
  /// earlier line). All zeros when every weight is zero.
  static List<int> allocate(int total, List<int> weights) {
    final int sum = weights.fold<int>(0, (int a, int b) => a + b);
    if (sum <= 0 || total <= 0) {
      return List<int>.filled(weights.length, 0);
    }
    final List<int> parts = <int>[for (final int w in weights) total * w ~/ sum];
    final List<int> remainders = <int>[for (final int w in weights) total * w % sum];
    int left = total - parts.fold<int>(0, (int a, int b) => a + b);
    final List<int> order = List<int>.generate(weights.length, (int i) => i)
      ..sort((int a, int b) {
        final int byRemainder = remainders[b].compareTo(remainders[a]);
        return byRemainder != 0 ? byRemainder : a.compareTo(b);
      });
    for (final int i in order) {
      if (left == 0) {
        break;
      }
      if (weights[i] > 0) {
        parts[i] += 1;
        left -= 1;
      }
    }
    return parts;
  }

  /// Applies line discounts, then the invoice discount over the lines' remaining amounts.
  static InvoiceResult apply(
    List<LineInput> lines,
    DiscountSpec? invoiceDiscount, {
    required int roundMinor,
  }) {
    final List<int> lineDiscounts = <int>[
      for (final LineInput l in lines) discountOn(l.baseMinor, l.discount, roundMinor),
    ];
    final List<int> nets = <int>[
      for (int i = 0; i < lines.length; i++) lines[i].baseMinor - lineDiscounts[i],
    ];
    final int netSum = nets.fold<int>(0, (int a, int b) => a + b);
    final int invoiceDiscount0 = discountOn(netSum, invoiceDiscount, roundMinor);
    final List<int> shares = allocate(invoiceDiscount0, nets);
    final int subtotal = lines.fold<int>(0, (int a, LineInput l) => a + l.baseMinor);
    final int lineDiscountSum = lineDiscounts.fold<int>(0, (int a, int b) => a + b);
    return InvoiceResult(
      lines: <LineResult>[
        for (int i = 0; i < lines.length; i++)
          LineResult(
            discountMinor: lineDiscounts[i],
            shareMinor: shares[i],
            totalMinor: nets[i] - shares[i],
          ),
      ],
      subtotalMinor: subtotal,
      lineDiscountMinor: lineDiscountSum,
      invoiceDiscountMinor: invoiceDiscount0,
      totalMinor: subtotal - lineDiscountSum - invoiceDiscount0,
    );
  }

  /// A role's discount cap read from its `limits` JSON (readiness F-disc): the whole percent when
  /// `max_discount_pct` is a number from 0 to 100, else 0. A missing, empty or unreadable cap fails
  /// closed, as on the server (`record_money`); only the owner role has no cap, decided by the caller.
  static int capFromLimits(Object? limits) {
    try {
      final Object? m = limits is String ? jsonDecode(limits) : limits;
      final Object? v = m is Map ? m['max_discount_pct'] : null;
      if (v is num && v >= 0 && v <= 100) {
        return v.floor();
      }
    } on Object {
      return 0;
    }
    return 0;
  }

  /// Whether line plus invoice discounts stay within [maxPct] percent of the subtotal; null = no limit.
  /// Compared as integers: `discount * 100 <= maxPct * subtotal`.
  static bool withinLimit({
    required int subtotalMinor,
    required int totalDiscountMinor,
    required int? maxPct,
  }) {
    if (maxPct == null || subtotalMinor <= 0) {
      return true;
    }
    return totalDiscountMinor * 100 <= maxPct * subtotalMinor;
  }
}
