import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_numbers.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/rules/flow_check_input.dart';
import 'package:synapse/features/automation/domain/rules/flow_checks.dart';
import 'package:synapse/features/automation/domain/rules/flow_graph.dart';
import 'package:synapse/features/automation/domain/rules/flow_suggestions.dart';

// The coach's suggestions from the numbers (T041) and what it reads from the editor (T040).
MessageTemplateEntity _t(
  String id,
  int version,
  TemplateStatus status, {
  String language = 'ar',
  TemplateKind kind = TemplateKind.template,
}) => MessageTemplateEntity(
  id: id,
  key: 'remind',
  version: version,
  kind: kind,
  language: language,
  body: 'Hello',
  status: status,
  category: kind == TemplateKind.template ? TemplateCategory.utility : null,
);

void main() {
  test('A/B: the side with more bookings wins once both have 50 people; replies break a tie', () {
    const SplitSide a = SplitSide(side: 'a', entered: 60, replied: 30, booked: 12);
    const SplitSide b = SplitSide(side: 'b', entered: 50, replied: 30, booked: 5);
    final FlowSuggestion x = FlowSuggestions.of(const <StepNumbers>[], const <SplitSide>[
      a,
      b,
    ]).single;
    expect(x.kind, FlowSuggestionKind.abWinner);
    expect(
      <Object?>[x.winner, x.winnerBooked, x.loserBooked, x.loserReplied],
      <Object?>['a', 20, 10, 60],
    );
    expect(
      FlowSuggestions.of(const <StepNumbers>[], const <SplitSide>[
        a,
        SplitSide(side: 'b', entered: 49, booked: 40),
      ]),
      isEmpty,
      reason: 'under 50 on a side says nothing',
    );
    expect(
      FlowSuggestions.of(const <StepNumbers>[], const <SplitSide>[
        SplitSide(side: 'a', entered: 50, replied: 10, booked: 5),
        SplitSide(side: 'b', entered: 100, replied: 30, booked: 10),
      ]).single.winner,
      'b',
    );
  });

  test('a drop-off of 40% and a message read by 80% with almost no replies', () {
    final List<FlowSuggestion> s = FlowSuggestions.of(const <StepNumbers>[
      StepNumbers(
        stepKey: 'm1',
        kind: 'message',
        entered: 50,
        sent: 30,
        failed: 10,
        expired: 5,
        skipped: <String, int>{'do_not_message': 5},
      ),
      StepNumbers(stepKey: 'm2', kind: 'message', entered: 40, sent: 40, read: 34, replied: 1),
      StepNumbers(stepKey: 'm3', kind: 'message', entered: 40, sent: 40, read: 34, replied: 4),
      StepNumbers(stepKey: 'w1', kind: 'wait', entered: 50, failed: 40),
      StepNumbers(stepKey: 'm4', kind: 'message', entered: 10, failed: 9),
    ], const <SplitSide>[]);
    expect(s.map((FlowSuggestion x) => '${x.kind.name}:${x.stepKey}:${x.percent}'), <String>[
      'dropOff:m1:40',
      'readNoReply:m2:85',
    ]);
  });

  test('an archived version replaced by an approved one is sendable, like the server', () {
    final FlowEditorData d = FlowEditorData(
      flow: const FlowEntity(id: 'f1', key: 'f1'),
      templates: <MessageTemplateEntity>[_t('v2', 2, TemplateStatus.approved)],
      archivedTemplates: <MessageTemplateEntity>[_t('v1', 1, TemplateStatus.archived)],
    );
    expect(FlowCheckInputs.template(d.archivedTemplates.single, d).sendable, isTrue);
    expect(
      FlowCheckInputs.template(_t('en1', 1, TemplateStatus.draft, language: 'en'), d).sendable,
      isFalse,
    );
  });

  test('the cost reads each message step; the fix adds a ready fallback', () {
    const StepDraft m1 = StepDraft(
      id: 'm1',
      key: 'm1',
      kind: 'message',
      next: 'm2',
      fields: <String, Object?>{'method': 'sms', 'template_id': 'v2'},
    );
    const StepDraft m2 = StepDraft(
      id: 'm2',
      key: 'm2',
      kind: 'message',
      fields: <String, Object?>{'method': 'wa_auto', 'template_id': 'nope'},
    );
    final FlowEditorData d = FlowEditorData(
      flow: const FlowEntity(id: 'f1', key: 'f1', kind: FlowKind.sales),
      templates: <MessageTemplateEntity>[_t('v2', 2, TemplateStatus.approved)],
    );
    const FlowGraph g = FlowGraph(firstId: 'm1', steps: <String, StepDraft>{'m1': m1, 'm2': m2});
    final List<String> lines = <String>[
      for (final c in FlowCheckInputs.costSteps(d, g, const <FlowProblem>[
        FlowProblem(FlowCheckCode.afterFreeWindow, 'm2'),
      ]))
        '${c.stepId}:${c.category}:${c.byHand}:${c.insideFreeWindow}',
    ];
    expect(lines, <String>['m1:utility:true:true', 'm2:service:false:false']);
    final (StepDraft fixed, String method) = FlowCheckInputs.withReadyFallback(m1, d);
    expect(<Object?>[method, fixed.text('fallback1')], <Object?>['wa_manual', 'wa_manual']);
    expect(FlowCheckInputs.withReadyFallback(m2, d).$2, 'call_task');
  });
}
