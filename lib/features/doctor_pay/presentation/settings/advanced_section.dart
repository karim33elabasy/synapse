import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/utils/basis_points.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_lookups_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_plan_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/settings/rule_dialog.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/earning_mode_picker.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/pay_fields.dart';

/// 4. "Advanced" (folded, specs/015 T021): share rules per service, category or branch, who carries
/// a discount, the card fee, the earning basis, withholding, the assistant's share, and whether the
/// doctor may see their own statement.
class AdvancedSection extends StatefulWidget {
  const AdvancedSection({
    required this.state,
    required this.cubit,
    required this.lookups,
    required this.currency,
    super.key,
  });

  final PayPlanState state;
  final PayPlanCubit cubit;
  final PayLookups lookups;
  final CurrencyCode currency;

  @override
  State<AdvancedSection> createState() => _AdvancedSectionState();
}

class _AdvancedSectionState extends State<AdvancedSection> {
  bool _open = false;

  PayPlanCubit get _cubit => widget.cubit;

  void _set(PayPlan Function(PayPlan) change) => _cubit.update(change);

  Future<void> _rule([PayRule? existing]) async {
    final RuleEdit? r = await showRuleDialog(
      context,
      lookups: widget.lookups,
      currency: widget.currency,
      existing: existing,
      inherited: EarningModes.resolve(
        doctor: widget.state.draft.longMode,
        clinic: widget.lookups.clinicMode,
      ),
      doctorName: widget.lookups.doctorName,
      canSetMode: _cubit.canEdit,
    );
    if (r == null) {
      return;
    }
    if (existing != null &&
        (r.remove || existing.scope != r.scope || existing.targetId != r.targetId)) {
      _cubit.dropRule(existing.scope, existing.targetId);
    }
    if (!r.remove) {
      _cubit.putRule(r.scope, r.targetId, r.kind, r.value, earningMode: r.earningMode);
    }
  }

  String _target(PayRule r) =>
      switch (r.scope) {
        RuleScope.service => widget.lookups.services[r.targetId],
        RuleScope.category => widget.lookups.categories[r.targetId],
        RuleScope.branch => widget.lookups.branches[r.targetId],
      } ??
      r.targetId;

  String _share(PayRule r) => switch (r.shareKind) {
    ShareKind.percent => '${BasisPoints.format(r.shareValue)}%',
    ShareKind.amount => MoneyFormat.amount(Money(r.shareValue, widget.currency)),
    ShareKind.none => DoctorPayStrings.shareNothing.tr(),
  };

  @override
  Widget build(BuildContext context) {
    return AppSection(
      key: const ValueKey<String>('plan_advanced'),
      icon: AppIcons.settings,
      title: DoctorPayStrings.advancedTitle.tr(),
      help: DoctorPayStrings.advancedHelp.tr(),
      action: AppButton(
        key: const ValueKey<String>('plan_advanced_toggle'),
        label: (_open ? DoctorPayStrings.advancedHide : DoctorPayStrings.advancedShow).tr(),
        variant: AppButtonVariant.ghost,
        icon: _open ? AppIcons.chevronUp : AppIcons.chevronDown,
        onPressed: () => setState(() => _open = !_open),
      ),
      child: _open ? _body(context) : const SizedBox.shrink(),
    );
  }

