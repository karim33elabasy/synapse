import 'dart:async';

import 'package:dartz/dartz.dart' hide State;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_step_card.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_run.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/editor_dialogs.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';
import 'package:synapse/features/patients/presentation/manager/patient_flows_cubit.dart';

/// "Flows" on the profile (specs/017 ui-contract "Profile"): live runs with their step and next time (**Stop**),
/// runs ended in the last 90 days with their reason, and **Enter into a flow…**. Without `automation.view` one line,
/// "In 2 flows". Shows nothing when the route gives no [PatientFlowsCubit].
class PatientFlowsSection extends StatelessWidget {
  const PatientFlowsSection({this.personName = '', super.key});

  final String personName;

  static PatientFlowsCubit? _cubit(BuildContext context) {
    try {
      return BlocProvider.of<PatientFlowsCubit>(context);
    } on Object {
      return null;
    }
  }

  static void _toast(BuildContext context, Failure? f, String done) => AppToast.show(
    context,
    message: f == null ? done : f.messageKey.tr(),
    tone: f == null ? AppTone.success : AppTone.danger,
  );

  Future<void> _enter(BuildContext context, PatientFlowsCubit cubit) async {
    final List<EditorOption> flows = await cubit.activeFlows();
    if (!context.mounted) {
      return;
    }
    final String lang = context.locale.languageCode;
    String? picked;
    final String? id = await showAppDialog<String>(
      context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter set) => AppDialog(
          title: AutomationStrings.flowEnterTitle.tr(args: <String>[personName]),
          body: AppSelect<String>(
            label: AutomationStrings.flowEnterField.tr(),
            help: AutomationStrings.flowEnterHelp.tr(),
            items: <String>[for (final EditorOption f in flows) f.id],
            labelOf: (String x) => flows.firstWhere((EditorOption f) => f.id == x).nameIn(lang),
            value: picked,
            placeholder: flows.isEmpty
                ? AutomationStrings.flowEnterNone.tr()
                : AutomationStrings.flowChoose.tr(),
            onChanged: (String x) => set(() => picked = x),
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            AppButton(
              key: const ValueKey<String>('flow_enter_confirm'),
              label: AutomationStrings.flowEnter.tr(),
              onPressed: picked == null ? null : () => Navigator.of(ctx).pop(picked),
              disabledReason: AutomationStrings.flowEnterPick.tr(),
            ),
          ],
        ),
      ),
    );
    if (id == null || !context.mounted) {
      return;
    }
    final Either<Failure, String> r = await cubit.enter(id);
    if (context.mounted) {
      r.fold(
        (Failure f) => _toast(context, f, ''),
        (String result) => result == 'entered' || result == 'waiting'
            ? _toast(
                context,
                null,
                (result == 'entered'
                        ? AutomationStrings.flowEntered
                        : AutomationStrings.flowEnterTomorrow)
                    .tr(),
              )
            : AppToast.show(
                context,
                message: AutomationStrings.flowEnterSkipped.tr(
                  args: <String>[FlowLabels.reason(result)],
                ),
                tone: AppTone.warning,
              ),
      );
    }
  }

  Future<void> _stop(BuildContext context, PatientFlowsCubit cubit, FlowRunEntity r) async {
    final String flow = r.flowName(context.locale.languageCode);
    final String? reason = await EditorDialogs.stopPerson(context, person: personName, flow: flow);
    if (reason == null || !context.mounted) {
      return;
    }
    final Failure? f = await cubit.stop(r.id, reason);
    if (context.mounted) {
      _toast(context, f, AutomationStrings.flowPersonStopped.tr());
    }
  }

  @override
  Widget build(BuildContext context) {
    final PatientFlowsCubit? cubit = _cubit(context);
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String lang = context.locale.languageCode;
    return BlocBuilder<PatientFlowsCubit, PatientFlowsState>(
      bloc: cubit,
      builder: (BuildContext context, PatientFlowsState s) {
        final PersonFlows p = s.flows;
        if (!cubit.canView) {
          return p.liveCount == 0
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
                  child: AppStatusChip(
                    label: AutomationStrings.flowInCount.counted(p.liveCount),
                    tone: AppTone.info,
                  ),
                );
        }
        final String offline = AutomationStrings.msgNeedsInternet.tr();
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
          child: AppSection(
            title: AutomationStrings.flowsTitle.tr(),
            icon: AppIcons.automation,
            help: AutomationStrings.flowProfileHelp.tr(),
            action: cubit.canEnter
                ? AppButton(
                    key: const ValueKey<String>('profile_enter_flow'),
                    label: AutomationStrings.flowEnterMenu.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: s.online ? () => unawaited(_enter(context, cubit)) : null,
                    disabledReason: offline,
                  )
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                if (p.live.isEmpty && p.ended.isEmpty)
                  Text(
                    AutomationStrings.flowProfileNone.tr(),
                    style: t.caption.copyWith(color: c.textMuted),
                  ),
                for (final FlowRunEntity r in p.live)
                  Row(
                    spacing: AppSizes.s8,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(r.flowName(lang), style: t.bodyStrong),
                            Text(
                              <String>[
                                AutomationStrings.flowAtStep.tr(
                                  args: <String>[
                                    '${r.stepNumber ?? '–'}',
                                    AppStepKind.fromCode(r.stepKind).word,
                                  ],
                                ),
                                if (r.nextAt != null)
                                  AutomationStrings.flowNextAt.tr(
                                    args: <String>[AppFormat.dateTime(r.nextAt!, lang)],
                                  ),
                              ].join(' · '),
                              style: t.caption.copyWith(color: c.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (cubit.canStop)
                        AppButton(
                          label: AutomationStrings.flowStopShort.tr(),
                          variant: AppButtonVariant.ghost,
                          onPressed: s.online ? () => unawaited(_stop(context, cubit, r)) : null,
                          disabledReason: offline,
                        ),
                    ],
                  ),
                for (final FlowRunEntity r in p.ended.take(10))
                  Text(
                    AutomationStrings.flowEndedLine.tr(
                      args: <String>[
                        r.flowName(lang),
                        FlowLabels.reason(r.endReason ?? r.status),
                        AppFormat.dateTime(r.endedAt ?? r.enteredAt, lang),
                      ],
                    ),
                    style: t.caption.copyWith(color: c.textMuted),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
