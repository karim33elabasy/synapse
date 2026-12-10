import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/presentation/rules/manager/rules_cubit.dart';
import 'package:synapse/features/automation/presentation/rules/widgets/rule_labels.dart';
import 'package:synapse/features/automation/presentation/rules/widgets/rule_sheet.dart';

/// Automation › Rules (`/automation/rules`, ui-contract "Rules"): name, event, conditions, actions, priority, state
/// and fires of 30 days; the editor in a side sheet. Works offline; the preview needs the internet.
class RulesScreen extends StatefulWidget {
  const RulesScreen({this.eventKey, this.itemId, super.key});

  /// From **Link to a flow** of the next-steps report (`?event=…&item=…`): a new rule opens prefilled once.
  final String? eventKey;
  final String? itemId;

  static Future<void> open(
    BuildContext context, [
    RuleEntity? rule,
    String? eventKey,
    String? itemId,
  ]) {
    final RulesCubit cubit = context.read<RulesCubit>();
    return showAppSideSheet<void>(
      context,
      width: AppSizes.sheetMedium,
      builder: (_) => BlocProvider<RulesCubit>.value(
        value: cubit,
        child: RuleSheet(
          key: ValueKey<String?>(rule?.id),
          rule: rule,
          eventKey: eventKey,
          itemId: itemId,
        ),
      ),
    );
  }

  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends State<RulesScreen> {
  @override
  void initState() {
    super.initState();
    final String? event = widget.eventKey;
    if (event != null && context.read<RulesCubit>().canManage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(RulesScreen.open(context, null, event, widget.itemId));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => const _RulesPage();
}

class _RulesPage extends StatelessWidget {
  const _RulesPage();

  static Future<void> open(BuildContext context, [RuleEntity? rule]) =>
      RulesScreen.open(context, rule);

  static Future<void> _toggle(BuildContext context, RuleEntity r) async {
    final bool on = r.state == RuleState.active;
    final Failure? f = await context.read<RulesCubit>().setState(
      r,
      on ? RuleState.paused : RuleState.active,
    );
    if (context.mounted) {
      AppToast.show(
        context,
        message:
            f?.messageKey.tr() ??
            (on ? AutomationStrings.rulePaused : AutomationStrings.ruleActivated).tr(),
        tone: f == null ? AppTone.success : AppTone.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final RulesCubit cubit = context.read<RulesCubit>();
    return BlocBuilder<RulesCubit, RulesState>(
      builder: (BuildContext context, RulesState s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPageHeader(
            title: AutomationStrings.ruleTitle.tr(),
            help: AutomationStrings.ruleTitleHelp.tr(),
            primaryAction: cubit.canManage
                ? AppButton(
                    key: const ValueKey<String>('rule_new'),
                    label: AutomationStrings.ruleNew.tr(),
                    icon: AppIcons.add,
                    onPressed: () => unawaited(open(context)),
                  )
                : null,
          ),
          AppDescription(AutomationStrings.ruleDesc.tr()),
          const SizedBox(height: AppSizes.s16),
          Expanded(child: _body(context, s)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, RulesState s) {
    if (s.failure != null && s.rules.isEmpty) {
      return AppEmptyState(icon: AppIcons.automation, title: AutomationStrings.ruleError.tr());
    }
    if (!s.loaded) {
      return const AppSkeleton(rows: 4);
    }
    if (s.rules.isEmpty) {
      return AppEmptyState(
        icon: AppIcons.automation,
        title: AutomationStrings.ruleEmpty.tr(),
        body: AutomationStrings.ruleEmptyBody.tr(),
        action: context.read<RulesCubit>().canManage
            ? AppButton(
                key: const ValueKey<String>('rule_empty_new'),
                label: AutomationStrings.ruleNew.tr(),
                icon: AppIcons.add,
                onPressed: () => unawaited(open(context)),
              )
            : null,
      );
    }
    return AppTable<RuleEntity>(
      columns: _columns(context, s),
      items: s.rules,
      idOf: (RuleEntity r) => r.id,
      onOpen: (RuleEntity r) => unawaited(open(context, r)),
    );
  }

  List<AppTableColumn<RuleEntity>> _columns(BuildContext context, RulesState s) {
    final String lang = context.locale.languageCode;
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final bool manage = context.read<RulesCubit>().canManage;
    Widget line(String text, {Color? color}) => Text(
      text,
      style: t.body.copyWith(color: color),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    return <AppTableColumn<RuleEntity>>[
      AppTableColumn<RuleEntity>(
        label: AutomationStrings.ruleColName.tr(),
        flex: 3,
        cell: (_, RuleEntity r) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(r.nameIn(lang), style: t.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (r.activationProblem != null)
              Text(
                RuleLabels.problem(r.activationProblem),
                style: t.caption.copyWith(color: c.danger),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
      AppTableColumn<RuleEntity>(
        label: AutomationStrings.ruleColWhen.tr(),
        flex: 3,
        cell: (_, RuleEntity r) => line(RuleLabels.event(r, s.options, lang)),
      ),
      AppTableColumn<RuleEntity>(
        label: AutomationStrings.ruleColIf.tr(),
        flex: 2,
        cell: (_, RuleEntity r) =>
            line(RuleLabels.conditions(r.conditions), color: c.textSecondary),
      ),
      AppTableColumn<RuleEntity>(
        label: AutomationStrings.ruleColDo.tr(),
        flex: 4,
        cell: (_, RuleEntity r) => line(
          <String>[
            for (final RuleAction a in r.actions) RuleLabels.action(a, s.options, lang),
          ].join(' · '),
        ),
      ),
      AppTableColumn<RuleEntity>(
        label: AutomationStrings.ruleColPriority.tr(),
        endAligned: true,
        cell: (_, RuleEntity r) => Text(r.priority.toString(), style: t.numeric(t.body)),
      ),
      AppTableColumn<RuleEntity>(
        label: AutomationStrings.ruleColState.tr(),
        flex: 2,
        cell: (_, RuleEntity r) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppStatusChip(
            label: RuleLabels.state(r.state),
            tone: r.activationProblem != null ? AppTone.danger : RuleLabels.stateTone(r.state),
            icon: r.activationProblem != null ? AppIcons.warning : null,
          ),
        ),
      ),
      AppTableColumn<RuleEntity>(
        label: AutomationStrings.ruleColFired.tr(),
        endAligned: true,
        cell: (_, RuleEntity r) => Text(r.fired30d.toString(), style: t.numeric(t.body)),
      ),
      if (manage)
        AppTableColumn<RuleEntity>(
          label: AutomationStrings.flowColActions.tr(),
          endAligned: true,
          cell: (BuildContext ctx, RuleEntity r) => r.state == RuleState.draft
              ? const SizedBox.shrink()
              : Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AppIconButton(
                    icon: r.state == RuleState.active ? AppIcons.paused : AppIcons.play,
                    tooltip:
                        (r.state == RuleState.active
                                ? AutomationStrings.rulePause
                                : AutomationStrings.ruleResume)
                            .tr(),
                    onPressed: () => unawaited(_toggle(ctx, r)),
                  ),
                ),
        ),
    ];
  }
}
