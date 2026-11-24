import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_coach_panel.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/rules/flow_checks.dart';
import 'package:synapse/features/automation/domain/rules/flow_graph.dart';
import 'package:synapse/features/automation/presentation/flows/manager/flow_editor_cubit.dart';
import 'package:synapse/features/automation/presentation/flows/step_sheets/step_sheet.dart';
import 'package:synapse/features/automation/presentation/flows/test_run_sheet.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/editor_dialogs.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/editor_header.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/step_lanes.dart';

/// The flow editor (`/automation/flows/:id`, ui-contract "Flow editor"): steps (flexible) and the coach (360) side
/// by side from 1280 wide, the coach in a sheet below. Edits stay here until **Save** writes the draft (offline).
/// Keys: ↑ ↓ and Enter move between and open steps, Alt+↑ / Alt+↓ move the selected step, Ctrl+Enter adds a step
/// after it, Ctrl+Shift+T tests on my number.
class FlowEditorScreen extends StatelessWidget {
  const FlowEditorScreen({super.key});

  static Future<void> openStep(BuildContext context, StepDraft s) async {
    final FlowEditorCubit cubit = context.read<FlowEditorCubit>();
    final FlowEditorState st = cubit.state;
    final FlowEditorData? d = st.data;
    if (d == null) {
      return;
    }
    cubit.select(s.id);
    final StepSheetResult? r = await showStepSheet(
      context,
      step: s,
      number: st.graph.numbers()[s.id] ?? 0,
      data: d,
      canEdit: cubit.canManage,
      removes: st.graph.removedCount(s.id),
    );
    switch (r) {
      case StepChanged(:final StepDraft step):
        cubit.replace(step);
      case StepDeleted(:final String id):
        cubit.remove(id);
      case null:
        break;
    }
  }

  static Future<void> addStep(BuildContext context, AddPosition p) async {
    final FlowEditorCubit cubit = context.read<FlowEditorCubit>();
    final String? kind = await EditorDialogs.stepKind(
      context,
      allowTerminal: cubit.state.graph.canAddTerminal(p),
    );
    if (kind == null || !context.mounted) {
      return;
    }
    await openStep(context, cubit.add(kind, p));
  }

  static AppCoachPanel coach(BuildContext context, FlowEditorState s) {
    final Map<String, int> numbers = s.graph.numbers();
    final FlowEditorCubit cubit = context.read<FlowEditorCubit>();
    return AppCoachPanel(
      problems: <AppCoachProblem>[
        for (final FlowProblem p in s.problems)
          AppCoachProblem(
            text: EditorDialogs.line(p, numbers),
            blocks: p.severity == CheckSeverity.block,
            onShow: p.stepId == null || s.graph.steps[p.stepId] == null
                ? null
                : () => unawaited(openStep(context, s.graph.steps[p.stepId]!)),
          ),
      ],
      who: s.who == null
          ? null
          : AppCoachWho(
              now: s.who!.now,
              last30: s.who!.last30,
              confirmed: s.who!.confirmed,
              unknown: s.who!.unknown,
              none: s.who!.none,
              noPermission: s.who!.noPermission,
            ),
      whoOffline: !s.online,
      suggestions: <String>[if (cubit.state.dirty) AutomationStrings.flowUnsaved.tr()],
    );
  }

  Map<ShortcutActivator, VoidCallback> _keys(BuildContext context) {
    final FlowEditorCubit cubit = context.read<FlowEditorCubit>();
    String? sel() => cubit.state.selectedId;
    return <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): () {
        if (sel() != null) {
          cubit.moveUp(sel()!);
        }
      },
      const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): () {
        if (sel() != null) {
          cubit.moveDown(sel()!);
        }
      },
      const SingleActivator(LogicalKeyboardKey.enter, control: true): () {
        final String? id = sel();
        final StepDraft? s = id == null ? null : cubit.state.graph.steps[id];
        if (cubit.canManage) {
          unawaited(
            addStep(
              context,
              s != null && s.isLinear ? AddPosition.after(s.id) : const AddPosition.start(),
            ),
          );
        }
      },
      const SingleActivator(LogicalKeyboardKey.keyT, control: true, shift: true): () {
        final FlowEditorState s = cubit.state;
        if (s.online &&
            (s.data?.testNumbers.isNotEmpty ?? false) &&
            !s.graph.isEmpty &&
            cubit.canManage) {
          unawaited(TestRun.start(context, cubit));
        }
      },
      const SingleActivator(LogicalKeyboardKey.keyS, control: true): () {
        if (cubit.state.dirty) {
          unawaited(EditorHeader.save(context, cubit));
        }
      },
    };
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FlowEditorCubit, FlowEditorState>(
      builder: (BuildContext context, FlowEditorState s) {
        if (s.data == null) {
          return s.failure != null
              ? AppEmptyState(icon: AppIcons.automation, title: AutomationStrings.flowsError.tr())
              : const AppSkeleton(rows: 5);
        }
        final bool wide = MediaQuery.sizeOf(context).width >= AppSizes.bpDesktopWide;
        final FlowEditorCubit cubit = context.read<FlowEditorCubit>();
        final Widget steps = SingleChildScrollView(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24, end: AppSizes.s8),
          child: StepLanes(
            data: s.data!,
            graph: s.graph,
            problems: s.problems,
            selectedId: s.selectedId,
            canEdit: cubit.canManage,
            onOpen: (StepDraft x) => unawaited(openStep(context, x)),
            onAdd: (AddPosition p) => unawaited(addStep(context, p)),
            onMove: (String id, bool up) => up ? cubit.moveUp(id) : cubit.moveDown(id),
          ),
        );
        return CallbackShortcuts(
          bindings: _keys(context),
          child: FocusScope(
            autofocus: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                EditorHeader(
                  cubit: cubit,
                  s: s,
                  onCoach: wide
                      ? null
                      : () => unawaited(
                          showAppSideSheet<void>(
                            context,
                            width: AppSizes.coachPanel,
                            builder: (_) => BlocProvider<FlowEditorCubit>.value(
                              value: cubit,
                              child: Builder(
                                builder: (BuildContext ctx) => AppSideSheet(
                                  title: AutomationStrings.coachTitle.tr(),
                                  closeTooltip: CommonStrings.close.tr(),
                                  onCloseRequested: () => Navigator.of(ctx).pop(),
                                  child: coach(ctx, cubit.state),
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: AppSizes.s16),
                Expanded(
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSizes.s16,
                          children: <Widget>[
                            Expanded(child: steps),
                            SizedBox(
                              width: AppSizes.coachPanel,
                              child: SingleChildScrollView(child: coach(context, s)),
                            ),
                          ],
                        )
                      : steps,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
