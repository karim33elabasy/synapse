import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/features/automation/domain/entities/next_step.dart';
import 'package:synapse/features/automation/presentation/next_steps/manager/next_steps_cubit.dart';

/// Automation › Next steps (`/automation/next-steps`, ui-contract "Next steps report", FR-037): each service and
/// diagnosis recorded in the period with how many times, whether a switched-on rule follows it, and the patients
/// with no next step, highest first; **Link to a flow** opens the rule editor on that event and item. From this PC's
/// synced data, so it works offline.
class NextStepsScreen extends StatelessWidget {
  const NextStepsScreen({super.key});

  static void _link(BuildContext context, NextStepRow r) =>
      context.go(AppRoutes.automationRuleFor(r.eventKey, r.itemId));

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NextStepsCubit, NextStepsState>(
      builder: (BuildContext context, NextStepsState s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPageHeader(
            title: AutomationStrings.nextHeader.tr(),
            help: AutomationStrings.nextHeaderHelp.tr(),
          ),
          AppDescription(AutomationStrings.nextDesc.tr()),
          const SizedBox(height: AppSizes.s12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppSegmented<int>(
              key: const ValueKey<String>('next_steps_period'),
              label: AutomationStrings.nextPeriod.tr(),
              help: AutomationStrings.nextPeriodHelp.tr(),
              segments: <AppSegment<int>>[
                for (final int d in NextStepsPeriod.days)
                  AppSegment<int>(
                    value: d,
                    label: AutomationStrings.flowLastDays.tr(args: <String>['$d']),
                  ),
              ],
              value: s.days,
              onChanged: context.read<NextStepsCubit>().period,
            ),
          ),
          const SizedBox(height: AppSizes.s16),
          Expanded(child: _body(context, s)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, NextStepsState s) {
    if (s.failure != null && s.rows.isEmpty) {
      return AppEmptyState(icon: AppIcons.automation, title: AutomationStrings.nextError.tr());
    }
    if (!s.loaded) {
      return const AppSkeleton(rows: 4);
    }
    if (s.rows.isEmpty) {
      return AppEmptyState(icon: AppIcons.automation, title: AutomationStrings.nextEmpty.tr());
    }
    final bool manage = context.read<NextStepsCubit>().canManage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (s.rows.every((NextStepRow r) => r.noNextStep == 0)) ...<Widget>[
          AppDescription(AutomationStrings.nextAllCovered.tr()),
          const SizedBox(height: AppSizes.s8),
        ],
        Expanded(
          child: AppTable<NextStepRow>(
            key: const ValueKey<String>('next_steps_table'),
            columns: _columns(context, manage),
            items: s.rows,
            idOf: (NextStepRow r) => '${r.itemId}:${r.isDiagnosis}',
            onOpen: (NextStepRow r) {
              if (manage && !r.hasRule) {
                _link(context, r);
              }
            },
          ),
        ),
      ],
    );
  }

  List<AppTableColumn<NextStepRow>> _columns(BuildContext context, bool manage) {
    final String lang = context.locale.languageCode;
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    Widget number(int n, {bool strong = false}) =>
        Text(n.toString(), style: t.numeric(strong && n > 0 ? t.bodyStrong : t.body));
    return <AppTableColumn<NextStepRow>>[
      AppTableColumn<NextStepRow>(
        label: AutomationStrings.nextColItem.tr(),
        flex: 3,
        cell: (_, NextStepRow r) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              r.nameIn(lang) ?? AutomationStrings.nextRemovedItem.tr(),
              style: t.bodyStrong,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              (r.isDiagnosis
                      ? AutomationStrings.nextKindDiagnosis
                      : AutomationStrings.nextKindService)
                  .tr(),
              style: t.caption.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      ),
      AppTableColumn<NextStepRow>(
        label: AutomationStrings.nextColDept.tr(),
        flex: 2,
        cell: (_, NextStepRow r) => Text(
          r.departmentIn(lang) ?? '',
          style: t.body,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      AppTableColumn<NextStepRow>(
        label: AutomationStrings.nextColRecorded.tr(),
        endAligned: true,
        cell: (_, NextStepRow r) => number(r.recorded),
      ),
      AppTableColumn<NextStepRow>(
        label: AutomationStrings.nextColRule.tr(),
        cell: (_, NextStepRow r) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppStatusChip(
            label: (r.hasRule ? AutomationStrings.nextRuleYes : AutomationStrings.nextRuleNo).tr(),
            tone: r.hasRule ? AppTone.success : AppTone.neutral,
            icon: r.hasRule ? AppIcons.check : null,
          ),
        ),
      ),
      AppTableColumn<NextStepRow>(
        label: AutomationStrings.nextColNoNext.tr(),
        flex: 2,
        endAligned: true,
        cell: (_, NextStepRow r) => number(r.noNextStep, strong: true),
      ),
      AppTableColumn<NextStepRow>(
        label: AutomationStrings.flowColActions.tr(),
        flex: 2,
        endAligned: true,
        cell: (BuildContext ctx, NextStepRow r) => r.hasRule
            ? const SizedBox.shrink()
            : Align(
                alignment: AlignmentDirectional.centerEnd,
                child: AppButton(
                  key: ValueKey<String>('next_link_${r.itemId}'),
                  label: AutomationStrings.nextLink.tr(),
                  variant: AppButtonVariant.soft,
                  onPressed: manage ? () => _link(ctx, r) : null,
                  disabledReason: AutomationStrings.nextNoManage.tr(),
                ),
              ),
      ),
    ];
  }
}
