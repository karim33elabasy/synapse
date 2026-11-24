import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_step_card.dart';
import 'package:synapse/core/widgets/app_template_status_chip.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/rules/flow_checks.dart';
import 'package:synapse/features/automation/domain/rules/flow_graph.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_labels.dart';

/// The steps of the flow editor (ui-contract "Flow editor"): one card per step, a branch's or split's two lanes
/// indented on the start side with a 2 px line, and **+ Add step** at the end of every lane. Plain steps reorder by
/// drag (press and hold) and by Move up / Move down.
class StepLanes extends StatelessWidget {
  const StepLanes({
    required this.data,
    required this.graph,
    required this.problems,
    required this.selectedId,
    required this.canEdit,
    required this.onOpen,
    required this.onAdd,
    required this.onMove,
    super.key,
  });

  final FlowEditorData data;
  final FlowGraph graph;
  final List<FlowProblem> problems;
  final String? selectedId;
  final bool canEdit;
  final ValueChanged<StepDraft> onOpen;
  final ValueChanged<AddPosition> onAdd;

  /// Moves a step up (true) or down (false).
  final void Function(String id, bool up) onMove;

  @override
  Widget build(BuildContext context) {
    final FlowLane root = graph.layout();
    return _Lane(lane: root, start: const AddPosition.start(), view: this);
  }

  AppStepProblem problemOf(String id) {
    AppStepProblem p = AppStepProblem.none;
    for (final FlowProblem x in problems) {
      if (x.stepId == id) {
        if (x.severity == CheckSeverity.block) {
          return AppStepProblem.block;
        }
        p = AppStepProblem.warn;
      }
    }
    return p;
  }

  Widget card(BuildContext context, LaneNode n, {bool drag = false}) {
    final StepDraft s = n.step;
    final String lang = context.locale.languageCode;
    final MessageTemplateEntity? t = s.kind == 'message'
        ? FlowLabels.template(
            data.templates,
            s.text(FlowStepsCols.templateId) ?? s.text(FlowStepsCols.sessionTemplateId),
          )
        : null;
    return AppStepCard(
      key: ValueKey<String>('step_${s.id}'),
      number: n.number,
      kind: AppStepKind.fromCode(s.kind),
      summary: FlowLabels.summary(s, data, lang),
      detail: FlowLabels.methodLine(s),
      chips: <Widget>[
        if (t != null)
          AppTemplateStatusChip(TemplateLabels.status(t.status), reason: t.statusReason),
      ],
      problem: problemOf(s.id),
      selected: s.id == selectedId,
      showDragHandle: drag,
      onPressed: () => onOpen(s),
      onMoveUp: canEdit && graph.canMoveUp(s.id) ? () => onMove(s.id, true) : null,
      onMoveDown: canEdit && graph.canMoveDown(s.id) ? () => onMove(s.id, false) : null,
    );
  }
}

class _Lane extends StatelessWidget {
  const _Lane({required this.lane, required this.start, required this.view});

  final FlowLane lane;

  /// Where a step goes when the lane is empty.
  final AddPosition start;
  final StepLanes view;

  @override
  Widget build(BuildContext context) {
    final List<LaneNode> plain = <LaneNode>[
      for (final LaneNode n in lane.nodes)
        if (n.step.isLinear) n,
    ];
    final LaneNode? last = lane.nodes.isEmpty ? null : lane.nodes.last;
    final LaneNode? tail = last != null && !last.step.isLinear ? last : null;
    final AppTypography t = context.type;
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (plain.isNotEmpty)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: plain.length,
            onReorder: (int from, int to) {
              if (!view.canEdit) {
                return;
              }
              final int target = to > from ? to - 1 : to;
              for (int i = 0; i < (target - from).abs(); i++) {
                view.onMove(plain[from].step.id, target < from);
              }
            },
            itemBuilder: (BuildContext context, int i) => Padding(
              key: ValueKey<String>('lane_${plain[i].step.id}'),
              padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
              child: view.canEdit
                  ? ReorderableDelayedDragStartListener(
                      index: i,
                      child: view.card(context, plain[i], drag: true),
                    )
                  : view.card(context, plain[i]),
            ),
          ),
        if (tail != null) ...<Widget>[
          view.card(context, tail),
          if (tail.step.isBranching) ...<Widget>[
            _branch(context, tail, first: true),
            _branch(context, tail, first: false),
          ],
          const SizedBox(height: AppSizes.s8),
        ],
        if (lane.jumpTo != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
            child: Text(
              AutomationStrings.flowContinuesAt.tr(
                args: <String>['${view.graph.numbers()[lane.jumpTo] ?? ''}'],
              ),
              style: t.caption.copyWith(color: c.textMuted),
            ),
          )
        else if (tail == null && view.canEdit)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              label: AutomationStrings.addStep.tr(),
              icon: AppIcons.add,
              variant: AppButtonVariant.ghost,
              onPressed: () => view.onAdd(last == null ? start : AddPosition.after(last.step.id)),
            ),
          ),
      ],
    );
  }

  Widget _branch(BuildContext context, LaneNode n, {required bool first}) {
    final AppColors c = context.colors;
    final bool split = n.step.kind == 'split';
    final String label = split
        ? (first ? AutomationStrings.laneA : AutomationStrings.laneB).tr()
        : (first ? AutomationStrings.laneYes : AutomationStrings.laneNo).tr();
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: AppSizes.s24, top: AppSizes.s8),
      child: Container(
        padding: const EdgeInsetsDirectional.only(start: AppSizes.s12),
        decoration: BoxDecoration(
          border: BorderDirectional(start: BorderSide(color: c.border, width: 2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4),
              child: Text(label, style: context.type.caption.copyWith(color: c.textSecondary)),
            ),
            _Lane(
              lane: (first ? n.first : n.second) ?? const FlowLane(),
              start: AddPosition.lane(n.step.id, elseSide: !first),
              view: view,
            ),
          ],
        ),
      ),
    );
  }
}
