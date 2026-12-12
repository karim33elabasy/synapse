import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/automation/domain/entities/flow_run.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/editor_dialogs.dart';
import 'package:synapse/features/patients/presentation/manager/patient_flows_cubit.dart';

/// The Inbox thread's flow chips (specs/017 T032, ui-contract "Inbox"): "In: 72-hour race · step 3" for each flow
/// the person is inside, with **Stop** (a reason, online). Members without `automation.view` see "In 2 flows".
/// Nothing when the person is in no flow. Made per person by the route, with its own [PatientFlowsCubit].
class PersonFlowChips extends StatelessWidget {
  const PersonFlowChips({required this.create, this.personName = '', super.key});

  final PatientFlowsCubit Function() create;
  final String personName;

  Future<void> _stop(BuildContext context, PatientFlowsCubit cubit, FlowRunEntity r) async {
    final String flow = r.flowName(context.locale.languageCode);
    final String? reason = await EditorDialogs.stopPerson(context, person: personName, flow: flow);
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
    return BlocProvider<PatientFlowsCubit>(
      create: (_) => create()..start(),
      child: BlocBuilder<PatientFlowsCubit, PatientFlowsState>(
        builder: (BuildContext context, PatientFlowsState s) {
          final PatientFlowsCubit cubit = context.read<PatientFlowsCubit>();
          final PersonFlows p = s.flows;
          if (!cubit.canView) {
            return p.liveCount == 0
                ? const SizedBox.shrink()
                : AppStatusChip(
                    label: AutomationStrings.flowInCount.counted(p.liveCount),
                    tone: AppTone.info,
                  );
          }
          if (p.live.isEmpty) {
            return const SizedBox.shrink();
          }
          final String lang = context.locale.languageCode;
          return Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              for (final FlowRunEntity r in p.live) ...<Widget>[
                AppStatusChip(
                  key: ValueKey<String>('inbox_flow_${r.id}'),
                  label: AutomationStrings.inboxFlowChip.tr(
                    args: <String>[r.flowName(lang), '${r.stepNumber ?? '–'}'],
                  ),
                  tone: AppTone.info,
                ),
                if (cubit.canStop)
                  AppButton(
                    key: ValueKey<String>('inbox_flow_stop_${r.id}'),
                    label: AutomationStrings.flowStopShort.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: s.online ? () => unawaited(_stop(context, cubit, r)) : null,
                    disabledReason: AutomationStrings.msgNeedsInternet.tr(),
                  ),
              ],
              AppInfoTip(body: AutomationStrings.inboxFlowChipTip.tr()),
            ],
          );
        },
      ),
    );
  }
}
