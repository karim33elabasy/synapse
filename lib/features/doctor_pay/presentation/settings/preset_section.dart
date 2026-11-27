import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/plan_presets.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_plan_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/pay_fields.dart';

/// 1. "Choose a way of paying": the seven presets and "custom", each with its example; 2. only the
/// numbers the chosen one asks for (for "custom", the four parts of a plan).
class PresetSection extends StatelessWidget {
  const PresetSection({
    required this.state,
    required this.cubit,
    required this.currency,
    super.key,
  });

  final PayPlanState state;
  final PayPlanCubit cubit;
  final CurrencyCode currency;

  @override
  Widget build(BuildContext context) {
    final PlanPreset? chosen = state.chosen ? PlanPresets.of(state.draft.preset) : null;
    return AppSection(
      icon: AppIcons.wallet,
      title: DoctorPayStrings.planChoose.tr(),
      help: DoctorPayStrings.planChooseHelp.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s12,
            children: <Widget>[
              for (final PlanPreset p in PlanPresets.all)
                _PresetCard(
                  preset: p,
                  selected: chosen?.preset == p.preset,
                  onPressed: cubit.canEdit ? () => cubit.choosePreset(p.preset) : null,
                ),
            ],
          ),
          if (chosen != null && chosen.preset == PayPreset.custom)
            _CustomParts(state: state, cubit: cubit, currency: currency)
          else if (chosen != null && chosen.fields.isNotEmpty)
            Wrap(
              key: ValueKey<String>('plan_fields_${chosen.preset.wire}'),
              spacing: AppSizes.s16,
              runSpacing: AppSizes.s16,
              children: <Widget>[
                for (final PresetField f in chosen.fields) SizedBox(width: 240, child: _field(f)),
              ],
            ),
          if (chosen != null && chosen.preset != PayPreset.none) _schedule(),
        ],
      ),
    );
  }

  /// When reception pays this doctor (review C item 20); a target plan is paid with the month.
  Widget _schedule() {
    final PayPlan p = state.draft;
    return Column(
      key: const ValueKey<String>('plan_schedule'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppSegmented<PayEvery>(
          label: DoctorPayStrings.scheduleTitle.tr(),
          help: DoctorPayStrings.scheduleHelp.tr(),
          segments: <AppSegment<PayEvery>>[
            if (!p.hasTarget) ...<AppSegment<PayEvery>>[
              AppSegment<PayEvery>(value: PayEvery.day, label: DoctorPayStrings.scheduleDay.tr()),
              AppSegment<PayEvery>(value: PayEvery.week, label: DoctorPayStrings.scheduleWeek.tr()),
            ],
            AppSegment<PayEvery>(value: PayEvery.month, label: DoctorPayStrings.scheduleMonth.tr()),
            if (!p.hasTarget)
              AppSegment<PayEvery>(
                value: PayEvery.onRequest,
                label: DoctorPayStrings.scheduleOnRequest.tr(),
              ),
          ],
          value: p.hasTarget ? PayEvery.month : p.payEvery,
          onChanged: (PayEvery e) {
            if (cubit.canEdit) {
              cubit.update((PayPlan x) => x.copyWith(payEvery: e));
            }
          },
        ),
        if (p.payEvery == PayEvery.month || p.hasTarget)
          SizedBox(
            width: 240,
            child: PayDayField(
              initial: p.payDay,
              label: DoctorPayStrings.schedulePayDay.tr(),
              help: DoctorPayStrings.scheduleHelp.tr(),
              enabled: cubit.canEdit,
              onChanged: (int? d) => cubit.update((PayPlan x) => x.copyWith(payDay: () => d)),
            ),
          ),
      ],
    );
  }

  Widget _field(PresetField f) {
    final int v = state.values[f] ?? 0;
    if (f == PresetField.percent) {
      return PercentField(
        key: const ValueKey<String>('plan_percent'),
        initialBp: v < 0 ? 0 : v,
        label: DoctorPayStrings.fieldPercent.tr(),
        help: DoctorPayStrings.fieldPercentHelp.tr(),
        enabled: cubit.canEdit,
        onChanged: (int? bp) => cubit.setValue(f, bp),
      );
    }
    final (String label, String help) = switch (f) {
      PresetField.shiftAmount => (DoctorPayStrings.fieldShift, DoctorPayStrings.fieldShiftHelp),
      PresetField.visitAmount => (DoctorPayStrings.fieldVisit, DoctorPayStrings.fieldVisitHelp),
      PresetField.monthlySalary => (DoctorPayStrings.fieldSalary, DoctorPayStrings.fieldSalaryHelp),
      PresetField.monthTarget => (DoctorPayStrings.fieldTarget, DoctorPayStrings.fieldTargetHelp),
      _ => (DoctorPayStrings.fieldGuarantee, DoctorPayStrings.fieldGuaranteeHelp),
    };
    return AmountField(
      key: ValueKey<String>('plan_${f.name}'),
      initialMinor: v < 0 ? 0 : v,
      currency: currency,
      label: label.tr(),
      help: help.tr(),
      enabled: cubit.canEdit,
      onChanged: (int minor) => cubit.setValue(f, minor),
    );
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({required this.preset, required this.selected, required this.onPressed});

  final PlanPreset preset;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return AppPressable(
      key: ValueKey<String>('preset_${preset.preset.wire}'),
      semanticLabel: preset.titleKey.tr(),
      radius: AppSizes.rLg,
      onPressed: onPressed,
      builder: (BuildContext context, PressState s) => Container(
        width: 220,
        constraints: const BoxConstraints(minHeight: 96),
        padding: const EdgeInsets.all(AppSizes.s16),
        decoration: BoxDecoration(
          color: selected ? c.primarySoft : (s.hovered ? c.surfaceSunken : c.surface),
          borderRadius: BorderRadius.circular(AppSizes.rLg),
          border: Border.all(color: selected ? c.primary : c.border, width: selected ? 2 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s4,
          children: <Widget>[
            Text(preset.titleKey.tr(), style: t.bodyStrong.copyWith(color: c.textPrimary)),
            Text(preset.exampleKey.tr(), style: t.caption.copyWith(color: c.textSecondary)),
          ],
        ),
      ),
    );
  }
}

