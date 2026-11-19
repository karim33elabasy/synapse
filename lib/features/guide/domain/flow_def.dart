import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:synapse/features/guide/domain/registry/guide_keys.dart';

/// One step of a flow, read from `assets/guide/flows.json` (specs/013 contracts/flow-definition.md).
class StepDef extends Equatable {
  const StepDef({
    required this.key,
    required this.textKey,
    required this.hintKey,
    required this.condition,
    required this.action,
    this.args = const <String>[],
    this.needs,
    this.alt,
    this.required = false,
    this.appliesWhen,
  });

  final String key;
  final String textKey;
  final String hintKey;

  /// A condition key from [GuideKeys.conditions], or `manual` (ticked by a person).
  final String condition;

  /// An action key from [GuideKeys.actions].
  final String action;

  /// Values put into the text, by name ([GuideKeys.args]), in order.
  final List<String> args;

  /// The permission the action needs; null when anyone may do it.
  final String? needs;

  /// The step shown instead to a member who lacks [needs] (for example "Send to the cashier").
  final StepDef? alt;

  /// Required steps cannot be skipped or turned off (money and closing the day).
  final bool required;

  /// An applies-when key ([GuideKeys.appliesWhen]): the step is hidden when it is false.
  final String? appliesWhen;

  bool get manual => condition == GuideKeys.manual;

  @override
  List<Object?> get props => <Object?>[
    key,
    textKey,
    hintKey,
    condition,
    action,
    args,
    needs,
    alt,
    required,
    appliesWhen,
  ];
}

/// One flow: what makes it appear, its title and its steps.
class FlowDef extends Equatable {
  const FlowDef({
    required this.key,
    required this.trigger,
    required this.subjectKind,
    required this.titleKey,
    required this.urgency,
    required this.steps,
    this.titleArgs = const <String>[],
    this.canTurnOff = true,
    this.descKey,
  });

  final String key;

  /// A trigger key ([GuideKeys.triggers]) that yields this flow's subjects.
  final String trigger;
  final String subjectKind;
  final String titleKey;
  final List<String> titleArgs;

  /// The plain description shown on the owner's settings page.
  final String? descKey;

  /// 1 money and clashes, 2 patients waiting, 3 calls, 4 tasks, 5 information (FR-014).
  final int urgency;
  final bool canTurnOff;
  final List<StepDef> steps;

  @override
  List<Object?> get props => <Object?>[
    key,
    trigger,
    subjectKind,
    titleKey,
    titleArgs,
    descKey,
    urgency,
    canTurnOff,
    steps,
  ];
}

/// Every flow the app ships, with the definition's version.
class FlowDefs extends Equatable {
  const FlowDefs({required this.version, required this.flows});

  final int version;
  final List<FlowDef> flows;

  FlowDef? byKey(String key) {
    for (final FlowDef f in flows) {
      if (f.key == key) {
        return f;
      }
    }
    return null;
  }

  /// `flow.step` of every required step (the server keeps the same list).
  Set<String> get requiredSteps => <String>{
    for (final FlowDef f in flows)
      for (final StepDef s in f.steps)
        if (s.required) '${f.key}.${s.key}',
  };

  /// Reads and checks the definition. Throws [FormatException] naming the first problem, so a broken
  /// file fails the loader test instead of showing wrong steps.
  static FlowDefs parse(String source) {
    final Object? root = jsonDecode(source);
    if (root is! Map<String, dynamic>) {
      throw const FormatException('flows.json: the root must be an object');
    }
    final Object? version = root['version'];
    final Object? list = root['flows'];
    if (version is! int || list is! List<dynamic>) {
      throw const FormatException('flows.json: "version" (int) and "flows" (list) are required');
    }
    final Set<String> flowKeys = <String>{};
    final List<FlowDef> flows = <FlowDef>[];
    for (final Object? raw in list) {
      final FlowDef f = _flow(raw);
      if (!flowKeys.add(f.key)) {
        throw FormatException('flows.json: flow "${f.key}" appears twice');
      }
      flows.add(f);
    }
    return FlowDefs(version: version, flows: flows);
  }

  static const Set<String> _flowFields = <String>{
    'key',
    'trigger',
    'subject',
    'title',
    'title_args',
    'desc',
    'urgency',
    'can_turn_off',
    'steps', //
  };
  static const Set<String> _stepFields = <String>{
    'key',
    'text',
    'hint',
    'condition',
    'action',
    'args',
    'needs',
    'alt',
    'required',
    'applies_when', //
  };

