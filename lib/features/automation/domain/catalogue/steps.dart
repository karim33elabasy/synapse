import 'package:synapse/core/strings/automation_help_strings.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';

/// The kinds of step of a flow (FR-009), as `flow_steps.kind`.
abstract final class FlowStepKinds {
  static const List<CatalogueEntry> all = <CatalogueEntry>[
    CatalogueEntry(
      key: 'message',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.stepMessageName,
      description: AutomationHelpStrings.stepMessageDescription,
      example: AutomationHelpStrings.stepMessageExample,
      when: AutomationHelpStrings.stepMessageWhen,
      params: <CatalogueParam>[CatalogueParam.template],
    ),
    CatalogueEntry(
      key: 'wait',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.stepWaitName,
      description: AutomationHelpStrings.stepWaitDescription,
      example: AutomationHelpStrings.stepWaitExample,
      when: AutomationHelpStrings.stepWaitWhen,
      params: <CatalogueParam>[
        CatalogueParam.minutes,
        CatalogueParam.timeOfDay,
        CatalogueParam.event,
      ],
    ),
    CatalogueEntry(
      key: 'branch',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.stepBranchName,
      description: AutomationHelpStrings.stepBranchDescription,
      example: AutomationHelpStrings.stepBranchExample,
      when: AutomationHelpStrings.stepBranchWhen,
      params: <CatalogueParam>[CatalogueParam.list],
    ),
    CatalogueEntry(
      key: 'tag',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.stepTagName,
      description: AutomationHelpStrings.stepTagDescription,
      example: AutomationHelpStrings.stepTagExample,
      when: AutomationHelpStrings.stepTagWhen,
      params: <CatalogueParam>[CatalogueParam.tag, CatalogueParam.days],
    ),
    CatalogueEntry(
      key: 'stage',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.stepStageName,
      description: AutomationHelpStrings.stepStageDescription,
      example: AutomationHelpStrings.stepStageExample,
      when: AutomationHelpStrings.stepStageWhen,
      params: <CatalogueParam>[CatalogueParam.stage, CatalogueParam.item],
    ),
    CatalogueEntry(
      key: 'task',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.stepTaskName,
      description: AutomationHelpStrings.stepTaskDescription,
      example: AutomationHelpStrings.stepTaskExample,
      when: AutomationHelpStrings.stepTaskWhen,
      params: <CatalogueParam>[CatalogueParam.text, CatalogueParam.role],
    ),
    CatalogueEntry(
      key: 'notify',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.stepNotifyName,
      description: AutomationHelpStrings.stepNotifyDescription,
      example: AutomationHelpStrings.stepNotifyExample,
      when: AutomationHelpStrings.stepNotifyWhen,
      params: <CatalogueParam>[CatalogueParam.role, CatalogueParam.member, CatalogueParam.text],
    ),
    CatalogueEntry(
      key: 'split',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.stepSplitName,
      description: AutomationHelpStrings.stepSplitDescription,
      example: AutomationHelpStrings.stepSplitExample,
      when: AutomationHelpStrings.stepSplitWhen,
      params: <CatalogueParam>[CatalogueParam.percent],
    ),
    CatalogueEntry(
      key: 'goto_flow',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.stepGotoFlowName,
      description: AutomationHelpStrings.stepGotoFlowDescription,
      example: AutomationHelpStrings.stepGotoFlowExample,
      when: AutomationHelpStrings.stepGotoFlowWhen,
      params: <CatalogueParam>[CatalogueParam.flow],
    ),
    CatalogueEntry(
      key: 'end',
      group: CatalogueGroup.flows,
      name: AutomationHelpStrings.stepEndName,
      description: AutomationHelpStrings.stepEndDescription,
      example: AutomationHelpStrings.stepEndExample,
      when: AutomationHelpStrings.stepEndWhen,
    ),
  ];

  /// Steps after which a person waits (a loop through none of them never ends; the coach blocks it).
  static const Set<String> pausing = <String>{'wait', 'message', 'task'};

  static CatalogueEntry? byKey(String? key) => entryByKey(all, key);
}
