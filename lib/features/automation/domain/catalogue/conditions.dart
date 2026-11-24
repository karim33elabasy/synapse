import 'package:equatable/equatable.dart';
import 'package:synapse/core/strings/automation_help_strings.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';

/// How a condition compares (stored as its code in the tree).
enum ConditionOp {
  inList('in', AutomationStrings.opIn),
  notIn('not_in', AutomationStrings.opNotIn),
  isValue('is', AutomationStrings.opIs),
  isNot('is_not', AutomationStrings.opIsNot),
  gte('gte', AutomationStrings.opGte),
  lte('lte', AutomationStrings.opLte),
  eq('eq', AutomationStrings.opEq),
  hasAny('has_any', AutomationStrings.opHasAny),
  hasAll('has_all', AutomationStrings.opHasAll),
  hasNone('has_none', AutomationStrings.opHasNone);

  const ConditionOp(this.code, this.label);

  final String code;
  final String label;

  static ConditionOp? fromCode(String? code) {
    for (final ConditionOp o in values) {
      if (o.code == code) {
        return o;
      }
    }
    return null;
  }
}

/// One field a condition can check (FR-004) with the comparisons it allows.
class ConditionField extends Equatable {
  const ConditionField({required this.entry, required this.ops});

  final CatalogueEntry entry;
  final List<ConditionOp> ops;

  String get key => entry.key;

  @override
  List<Object?> get props => <Object?>[entry, ops];
}