  static FlowDef _flow(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('flows.json: a flow must be an object');
    }
    _known(raw, _flowFields, 'flow');
    final String key = _str(raw, 'key', 'flow');
    final String trigger = _str(raw, 'trigger', key);
    if (!GuideKeys.isTrigger(trigger)) {
      throw FormatException('flows.json: flow "$key" has unknown trigger "$trigger"');
    }
    final String subject = _str(raw, 'subject', key);
    if (!GuideKeys.subjectKinds.contains(subject)) {
      throw FormatException('flows.json: flow "$key" has unknown subject "$subject"');
    }
    final Object? urgency = raw['urgency'];
    if (urgency is! int || urgency < 0 || urgency > 5) {
      throw FormatException('flows.json: flow "$key" needs "urgency" 0–5');
    }
    final Object? steps = raw['steps'];
    if (steps is! List<dynamic> || steps.isEmpty) {
      throw FormatException('flows.json: flow "$key" needs at least one step');
    }
    final Set<String> stepKeys = <String>{};
    final List<StepDef> parsed = <StepDef>[];
    for (final Object? s in steps) {
      final StepDef step = _step(s, key, allowAlt: true);
      if (!stepKeys.add(step.key)) {
        throw FormatException('flows.json: step "${step.key}" appears twice in flow "$key"');
      }
      parsed.add(step);
    }
    final List<String> titleArgs = _args(raw['title_args'], key);
    return FlowDef(
      key: key,
      trigger: trigger,
      subjectKind: subject,
      titleKey: _str(raw, 'title', key),
      titleArgs: titleArgs,
      descKey: raw['desc'] as String?,
      urgency: urgency,
      canTurnOff: raw['can_turn_off'] as bool? ?? true,
      steps: parsed,
    );
  }

  static StepDef _step(Object? raw, String flow, {required bool allowAlt}) {
    if (raw is! Map<String, dynamic>) {
      throw FormatException('flows.json: a step of "$flow" must be an object');
    }
    _known(raw, _stepFields, 'step of "$flow"');
    final String key = _str(raw, 'key', flow);
    final String where = '$flow.$key';
    final String condition = _str(raw, 'condition', where);
    if (!GuideKeys.isCondition(condition)) {
      throw FormatException('flows.json: step "$where" has unknown condition "$condition"');
    }
    final String action = _str(raw, 'action', where);
    if (!GuideKeys.actions.contains(action)) {
      throw FormatException('flows.json: step "$where" has unknown action "$action"');
    }
    final String? applies = raw['applies_when'] as String?;
    if (applies != null && !GuideKeys.appliesWhen.contains(applies)) {
      throw FormatException('flows.json: step "$where" has unknown applies_when "$applies"');
    }
    final bool required = raw['required'] as bool? ?? false;
    if (required && condition == GuideKeys.manual) {
      throw FormatException(
        'flows.json: step "$where" is required, so its condition cannot be manual',
      );
    }
    final Object? alt = raw['alt'];
    if (alt != null && !allowAlt) {
      throw FormatException(
        'flows.json: step "$where": an alternative step cannot have its own alternative',
      );
    }
    return StepDef(
      key: key,
      textKey: _str(raw, 'text', where),
      hintKey: _str(raw, 'hint', where),
      condition: condition,
      action: action,
      args: _args(raw['args'], where),
      needs: raw['needs'] as String?,
      alt: alt == null ? null : _step(alt, flow, allowAlt: false),
      required: required,
      appliesWhen: applies,
    );
  }

  static List<String> _args(Object? raw, String where) {
    if (raw == null) {
      return const <String>[];
    }
    if (raw is! List<dynamic> ||
        raw.any((Object? a) => a is! String || !GuideKeys.args.contains(a))) {
      throw FormatException('flows.json: "$where" has an unknown text value in "args"');
    }
    return raw.cast<String>();
  }

  static void _known(Map<String, dynamic> m, Set<String> allowed, String where) {
    for (final String k in m.keys) {
      if (!allowed.contains(k)) {
        throw FormatException('flows.json: unknown field "$k" in $where');
      }
    }
  }

  static String _str(Map<String, dynamic> m, String field, String where) {
    final Object? v = m[field];
    if (v is! String || v.isEmpty) {
      throw FormatException('flows.json: "$where" needs "$field"');
    }
    return v;
  }

  @override
  List<Object?> get props => <Object?>[version, flows];
}
