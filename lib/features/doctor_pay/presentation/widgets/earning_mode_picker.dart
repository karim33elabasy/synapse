import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/basis_points.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';

/// The words of the earning modes (specs/032 §E), in plain language.
abstract final class EarningModeWords {
  static String label(EarningMode m) => switch (m) {
    EarningMode.onCollection => DoctorPayStrings.modeOnCollection,
    EarningMode.onInvoice => DoctorPayStrings.modeOnInvoice,
    EarningMode.onStep => DoctorPayStrings.modeOnStep,
    EarningMode.fixedFee => DoctorPayStrings.modeFixedFee,
  }.tr();

  static String level(EarningModeLevel l) => switch (l) {
    EarningModeLevel.stepFee => DoctorPayStrings.modeLevelStepFee,
    EarningModeLevel.agreement => DoctorPayStrings.modeLevelAgreement,
    EarningModeLevel.plan => DoctorPayStrings.modeLevelPlan,
    EarningModeLevel.rule => DoctorPayStrings.modeLevelRule,
    EarningModeLevel.doctor => DoctorPayStrings.modeLevelDoctor,
    EarningModeLevel.clinic => DoctorPayStrings.modeLevelClinic,
    EarningModeLevel.builtIn => DoctorPayStrings.modeLevelBuiltIn,
  }.tr();

  /// "40%" or "150.00 EGP" for a share; null when there is none.
  static String? rate(ShareKind kind, int value, CurrencyCode currency) => switch (kind) {
    ShareKind.percent => DoctorPayStrings.wordsPercent.tr(
      args: <String>[BasisPoints.format(value)],
    ),
    ShareKind.amount => payMoney(value, currency),
    ShareKind.none => null,
  };

  /// One plain sentence: "د. أحمد بياخد 40% من كل دفعة يدفعها المريض."
  static String explain(EarningMode m, {required String doctor, String? rate}) {
    if (m == EarningMode.fixedFee) {
      return DoctorPayStrings.modeExplainFee.tr(args: <String>[doctor]);
    }
    if (rate == null) {
      return DoctorPayStrings.modeExplainNoRate.tr(args: <String>[doctor]);
    }
    return switch (m) {
      EarningMode.onCollection => DoctorPayStrings.modeExplainCollection,
      EarningMode.onInvoice => DoctorPayStrings.modeExplainInvoice,
      _ => DoctorPayStrings.modeExplainStep,
    }.tr(args: <String>[doctor, rate]);
  }
}

/// Chooses how a doctor earns on long treatments, or "as set above it" ([inherited], shown as the
/// first choice and as the field's text when nothing is chosen here). Under it, the mode in force
/// in one plain sentence ([explanation]) and where it comes from.
class EarningModePicker extends StatelessWidget {
  const EarningModePicker({
    required this.value,
    required this.onChanged,
    required this.label,
    this.help,
    this.inherited,
    this.explanation,
    this.enabled = true,
    this.disabledNote,
    this.defaultLabel,
    this.valueLevel,
    super.key,
  });

  /// The mode set at this level; null = inherited.
  final EarningMode? value;
  final ValueChanged<EarningMode?> onChanged;
  final String label;
  final String? help;

  /// The mode from the level above (null: no "inherit" choice, a mode must be picked).
  final EffectiveEarningMode? inherited;

  /// The plain sentence of the mode in force.
  final String? explanation;
  final bool enabled;

  /// Why it cannot be changed (shown instead of the field when [enabled] is false).
  final String? disabledNote;

  /// The first choice's words when it is not "the clinic default" (e.g. "As the doctor's setting").
  final String? defaultLabel;

  /// When set, the "From: ..." line also shows for a mode chosen here (e.g. "set for this service").
  final EarningModeLevel? valueLevel;

  String _labelOf(EarningMode? m) {
    if (m != null) {
      return EarningModeWords.label(m);
    }
    final EffectiveEarningMode? up = inherited;
    final String first = defaultLabel ?? DoctorPayStrings.modeDefault.tr();
    return up == null ? first : '$first (${EarningModeWords.label(up.mode)})';
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<EarningMode?> items = <EarningMode?>[
      if (inherited != null) null,
      ...EarningMode.values,
    ];
    final EffectiveEarningMode? inForce = value != null
        ? EffectiveEarningMode(value!, valueLevel ?? EarningModeLevel.doctor)
        : inherited;
    return Column(
      key: const ValueKey<String>('earning_mode_picker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (enabled)
          AppSelect<EarningMode?>(
            items: items,
            labelOf: _labelOf,
            value: value,
            placeholder: _labelOf(null),
            label: label,
            help: help,
            onChanged: onChanged,
          )
        else ...<Widget>[
          Text(label, style: context.type.bodyStrong.copyWith(color: c.textPrimary)),
          const SizedBox(height: AppSizes.s4),
          Text(_labelOf(value), style: context.type.body.copyWith(color: c.textPrimary)),
          if (disabledNote != null)
            Text(disabledNote!, style: context.type.caption.copyWith(color: c.textSecondary)),
        ],
        if (explanation != null) ...<Widget>[
          const SizedBox(height: AppSizes.s8),
          Text(
            explanation!,
            key: const ValueKey<String>('earning_mode_explanation'),
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
        ],
        if (inForce != null && (value == null || valueLevel != null))
          Text(
            DoctorPayStrings.modeFrom.tr(args: <String>[EarningModeWords.level(inForce.level)]),
            style: context.type.caption.copyWith(color: c.textMuted),
          ),
      ],
    );
  }
}
