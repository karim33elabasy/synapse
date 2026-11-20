import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';

enum DoctorMoneyKind {
  payout('payout'),
  advance('advance'),
  adjustment('adjustment');

  const DoctorMoneyKind(this.wire);
  final String wire;

  static DoctorMoneyKind of(String? v) => wireOf(values, (DoctorMoneyKind x) => x.wire, v, payout);
}

/// One `doctor_money` row: a payout, an advance or an adjustment. Insert-only: a mistake is a
/// second row with the negative amount, a reason and [reversesId].
class DoctorMoney extends Equatable {
  const DoctorMoney({
    required this.id,
    required this.doctorId,
    required this.branchId,
    required this.kind,
    required this.amountMinor,
    required this.paidAt,
    this.withholdingMinor = 0,
    this.currency = '',
    this.accountId,
    this.cashDayId,
    this.instalments = 1,
    this.reason,
    this.periodTo,
    this.reversesId,
    this.approvalId,
    this.createdAt,
  });

  final String id;
  final String doctorId;
  final String branchId;
  final DoctorMoneyKind kind;

  /// Payout and advance > 0; an adjustment ≠ 0 (+ owed to the doctor). A reversal is the negative
  /// of its original.
  final int amountMinor;

  /// Payout only: the part kept back (paid to the tax office), 0..amount.
  final int withholdingMinor;
  final String currency;
  final String? accountId;
  final String? cashDayId;

  /// Advance only: months to take it back over (1–24).
  final int instalments;
  final String? reason;

  /// Payout: the date up to which it settles (`yyyy-MM-dd`).
  final String? periodTo;
  final String? reversesId;
  final String? approvalId;

  /// The clinic day (`yyyy-MM-dd`).
  final String paidAt;
  final DateTime? createdAt;

  bool get isReversal => reversesId != null;

  /// The cash that left the account: the amount less what was withheld.
  int get netPaidMinor => amountMinor - withholdingMinor;

  @override
  List<Object?> get props => <Object?>[
    id,
    doctorId,
    branchId,
    kind,
    amountMinor,
    withholdingMinor,
    currency,
    accountId,
    cashDayId,
    instalments,
    reason,
    periodTo,
    reversesId,
    approvalId,
    paidAt,
    createdAt,
  ];
}

enum ShiftHow {
  firstPatient('first_patient'),
  manual('manual');

  const ShiftHow(this.wire);
  final String wire;

  static ShiftHow of(String? v) => wireOf(values, (ShiftHow x) => x.wire, v, manual);
}

/// A shift attended (`doctor_shifts_worked`): marked by the first patient in or "Doctor arrived".
/// The id is uuid v5 of `org|shift_worked|doctor|date|period`, so two PCs write one row.
class ShiftWorked extends Equatable {
  const ShiftWorked({
    required this.id,
    required this.doctorId,
    required this.branchId,
    required this.date,
    required this.how,
    this.periodId,
    this.undone = false,
  });

  final String id;
  final String doctorId;
  final String branchId;

  /// `yyyy-MM-dd`.
  final String date;

  /// Null for a manual mark outside a schedule period.
  final String? periodId;
  final ShiftHow how;

  /// Undone the same day (`deleted_at` set): it counts for nothing.
  final bool undone;

  ShiftWorked copyWith({bool? undone}) => ShiftWorked(
    id: id,
    doctorId: doctorId,
    branchId: branchId,
    date: date,
    how: how,
    periodId: periodId,
    undone: undone ?? this.undone,
  );

  @override
  List<Object?> get props => <Object?>[id, doctorId, branchId, date, periodId, how, undone];
}
