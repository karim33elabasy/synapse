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

/// What booked a row the server wrote for a long treatment (specs/032 §E); [none] for every row a
/// PC writes (the per-payment, per-invoice and lab rows).
enum EarningAccrual {
  none(''),

  /// The server's correction of a case line to its target (on_collection / on_invoice).
  caseShare('case'),

  /// A treatment-plan step done under on_step (a percent or amount of the step's price).
  step('step'),

  /// A fixed fee on a step (an outside doctor, or a fee per step).
  stepFee('step_fee'),

  /// A fixed fee per case, earned when the plan is done.
  caseFee('case_fee');

  const EarningAccrual(this.wire);
  final String wire;

  static EarningAccrual of(String? v) => wireOf(values, (EarningAccrual x) => x.wire, v, none);

  /// Earned for a step done (per-step dues).
  bool get isStep => this == step;

  /// A fixed fee (per step or per case).
  bool get isFixedFee => this == stepFee || this == caseFee;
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
    this.accrual = EarningAccrual.none,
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

  /// Set on the rows the server books for long treatments.
  final EarningAccrual accrual;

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
    accrual,
  ];
}
