import 'package:equatable/equatable.dart';

/// An invoice's state, worked out from its payments and its void row; never stored.
enum InvoiceStatus { open, partlyPaid, paid, overpaid, voided }

abstract class InvoiceStates {
  /// [paidNetMinor]: payments and credit used on the invoice, minus refunds.
  static InvoiceStatus of({
    required int totalMinor,
    required int paidNetMinor,
    required bool voided,
  }) {
    if (voided) {
      return InvoiceStatus.voided;
    }
    if (paidNetMinor == totalMinor) {
      return InvoiceStatus.paid;
    }
    if (paidNetMinor > totalMinor) {
      return InvoiceStatus.overpaid;
    }
    return paidNetMinor > 0 ? InvoiceStatus.partlyPaid : InvoiceStatus.open;
  }
}

class OpenInvoice extends Equatable {
  const OpenInvoice({
    required this.id,
    required this.number,
    required this.issuedAt,
    required this.owedMinor,
  });

  final String id;
  final String number;
  final DateTime issuedAt;
  final int owedMinor;

  @override
  List<Object?> get props => <Object?>[id, number, issuedAt, owedMinor];
}

class SplitResult extends Equatable {
  const SplitResult({required this.parts, required this.extraToCreditMinor});

  /// `(invoice id, amount)` in the order the payment rows are written.
  final List<(String, int)> parts;
  final int extraToCreditMinor;

  @override
  List<Object?> get props => <Object?>[parts, extraToCreditMinor];
}

abstract class PaymentSplit {
  /// Settles the oldest unpaid invoices first; what is left over becomes credit (FR-016, FR-017).
  static SplitResult oldestFirst(List<OpenInvoice> open, int amountMinor) {
    final List<OpenInvoice> sorted = List<OpenInvoice>.of(open)
      ..sort((OpenInvoice a, OpenInvoice b) {
        final int byTime = a.issuedAt.compareTo(b.issuedAt);
        return byTime != 0 ? byTime : a.number.compareTo(b.number);
      });
    int left = amountMinor;
    final List<(String, int)> parts = <(String, int)>[];
    for (final OpenInvoice inv in sorted) {
      if (left <= 0) {
        break;
      }
      if (inv.owedMinor <= 0) {
        continue;
      }
      final int pay = left < inv.owedMinor ? left : inv.owedMinor;
      parts.add((inv.id, pay));
      left -= pay;
    }
    return SplitResult(parts: parts, extraToCreditMinor: left);
  }
}

abstract class RefundRules {
  /// What can still be refunded of a payment: the payment minus earlier refunds of it.
  static int maxRefund({required int paymentMinor, required int earlierRefundsMinor}) {
    final int left = paymentMinor - earlierRefundsMinor;
    return left < 0 ? 0 : left;
  }
}

/// A service on an invoice, as the visit diff needs it.
class BilledLine extends Equatable {
  const BilledLine(this.itemId, this.qty);

  final String itemId;
  final int qty;

  @override
  List<Object?> get props => <Object?>[itemId, qty];
}

class BilledInvoice extends Equatable {
  const BilledInvoice({
    required this.id,
    required this.lines,
    required this.paidNetMinor,
    required this.voided,
  });

  final String id;
  final List<BilledLine> lines;
  final int paidNetMinor;
  final bool voided;

  bool get isUnpaid => paidNetMinor == 0;

  @override
  List<Object?> get props => <Object?>[id, lines, paidNetMinor, voided];
}

/// What recording a visit does to the invoices already made for its appointment (research R11).
sealed class BillingDiff extends Equatable {
  const BillingDiff();

  @override
  List<Object?> get props => <Object?>[];
}

/// Nothing is billed yet: one new invoice with every ticked service.
class BillNew extends BillingDiff {
  const BillNew(this.lines);

  final List<BilledLine> lines;

  @override
  List<Object?> get props => <Object?>[lines];
}

/// The services match what was billed: only link the visit.
class BillNothing extends BillingDiff {
  const BillNothing();
}

/// Every active invoice is unpaid: void them (reason `services_changed`) and issue one new invoice.
class BillReplace extends BillingDiff {
  const BillReplace({required this.voidInvoiceIds, required this.lines});

  final List<String> voidInvoiceIds;
  final List<BilledLine> lines;

  @override
  List<Object?> get props => <Object?>[voidInvoiceIds, lines];
}

/// Something is paid: only the added services go on an extra invoice.
class BillExtra extends BillingDiff {
  const BillExtra(this.lines);

  final List<BilledLine> lines;

  @override
  List<Object?> get props => <Object?>[lines];
}

/// A paid service was removed: a refund is needed first.
class BillNeedsRefund extends BillingDiff {
  const BillNeedsRefund(this.itemIds);

  final List<String> itemIds;

  @override
  List<Object?> get props => <Object?>[itemIds];
}

abstract class VisitBillingDiff {
  /// [keepBilled]: what is already billed stays as it is, even unpaid (an invoice made at arrival is
  /// never voided and re-issued at checkout); only the added services go on an extra invoice.
  static BillingDiff of({
    required List<BilledInvoice> invoices,
    required List<BilledLine> ticked,
    bool keepBilled = false,
  }) {
    final List<BilledInvoice> active = invoices.where((BilledInvoice i) => !i.voided).toList();
    if (active.isEmpty) {
      return BillNew(ticked);
    }
    final Map<String, int> billed = _sum(active.expand((BilledInvoice i) => i.lines));
    final Map<String, int> want = _sum(ticked);
    final List<BilledLine> added = <BilledLine>[];
    final List<String> removed = <String>[];
    for (final MapEntry<String, int> e in want.entries) {
      final int has = billed[e.key] ?? 0;
      if (e.value > has) {
        added.add(BilledLine(e.key, e.value - has));
      }
    }
    for (final MapEntry<String, int> e in billed.entries) {
      if ((want[e.key] ?? 0) < e.value) {
        removed.add(e.key);
      }
    }
    if (added.isEmpty && removed.isEmpty) {
      return const BillNothing();
    }
    final bool allUnpaid = active.every((BilledInvoice i) => i.isUnpaid);
    if (allUnpaid && !keepBilled) {
      return BillReplace(
        voidInvoiceIds: <String>[for (final BilledInvoice i in active) i.id],
        lines: ticked,
      );
    }
    if (removed.isNotEmpty) {
      return BillNeedsRefund(removed);
    }
    return BillExtra(added);
  }

  static Map<String, int> _sum(Iterable<BilledLine> lines) {
    final Map<String, int> out = <String, int>{};
    for (final BilledLine l in lines) {
      out[l.itemId] = (out[l.itemId] ?? 0) + l.qty;
    }
    return out;
  }
}
