import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';

/// Reads a wire value back to its enum, falling back to [fallback] for an unknown one.
T wireOf<T extends Enum>(List<T> values, String Function(T) wire, String? v, T fallback) {
  for (final T x in values) {
    if (wire(x) == v) {
      return x;
    }
  }
  return fallback;
}

/// The seven ready arrangements (research.md R3), plus "custom" for anything set by hand.
enum PayPreset {
  perShift('per_shift'),
  percent('percent'),
  percentAfterLab('percent_after_lab'),
  perVisit('per_visit'),
  salaryPercent('salary_percent'),

  /// A month salary plus a percent of what is above a month target (review C item 20). Stored as
  /// `salary_percent` with `target_minor > 0`, so no server CHECK changes.
  salaryTarget('salary_target'),
  guaranteePercent('guarantee_percent'),
  none('none'),
  custom('custom');

  const PayPreset(this.wire);
  final String wire;

  static PayPreset of(String? v) => wireOf(values, (PayPreset x) => x.wire, v, custom);

  /// The value written to `doctor_pay_plans.preset`.
  String get stored => this == salaryTarget ? salaryPercent.wire : wire;
}

/// When a doctor is paid (review C item 20): reception is only offered a payout on that rhythm.
enum PayEvery {
  day('day'),
  week('week'),
  month('month'),
  onRequest('on_request');

  const PayEvery(this.wire);
  final String wire;

  static PayEvery of(String? v) => wireOf(values, (PayEvery x) => x.wire, v, onRequest);
}

/// When a share is earned: when the patient pays (default) or when the invoice is issued.
enum PayBasis {
  collection('collection'),
  production('production');

  const PayBasis(this.wire);
  final String wire;

  static PayBasis of(String? v) => wireOf(values, (PayBasis x) => x.wire, v, collection);
}

/// The unit of a fixed part or a guarantee.
enum PeriodKind {
  none('none'),
  shift('shift'),
  day('day'),
  month('month');

  const PeriodKind(this.wire);
  final String wire;

  static PeriodKind of(String? v) => wireOf(values, (PeriodKind x) => x.wire, v, none);
}

/// A share: nothing, a percent in basis points (40% = 4000) or an amount in minor units per line.
enum ShareKind {
  none('none'),
  percent('percent'),
  amount('amount');

  const ShareKind(this.wire);
  final String wire;

  static ShareKind of(String? v) => wireOf(values, (ShareKind x) => x.wire, v, none);
}

/// Who carries a discount: shared (share on the price after it), the clinic (share on the price
/// before it) or the doctor (the whole discount comes off the share).
enum DiscountRule {
  shared('shared'),
  clinic('clinic'),
  doctor('doctor');

  const DiscountRule(this.wire);
  final String wire;

  static DiscountRule of(String? v) => wireOf(values, (DiscountRule x) => x.wire, v, shared);
}

/// The reach of a share override.
enum RuleScope {
  service('service'),
  category('category'),
  branch('branch');

  const RuleScope(this.wire);
  final String wire;

  static RuleScope of(String? v) => wireOf(values, (RuleScope x) => x.wire, v, branch);
}

/// One dated version of a doctor's pay arrangement (`doctor_pay_plans`). Shares are always worked
/// out by the version in force on the service date.
class PayPlan extends Equatable {
  const PayPlan({
    required this.id,
    required this.doctorId,
    required this.validFrom,
    this.preset = PayPreset.custom,
    this.basis = PayBasis.collection,
    this.fixedKind = PeriodKind.none,
    this.fixedMinor = 0,
    this.shareKind = ShareKind.none,
    this.shareValue = 0,
    this.discountRule = DiscountRule.shared,
    this.deductExternal = false,
    this.cardFeeBp = 0,
    this.guaranteeKind = PeriodKind.none,
    this.guaranteeMinor = 0,
    this.withholdingBp = 0,
    this.assistKind = ShareKind.none,
    this.assistValue = 0,
    this.showStatement = false,
    this.note,
    this.payEvery = PayEvery.onRequest,
    this.payDay,
    this.targetMinor = 0,
    this.longMode,
  });

  final String id;
  final String doctorId;

  /// `yyyy-MM-dd`.
  final String validFrom;
  final PayPreset preset;
  final PayBasis basis;
  final PeriodKind fixedKind;
  final int fixedMinor;
  final ShareKind shareKind;

  /// Basis points for a percent, minor units for an amount.
  final int shareValue;
  final DiscountRule discountRule;
  final bool deductExternal;

  /// 0–1000; taken off card-method payments before the percent.
  final int cardFeeBp;
  final PeriodKind guaranteeKind;
  final int guaranteeMinor;

  /// 0–5000; taken off each payout.
  final int withholdingBp;

  /// The share when this doctor is a line's assistant.
  final ShareKind assistKind;
  final int assistValue;
  final bool showStatement;
  final String? note;

  /// When reception pays this doctor.
  final PayEvery payEvery;

  /// The day of the month a monthly doctor is paid (1–28); null = the month's last day.
  final int? payDay;

