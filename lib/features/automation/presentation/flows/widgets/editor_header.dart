import 'dart:async';

import 'package:dartz/dartz.dart' hide State;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';
import 'package:synapse/features/automation/domain/rules/flow_rules.dart';
import 'package:synapse/features/automation/presentation/flows/manager/flow_editor_cubit.dart';
import 'package:synapse/features/automation/presentation/flows/test_run_sheet.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/editor_dialogs.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_settings_sheet.dart';

/// The flow editor's header (ui-contract "Header actions", "Versions"): name, kind and priority, state, versions,
/// Settings, Numbers, **Test on my number**, **Save**, **Activate** / **Pause**, **Emergency stop**; and the banners
/// of a refused activation and of people waiting on an older version.
class EditorHeader extends StatelessWidget {
  const EditorHeader({required this.cubit, required this.s, this.onCoach, super.key});

  final FlowEditorCubit cubit;
  final FlowEditorState s;

  /// Opens the coach in a sheet (narrow windows).
  final VoidCallback? onCoach;

  static void _toast(BuildContext context, Failure? f, String done) => AppToast.show(
    context,
    message: f == null ? done : f.messageKey.tr(),
    tone: f == null ? AppTone.success : AppTone.danger,
  );

  /// Back to the list; unsaved steps are asked about first.
  static Future<void> leave(BuildContext context, FlowEditorCubit cubit) async {
    if (cubit.state.dirty &&
        !await showAppConfirm(
          context,
          title: AutomationStrings.flowLeaveTitle.tr(),
          body: AutomationStrings.flowLeaveBody.tr(),
          confirmLabel: AutomationStrings.flowLeave.tr(),
          cancelLabel: CommonStrings.cancel.tr(),
          danger: true,
        )) {
      return;
    }
    if (context.mounted) {
      context.go(AppRoutes.automationFlows);
    }
  }

  static Future<void> save(BuildContext context, FlowEditorCubit cubit) async {
    final Failure? f = await cubit.save();
    if (context.mounted) {
      _toast(context, f, AutomationStrings.flowSaved.tr());
    }
  }

  static Future<void> activate(BuildContext context, FlowEditorCubit cubit) async {
    final FlowEditorState s = cubit.state;
    final FlowEntity? flow = s.data?.flow;
    if (flow == null) {
      return;
    }
    if (s.blocked) {
      await EditorDialogs.refused(context, s.problems, s.graph.numbers());
      return;
    }
    int? priority;
    if (flow.priority == FlowRules.defaultPriority && flow.state == FlowState.draft) {
      priority = await EditorDialogs.priority(context, flow.priority);
      if (priority == null) {
        return;
      }
    }
    final Failure? f = await cubit.activate(priority: priority);
    if (context.mounted) {
      _toast(context, f, AutomationStrings.flowActivated.tr());
    }
  }

  static Future<void> emergencyStop(
    BuildContext context,
    FlowEditorCubit cubit,
    FlowEntity flow,
  ) async {
    final String? reason = await EditorDialogs.emergencyStop(
      context,
      flow: flow.nameIn(context.locale.languageCode),
      inside: flow.insideNow,
    );
    if (reason == null || !context.mounted) {
      return;
    }
    final Failure? f = await cubit.emergencyStop(reason);
    if (context.mounted) {
      _toast(context, f, AutomationStrings.flowStopped.tr());
    }
  }

  static Future<void> movePeople(
    BuildContext context,
    FlowEditorCubit cubit,
    FlowEditorData d,
  ) async {
    final int to = d.flow.currentVersionNo ?? 0;
    final Map<String, String>? map = await EditorDialogs.movePeople(context, data: d, toNumber: to);
    if (map == null || d.olderId == null || d.flow.currentVersionId == null || !context.mounted) {
      return;
    }
    final Either<Failure, int> r = await cubit.migrate(
      MigrateRunsParams(
        flowId: d.flow.id,
        fromVersionId: d.olderId!,
        toVersionId: d.flow.currentVersionId!,
        map: map,
      ),
    );
    if (context.mounted) {
      r.fold(
        (Failure f) => _toast(context, f, ''),
        (int n) => _toast(context, null, AutomationStrings.flowMoved.counted(n)),
      );
    }
  }

