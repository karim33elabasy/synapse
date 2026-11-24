import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/features/automation/domain/catalogue/actions.dart';
import 'package:synapse/features/automation/domain/catalogue/conditions.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';
import 'package:synapse/features/automation/presentation/widgets/condition_tree_editor.dart';

/// The words of the rules screens: states, the server's refusals, and one-line summaries of a rule's event,
/// conditions and actions.
abstract final class RuleLabels {
  static String state(RuleState s) => switch (s) {
    RuleState.draft => AutomationStrings.flowStateDraft,
    RuleState.active => AutomationStrings.flowStateActive,
    RuleState.paused => AutomationStrings.flowStatePaused,
  }.tr();

  static AppTone stateTone(RuleState s) => switch (s) {
    RuleState.active => AppTone.success,
    RuleState.paused => AppTone.warning,
    RuleState.draft => AppTone.info,
  };

  /// Why the server kept a rule off (`activate_rule`).
  static String problem(String? code) => switch (code) {
    'unknown_event' => AutomationStrings.ruleProblemEvent,
    'bad_conditions' => AutomationStrings.ruleProblemConditions,
    _ => AutomationStrings.ruleProblemActions,
  }.tr();

  static String _named(List<EditorOption> all, Object? id, String lang) {
    for (final EditorOption o in all) {
      if (o.id == '$id') {
        return o.nameIn(lang);
      }
    }
    return AutomationStrings.flowNone.tr();
  }

  /// "Lead created" or "Service recorded · Root canal".
  static String event(RuleEntity r, RuleOptions o, String lang) {
    final String e = FlowLabels.event(r.eventKey);
    return r.eventItemId == null ? e : '$e · ${_named(o.items, r.eventItemId, lang)}';
  }

  /// The condition fields in words ("Tags, WhatsApp +1"), or "Everyone".
  static String conditions(Map<String, Object?> tree) {
    final Object? rows = tree['all'] ?? tree['any'];
    final List<String> names = <String>[
      if (rows is List)
        for (final Object? row in rows)
          if (row is Map)
            ConditionFields.byKey('${row['field']}')?.entry.name.tr() ?? '${row['field']}',
    ];
    if (names.isEmpty) {
      return AutomationStrings.ruleEveryone.tr();
    }
    final String head = names.take(2).join(', ');
    return names.length > 2
        ? '$head ${AutomationStrings.ruleMore.tr(args: <String>['${names.length - 2}'])}'
        : head;
  }

  /// One action in words: "Enter: 72-hour race", "Add tag: From an ad", "Set the rating: Ready".
  static String action(RuleAction a, RuleOptions o, String lang) {
    final String name = RuleActions.byKey(a.type)?.name.tr() ?? a.type;
    final String? what = switch (a.type) {
      'tag' || 'untag' => _named(o.tags, a.text('tag_id'), lang),
      'enter_flow' || 'leave_flow' => _named(o.flows, a.text('flow_id'), lang),
      'set_score' =>
        a.text('grade') == null ? null : ConditionTreeEditor.codeWord(a.text('grade')!),
      'journey' => <String>[
        if (a.text('item_id') != null) _named(o.items, a.text('item_id'), lang),
        FlowLabels.stage(a.text('stage') ?? 'plan'),
      ].join(' · '),
      'task' =>
        lang == 'ar'
            ? (a.text('title_ar') ?? a.text('title_en'))
            : (a.text('title_en') ?? a.text('title_ar')),
      'notify' =>
        a.text('member_id') != null
            ? _named(o.members, a.text('member_id'), lang)
            : _named(o.roles, a.text('role_id'), lang),
      _ => null,
    };
    return what == null || what.isEmpty ? name : '$name: $what';
  }

  /// The words of a flow in a picker: its name, and its state when it is not active.
  static String flow(EditorOption f, String lang) => f.detail == null || f.detail == 'active'
      ? f.nameIn(lang)
      : '${f.nameIn(lang)} (${RuleLabels.state(RuleState.fromCode(f.detail))})';
}
