import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/rules/flow_graph.dart';

StepDraft _s(String id, String kind) => StepDraft(id: id, key: 'k_$id', kind: kind);

void main() {
  // message → wait → message, the story's three-step flow.
  FlowGraph three() => const FlowGraph()
      .add(_s('m1', 'message'), const AddPosition.start())
      .add(_s('w', 'wait'), const AddPosition.after('m1'))
      .add(_s('m2', 'message'), const AddPosition.after('w'));

  test('steps are added in order and numbered in reading order', () {
    final FlowGraph g = three();
    expect(g.firstId, 'm1');
    expect(g.ordered().map((StepDraft s) => s.id), <String>['m1', 'w', 'm2']);
    expect(g.numbers(), <String, int>{'m1': 1, 'w': 2, 'm2': 3});
  });

  test('a branch takes what followed into its yes lane; each lane grows on its own', () {
    final FlowGraph g = three()
        .add(_s('b', 'branch'), const AddPosition.after('m1'))
        .add(_s('e', 'end'), const AddPosition.lane('b', elseSide: true));
    expect(g.steps['b']!.next, 'w');
    expect(g.steps['b']!.elseId, 'e');
    final FlowLane root = g.layout();
    expect(root.nodes.map((LaneNode n) => n.step.id), <String>['m1', 'b']);
    expect(root.nodes.last.first!.nodes.map((LaneNode n) => n.step.id), <String>['w', 'm2']);
    expect(root.nodes.last.second!.nodes.single.step.id, 'e');
  });

  test('moving a plain step keeps the chain whole', () {
    final FlowGraph g = three().moveUp('m2');
    expect(g.ordered().map((StepDraft s) => s.id), <String>['m1', 'm2', 'w']);
    expect(g.moveDown('m2').ordered().map((StepDraft s) => s.id), <String>['m1', 'w', 'm2']);
    expect(three().canMoveUp('m1'), isFalse);
  });

  test('removing a plain step closes the gap; removing a branch takes its lanes', () {
    expect(three().remove('w').ordered().map((StepDraft s) => s.id), <String>['m1', 'm2']);
    final FlowGraph b = three().add(_s('b', 'branch'), const AddPosition.after('m1'));
    expect(b.removedCount('b'), 3);
    expect(b.remove('b').ordered().map((StepDraft s) => s.id), <String>['m1']);
  });

  test('a step that ends the flow is only offered at the end of a lane', () {
    expect(three().canAddTerminal(const AddPosition.after('w')), isFalse);
    expect(three().canAddTerminal(const AddPosition.after('m2')), isTrue);
  });
}