  /// specs/032 §E: when this doctor earns on instalment agreements and treatment plans, and the
  /// clinic's default, each with the mode in force in one plain sentence.
  Widget _longTreatments(BuildContext context, PayPlan p, bool can) {
    final PayLookups l = widget.lookups;
    final EffectiveEarningMode clinic = EarningModes.resolve(clinic: l.clinicMode);
    final EffectiveEarningMode mine = EarningModes.resolve(
      doctor: p.longMode,
      clinic: l.clinicMode,
    );
    final String doctor = l.doctorName.isEmpty
        ? DoctorPayStrings.modeLevelDoctor.tr()
        : l.doctorName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        EarningModePicker(
          key: const ValueKey<String>('plan_long_mode'),
          label: DoctorPayStrings.modeTitle.tr(),
          help: DoctorPayStrings.modeHelp.tr(),
          value: p.longMode,
          inherited: clinic,
          enabled: can,
          explanation: EarningModeWords.explain(
            mine.mode,
            doctor: doctor,
            rate: EarningModeWords.rate(p.shareKind, p.shareValue, widget.currency),
          ),
          onChanged: (EarningMode? m) => _set((PayPlan x) => x.copyWith(longMode: () => m)),
        ),
        EarningModePicker(
          key: const ValueKey<String>('clinic_long_mode'),
          label: DoctorPayStrings.modeClinicTitle.tr(),
          help: DoctorPayStrings.modeClinicHelp.tr(),
          value: l.clinicMode,
          inherited: const EffectiveEarningMode(EarningModes.builtIn, EarningModeLevel.builtIn),
          enabled: can,
          disabledNote: DoctorPayStrings.modeOnlyOwner.tr(),
          onChanged: (EarningMode? m) => unawaited(_saveClinic(m)),
        ),
      ],
    );
  }

  Future<void> _saveClinic(EarningMode? m) async {
    final bool ok = await context.read<PayLookupsCubit>().setClinicMode(m);
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      message: (ok ? DoctorPayStrings.modeSaved : DoctorPayStrings.modeOnlyOwner).tr(),
      tone: ok ? AppTone.success : AppTone.warning,
    );
  }

  Widget _body(BuildContext context) {
    final PayPlan p = widget.state.draft;
    final List<PayRule> rules = widget.state.draftRules;
    final bool can = _cubit.canEdit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                DoctorPayStrings.rulesTitle.tr(),
                style: context.type.bodyStrong.copyWith(color: context.colors.textPrimary),
              ),
            ),
            if (can)
              AppButton(
                key: const ValueKey<String>('rule_add'),
                label: DoctorPayStrings.ruleAdd.tr(),
                icon: AppIcons.add,
                variant: AppButtonVariant.secondary,
                onPressed: () => unawaited(_rule()),
              ),
          ],
        ),
        if (rules.isEmpty)
          Text(
            DoctorPayStrings.rulesEmpty.tr(),
            style: context.type.caption.copyWith(color: context.colors.textMuted),
          )
        else
          SizedBox(
            height: 40 + AppDensity.rowHeight(context) * rules.length + AppSizes.s8,
            child: AppTable<PayRule>(
              columns: <AppTableColumn<PayRule>>[
                AppTableColumn<PayRule>(
                  label: DoctorPayStrings.ruleScope.tr(),
                  cell: (_, PayRule r) => Text(switch (r.scope) {
                    RuleScope.service => DoctorPayStrings.scopeService.tr(),
                    RuleScope.category => DoctorPayStrings.scopeCategory.tr(),
                    RuleScope.branch => DoctorPayStrings.scopeBranch.tr(),
                  }),
                ),
                AppTableColumn<PayRule>(
                  label: DoctorPayStrings.ruleTarget.tr(),
                  flex: 2,
                  cell: (_, PayRule r) => Text(_target(r)),
                ),
                AppTableColumn<PayRule>(
                  label: DoctorPayStrings.customShare.tr(),
                  endAligned: true,
                  cell: (_, PayRule r) => Text(_share(r)),
                ),
                AppTableColumn<PayRule>(
                  label: DoctorPayStrings.ruleModeColumn.tr(),
                  flex: 2,
                  cell: (_, PayRule r) => Text(
                    r.scope == RuleScope.branch || r.earningMode == null
                        ? DoctorPayStrings.ruleModeDefault.tr()
                        : EarningModeWords.label(r.earningMode!),
                  ),
                ),
              ],
              items: rules,
              idOf: (PayRule r) => '${r.scope.wire}|${r.targetId}',
              onOpen: (PayRule r) => can ? unawaited(_rule(r)) : null,
            ),
          ),
        AppSegmented<DiscountRule>(
          label: DoctorPayStrings.discountRule.tr(),
          help: DoctorPayStrings.discountRuleHelp.tr(),
          segments: <AppSegment<DiscountRule>>[
            AppSegment<DiscountRule>(
              value: DiscountRule.shared,
              label: DoctorPayStrings.discountShared.tr(),
            ),
            AppSegment<DiscountRule>(
              value: DiscountRule.clinic,
              label: DoctorPayStrings.discountClinic.tr(),
            ),
            AppSegment<DiscountRule>(
              value: DiscountRule.doctor,
              label: DoctorPayStrings.discountDoctor.tr(),
            ),
          ],
          value: p.discountRule,
          onChanged: (DiscountRule v) => _set((PayPlan x) => x.copyWith(discountRule: v)),
        ),
        AppSegmented<PayBasis>(
          label: DoctorPayStrings.basis.tr(),
          help: DoctorPayStrings.basisHelp.tr(),
          segments: <AppSegment<PayBasis>>[
            AppSegment<PayBasis>(
              value: PayBasis.collection,
              label: DoctorPayStrings.basisCollection.tr(),
            ),
            AppSegment<PayBasis>(
              value: PayBasis.production,
              label: DoctorPayStrings.basisProduction.tr(),
            ),
          ],
          value: p.basis,
          onChanged: (PayBasis v) => _set((PayPlan x) => x.copyWith(basis: v)),
        ),
        _longTreatments(context, p, can),
        Wrap(
          spacing: AppSizes.s16,
          runSpacing: AppSizes.s16,
          children: <Widget>[
            SizedBox(
              width: 220,
              child: PercentField(
                key: const ValueKey<String>('plan_card_fee'),
                initialBp: p.cardFeeBp,
                maxBp: 1000,
                label: DoctorPayStrings.cardFee.tr(),
                help: DoctorPayStrings.cardFeeHelp.tr(),
                enabled: can,
                onChanged: (int? v) => _set((PayPlan x) => x.copyWith(cardFeeBp: v ?? -1)),
              ),
            ),
            SizedBox(
              width: 220,
              child: PercentField(
                key: const ValueKey<String>('plan_withholding'),
                initialBp: p.withholdingBp,
                maxBp: 5000,
                label: DoctorPayStrings.withholding.tr(),
                help: DoctorPayStrings.withholdingHelp.tr(),
                enabled: can,
                onChanged: (int? v) => _set((PayPlan x) => x.copyWith(withholdingBp: v ?? -1)),
              ),
            ),
          ],
        ),
        AppSegmented<ShareKind>(
          label: DoctorPayStrings.assist.tr(),
          help: DoctorPayStrings.assistHelp.tr(),
          segments: <AppSegment<ShareKind>>[
            AppSegment<ShareKind>(value: ShareKind.none, label: DoctorPayStrings.shareNothing.tr()),
            AppSegment<ShareKind>(
              value: ShareKind.percent,
              label: DoctorPayStrings.sharePercent.tr(),
            ),
            AppSegment<ShareKind>(
              value: ShareKind.amount,
              label: DoctorPayStrings.shareAmount.tr(),
            ),
          ],
          value: p.assistKind,
          onChanged: (ShareKind v) =>
              _set((PayPlan x) => x.copyWith(assistKind: v, assistValue: 0)),
        ),
        if (p.assistKind == ShareKind.percent)
          SizedBox(
            width: 220,
            child: PercentField(
              key: const ValueKey<String>('plan_assist_pct'),
              initialBp: p.assistValue,
              label: DoctorPayStrings.fieldPercent.tr(),
              help: DoctorPayStrings.assistHelp.tr(),
              onChanged: (int? v) => _set((PayPlan x) => x.copyWith(assistValue: v ?? 100000)),
            ),
          ),
        if (p.assistKind == ShareKind.amount)
          SizedBox(
            width: 220,
            child: AmountField(
              key: const ValueKey<String>('plan_assist_amount'),
              initialMinor: p.assistValue,
              currency: widget.currency,
              label: DoctorPayStrings.fieldVisit.tr(),
              help: DoctorPayStrings.assistHelp.tr(),
              onChanged: (int v) => _set((PayPlan x) => x.copyWith(assistValue: v)),
            ),
          ),
        AppCheckbox(
          value: p.showStatement,
          label: DoctorPayStrings.showStatement.tr(),
          help: DoctorPayStrings.showStatementHelp.tr(),
          onChanged: can ? (bool v) => _set((PayPlan x) => x.copyWith(showStatement: v)) : null,
        ),
      ],
    );
  }
}
