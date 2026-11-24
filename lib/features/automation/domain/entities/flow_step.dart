import 'package:equatable/equatable.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';

/// One step of a flow version being edited (`flow_steps`). Its parameters are kept by column name
/// ([FlowStepsCols]) so a step of any kind is one small value; [next] and [elseId] link the steps (a branch's
/// "yes" and "no", a split's A and B).
class StepDraft extends Equatable {
  const StepDraft({
    required this.id,
    required this.key,
    required this.kind,
    this.next,
    this.elseId,
    this.fields = const <String, Object?>{},
  });

  final String id;

  /// `flow_steps.step_key`: stable across versions, so people can be moved from one version to the next.
  final String key;

  /// `flow_steps.kind`: message, wait, branch, tag, stage, task, notify, split, goto_flow, end.
  final String kind;
  final String? next;
  final String? elseId;

  /// The other columns of the step (method, template, wait, condition…), by column name.
  final Map<String, Object?> fields;

  static const Set<String> branching = <String>{'branch', 'split'};
  static const Set<String> terminal = <String>{'end', 'goto_flow'};

  /// A step with two ways out (branch, split).
  bool get isBranching => branching.contains(kind);

  /// A step after which nothing follows in this flow (end, go to another flow).
  bool get isTerminal => terminal.contains(kind);

  /// A plain step: one way in, one way out.
  bool get isLinear => !isBranching && !isTerminal;

  String? text(String col) {
    final Object? v = fields[col];
    return v is String && v.trim().isNotEmpty ? v : null;
  }

  int? number(String col) {
    final Object? v = fields[col];
    return v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
  }

  Object? operator [](String col) => fields[col];

  StepDraft withField(String col, Object? value) =>
      copyWith(fields: <String, Object?>{...fields, col: value});

  StepDraft withFields(Map<String, Object?> changes) =>
      copyWith(fields: <String, Object?>{...fields, ...changes});

  StepDraft copyWith({
    String? id,
    String? kind,
    String? Function()? next,
    String? Function()? elseId,
    Map<String, Object?>? fields,
  }) => StepDraft(
    id: id ?? this.id,
    key: key,
    kind: kind ?? this.kind,
    next: next == null ? this.next : next(),
    elseId: elseId == null ? this.elseId : elseId(),
    fields: fields ?? this.fields,
  );

  /// The defaults of a new step of [kind] (the coach shows what is still missing).
  static Map<String, Object?> defaultsFor(String kind) => switch (kind) {
    'message' => <String, Object?>{FlowStepsCols.method: 'wa_auto'},
    'wait' => <String, Object?>{
      FlowStepsCols.waitKind: 'duration',
      FlowStepsCols.waitMinutes: 1440,
    },
    'tag' => <String, Object?>{FlowStepsCols.tagAction: 'add'},
    'split' => <String, Object?>{FlowStepsCols.splitPercent: 50},
    'branch' => <String, Object?>{
      FlowStepsCols.condition: <String, Object?>{'all': <Object?>[]},
    },
    _ => const <String, Object?>{},
  };

  @override
  List<Object?> get props => <Object?>[id, key, kind, next, elseId, fields];
}