/// The fields of rule and branch conditions. Keys and comparisons are the server's `_engine_condition_fields()` and
/// `_engine_tree_ok()`: a tree `{"all": [...]}` or `{"any": [...]}` of leaves `{"field", "op", "value"}`.
abstract final class ConditionFields {
  static const List<ConditionField> all = <ConditionField>[
    ConditionField(
      entry: CatalogueEntry(
        key: 'tags',
        group: CatalogueGroup.leadsPatients,
        name: AutomationHelpStrings.conditionTagsName,
        description: AutomationHelpStrings.conditionTagsDescription,
        example: AutomationHelpStrings.conditionTagsExample,
        when: AutomationHelpStrings.conditionTagsWhen,
        params: <CatalogueParam>[CatalogueParam.tags],
      ),
      ops: <ConditionOp>[ConditionOp.hasAny, ConditionOp.hasAll, ConditionOp.hasNone],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'lifecycle',
        group: CatalogueGroup.leadsPatients,
        name: AutomationHelpStrings.conditionLifecycleName,
        description: AutomationHelpStrings.conditionLifecycleDescription,
        example: AutomationHelpStrings.conditionLifecycleExample,
        when: AutomationHelpStrings.conditionLifecycleWhen,
        params: <CatalogueParam>[CatalogueParam.list],
      ),
      ops: <ConditionOp>[ConditionOp.inList, ConditionOp.notIn],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'department',
        group: CatalogueGroup.treatment,
        name: AutomationHelpStrings.conditionDepartmentName,
        description: AutomationHelpStrings.conditionDepartmentDescription,
        example: AutomationHelpStrings.conditionDepartmentExample,
        when: AutomationHelpStrings.conditionDepartmentWhen,
        params: <CatalogueParam>[CatalogueParam.list],
      ),
      ops: <ConditionOp>[ConditionOp.inList],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'source',
        group: CatalogueGroup.leadsPatients,
        name: AutomationHelpStrings.conditionSourceName,
        description: AutomationHelpStrings.conditionSourceDescription,
        example: AutomationHelpStrings.conditionSourceExample,
        when: AutomationHelpStrings.conditionSourceWhen,
        params: <CatalogueParam>[CatalogueParam.list],
      ),
      ops: <ConditionOp>[ConditionOp.inList, ConditionOp.notIn],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'first_ad',
        group: CatalogueGroup.leadsPatients,
        name: AutomationHelpStrings.conditionFirstAdName,
        description: AutomationHelpStrings.conditionFirstAdDescription,
        example: AutomationHelpStrings.conditionFirstAdExample,
        when: AutomationHelpStrings.conditionFirstAdWhen,
        params: <CatalogueParam>[CatalogueParam.choice],
      ),
      ops: <ConditionOp>[ConditionOp.isValue],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'event_item',
        group: CatalogueGroup.treatment,
        name: AutomationHelpStrings.conditionEventItemName,
        description: AutomationHelpStrings.conditionEventItemDescription,
        example: AutomationHelpStrings.conditionEventItemExample,
        when: AutomationHelpStrings.conditionEventItemWhen,
        params: <CatalogueParam>[CatalogueParam.list],
      ),
      ops: <ConditionOp>[ConditionOp.inList],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'event_tag',
        group: CatalogueGroup.leadsPatients,
        name: AutomationHelpStrings.conditionEventTagName,
        description: AutomationHelpStrings.conditionEventTagDescription,
        example: AutomationHelpStrings.conditionEventTagExample,
        when: AutomationHelpStrings.conditionEventTagWhen,
        params: <CatalogueParam>[CatalogueParam.tags],
      ),
      ops: <ConditionOp>[ConditionOp.inList],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'visits',
        group: CatalogueGroup.treatment,
        name: AutomationHelpStrings.conditionVisitsName,
        description: AutomationHelpStrings.conditionVisitsDescription,
        example: AutomationHelpStrings.conditionVisitsExample,
        when: AutomationHelpStrings.conditionVisitsWhen,
        params: <CatalogueParam>[CatalogueParam.number],
      ),
      ops: <ConditionOp>[ConditionOp.gte, ConditionOp.lte, ConditionOp.eq],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'days_since_visit',
        group: CatalogueGroup.treatment,
        name: AutomationHelpStrings.conditionDaysSinceVisitName,
        description: AutomationHelpStrings.conditionDaysSinceVisitDescription,
        example: AutomationHelpStrings.conditionDaysSinceVisitExample,
        when: AutomationHelpStrings.conditionDaysSinceVisitWhen,
        params: <CatalogueParam>[CatalogueParam.number],
      ),
      ops: <ConditionOp>[ConditionOp.gte, ConditionOp.lte],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'temperature',
        group: CatalogueGroup.leadsPatients,
        name: AutomationHelpStrings.conditionTemperatureName,
        description: AutomationHelpStrings.conditionTemperatureDescription,
        example: AutomationHelpStrings.conditionTemperatureExample,
        when: AutomationHelpStrings.conditionTemperatureWhen,
        params: <CatalogueParam>[CatalogueParam.list],
      ),
      ops: <ConditionOp>[ConditionOp.inList, ConditionOp.notIn],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'ai_grade',
        group: CatalogueGroup.leadsPatients,
        name: AutomationHelpStrings.conditionAiGradeName,
        description: AutomationHelpStrings.conditionAiGradeDescription,
        example: AutomationHelpStrings.conditionAiGradeExample,
        when: AutomationHelpStrings.conditionAiGradeWhen,
        params: <CatalogueParam>[CatalogueParam.list],
      ),
      ops: <ConditionOp>[ConditionOp.inList],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'ai_score',
        group: CatalogueGroup.leadsPatients,
        name: AutomationHelpStrings.conditionAiScoreName,
        description: AutomationHelpStrings.conditionAiScoreDescription,
        example: AutomationHelpStrings.conditionAiScoreExample,
        when: AutomationHelpStrings.conditionAiScoreWhen,
        params: <CatalogueParam>[CatalogueParam.number],
      ),
      ops: <ConditionOp>[ConditionOp.gte, ConditionOp.lte],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'wa_state',
        group: CatalogueGroup.messages,
        name: AutomationHelpStrings.conditionWaStateName,
        description: AutomationHelpStrings.conditionWaStateDescription,
        example: AutomationHelpStrings.conditionWaStateExample,
        when: AutomationHelpStrings.conditionWaStateWhen,
        params: <CatalogueParam>[CatalogueParam.list],
      ),
      ops: <ConditionOp>[ConditionOp.inList],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'permission',
        group: CatalogueGroup.messages,
        name: AutomationHelpStrings.conditionPermissionName,
        description: AutomationHelpStrings.conditionPermissionDescription,
        example: AutomationHelpStrings.conditionPermissionExample,
        when: AutomationHelpStrings.conditionPermissionWhen,
        params: <CatalogueParam>[CatalogueParam.list],
      ),
      ops: <ConditionOp>[ConditionOp.inList],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'in_flow',
        group: CatalogueGroup.flows,
        name: AutomationHelpStrings.conditionInFlowName,
        description: AutomationHelpStrings.conditionInFlowDescription,
        example: AutomationHelpStrings.conditionInFlowExample,
        when: AutomationHelpStrings.conditionInFlowWhen,
        params: <CatalogueParam>[CatalogueParam.choice],
      ),
      ops: <ConditionOp>[ConditionOp.isValue, ConditionOp.isNot],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'replied',
        group: CatalogueGroup.messages,
        name: AutomationHelpStrings.conditionRepliedName,
        description: AutomationHelpStrings.conditionRepliedDescription,
        example: AutomationHelpStrings.conditionRepliedExample,
        when: AutomationHelpStrings.conditionRepliedWhen,
        params: <CatalogueParam>[CatalogueParam.choice],
      ),
      ops: <ConditionOp>[ConditionOp.isValue],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'button',
        group: CatalogueGroup.messages,
        name: AutomationHelpStrings.conditionButtonName,
        description: AutomationHelpStrings.conditionButtonDescription,
        example: AutomationHelpStrings.conditionButtonExample,
        when: AutomationHelpStrings.conditionButtonWhen,
        params: <CatalogueParam>[CatalogueParam.choice],
      ),
      ops: <ConditionOp>[ConditionOp.isValue, ConditionOp.isNot],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'read',
        group: CatalogueGroup.messages,
        name: AutomationHelpStrings.conditionReadName,
        description: AutomationHelpStrings.conditionReadDescription,
        example: AutomationHelpStrings.conditionReadExample,
        when: AutomationHelpStrings.conditionReadWhen,
        params: <CatalogueParam>[CatalogueParam.choice],
      ),
      ops: <ConditionOp>[ConditionOp.isValue],
    ),
    ConditionField(
      entry: CatalogueEntry(
        key: 'booked',
        group: CatalogueGroup.appointments,
        name: AutomationHelpStrings.conditionBookedName,
        description: AutomationHelpStrings.conditionBookedDescription,
        example: AutomationHelpStrings.conditionBookedExample,
        when: AutomationHelpStrings.conditionBookedWhen,
        params: <CatalogueParam>[CatalogueParam.choice],
      ),
      ops: <ConditionOp>[ConditionOp.isValue],
    ),
  ];

  static ConditionField? byKey(String? key) {
    for (final ConditionField f in all) {
      if (f.key == key) {
        return f;
      }
    }
    return null;
  }

  /// Whether [tree] is a condition the server accepts (the same rule as `_engine_tree_ok`): at most 4 levels, at most
  /// 20 rows per level, known fields and comparisons, and a value on every row.
  static bool isValid(Object? tree, [int depth = 0]) {
    if (tree is! Map<String, Object?> || depth > 4) {
      return false;
    }
    if (tree.containsKey('all') || tree.containsKey('any')) {
      final Object? list = tree['all'] ?? tree['any'];
      if (list is! List<Object?> || list.length > 20) {
        return false;
      }
      return list.every((Object? e) => isValid(e, depth + 1));
    }
    final String? field = tree['field'] as String?;
    final String? op = tree['op'] as String?;
    return byKey(field) != null && ConditionOp.fromCode(op) != null && tree.containsKey('value');
  }
}