  /// The month target: the percent is earned only on what is above it ([PayPreset.salaryTarget]).
  final int targetMinor;

  /// How this doctor earns on long treatments (instalment agreements, plans); null = the clinic's
  /// default (specs/032 §E). Ordinary invoices keep [basis].
  final EarningMode? longMode;

  bool get hasTarget => targetMinor > 0;

  /// Why the plan cannot be saved (a field name), or null.
  String? problem() {
    if (shareKind == ShareKind.percent && (shareValue < 0 || shareValue > 10000)) {
      return 'share_value';
    }
    if (shareValue < 0 || fixedMinor < 0 || guaranteeMinor < 0 || assistValue < 0) {
      return 'amount';
    }
    if (fixedKind != PeriodKind.none && fixedMinor <= 0) {
      return 'fixed_minor';
    }
    if (guaranteeKind != PeriodKind.none && guaranteeMinor <= 0) {
      return 'guarantee_minor';
    }
    if (cardFeeBp < 0 || cardFeeBp > 1000) {
      return 'card_fee_bp';
    }
    if (withholdingBp < 0 || withholdingBp > 5000) {
      return 'withholding_bp';
    }
    if (assistKind == ShareKind.percent && assistValue > 10000) {
      return 'assist_value';
    }
    if (targetMinor < 0 || (payDay != null && (payDay! < 1 || payDay! > 28))) {
      return 'target_minor';
    }
    if ((note ?? '').length > 300) {
      return 'note';
    }
    return null;
  }

  PayPlan copyWith({
    String? id,
    String? validFrom,
    PayPreset? preset,
    PayBasis? basis,
    PeriodKind? fixedKind,
    int? fixedMinor,
    ShareKind? shareKind,
    int? shareValue,
    DiscountRule? discountRule,
    bool? deductExternal,
    int? cardFeeBp,
    PeriodKind? guaranteeKind,
    int? guaranteeMinor,
    int? withholdingBp,
    ShareKind? assistKind,
    int? assistValue,
    bool? showStatement,
    String? note,
    PayEvery? payEvery,
    int? Function()? payDay,
    int? targetMinor,
    EarningMode? Function()? longMode,
  }) => PayPlan(
    id: id ?? this.id,
    doctorId: doctorId,
    validFrom: validFrom ?? this.validFrom,
    preset: preset ?? this.preset,
    basis: basis ?? this.basis,
    fixedKind: fixedKind ?? this.fixedKind,
    fixedMinor: fixedMinor ?? this.fixedMinor,
    shareKind: shareKind ?? this.shareKind,
    shareValue: shareValue ?? this.shareValue,
    discountRule: discountRule ?? this.discountRule,
    deductExternal: deductExternal ?? this.deductExternal,
    cardFeeBp: cardFeeBp ?? this.cardFeeBp,
    guaranteeKind: guaranteeKind ?? this.guaranteeKind,
    guaranteeMinor: guaranteeMinor ?? this.guaranteeMinor,
    withholdingBp: withholdingBp ?? this.withholdingBp,
    assistKind: assistKind ?? this.assistKind,
    assistValue: assistValue ?? this.assistValue,
    showStatement: showStatement ?? this.showStatement,
    note: note ?? this.note,
    payEvery: payEvery ?? this.payEvery,
    payDay: payDay == null ? this.payDay : payDay(),
    targetMinor: targetMinor ?? this.targetMinor,
    longMode: longMode == null ? this.longMode : longMode(),
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    doctorId,
    validFrom,
    preset,
    basis,
    fixedKind,
    fixedMinor,
    shareKind,
    shareValue,
    discountRule,
    deductExternal,
    cardFeeBp,
    guaranteeKind,
    guaranteeMinor,
    withholdingBp,
    assistKind,
    assistValue,
    showStatement,
    note,
    payEvery,
    payDay,
    targetMinor,
    longMode,
  ];
}

/// A share override within one plan version (`doctor_pay_rules`). The most specific wins:
/// service, then category, then branch, then the plan's own share.
class PayRule extends Equatable {
  const PayRule({
    required this.id,
    required this.planId,
    required this.scope,
    required this.targetId,
    required this.shareKind,
    required this.shareValue,
    this.earningMode,
  });

  final String id;
  final String planId;
  final RuleScope scope;

  /// A catalog item, a department (category) or a branch, by [scope].
  final String targetId;
  final ShareKind shareKind;
  final int shareValue;

  /// When this service / category earns on long treatments (specs/032 §E); null = the doctor's.
  final EarningMode? earningMode;

  PayRule copyWith({
    RuleScope? scope,
    String? targetId,
    ShareKind? shareKind,
    int? shareValue,
    EarningMode? Function()? earningMode,
  }) => PayRule(
    id: id,
    planId: planId,
    scope: scope ?? this.scope,
    targetId: targetId ?? this.targetId,
    shareKind: shareKind ?? this.shareKind,
    shareValue: shareValue ?? this.shareValue,
    earningMode: earningMode == null ? this.earningMode : earningMode(),
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    planId,
    scope,
    targetId,
    shareKind,
    shareValue,
    earningMode,
  ];
}
