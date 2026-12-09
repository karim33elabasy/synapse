/// WHEN a doctor earns on a long treatment (an instalment agreement, a treatment plan): specs/032 §E.
/// The server books the case's earnings (migration `20270520040000_acct_earning_modes`); this is the
/// same resolution for the screens that show and explain it.
enum EarningMode {
  /// The share accrues as the patient pays, proportionally (the default for agreements).
  onCollection('on_collection'),

  /// The whole share when invoiced / agreed: the clinic finances the instalments.
  onInvoice('on_invoice'),

  /// A percent or amount of a treatment-plan step's price when the step is done.
  onStep('on_step'),

  /// A fixed fee per step or per case (an outside / visiting doctor), no percentage.
  fixedFee('fixed_fee');

  const EarningMode(this.wire);
  final String wire;

  /// Null for null, empty or an unknown value (= "not set here").
  static EarningMode? of(String? v) {
    for (final EarningMode m in values) {
      if (m.wire == v) {
        return m;
      }
    }
    return null;
  }
}

/// Where the mode in force was set, most specific first.
enum EarningModeLevel { stepFee, agreement, plan, rule, doctor, clinic, builtIn }

/// The mode in force and the level that set it.
class EffectiveEarningMode {
  const EffectiveEarningMode(this.mode, this.level);

  final EarningMode mode;
  final EarningModeLevel level;

  @override
  bool operator ==(Object other) =>
      other is EffectiveEarningMode && other.mode == mode && other.level == level;

  @override
  int get hashCode => Object.hash(mode, level);

  @override
  String toString() => '${mode.wire}@${level.name}';
}

abstract final class EarningModes {
  /// The default when nothing is set anywhere (owner decision, specs/032 §E).
  static const EarningMode builtIn = EarningMode.onCollection;

  /// Most specific wins: a fixed fee on one of the doctor's steps of the case, then the agreement,
  /// the treatment plan, the service / category rule, the doctor, the clinic, the built-in default.
  static EffectiveEarningMode resolve({
    bool hasStepFee = false,
    EarningMode? agreement,
    EarningMode? plan,
    EarningMode? rule,
    EarningMode? doctor,
    EarningMode? clinic,
  }) {
    if (hasStepFee) {
      return const EffectiveEarningMode(EarningMode.fixedFee, EarningModeLevel.stepFee);
    }
    final List<(EarningMode?, EarningModeLevel)> order = <(EarningMode?, EarningModeLevel)>[
      (agreement, EarningModeLevel.agreement),
      (plan, EarningModeLevel.plan),
      (rule, EarningModeLevel.rule),
      (doctor, EarningModeLevel.doctor),
      (clinic, EarningModeLevel.clinic),
    ];
    for (final (EarningMode? m, EarningModeLevel l) in order) {
      if (m != null) {
        return EffectiveEarningMode(m, l);
      }
    }
    return const EffectiveEarningMode(builtIn, EarningModeLevel.builtIn);
  }

  /// What the doctor earns under [mode] when the patient has paid [paidMinor] of a case of
  /// [totalMinor] whose full share is [shareMinor] (on_collection: proportional, rounded half up;
  /// on_invoice: all of it; on_step / fixed_fee: nothing on the invoice). A preview for the screens;
  /// the server's rows are the record.
  static int earnedOnCase({
    required EarningMode mode,
    required int shareMinor,
    required int totalMinor,
    required int paidMinor,
  }) {
    if (totalMinor <= 0 || shareMinor <= 0) {
      return 0;
    }
    return switch (mode) {
      EarningMode.onInvoice => shareMinor,
      EarningMode.onCollection => _ratio(shareMinor * paidMinor.clamp(0, totalMinor), totalMinor),
      EarningMode.onStep || EarningMode.fixedFee => 0,
    };
  }

  static int _ratio(int num, int den) => (num * 2 + den) ~/ (den * 2);
}
