import 'dart:async';

import 'package:dartz/dartz.dart' hide State;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/hairline/hairline_figure.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/rules/flow_rules.dart';
import 'package:synapse/features/automation/presentation/flows/manager/flows_cubit.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_settings_sheet.dart';
import 'package:synapse/features/automation/presentation/presets/widgets/save_preset_dialog.dart';

/// Automation › Flows (ui-contract "Flows list"): kind, priority, name, state with a problem mark, people inside,
/// entered and booked in 30 days (no spend: decision 2 keeps it to Settings and the admin console); Open,
/// Pause/Resume, Duplicate, Archive; **+ New flow**.
class FlowsList extends StatelessWidget {
  const FlowsList({super.key});

  static void open(BuildContext context, FlowEntity f) =>
      context.go(AppRoutes.automationFlow(f.id));

  static Future<void> create(BuildContext context) async {
    final FlowsCubit cubit = context.read<FlowsCubit>();
    final String? id = await showFlowSettingsSheet(
      context,
      save: cubit.create,
      enabled: cubit.canManage,
    );
    if (id != null && context.mounted) {
      context.go(AppRoutes.automationFlow(id));
    }
  }

  static Future<void> _act(
    BuildContext context,
    Future<Failure?> Function() run,
    String done,
  ) async {
    final Failure? f = await run();
    if (context.mounted) {
      AppToast.show(
        context,
        message: f == null ? done : f.messageKey.tr(),
        tone: f == null ? AppTone.success : AppTone.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final FlowsCubit cubit = context.read<FlowsCubit>();
    return BlocBuilder<FlowsCubit, FlowsState>(
      builder: (BuildContext context, FlowsState s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPageHeader(
            title: AutomationStrings.flowsTitle.tr(),
            help: AutomationStrings.flowsTitleHelp.tr(),
            primaryAction: cubit.canManage
                ? AppButton(
                    key: const ValueKey<String>('flow_new'),
                    label: AutomationStrings.flowNew.tr(),
                    icon: AppIcons.add,
                    onPressed: () => unawaited(create(context)),
                  )
                : null,
          ),
          AppDescription(AutomationStrings.flowsDesc.tr()),
          const SizedBox(height: AppSizes.s16),
          Expanded(child: _body(context, s)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, FlowsState s) {
    if (s.failure != null && s.flows.isEmpty) {
      return AppEmptyState(icon: AppIcons.automation, title: AutomationStrings.flowsError.tr());
    }
    if (!s.loaded) {
      return const AppSkeleton(rows: 4);
    }
    if (s.flows.isEmpty) {
      return AppEmptyState(
        icon: AppIcons.automation,
        figure: HairlineFigureKind.hub,
        title: AutomationStrings.flowsEmpty.tr(),
        body: AutomationStrings.flowsEmptyBody.tr(),
        action: context.read<FlowsCubit>().canManage
            ? AppButton(
                key: const ValueKey<String>('flow_empty_new'),
                label: AutomationStrings.flowNew.tr(),
                icon: AppIcons.add,
                onPressed: () => unawaited(create(context)),
              )
            : null,
      );
    }
    return AppTable<FlowEntity>(
      columns: _columns(context),
      items: s.flows,
      idOf: (FlowEntity f) => f.id,
      onOpen: (FlowEntity f) => open(context, f),
    );
  }

  List<AppTableColumn<FlowEntity>> _columns(BuildContext context) {
    final String lang = context.locale.languageCode;
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final FlowsCubit cubit = context.read<FlowsCubit>();
    Widget number(int n) => Text(n.toString(), style: t.numeric(t.body));
    return <AppTableColumn<FlowEntity>>[
      AppTableColumn<FlowEntity>(
        label: AutomationStrings.flowColKind.tr(),
        minWidth: 96,
        cell: (_, FlowEntity f) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppStatusChip(label: FlowLabels.kind(f.kind), tone: FlowLabels.kindTone(f.kind)),
        ),
      ),
      AppTableColumn<FlowEntity>(
        label: GrowthStrings.groupLabel.tr(),
        minWidth: 110,
        flex: 2,
        cell: (_, FlowEntity f) => Text(
          FlowLabels.reportGroup(f.reportGroup),
          style: t.body,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      AppTableColumn<FlowEntity>(
        label: AutomationStrings.flowColPriority.tr(),
        minWidth: 84,
        cell: (_, FlowEntity f) => Row(
          spacing: AppSizes.s4,
          children: <Widget>[
            number(f.priority),
            AppInfoTip(body: AutomationStrings.flowPriorityTip.tr()),
          ],
        ),
      ),
      AppTableColumn<FlowEntity>(
        label: AutomationStrings.flowColName.tr(),
        minWidth: 200,
        flex: 4,
        cell: (_, FlowEntity f) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(f.nameIn(lang), style: t.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (f.hasProblem)
              Text(
                f.activationProblem != null
                    ? AutomationStrings.flowProblemRefused.tr()
                    : AutomationStrings.flowProblemTemplate.tr(),
                style: t.caption.copyWith(color: c.danger),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
      AppTableColumn<FlowEntity>(
        label: AutomationStrings.flowColState.tr(),
        minWidth: 110,
        flex: 2,
        cell: (_, FlowEntity f) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppStatusChip(
            label: FlowLabels.state(f.state),
            tone: f.hasProblem ? AppTone.danger : FlowLabels.stateTone(f.state),
            icon: f.hasProblem ? AppIcons.warning : null,
          ),
        ),
      ),
      AppTableColumn<FlowEntity>(
        label: AutomationStrings.flowColInside.tr(),
        minWidth: 100,
        endAligned: true,
        cell: (_, FlowEntity f) => number(f.insideNow),
      ),
      AppTableColumn<FlowEntity>(
        label: AutomationStrings.flowColEntered.tr(),
        minWidth: 96,
        endAligned: true,
        cell: (_, FlowEntity f) => number(f.entered30),
      ),
      AppTableColumn<FlowEntity>(
        label: AutomationStrings.flowColBooked.tr(),
        minWidth: 96,
        endAligned: true,
        cell: (_, FlowEntity f) => number(f.booked30),
      ),
      if (cubit.canManage)
        AppTableColumn<FlowEntity>(
          label: AutomationStrings.flowColActions.tr(),
          minWidth: 120,
          flex: 2,
          endAligned: true,
          cell: (BuildContext ctx, FlowEntity f) => _actions(ctx, cubit, f),
        ),
    ];
  }

  Widget _actions(BuildContext context, FlowsCubit cubit, FlowEntity f) {
    final bool active = f.state == FlowState.active;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        if (active || f.state == FlowState.paused)
          AppIconButton(
            icon: active ? AppIcons.paused : AppIcons.play,
            tooltip: (active ? AutomationStrings.flowPause : AutomationStrings.flowResume).tr(),
            onPressed: () => unawaited(
              _act(
                context,
                () => cubit.setState(f, active ? FlowState.paused : FlowState.active),
                (active ? AutomationStrings.flowPaused : AutomationStrings.flowActivated).tr(),
              ),
            ),
          ),
        if (cubit.canSavePreset)
          AppIconButton(
            key: ValueKey<String>('flow_save_preset_${f.id}'),
            icon: AppIcons.saved,
            tooltip: AutomationStrings.presetsSaveAs.tr(),
            onPressed: () => unawaited(_savePreset(context, cubit, f)),
          ),
        AppIconButton(
          icon: AppIcons.copy,
          tooltip: AutomationStrings.flowDuplicate.tr(),
          onPressed: () => unawaited(_duplicate(context, cubit, f)),
        ),
        if (f.state != FlowState.archived)
          AppIconButton(
            icon: AppIcons.archived,
            tooltip: FlowRules.canArchive(f)
                ? AutomationStrings.flowArchive.tr()
                : AutomationStrings.flowArchivePeople.tr(),
            onPressed: FlowRules.canArchive(f)
                ? () => unawaited(
                    _act(
                      context,
                      () => cubit.setState(f, FlowState.archived),
                      AutomationStrings.flowArchived.tr(),
                    ),
                  )
                : null,
          ),
      ],
    );
  }

  Future<void> _savePreset(BuildContext context, FlowsCubit cubit, FlowEntity f) async {
    final int? version = await showSavePresetDialog(context, flow: f, save: cubit.saveAsPreset);
    if (version != null && context.mounted) {
      AppToast.show(
        context,
        message: AutomationStrings.presetsSaved.tr(args: <String>['$version']),
        tone: AppTone.success,
      );
    }
  }

  Future<void> _duplicate(BuildContext context, FlowsCubit cubit, FlowEntity f) async {
    final Either<Failure, String> r = await cubit.duplicate(f, AutomationStrings.flowCopyWord.tr());
    if (!context.mounted) {
      return;
    }
    r.fold(
      (Failure x) => AppToast.show(context, message: x.messageKey.tr(), tone: AppTone.danger),
      (String id) => context.go(AppRoutes.automationFlow(id)),
    );
  }
}
