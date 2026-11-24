import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_step_card.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/automation/domain/entities/flow_numbers.dart';
import 'package:synapse/features/automation/domain/entities/flow_run.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';
import 'package:synapse/features/automation/presentation/flows/manager/flow_numbers_cubit.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/editor_dialogs.dart';

/// The people inside a flow now (50 a page): person, step, next time, entered, **Stop for this person**.
class PeopleInsideTable extends StatelessWidget {
  const PeopleInsideTable({
    required this.numbers,
    required this.page,
    required this.flow,
    super.key,
  });

  final FlowNumbers numbers;
  final int page;
  final String flow;

  static Future<void> _stop(BuildContext context, FlowRunEntity r, String flow) async {
    final FlowNumbersCubit cubit = context.read<FlowNumbersCubit>();
    final String? reason = await EditorDialogs.stopPerson(
      context,
      person: r.contactName ?? '',
      flow: flow,
    );
    if (reason == null || !context.mounted) {
      return;
    }
    final Failure? f = await cubit.stop(r.id, reason);
    if (context.mounted) {
      AppToast.show(
        context,
        message: f == null ? AutomationStrings.flowPersonStopped.tr() : f.messageKey.tr(),
        tone: f == null ? AppTone.success : AppTone.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final FlowNumbers n = numbers;
    final FlowNumbersCubit cubit = context.read<FlowNumbersCubit>();
    final AppTypography t = context.type;
    final AppColors c = context.colors;
    if (n.inside.isEmpty) {
      return AppDescription(AutomationStrings.flowInsideEmpty.tr());
    }
    final int pages = (n.insideTotal / FlowNumbersParams.pageSize).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        SizedBox(
          height: (n.inside.length + 1) * AppSizes.s48,
          child: AppTable<FlowRunEntity>(
            items: n.inside,
            idOf: (FlowRunEntity r) => r.id,
            onOpen: (FlowRunEntity r) => context.go(AppRoutes.patient(r.contactId)),
            columns: <AppTableColumn<FlowRunEntity>>[
              AppTableColumn<FlowRunEntity>(
                label: AutomationStrings.flowColPerson.tr(),
                flex: 3,
                cell: (_, FlowRunEntity r) => Text(r.contactName ?? '—', style: t.bodyStrong),
              ),
              AppTableColumn<FlowRunEntity>(
                label: AutomationStrings.flowColStep.tr(),
                flex: 2,
                cell: (_, FlowRunEntity r) => Text(
                  '${r.stepNumber ?? '–'} · ${AppStepKind.fromCode(r.stepKind).word}',
                  style: t.body,
                ),
              ),
              AppTableColumn<FlowRunEntity>(
                label: AutomationStrings.flowColNext.tr(),
                flex: 2,
                cell: (_, FlowRunEntity r) => r.nextAt == null
                    ? Text(
                        AutomationStrings.flowNone.tr(),
                        style: t.body.copyWith(color: c.textMuted),
                      )
                    : AppDateText(r.nextAt!.toLocal(), withTime: true, style: t.body),
              ),
              AppTableColumn<FlowRunEntity>(
                label: AutomationStrings.flowColEnteredAt.tr(),
                flex: 2,
                cell: (_, FlowRunEntity r) => AppDateText(r.enteredAt.toLocal(), style: t.body),
              ),
              if (cubit.canStop)
                AppTableColumn<FlowRunEntity>(
                  label: AutomationStrings.flowColActions.tr(),
                  endAligned: true,
                  flex: 2,
                  cell: (BuildContext ctx, FlowRunEntity r) => AppButton(
                    label: AutomationStrings.flowStopPerson.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: () => unawaited(_stop(ctx, r, flow)),
                  ),
                ),
            ],
          ),
        ),
        if (pages > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: AppSizes.s8,
            children: <Widget>[
              AppIconButton(
                icon: AppIcons.chevronStart(context),
                tooltip: AutomationStrings.flowPagePrev.tr(),
                onPressed: page > 0 ? () => cubit.page(page - 1) : null,
              ),
              Text(
                AutomationStrings.flowPageOf.tr(args: <String>['${page + 1}', '$pages']),
                style: t.body,
              ),
              AppIconButton(
                icon: AppIcons.chevronEnd(context),
                tooltip: AutomationStrings.flowPageNext.tr(),
                onPressed: page + 1 < pages ? () => cubit.page(page + 1) : null,
              ),
            ],
          ),
      ],
    );
  }
}

/// One key figure of the flow screen, with its info tip.
class FlowFigure extends StatelessWidget {
  const FlowFigure({required this.label, required this.value, this.tip, super.key});

  final String label;
  final String value;
  final String? tip;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return SizedBox(
      width: AppSizes.coachPanel / 2,
      child: AppCard(
        padding: const EdgeInsets.all(AppSizes.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s4,
          children: <Widget>[
            Row(
              spacing: AppSizes.s4,
              children: <Widget>[
                Flexible(
                  child: Text(label, style: t.label.copyWith(color: c.textSecondary)),
                ),
                if (tip != null) AppInfoTip(body: tip!),
              ],
            ),
            Text(value, style: t.numeric(t.title)),
          ],
        ),
      ),
    );
  }
}
