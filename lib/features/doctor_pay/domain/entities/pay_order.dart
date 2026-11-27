import 'package:equatable/equatable.dart';

/// A month-end pay order (review C item 20): the accountant or owner tells reception how much to pay a
/// monthly doctor for a period. The money itself is a `doctor_money` payout; the order only points at
/// it once paid ([moneyId]).
class PayOrder extends Equatable {
  const PayOrder({
    required this.id,
    required this.doctorId,
    required this.periodFrom,
    required this.periodTo,
    required this.amountMinor,
    this.branchId,
    this.status = 'open',
    this.moneyId,
    this.note,
  });

  final String id;
  final String doctorId;
  final String? branchId;

  /// `yyyy-MM-dd`.
  final String periodFrom;
  final String periodTo;
  final int amountMinor;

  /// `open`, `paid` or `cancelled`.
  final String status;
  final String? moneyId;
  final String? note;

  bool get isOpen => status == 'open';

  @override
  List<Object?> get props => <Object?>[
    id,
    doctorId,
    branchId,
    periodFrom,
    periodTo,
    amountMinor,
    status,
    moneyId,
    note,
  ];
}
