import 'package:synapse/core/strings/automation_help_strings.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';

/// What a rule does (FR-005), as `rules.actions[].type`; one to five per rule.
abstract final class RuleActions {
  static const List<CatalogueEntry> all = <CatalogueEntry>[
    CatalogueEntry(
      key: 'tag',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.actionTagName,
      description: AutomationHelpStrings.actionTagDescription,
      example: AutomationHelpStrings.actionTagExample,
      when: AutomationHelpStrings.actionTagWhen,
      params: <CatalogueParam>[CatalogueParam.tag, CatalogueParam.days],
    ),
    CatalogueEntry(
      key: 'untag',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.actionUntagName,
      description: AutomationHelpStrings.actionUntagDescription,
      example: AutomationHelpStrings.actionUntagExample,
      when: AutomationHelpStrings.actionUntagWhen,
      params: <CatalogueParam>[CatalogueParam.tag],
    ),
    CatalogueEntry(
      key: 'enter_flow',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.actionEnterFlowName,
      description: AutomationHelpStrings.actionEnterFlowDescription,
      example: AutomationHelpStrings.actionEnterFlowExample,
      when: AutomationHelpStrings.actionEnterFlowWhen,
      params: <CatalogueParam>[CatalogueParam.flow],
    ),
    CatalogueEntry(
      key: 'leave_flow',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.actionLeaveFlowName,
      description: AutomationHelpStrings.actionLeaveFlowDescription,
      example: AutomationHelpStrings.actionLeaveFlowExample,
      when: AutomationHelpStrings.actionLeaveFlowWhen,
      params: <CatalogueParam>[CatalogueParam.flow],
    ),
    CatalogueEntry(
      key: 'set_score',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.actionSetScoreName,
      description: AutomationHelpStrings.actionSetScoreDescription,
      example: AutomationHelpStrings.actionSetScoreExample,
      when: AutomationHelpStrings.actionSetScoreWhen,
      params: <CatalogueParam>[CatalogueParam.list],
    ),
    CatalogueEntry(
      key: 'journey',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.actionJourneyName,
      description: AutomationHelpStrings.actionJourneyDescription,
      example: AutomationHelpStrings.actionJourneyExample,
      when: AutomationHelpStrings.actionJourneyWhen,
      params: <CatalogueParam>[CatalogueParam.item, CatalogueParam.stage],
    ),
    CatalogueEntry(
      key: 'task',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.actionTaskName,
      description: AutomationHelpStrings.actionTaskDescription,
      example: AutomationHelpStrings.actionTaskExample,
      when: AutomationHelpStrings.actionTaskWhen,
      params: <CatalogueParam>[CatalogueParam.text, CatalogueParam.role],
    ),
    CatalogueEntry(
      key: 'notify',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.actionNotifyName,
      description: AutomationHelpStrings.actionNotifyDescription,
      example: AutomationHelpStrings.actionNotifyExample,
      when: AutomationHelpStrings.actionNotifyWhen,
      params: <CatalogueParam>[CatalogueParam.role, CatalogueParam.member, CatalogueParam.text],
    ),
  ];

  static const int maxPerRule = 5;

  static CatalogueEntry? byKey(String? key) => entryByKey(all, key);
}
