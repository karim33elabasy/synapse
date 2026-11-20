import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';

/// What made an earning row.
enum EarningSource {
  payment('payment'),
  refund('refund'),
  creditUse('credit_use'),
  invoice('invoice'),
  voidBill('void'),
  shift('shift'),
  costLink('cost_link'),
  backfill('backfill');

  const EarningSource(this.wire);
  final String wire;

  static EarningSource of(String? v) => wireOf(values, (EarningSource x) => x.wire, v, payment);

  /// A take-back of an earlier share.
  bool get isTakeBack => this == refund || this == voidBill;
}

/// Who earns on a line: the doctor who did the work, or the assistant.
enum EarnerRole {
  doctor('doctor'),
  assistant('assistant');

  const EarnerRole(this.wire);
  final String wire;

  static EarnerRole of(String? v) => wireOf(values, (EarnerRole x) => x.wire, v, doctor);
}

/// Which setting gave the rate.
enum RuleSource {
  service('service'),
  category('category'),
  branch('branch'),
  plan('plan'),
  shift('shift');

  const RuleSource(this.wire);
  final String wire;

  static RuleSource of(String? v) => wireOf(values, (RuleSource x) => x.wire, v, plan);
}

/// One `doctor_earnings` row: what a doctor earned on one line from one payment (or refund,
/// invoice, void, linked bill), with a snapshot of the rule used. Insert-only; the id is
/// deterministic so two PCs (or two uploads) make one row.
class Earning extends Equatable {
  const Earning({
    required this.id,
    required this.doctorId,
    required this.branchId,
    required this.earnedOn,
    required this.source,
    required this.sourceId,
    required this.role,
    required this.baseMinor,
    required this.ruleSource,
    required this.rateKind,
    required this.rateValue,
    required this.planId,
    required this.shareMinor,
    this.invoiceLineId,
    this.costMinor = 0,
    this.feeMinor = 0,
    this.discountMinor = 0,
  });

  final String id;
  final String doctorId;
  final String branchId;

  /// The clinic day (`yyyy-MM-dd`).
  final String earnedOn;
  final EarningSource source;

  /// The payment, refund, invoice, void, shift mark or expense.
  final String sourceId;
  final String? invoiceLineId;
  final EarnerRole role;

  /// The collected part of the line (signed; the invoiced part on the production basis).
  final int baseMinor;

  /// The deductions used (never negative): lab or external cost share, card fee, discount.
  final int costMinor;
  final int feeMinor;
  final int discountMinor;
  final RuleSource ruleSource;
  final ShareKind rateKind;

  /// Basis points for a percent, minor units for an amount.
  final int rateValue;

  /// The plan version used.
  final String planId;

  /// What was earned; negative for a take-back.
  final int shareMinor;

  @override
  List<Object?> get props => <Object?>[
    id,
    doctorId,
    branchId,
    earnedOn,
    source,
    sourceId,
    invoiceLineId,
    role,
    baseMinor,
    costMinor,
    feeMinor,
    discountMinor,
    ruleSource,
    rateKind,
    rateValue,
    planId,
    shareMinor,
  ];
}
