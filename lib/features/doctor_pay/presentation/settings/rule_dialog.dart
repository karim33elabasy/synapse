import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart' show showDialog;
import 'package:material_ui/material_ui.dart' hide showDialog;
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_lookups_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/earning_mode_picker.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/pay_fields.dart';

/// What the rule dialog gives back: a rule to keep, or `remove` for the one it opened with.
typedef RuleEdit = ({
  RuleScope scope,
  String targetId,
  ShareKind kind,
  int value,
  EarningMode? earningMode,
  bool remove,
});

/// Adds or changes one share rule: for a service, a category or a branch, a percent, an amount,
/// or nothing at all ("free follow-ups"). For a service or a category it also says WHEN the doctor
/// earns on long treatments ([inherited] = the mode of the doctor / clinic it falls back to).
Future<RuleEdit?> showRuleDialog(
  BuildContext context, {
  required PayLookups lookups,
  required CurrencyCode currency,
  PayRule? existing,
  EffectiveEarningMode? inherited,
  String doctorName = '',
  bool canSetMode = true,
}) => showDialog<RuleEdit>(
  context: context,
  builder: (BuildContext _) => _RuleDialog(
    lookups: lookups,
    currency: currency,
    existing: existing,
    inherited: inherited,
    doctorName: doctorName,
    canSetMode: canSetMode,
  ),
);

class _RuleDialog extends StatefulWidget {
  const _RuleDialog({
    required this.lookups,
    required this.currency,
    required this.canSetMode,
    required this.doctorName,
    this.existing,
    this.inherited,
  });

  final PayLookups lookups;
  final CurrencyCode currency;
  final PayRule? existing;
  final EffectiveEarningMode? inherited;
  final String doctorName;
  final bool canSetMode;

