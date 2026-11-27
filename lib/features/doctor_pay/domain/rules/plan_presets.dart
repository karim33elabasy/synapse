import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';

/// A number a preset asks for.
enum PresetField {
  /// Minor units per shift.
  shiftAmount,

  /// Basis points.
  percent,

  /// Minor units per check-up line.
  visitAmount,

  /// Minor units per month.
  monthlySalary,

  /// Minor units per day.
  dayGuarantee,

  /// Minor units per month: the percent counts only above it.
  monthTarget,
}

/// One ready arrangement (research.md R3): the fields it asks for, its example text and how its
/// numbers fill the four parts of a plan. Everything else stays as the plan had it.
class PlanPreset {
  const PlanPreset({
    required this.preset,
    required this.titleKey,
    required this.exampleKey,
    required this.fields,
    required this.defaults,
  });

  final PayPreset preset;
  final String titleKey;
  final String exampleKey;
  final List<PresetField> fields;

  /// Example numbers offered when the preset is first picked.
  final Map<PresetField, int> defaults;

  /// [base] with this preset's parts filled from [values] (missing ones from [defaults]).
  PayPlan apply(PayPlan base, [Map<PresetField, int> values = const <PresetField, int>{}]) {
    int v(PresetField f) => values[f] ?? defaults[f] ?? 0;
    final PayPlan cleared = base.copyWith(
      preset: preset,
      fixedKind: PeriodKind.none,
      fixedMinor: 0,
      shareKind: ShareKind.none,
      shareValue: 0,
      deductExternal: false,
      guaranteeKind: PeriodKind.none,
      guaranteeMinor: 0,
      targetMinor: 0,
      // A salary is paid with the month; the rest keep what the owner chose (review C item 20).
      payEvery: preset == PayPreset.salaryPercent || preset == PayPreset.salaryTarget
          ? PayEvery.month
          : (base.payEvery == PayEvery.month ? PayEvery.day : base.payEvery),
    );
    switch (preset) {
      case PayPreset.perShift:
        return cleared.copyWith(
          fixedKind: PeriodKind.shift,
          fixedMinor: v(PresetField.shiftAmount),
        );
      case PayPreset.percent:
        return cleared.copyWith(
          shareKind: ShareKind.percent,
          shareValue: v(PresetField.percent),
          discountRule: DiscountRule.shared,
        );
      case PayPreset.percentAfterLab:
        return cleared.copyWith(
          shareKind: ShareKind.percent,
          shareValue: v(PresetField.percent),
          deductExternal: true,
        );
      case PayPreset.perVisit:
        // Follow-ups earning less or nothing are a category rule added beside it.
        return cleared.copyWith(
          shareKind: ShareKind.amount,
          shareValue: v(PresetField.visitAmount),
        );
      case PayPreset.salaryPercent:
        return cleared.copyWith(
          fixedKind: PeriodKind.month,
          fixedMinor: v(PresetField.monthlySalary),
          shareKind: ShareKind.percent,
          shareValue: v(PresetField.percent),
        );
      case PayPreset.salaryTarget:
        return cleared.copyWith(
          fixedKind: PeriodKind.month,
          fixedMinor: v(PresetField.monthlySalary),
          shareKind: ShareKind.percent,
          shareValue: v(PresetField.percent),
          targetMinor: v(PresetField.monthTarget),
        );
      case PayPreset.guaranteePercent:
        return cleared.copyWith(
          shareKind: ShareKind.percent,
          shareValue: v(PresetField.percent),
          guaranteeKind: PeriodKind.day,
          guaranteeMinor: v(PresetField.dayGuarantee),
        );
      case PayPreset.none:
        return cleared;
      case PayPreset.custom:
        return base.copyWith(preset: PayPreset.custom);
    }
  }
}

/// The eight presets in the order the owner sees them, then "custom".
abstract final class PlanPresets {
  static const List<PlanPreset> all = <PlanPreset>[
    PlanPreset(
      preset: PayPreset.perShift,
      titleKey: DoctorPayStrings.presetPerShift,
      exampleKey: DoctorPayStrings.presetPerShiftExample,
      fields: <PresetField>[PresetField.shiftAmount],
      defaults: <PresetField, int>{PresetField.shiftAmount: 25000},
    ),
    PlanPreset(
      preset: PayPreset.percent,
      titleKey: DoctorPayStrings.presetPercent,
      exampleKey: DoctorPayStrings.presetPercentExample,
      fields: <PresetField>[PresetField.percent],
      defaults: <PresetField, int>{PresetField.percent: 5000},
    ),
    PlanPreset(
      preset: PayPreset.percentAfterLab,
      titleKey: DoctorPayStrings.presetPercentAfterLab,
      exampleKey: DoctorPayStrings.presetPercentAfterLabExample,
      fields: <PresetField>[PresetField.percent],
      defaults: <PresetField, int>{PresetField.percent: 5000},
    ),
    PlanPreset(
      preset: PayPreset.perVisit,
      titleKey: DoctorPayStrings.presetPerVisit,
      exampleKey: DoctorPayStrings.presetPerVisitExample,
      fields: <PresetField>[PresetField.visitAmount],
      defaults: <PresetField, int>{PresetField.visitAmount: 10000},
    ),
    PlanPreset(
      preset: PayPreset.salaryPercent,
      titleKey: DoctorPayStrings.presetSalaryPercent,
      exampleKey: DoctorPayStrings.presetSalaryPercentExample,
      fields: <PresetField>[PresetField.monthlySalary, PresetField.percent],
      defaults: <PresetField, int>{PresetField.monthlySalary: 800000, PresetField.percent: 2000},
    ),
    PlanPreset(
      preset: PayPreset.salaryTarget,
      titleKey: DoctorPayStrings.presetSalaryTarget,
      exampleKey: DoctorPayStrings.presetSalaryTargetExample,
      fields: <PresetField>[
        PresetField.monthlySalary,
        PresetField.monthTarget,
        PresetField.percent,
      ],
      defaults: <PresetField, int>{
        PresetField.monthlySalary: 800000,
        PresetField.monthTarget: 4000000,
        PresetField.percent: 3000,
      },
    ),
    PlanPreset(
      preset: PayPreset.guaranteePercent,
      titleKey: DoctorPayStrings.presetGuaranteePercent,
      exampleKey: DoctorPayStrings.presetGuaranteePercentExample,
      fields: <PresetField>[PresetField.dayGuarantee, PresetField.percent],
      defaults: <PresetField, int>{PresetField.dayGuarantee: 30000, PresetField.percent: 4000},
    ),
    PlanPreset(
      preset: PayPreset.none,
      titleKey: DoctorPayStrings.presetNone,
      exampleKey: DoctorPayStrings.presetNoneExample,
      fields: <PresetField>[],
      defaults: <PresetField, int>{},
    ),
    PlanPreset(
      preset: PayPreset.custom,
      titleKey: DoctorPayStrings.presetCustom,
      exampleKey: DoctorPayStrings.presetCustomExample,
      fields: <PresetField>[],
      defaults: <PresetField, int>{},
    ),
  ];

  static PlanPreset of(PayPreset p) => all.firstWhere((PlanPreset x) => x.preset == p);
}
