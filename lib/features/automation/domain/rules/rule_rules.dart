import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/features/automation/domain/catalogue/actions.dart';
import 'package:synapse/features/automation/domain/catalogue/conditions.dart';
import 'package:synapse/features/automation/domain/catalogue/events.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/rule_params.dart';

/// Who may do what with rules (decision 8: the owner and the Synapse team edit, a branch manager views) and the
/// checks of a rule before it is saved: the same as the server's `rules` checks and `activate_rule`.
abstract final class RuleRules {
  static const int defaultPriority = 5;
  static const int maxConditions = 20;
  static const int maxTagDays = 3650;

  /// The fields a rule's conditions offer (the editor keeps any other field a preset set).
  static const List<String> conditionFields = <String>[
    'tags',
    'lifecycle',
    'first_ad',
    'event_item',
    'event_tag',
    'visits',
    'days_since_visit',
    'temperature',
    'ai_grade',
    'wa_state',
    'permission',
    'in_flow',
    'replied',
    'booked',
  ];

  /// The ratings "Set the rating" can give (`conversations.rating`).
  static const List<String> grades = <String>['hot', 'warm', 'cold'];

  /// A null member is the unlocked development app: everything is allowed.
  static bool canManage(CurrentMember? m) => m == null || m.can(Permission.automationManage);

  static bool canView(CurrentMember? m) => m == null || m.can(Permission.automationView);

  /// A treatment event names the service or diagnosis it carries (the item picker and the journey's default).
  static bool isTreatment(String? eventKey) => EngineEvents.treatment.contains(eventKey);

  /// Whether [a] has what the server needs to run it.
  static bool actionComplete(RuleAction a, {String? eventKey}) {
    switch (a.type) {
      case 'tag':
        final int? days = a.number('days');
        return a.text('tag_id') != null &&
            (a.params['days'] == null || (days != null && days >= 1 && days <= maxTagDays));
      case 'untag':
        return a.text('tag_id') != null;
      case 'enter_flow':
      case 'leave_flow':
        return a.text('flow_id') != null;
      case 'set_score':
        return grades.contains(a.text('grade'));
      case 'journey':
        return a.text('item_id') != null || isTreatment(eventKey);
      case 'task':
        return a.text('title_en') != null || a.text('title_ar') != null;
      case 'notify':
        return a.text('role_id') != null || a.text('member_id') != null;
    }
    return false;
  }

  static ValidationFailure? validate(SaveRuleParams p) {
    final String en = p.nameEn.trim();
    final String ar = p.nameAr.trim();
    if ((en.isEmpty && ar.isEmpty) || en.length > 120 || ar.length > 120) {
      return const ValidationFailure(field: 'name', messageKey: AutomationStrings.ruleErrName);
    }
    if (EngineEvents.byKey(p.eventKey) == null) {
      return const ValidationFailure(field: 'event', messageKey: AutomationStrings.ruleErrEvent);
    }
    if (p.priority < 1 || p.priority > 10) {
      return const ValidationFailure(
        field: 'priority',
        messageKey: AutomationStrings.flowErrPriority,
      );
    }
    final Object? rows = p.conditions['all'] ?? p.conditions['any'];
    if (!ConditionFields.isValid(p.conditions) || (rows is List && rows.length > maxConditions)) {
      return const ValidationFailure(
        field: 'conditions',
        messageKey: AutomationStrings.ruleErrConditions,
      );
    }
    if (p.actions.isEmpty ||
        p.actions.length > RuleActions.maxPerRule ||
        p.actions.any((RuleAction a) => !actionComplete(a, eventKey: p.eventKey))) {
      return const ValidationFailure(
        field: 'actions',
        messageKey: AutomationStrings.ruleErrActions,
      );
    }
    return null;
  }
}