  @override
  State<_RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<_RuleDialog> {
  late RuleScope _scope = widget.existing?.scope ?? RuleScope.category;
  late String? _target = widget.existing?.targetId;
  late ShareKind _kind = widget.existing?.shareKind ?? ShareKind.percent;
  late int? _value = widget.existing?.shareValue ?? 0;
  late EarningMode? _mode = widget.existing?.earningMode;

  Map<String, String> get _targets => switch (_scope) {
    RuleScope.service => widget.lookups.services,
    RuleScope.category => widget.lookups.categories,
    RuleScope.branch => widget.lookups.branches,
  };

  /// A mode applies to a service or a category only (a branch has no long treatments of its own).
  bool get _hasMode => _scope != RuleScope.branch;

  Widget _modePicker() {
    final EffectiveEarningMode? up = widget.inherited;
    final EarningMode shown = _mode ?? up?.mode ?? EarningModes.builtIn;
    final String? rate = _kind == ShareKind.none || _value == null
        ? null
        : EarningModeWords.rate(_kind, _value!, widget.currency);
    final String doctor = widget.doctorName.isEmpty
        ? DoctorPayStrings.modeLevelDoctor.tr()
        : widget.doctorName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        EarningModePicker(
          key: const ValueKey<String>('rule_mode'),
          label: DoctorPayStrings.ruleModeLabel.tr(),
          help: DoctorPayStrings.ruleModeHelp.tr(),
          value: _mode,
          inherited: up,
          defaultLabel: DoctorPayStrings.ruleModeDefault.tr(),
          valueLevel: EarningModeLevel.rule,
          enabled: widget.canSetMode,
          disabledNote: DoctorPayStrings.modeOnlyOwner.tr(),
          explanation: EarningModeWords.explain(shown, doctor: doctor, rate: rate),
          onChanged: (EarningMode? m) => setState(() => _mode = m),
        ),
        if (_mode == EarningMode.fixedFee)
          Text(
            DoctorPayStrings.ruleModeFeeNote.tr(),
            key: const ValueKey<String>('rule_mode_fee_note'),
            style: context.type.caption.copyWith(color: context.colors.textSecondary),
          ),
      ],
    );
  }

  String? get _why {
    if (_target == null) {
      return DoctorPayStrings.ruleWhyTarget.tr();
    }
    if (_value == null) {
      return DoctorPayStrings.errPercent.tr();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, String> targets = _targets;
    return AppDialog(
      title: DoctorPayStrings.ruleTitle.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppSegmented<RuleScope>(
            label: DoctorPayStrings.ruleScope.tr(),
            help: DoctorPayStrings.ruleScopeHelp.tr(),
            segments: <AppSegment<RuleScope>>[
              AppSegment<RuleScope>(
                value: RuleScope.service,
                label: DoctorPayStrings.scopeService.tr(),
              ),
              AppSegment<RuleScope>(
                value: RuleScope.category,
                label: DoctorPayStrings.scopeCategory.tr(),
              ),
              AppSegment<RuleScope>(
                value: RuleScope.branch,
                label: DoctorPayStrings.scopeBranch.tr(),
              ),
            ],
            value: _scope,
            onChanged: (RuleScope s) => setState(() {
              _scope = s;
              _target = null;
            }),
          ),
          AppSelect<String>(
            key: const ValueKey<String>('rule_target'),
            items: targets.keys.toList(),
            labelOf: (String id) => targets[id] ?? id,
            value: _target,
            placeholder: DoctorPayStrings.ruleTarget.tr(),
            label: DoctorPayStrings.ruleTarget.tr(),
            help: DoctorPayStrings.ruleTargetHelp.tr(),
            onChanged: (String id) => setState(() => _target = id),
          ),
          AppSegmented<ShareKind>(
            label: DoctorPayStrings.customShare.tr(),
            help: DoctorPayStrings.ruleShareHelp.tr(),
            segments: <AppSegment<ShareKind>>[
              AppSegment<ShareKind>(
                value: ShareKind.percent,
                label: DoctorPayStrings.sharePercent.tr(),
              ),
              AppSegment<ShareKind>(
                value: ShareKind.amount,
                label: DoctorPayStrings.shareAmount.tr(),
              ),
              AppSegment<ShareKind>(
                value: ShareKind.none,
                label: DoctorPayStrings.shareNothing.tr(),
              ),
            ],
            value: _kind,
            onChanged: (ShareKind k) => setState(() {
              _kind = k;
              _value = 0;
            }),
          ),
          if (_kind == ShareKind.percent)
            PercentField(
              key: const ValueKey<String>('rule_percent'),
              initialBp: _value ?? 0,
              label: DoctorPayStrings.fieldPercent.tr(),
              help: DoctorPayStrings.fieldPercentHelp.tr(),
              onChanged: (int? v) => setState(() => _value = v),
            ),
          if (_kind == ShareKind.amount)
            AmountField(
              key: const ValueKey<String>('rule_amount'),
              initialMinor: _value ?? 0,
              currency: widget.currency,
              label: DoctorPayStrings.fieldVisit.tr(),
              help: DoctorPayStrings.fieldVisitHelp.tr(),
              onChanged: (int v) => setState(() => _value = v),
            ),
          if (_hasMode) _modePicker(),
        ],
      ),
      actions: <Widget>[
        if (widget.existing != null)
          AppButton(
            label: DoctorPayStrings.ruleRemove.tr(),
            variant: AppButtonVariant.danger,
            onPressed: () => Navigator.of(context).pop((
              scope: widget.existing!.scope,
              targetId: widget.existing!.targetId,
              kind: widget.existing!.shareKind,
              value: widget.existing!.shareValue,
              earningMode: widget.existing!.earningMode,
              remove: true,
            )),
          ),
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('rule_save'),
          label: DoctorPayStrings.ruleKeep.tr(),
          disabledReason: _why,
          onPressed: _why != null
              ? null
              : () => Navigator.of(context).pop((
                  scope: _scope,
                  targetId: _target!,
                  kind: _kind,
                  value: _kind == ShareKind.none ? 0 : _value!,
                  earningMode: _hasMode ? _mode : null,
                  remove: false,
                )),
        ),
      ],
    );
  }
}
