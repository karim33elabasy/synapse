import 'package:equatable/equatable.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';

/// What a statement line is.
enum VendorEntryKind { bill, billReversal, payment, paymentReversal, purchase, purchaseReversal }

/// One dated line of a vendor's statement.
class VendorEntry extends Equatable {
  const VendorEntry({
    required this.kind,
    required this.id,
    required this.day,
    required this.at,
    required this.billedMinor,
    required this.paidMinor,
    required this.balanceMinor,
    this.reference,
    this.note,
    this.accountName = '',
    this.bill,
    this.settled = false,
    this.hasPhoto = false,
  });

  final VendorEntryKind kind;
  final String id;

  /// `yyyy-MM-dd`.
  final String day;
  final DateTime at;

  /// What this line added to "billed" (negative for a reversal).
  final int billedMinor;

  /// What this line added to "paid".
  final int paidMinor;

  /// What the clinic owes after this line.
  final int balanceMinor;
  final String? reference;
  final String? note;
  final String accountName;

  /// The bill behind a [VendorEntryKind.bill] line.
  final VendorBill? bill;

  /// A bill fully covered by the payments so far (oldest bills first).
  final bool settled;
  final bool hasPhoto;

  bool get isSpot => kind == VendorEntryKind.purchase || kind == VendorEntryKind.purchaseReversal;

  @override
  List<Object?> get props => <Object?>[
    kind,
    id,
    day,
    at,
    billedMinor,
    paidMinor,
    balanceMinor,
    reference,
    note,
    accountName,
    bill,
    settled,
    hasPhoto,
  ];
}

/// A vendor's statement: every bill and payment by date with the running balance.
class VendorStatement extends Equatable {
  const VendorStatement({required this.entries, required this.totals});

  /// Builds the statement. Payments settle the oldest bills first; a purchase paid on the spot shows on
  /// both sides and never changes the balance. Pure: no clock, no database.
  factory VendorStatement.build(List<VendorBill> bills, List<VendorPayment> payments) {
    final List<_Raw> raw =
        <_Raw>[
          for (final VendorBill b in bills)
            _Raw(
              kind: b.isReversal ? VendorEntryKind.billReversal : VendorEntryKind.bill,
              id: b.id,
              day: b.billedOn,
              at: b.createdAt,
              billed: b.amountMinor,
              paid: 0,
              reference: b.reference,
              note: b.isReversal ? b.reason : b.note,
              bill: b,
              hasPhoto: b.photoPath != null,
            ),
          for (final VendorPayment p in payments)
            _Raw(
              kind: p.paysBalance
                  ? (p.isReversal ? VendorEntryKind.paymentReversal : VendorEntryKind.payment)
                  : (p.isReversal ? VendorEntryKind.purchaseReversal : VendorEntryKind.purchase),
              id: p.id,
              day: p.spentAt,
              at: p.createdAt,
              billed: p.paysBalance ? 0 : p.amountMinor,
              paid: p.amountMinor,
              reference: p.reference,
              note: p.note,
              accountName: p.accountName,
              hasPhoto: p.hasPhoto,
            ),
        ]..sort((_Raw a, _Raw b) {
          final int d = a.day.compareTo(b.day);
          return d != 0 ? d : a.at.compareTo(b.at);
        });

    int billed = 0;
    int paid = 0;
    int bought = 0;
    for (final _Raw r in raw) {
      if (r.spot) {
        bought += r.paid;
      } else {
        billed += r.billed;
        paid += r.paid;
      }
    }

    // Oldest bills are paid first: a bill is settled when the bills up to it fit in what was paid.
    final Set<String> reversed = <String>{
      for (final VendorBill b in bills)
        if (b.reversesBillId != null) b.reversesBillId!,
    };
    int covered = paid;
    final Set<String> settled = <String>{};
    String? oldestUnpaid;
    for (final _Raw r in raw) {
      if (r.kind != VendorEntryKind.bill || reversed.contains(r.id)) {
        continue;
      }
      if (covered >= r.billed) {
        covered -= r.billed;
        settled.add(r.id);
      } else {
        covered = 0;
        oldestUnpaid ??= r.day;
      }
    }

    int balance = 0;
    final List<VendorEntry> entries = <VendorEntry>[];
    for (final _Raw r in raw) {
      if (!r.spot) {
        balance += r.billed - r.paid;
      }
      entries.add(
        VendorEntry(
          kind: r.kind,
          id: r.id,
          day: r.day,
          at: r.at,
          billedMinor: r.billed,
          paidMinor: r.paid,
          balanceMinor: balance,
          reference: r.reference,
          note: r.note,
          accountName: r.accountName,
          bill: r.bill,
          settled: settled.contains(r.id) || reversed.contains(r.id),
          hasPhoto: r.hasPhoto,
        ),
      );
    }
    return VendorStatement(
      entries: entries,
      totals: VendorTotals(
        billedMinor: billed,
        paidMinor: paid,
        boughtMinor: bought,
        oldestUnpaidOn: oldestUnpaid,
        lastOn: raw.isEmpty ? null : raw.last.day,
      ),
    );
  }

  /// Oldest first.
  final List<VendorEntry> entries;
  final VendorTotals totals;

  @override
  List<Object?> get props => <Object?>[entries, totals];
}

class _Raw {
  const _Raw({
    required this.kind,
    required this.id,
    required this.day,
    required this.at,
    required this.billed,
    required this.paid,
    this.reference,
    this.note,
    this.accountName = '',
    this.bill,
    this.hasPhoto = false,
  });

  final VendorEntryKind kind;
  final String id;
  final String day;
  final DateTime at;
  final int billed;
  final int paid;
  final String? reference;
  final String? note;
  final String accountName;
  final VendorBill? bill;
  final bool hasPhoto;

  bool get spot => kind == VendorEntryKind.purchase || kind == VendorEntryKind.purchaseReversal;
}
