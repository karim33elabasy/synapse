import 'package:equatable/equatable.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';

/// A lane of the editor: steps one under another. A branch or split ends its lane and opens two lanes of its own;
/// [jumpTo] says the lane goes on at a step shown elsewhere (a flow made by a preset may join two lanes).
class FlowLane extends Equatable {
  const FlowLane({this.nodes = const <LaneNode>[], this.jumpTo});

  final List<LaneNode> nodes;
  final String? jumpTo;

  @override
  List<Object?> get props => <Object?>[nodes, jumpTo];
}

/// One step in a lane with its number and, for a branch or split, its two lanes.
class LaneNode extends Equatable {
  const LaneNode({required this.step, required this.number, this.first, this.second});

  final StepDraft step;
  final int number;
  final FlowLane? first;
  final FlowLane? second;

  @override
  List<Object?> get props => <Object?>[step, number, first, second];
}

/// Where a new step goes: after a step, at the start of a branch's lane, or at the start of the flow.
class AddPosition extends Equatable {
  const AddPosition.after(String this.afterId) : parentId = null, elseSide = false;

  const AddPosition.lane(String this.parentId, {required this.elseSide}) : afterId = null;

  const AddPosition.start() : afterId = null, parentId = null, elseSide = false;

  final String? afterId;
  final String? parentId;
  final bool elseSide;

  @override
  List<Object?> get props => <Object?>[afterId, parentId, elseSide];
}

/// The steps of a version as a graph (first step, links by id) and the edits of the editor. Pure and immutable:
/// every edit returns a new graph.
class FlowGraph extends Equatable {
  const FlowGraph({this.firstId, this.steps = const <String, StepDraft>{}});

  final String? firstId;
  final Map<String, StepDraft> steps;

  bool get isEmpty => firstId == null || steps[firstId] == null;

  /// The steps in reading order (depth first: a branch's "yes" lane before its "no" lane), each once.
  List<StepDraft> ordered() {
    final List<StepDraft> out = <StepDraft>[];
    final Set<String> seen = <String>{};
    void walk(String? id) {
      while (id != null && steps[id] != null && seen.add(id)) {
        final StepDraft s = steps[id]!;
        out.add(s);
        if (s.isBranching) {
          walk(s.next);
          walk(s.elseId);
          return;
        }
        id = s.isTerminal ? null : s.next;
      }
    }

    walk(firstId);
    return out;
  }

  /// The number shown on each step (1, 2, 3… in reading order).
  Map<String, int> numbers() => <String, int>{
    for (final (int i, StepDraft s) in ordered().indexed) s.id: i + 1,
  };

  /// The lanes the editor draws.
  FlowLane layout() {
    final Map<String, int> n = numbers();
    final Set<String> shown = <String>{};
    FlowLane lane(String? id) {
      final List<LaneNode> nodes = <LaneNode>[];
      while (id != null && steps[id] != null) {
        if (!shown.add(id)) {
          return FlowLane(nodes: nodes, jumpTo: id);
        }
        final StepDraft s = steps[id]!;
        if (s.isBranching) {
          nodes.add(
            LaneNode(step: s, number: n[s.id] ?? 0, first: lane(s.next), second: lane(s.elseId)),
          );
          return FlowLane(nodes: nodes);
        }
        nodes.add(LaneNode(step: s, number: n[s.id] ?? 0));
        id = s.isTerminal ? null : s.next;
      }
      return FlowLane(nodes: nodes);
    }

    return lane(firstId);
  }

  /// Where a step can be added at [p]: anything at the end of a lane; in the middle of a lane not a step that ends
  /// the flow (the steps after it would be lost).
  bool canAddTerminal(AddPosition p) => _continuation(p) == null;

  String? _continuation(AddPosition p) {
    if (p.afterId != null) {
      final StepDraft? s = steps[p.afterId];
      return s == null || !s.isLinear ? null : s.next;
    }
    if (p.parentId != null) {
      final StepDraft? s = steps[p.parentId];
      return p.elseSide ? s?.elseId : s?.next;
    }
    return firstId;
  }

