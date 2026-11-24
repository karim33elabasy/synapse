import 'package:synapse/features/automation/domain/entities/rule.dart';

/// A new rule (null [id]) or a change to one. Saving never changes the state; [activate] asks for it after.
class SaveRuleParams {
  const SaveRuleParams({
    required this.eventKey,
    this.id,
    this.nameEn = '',
    this.nameAr = '',
    this.descriptionEn = '',
    this.descriptionAr = '',
    this.eventItemId,
    this.conditions = const <String, Object?>{'all': <Object?>[]},
    this.actions = const <RuleAction>[],
    this.priority = 5,
    this.activate = false,
    this.backfillDays,
  });

  final String? id;
  final String nameEn;
  final String nameAr;
  final String descriptionEn;
  final String descriptionAr;
  final String? eventKey;
  final String? eventItemId;
  final Map<String, Object?> conditions;
  final List<RuleAction> actions;
  final int priority;

  /// Save and switch on (the server checks it when it arrives).
  final bool activate;

  /// The answer to "N patients had this in the last D days — add them?" when a service or diagnosis rule is
  /// switched on (decision 10): the days (30, 60 or 90) for Yes, null for No (the default). Written with the switch-on;
  /// the server adds them once it accepts the rule.
  final int? backfillDays;
}

class RuleStateParams {
  const RuleStateParams({required this.ruleId, required this.state});

  final String ruleId;
  final RuleState state;
}

/// "How many would this affect?" for [conditions] as edited; [ruleId] adds the rule's fires of 30 days.
class RulePreviewParams {
  const RulePreviewParams({required this.conditions, this.ruleId});

  final Map<String, Object?> conditions;
  final String? ruleId;
}

/// "Enter into a flow…" for a selection (online). More than [reasonOver] people need a [reason].
class EnterFlowManyParams {
  const EnterFlowManyParams({required this.flowId, required this.contactIds, this.reason = ''});

  static const int reasonOver = 20;
  static const int max = 500;

  final String flowId;
  final List<String> contactIds;
  final String reason;

  bool get needsReason => contactIds.length > reasonOver;
}
