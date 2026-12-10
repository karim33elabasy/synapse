import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_time_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/domain/entities/messaging_rules.dart';
import 'package:synapse/features/settings/presentation/manager/messaging_rules_cubit.dart';

/// The form of Settings › Messaging rules: editable with `automation.manage`, read-only otherwise.
class MessagingRulesForm extends StatefulWidget {
  const MessagingRulesForm({required this.initial, super.key});

  final MessagingRules initial;

  @override
  State<MessagingRulesForm> createState() => _FormState();
}

class _FormState extends State<MessagingRulesForm> {
  late int _from = widget.initial.quietFrom;
  late int _to = widget.initial.quietTo;
  late final TextEditingController _weekly = TextEditingController(
    text: '${widget.initial.weeklyCap}',
  );
  late final TextEditingController _marketing = TextEditingController(
    text: '${widget.initial.weeklyMarketingCap}',
  );
  late final TextEditingController _tests = TextEditingController(
    text: widget.initial.testNumbers.split(',').join(', '),
  );

  @override
  void dispose() {
    _weekly.dispose();
    _marketing.dispose();
    _tests.dispose();
    super.dispose();
  }

  bool get _limitsOk => MessagingRules.limitsOk(
    int.tryParse(_weekly.text.trim()),
    int.tryParse(_marketing.text.trim()),
  );
  bool get _testsOk => MessagingRules.cleanTestNumbers(_tests.text) != null;

  MessagingRules _typed(MessagingRules saved) => saved.copyWith(
    quietFrom: _from,
    quietTo: _to,
    weeklyCap: int.tryParse(_weekly.text.trim()),
    weeklyMarketingCap: int.tryParse(_marketing.text.trim()),
    testNumbers: MessagingRules.cleanTestNumbers(_tests.text),
  );