  /// Adds [step] at [p]. What followed goes on after it (for a branch: in its "yes" lane).
  FlowGraph add(StepDraft step, AddPosition p) {
    final String? after = _continuation(p);
    final StepDraft added = step.isTerminal
        ? step.copyWith(next: () => null, elseId: () => null)
        : step.copyWith(next: () => after);
    final Map<String, StepDraft> m = <String, StepDraft>{...steps, added.id: added};
    String? first = firstId;
    if (p.afterId != null && m[p.afterId] != null) {
      m[p.afterId!] = m[p.afterId]!.copyWith(next: () => added.id);
    } else if (p.parentId != null && m[p.parentId] != null) {
      final StepDraft parent = m[p.parentId]!;
      m[p.parentId!] = p.elseSide
          ? parent.copyWith(elseId: () => added.id)
          : parent.copyWith(next: () => added.id);
    } else {
      first = added.id;
    }
    return FlowGraph(firstId: first, steps: m).pruned();
  }

  /// Replaces a step's parameters (its links stay).
  FlowGraph replace(StepDraft step) {
    final StepDraft? old = steps[step.id];
    if (old == null) {
      return this;
    }
    return FlowGraph(
      firstId: firstId,
      steps: <String, StepDraft>{
        ...steps,
        step.id: step.copyWith(next: () => old.next, elseId: () => old.elseId),
      },
    );
  }

  /// Removes a step. A plain step is cut out of its lane; a branch or split takes its two lanes with it.
  FlowGraph remove(String id) {
    final StepDraft? s = steps[id];
    if (s == null) {
      return this;
    }
    final FlowGraph g = _redirect(id, s.isLinear ? s.next : null);
    return FlowGraph(
      firstId: g.firstId,
      steps: Map<String, StepDraft>.of(g.steps)..remove(id),
    ).pruned();
  }

  /// How many steps [remove] would take away (the step and, for a branch, its lanes).
  int removedCount(String id) => steps.length - remove(id).steps.length;

  /// Moves a plain step above the plain step before it in its lane.
  FlowGraph moveUp(String id) {
    final StepDraft? s = steps[id];
    final StepDraft? before = _linearBefore(id);
    if (s == null || before == null || !s.isLinear) {
      return this;
    }
    final FlowGraph g = _redirect(before.id, id);
    final Map<String, StepDraft> m = Map<String, StepDraft>.of(g.steps);
    m[before.id] = m[before.id]!.copyWith(next: () => s.next);
    m[id] = m[id]!.copyWith(next: () => before.id);
    return FlowGraph(firstId: g.firstId, steps: m);
  }

  FlowGraph moveDown(String id) {
    final StepDraft? s = steps[id];
    final StepDraft? after = s == null || !s.isLinear ? null : steps[s.next];
    return after == null || !after.isLinear ? this : moveUp(after.id);
  }

  bool canMoveUp(String id) => (steps[id]?.isLinear ?? false) && _linearBefore(id) != null;

  bool canMoveDown(String id) {
    final StepDraft? s = steps[id];
    return (s?.isLinear ?? false) && (steps[s!.next]?.isLinear ?? false);
  }

  StepDraft? _linearBefore(String id) {
    for (final StepDraft p in steps.values) {
      if (p.isLinear && p.next == id) {
        return p;
      }
    }
    return null;
  }

  /// Every link to [from] now points at [to]; the steps no longer reachable are dropped.
  FlowGraph _redirect(String from, String? to) {
    final Map<String, StepDraft> m = <String, StepDraft>{
      for (final MapEntry<String, StepDraft> e in steps.entries)
        e.key: e.value.copyWith(
          next: e.value.next == from ? () => to : null,
          elseId: e.value.elseId == from ? () => to : null,
        ),
    };
    return FlowGraph(firstId: firstId == from ? to : firstId, steps: m);
  }

  /// Only the steps reachable from the first one.
  FlowGraph pruned() {
    final Set<String> keep = <String>{for (final StepDraft s in ordered()) s.id};
    return FlowGraph(
      firstId: firstId,
      steps: <String, StepDraft>{
        for (final MapEntry<String, StepDraft> e in steps.entries)
          if (keep.contains(e.key)) e.key: e.value,
      },
    );
  }

  @override
  List<Object?> get props => <Object?>[firstId, steps];
}