  String _versions(FlowEditorData d) {
    final FlowEntity f = d.flow;
    final String? draft = f.draftVersionNo == null
        ? null
        : AutomationStrings.flowVersionDraft.tr(args: <String>['${f.draftVersionNo}']);
    final String? live = f.currentVersionNo == null
        ? null
        : AutomationStrings.flowVersionLive.counted(
            f.insideNow,
            args: <String>['${f.currentVersionNo}', '${f.insideNow}'],
          );
    return <String?>[draft, live].whereType<String>().join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final FlowEditorData? d = s.data;
    if (d == null) {
      return const SizedBox.shrink();
    }
    final FlowEntity f = d.flow;
    final bool manage = cubit.canManage;
    final String noRight = AutomationStrings.msgNoPermission.tr();
    final String? testBlocked = !manage
        ? noRight
        : !s.online
        ? AutomationStrings.msgNeedsInternet.tr()
        : d.testNumbers.isEmpty
        ? AutomationStrings.msgErrNoTestNumber.tr()
        : s.graph.isEmpty
        ? AutomationStrings.flowTestNoSteps.tr()
        : null;
    final bool active = f.state == FlowState.active;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppPageHeader(
          leading: AppIconButton(
            key: const ValueKey<String>('back_from_flow'),
            icon: AppIcons.back(context),
            tooltip: CommonStrings.back.tr(),
            onPressed: () => unawaited(leave(context, cubit)),
          ),
          title: f.nameIn(context.locale.languageCode),
          subtitle: _versions(d),
          help: AutomationStrings.flowEditorHelp.tr(),
          primaryAction: AppButton(
            key: const ValueKey<String>('flow_save'),
            label: (active ? AutomationStrings.flowSavePublish : AutomationStrings.flowSave).tr(),
            isLoading: s.busy,
            onPressed: manage && s.dirty && !s.busy && !(active && s.blocked)
                ? () => unawaited(save(context, cubit))
                : null,
            disabledReason: !manage
                ? noRight
                : (active && s.blocked && s.dirty)
                ? AutomationStrings.flowSaveBlocked.tr()
                : AutomationStrings.msgNothingChanged.tr(),
          ),
        ),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            AppStatusChip(
              label: '${FlowLabels.kind(f.kind)} · ${f.priority}',
              tone: FlowLabels.kindTone(f.kind),
            ),
            AppStatusChip(label: FlowLabels.state(f.state), tone: FlowLabels.stateTone(f.state)),
            AppButton(
              key: const ValueKey<String>('flow_settings'),
              label: AutomationStrings.flowSettings.tr(),
              icon: AppIcons.settings,
              variant: AppButtonVariant.ghost,
              onPressed: () => unawaited(
                showFlowSettingsSheet(context, flow: f, save: cubit.saveSettings, enabled: manage),
              ),
            ),
            AppButton(
              label: AutomationStrings.flowNumbers.tr(),
              icon: AppIcons.reports,
              variant: AppButtonVariant.ghost,
              onPressed: () => context.go(AppRoutes.automationFlowNumbers(f.id)),
            ),
            AppButton(
              key: const ValueKey<String>('flow_test'),
              label: AutomationStrings.flowTest.tr(),
              icon: AppIcons.send,
              variant: AppButtonVariant.secondary,
              shortcutHint: 'Ctrl+Shift+T',
              onPressed: testBlocked == null && !s.busy
                  ? () => unawaited(TestRun.start(context, cubit))
                  : null,
              disabledReason: testBlocked ?? AutomationStrings.msgSaving.tr(),
            ),
            if (active)
              AppButton(
                key: const ValueKey<String>('flow_pause'),
                label: AutomationStrings.flowPause.tr(),
                icon: AppIcons.paused,
                variant: AppButtonVariant.secondary,
                onPressed: manage && !s.busy
                    ? () => unawaited(
                        cubit.pause().then((Failure? x) {
                          if (context.mounted) {
                            _toast(context, x, AutomationStrings.flowPaused.tr());
                          }
                        }),
                      )
                    : null,
                disabledReason: manage ? AutomationStrings.msgSaving.tr() : noRight,
              )
            else if (f.state != FlowState.archived)
              AppButton(
                key: const ValueKey<String>('flow_activate'),
                label:
                    (f.state == FlowState.paused
                            ? AutomationStrings.flowResume
                            : AutomationStrings.flowActivate)
                        .tr(),
                icon: AppIcons.play,
                onPressed: manage && !s.busy && !s.graph.isEmpty
                    ? () => unawaited(activate(context, cubit))
                    : null,
                disabledReason: manage ? AutomationStrings.flowTestNoSteps.tr() : noRight,
              ),
            if (active)
              AppButton(
                key: const ValueKey<String>('flow_emergency_stop'),
                label: AutomationStrings.flowStop.tr(),
                icon: AppIcons.stop,
                variant: AppButtonVariant.danger,
                onPressed: manage && !s.busy
                    ? () => unawaited(emergencyStop(context, cubit, f))
                    : null,
                disabledReason: manage ? AutomationStrings.msgSaving.tr() : noRight,
              ),
            if (onCoach != null)
              AppButton(
                label: AutomationStrings.coachTitle.tr(),
                icon: AppIcons.coach,
                variant: AppButtonVariant.ghost,
                onPressed: onCoach,
              ),
          ],
        ),
        if (f.activationProblem != null)
          AppAlertStrip(
            tone: AppAlertTone.danger,
            message: AutomationStrings.flowRefusedBanner.tr(
              args: <String>[f.problemCodes.map(FlowLabels.problemCode).join(' · ')],
            ),
          ),
        if (d.olderId != null && manage)
          AppAlertStrip(
            message: AutomationStrings.flowOlderBanner.counted(
              d.versionById(d.olderId)?.peopleInside ?? 0,
              args: <String>[
                '${d.versionById(d.olderId)?.peopleInside ?? 0}',
                '${d.versionById(d.olderId)?.number ?? ''}',
              ],
            ),
            actionLabel: AutomationStrings.flowMove.tr(
              args: <String>['${f.currentVersionNo ?? ''}'],
            ),
            onAction: s.online ? () => unawaited(movePeople(context, cubit, d)) : null,
          ),
      ],
    );
  }
}