  void _toast(MessagingRulesCubit cubit, bool ok, String done) {
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      message: ok ? done.tr() : (cubit.state.failure?.messageKey ?? 'errors.generic').tr(),
      tone: ok ? AppTone.success : AppTone.danger,
    );
  }

  Future<void> _save(MessagingRulesCubit cubit, MessagingRules saved) async =>
      _toast(cubit, await cubit.save(_typed(saved)), AutomationStrings.rulesSaved);

  Future<void> _pause(MessagingRulesCubit cubit, bool stop) async {
    if (stop) {
      final String? reason = await showAppReasonDialog(
        context,
        title: AutomationStrings.rulesStopReasonTitle.tr(),
        body: AutomationStrings.rulesStopAllDesc.tr(),
        presets: const <String>[],
        confirmLabel: AutomationStrings.rulesStopAll.tr(),
        cancelLabel: CommonStrings.cancel.tr(),
        typedLabel: AutomationStrings.rulesStopReason.tr(),
      );
      if (reason == null || !mounted) {
        return;
      }
      _toast(
        cubit,
        await cubit.setPaused(paused: true, reason: reason),
        AutomationStrings.rulesStopped,
      );
      return;
    }
    final bool ok = await showAppConfirm(
      context,
      title: AutomationStrings.rulesResumed.tr(),
      body: AutomationStrings.rulesResumeConfirm.tr(),
      confirmLabel: CommonStrings.save.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
    );
    if (ok && mounted) {
      _toast(cubit, await cubit.setPaused(paused: false), AutomationStrings.rulesResumed);
    }
  }

  Widget _readOnly(String label, String value, String help) => Row(
    spacing: AppSizes.s8,
    children: <Widget>[
      Expanded(
        child: AppInfoRow(label: label, value: value),
      ),
      AppInfoTip(title: label, body: help),
    ],
  );

  String _clock(int m) =>
      TimeInput.clock(m, amLabel: TimeStrings.am.tr(), pmLabel: TimeStrings.pm.tr());

  @override
  Widget build(BuildContext context) {
    final MessagingRulesCubit cubit = context.read<MessagingRulesCubit>();
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return BlocBuilder<MessagingRulesCubit, MessagingRulesState>(
      builder: (BuildContext context, MessagingRulesState s) {
        final MessagingRules saved = s.rules ?? widget.initial;
        final bool edit = cubit.canEdit;
        final bool valid = _limitsOk && _testsOk;
        final bool changed = _typed(saved) != saved;
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              if (edit) ...<Widget>[
                AppTimeField(
                  key: const ValueKey<String>('rules_quiet_from'),
                  value: _from,
                  label: AutomationStrings.rulesQuietFrom.tr(),
                  help: AutomationStrings.rulesQuietFromHelp.tr(),
                  onChanged: (int? m) => setState(() => _from = m ?? _from),
                ),
                AppTimeField(
                  key: const ValueKey<String>('rules_quiet_to'),
                  value: _to,
                  label: AutomationStrings.rulesQuietTo.tr(),
                  help: AutomationStrings.rulesQuietToHelp.tr(),
                  onChanged: (int? m) => setState(() => _to = m ?? _to),
                ),
                for (final (String key, TextEditingController ctl, String label, String help)
                    in <(String, TextEditingController, String, String)>[
                      (
                        'rules_weekly',
                        _weekly,
                        AutomationStrings.rulesWeekly,
                        AutomationStrings.rulesWeeklyHelp,
                      ),
                      (
                        'rules_marketing',
                        _marketing,
                        AutomationStrings.rulesMarketing,
                        AutomationStrings.rulesMarketingHelp,
                      ),
                    ])
                  AppTextField(
                    key: ValueKey<String>(key),
                    controller: ctl,
                    label: label.tr(),
                    help: help.tr(),
                    kind: AppTextFieldKind.number,
                    errorText: _limitsOk ? null : AutomationStrings.rulesLimitInvalid.tr(),
                    onChanged: (_) => setState(() {}),
                  ),
              ] else ...<Widget>[
                _readOnly(
                  AutomationStrings.termQuietHours.tr(),
                  '${_clock(saved.quietFrom)} – ${_clock(saved.quietTo)}',
                  AutomationStrings.rulesQuietFromHelp.tr(),
                ),
                _readOnly(
                  AutomationStrings.rulesWeekly.tr(),
                  '${saved.weeklyCap} · ${AutomationStrings.rulesMarketing.tr()} ${saved.weeklyMarketingCap}',
                  AutomationStrings.rulesWeeklyHelp.tr(),
                ),
              ],
              // What is saved right now, in words, whatever the two time boxes show.
              if (saved.quietFrom != saved.quietTo)
                Text(
                  AutomationStrings.rulesQuietSummary.tr(
                    args: <String>[_clock(saved.quietFrom), _clock(saved.quietTo)],
                  ),
                  key: const ValueKey<String>('rules_quiet_summary'),
                  style: t.body.copyWith(color: c.textSecondary),
                ),
              _readOnly(
                AutomationStrings.rulesCap.tr(),
                AutomationStrings.rulesCapValueEgp.tr(
                  args: <String>[
                    MessagingRules.usd(saved.dailySpendCapUsdMicro),
                    '${saved.capEgpApprox}',
                  ],
                ),
                '${AutomationStrings.rulesCapWhy.tr()} ${AutomationStrings.rulesCapHelp.tr()}',
              ),
              // Decision 2: the clinic owner only, here only.
              if (cubit.isOwner)
                Text(
                  AutomationStrings.rulesSpent.tr(
                    args: <String>[
                      MessagingRules.usd(saved.spendTodayUsdMicro),
                      MessagingRules.usd(saved.spendMonthUsdMicro),
                    ],
                  ),
                  key: const ValueKey<String>('rules_spent'),
                  style: t.caption.copyWith(color: c.textMuted),
                ),
              AppTextField(
                key: const ValueKey<String>('rules_test_numbers'),
                controller: _tests,
                label: AutomationStrings.rulesTestNumbers.tr(),
                help: AutomationStrings.rulesTestNumbersHelp.tr(),
                errorText: _testsOk ? null : AutomationStrings.rulesTestNumbersInvalid.tr(),
                enabled: edit,
                ltr: true,
                onChanged: (_) => setState(() {}),
              ),
              if (edit)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AppButton(
                    key: const ValueKey<String>('rules_save'),
                    label: CommonStrings.save.tr(),
                    isLoading: s.busy,
                    onPressed: valid && changed && !s.busy
                        ? () => unawaited(_save(cubit, saved))
                        : null,
                    disabledReason:
                        (valid ? AutomationStrings.rulesNoChanges : AutomationStrings.rulesFixFirst)
                            .tr(),
                  ),
                ),
              Container(height: 1, color: c.border),
              AppCheckbox(
                key: const ValueKey<String>('rules_stop_all'),
                value: saved.paused,
                label: AutomationStrings.rulesStopAll.tr(),
                description: AutomationStrings.rulesStopAllDesc.tr(),
                help: AutomationStrings.rulesStopAllHelp.tr(),
                onChanged: edit && !s.busy ? (bool v) => unawaited(_pause(cubit, v)) : null,
              ),
              if (saved.paused && (saved.pausedReason ?? '').isNotEmpty)
                Text(
                  AutomationStrings.rulesStoppedBecause.tr(args: <String>[saved.pausedReason!]),
                  style: t.caption.copyWith(color: c.danger),
                ),
              _readOnly(
                AutomationStrings.rulesRateNow.tr(),
                AutomationStrings.rulesRateNowValue.tr(
                  args: <String>['${MessagingRules.rateNowDaily}'],
                ),
                AutomationStrings.rulesRateNowHelp.tr(),
              ),
              if (!edit)
                Text(
                  AutomationStrings.rulesReadOnly.tr(),
                  style: t.caption.copyWith(color: c.textMuted),
                ),
            ],
          ),
        );
      },
    );
  }
}