/// "Custom": the fixed part, the share, the lab and the guarantee, each set by hand.
class _CustomParts extends StatelessWidget {
  const _CustomParts({required this.state, required this.cubit, required this.currency});

  final PayPlanState state;
  final PayPlanCubit cubit;
  final CurrencyCode currency;

  List<AppSegment<PeriodKind>> _periods(bool shift) => <AppSegment<PeriodKind>>[
    AppSegment<PeriodKind>(value: PeriodKind.none, label: DoctorPayStrings.periodNone.tr()),
    if (shift)
      AppSegment<PeriodKind>(value: PeriodKind.shift, label: DoctorPayStrings.periodShift.tr()),
    AppSegment<PeriodKind>(value: PeriodKind.day, label: DoctorPayStrings.periodDay.tr()),
    AppSegment<PeriodKind>(value: PeriodKind.month, label: DoctorPayStrings.periodMonthly.tr()),
  ];

  @override
  Widget build(BuildContext context) {
    final PayPlan p = state.draft;
    return Column(
      key: const ValueKey<String>('plan_custom'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppSegmented<PeriodKind>(
          label: DoctorPayStrings.customFixed.tr(),
          help: DoctorPayStrings.customFixedHelp.tr(),
          segments: _periods(true),
          value: p.fixedKind,
          onChanged: (PeriodKind k) => cubit.update((PayPlan x) => x.copyWith(fixedKind: k)),
        ),
        if (p.fixedKind != PeriodKind.none)
          SizedBox(
            width: 240,
            child: AmountField(
              initialMinor: p.fixedMinor,
              currency: currency,
              label: DoctorPayStrings.customFixedAmount.tr(),
              help: DoctorPayStrings.customFixedHelp.tr(),
              onChanged: (int v) => cubit.update((PayPlan x) => x.copyWith(fixedMinor: v)),
            ),
          ),
        AppSegmented<ShareKind>(
          label: DoctorPayStrings.customShare.tr(),
          help: DoctorPayStrings.customShareHelp.tr(),
          segments: <AppSegment<ShareKind>>[
            AppSegment<ShareKind>(value: ShareKind.none, label: DoctorPayStrings.shareNone.tr()),
            AppSegment<ShareKind>(
              value: ShareKind.percent,
              label: DoctorPayStrings.sharePercent.tr(),
            ),
            AppSegment<ShareKind>(
              value: ShareKind.amount,
              label: DoctorPayStrings.shareAmount.tr(),
            ),
          ],
          value: p.shareKind,
          onChanged: (ShareKind k) =>
              cubit.update((PayPlan x) => x.copyWith(shareKind: k, shareValue: 0)),
        ),
        if (p.shareKind == ShareKind.percent)
          SizedBox(
            width: 240,
            child: PercentField(
              key: ValueKey<String>('custom_pct_${p.shareKind.wire}'),
              initialBp: p.shareValue,
              label: DoctorPayStrings.fieldPercent.tr(),
              help: DoctorPayStrings.fieldPercentHelp.tr(),
              onChanged: (int? bp) =>
                  cubit.update((PayPlan x) => x.copyWith(shareValue: bp ?? 100000)),
            ),
          ),
        if (p.shareKind == ShareKind.amount)
          SizedBox(
            width: 240,
            child: AmountField(
              initialMinor: p.shareValue,
              currency: currency,
              label: DoctorPayStrings.fieldVisit.tr(),
              help: DoctorPayStrings.fieldVisitHelp.tr(),
              onChanged: (int v) => cubit.update((PayPlan x) => x.copyWith(shareValue: v)),
            ),
          ),
        AppCheckbox(
          value: p.deductExternal,
          label: DoctorPayStrings.customDeductLab.tr(),
          help: DoctorPayStrings.customDeductLabHelp.tr(),
          onChanged: (bool v) => cubit.update((PayPlan x) => x.copyWith(deductExternal: v)),
        ),
        AppSegmented<PeriodKind>(
          label: DoctorPayStrings.customGuarantee.tr(),
          help: DoctorPayStrings.customGuaranteeHelp.tr(),
          segments: _periods(true),
          value: p.guaranteeKind,
          onChanged: (PeriodKind k) => cubit.update((PayPlan x) => x.copyWith(guaranteeKind: k)),
        ),
        if (p.guaranteeKind != PeriodKind.none)
          SizedBox(
            width: 240,
            child: AmountField(
              initialMinor: p.guaranteeMinor,
              currency: currency,
              label: DoctorPayStrings.fieldGuarantee.tr(),
              help: DoctorPayStrings.customGuaranteeHelp.tr(),
              onChanged: (int v) => cubit.update((PayPlan x) => x.copyWith(guaranteeMinor: v)),
            ),
          ),
      ],
    );
  }
}
