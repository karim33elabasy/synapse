import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';
import 'package:synapse/features/automation/domain/catalogue/events.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/rules/rule_rules.dart';
import 'package:synapse/features/automation/presentation/flows/step_sheets/step_fields.dart';

/// "When this happens" (ui-contract "Rules"): the event picker grouped (Messages, Leads and patients, Appointments,
/// Treatment, Money, Time, Tasks, Flows, By hand) with the chosen event's description, example and "when to use it",
/// and the service or diagnosis of a treatment event.
class RuleEventField extends StatefulWidget {
  const RuleEventField({
    required this.eventKey,
    required this.itemId,
    required this.items,
    required this.onEvent,
    required this.onItem,
    required this.enabled,
    this.errorText,
    super.key,
  });

  final String? eventKey;
  final String? itemId;

  /// Services and diagnoses ([EditorOption.detail] is the kind).
  final List<EditorOption> items;
  final ValueChanged<String> onEvent;
  final ValueChanged<String?> onItem;
  final bool enabled;
  final String? errorText;

  static String groupWord(CatalogueGroup g) => switch (g) {
    CatalogueGroup.messages => AutomationStrings.groupMessages,
    CatalogueGroup.leadsPatients => AutomationStrings.groupLeadsPatients,
    CatalogueGroup.appointments => AutomationStrings.groupAppointments,
    CatalogueGroup.treatment => AutomationStrings.groupTreatment,
    CatalogueGroup.money => AutomationStrings.groupMoney,
    CatalogueGroup.time => AutomationStrings.groupTime,
    CatalogueGroup.tasks => AutomationStrings.groupTasks,
    CatalogueGroup.flows => AutomationStrings.groupFlows,
    CatalogueGroup.byHand => AutomationStrings.groupByHand,
  }.tr();

  @override
  State<RuleEventField> createState() => _RuleEventFieldState();
}

class _RuleEventFieldState extends State<RuleEventField> {
  late CatalogueGroup _group =
      EngineEvents.byKey(widget.eventKey)?.group ?? EngineEvents.all.first.group;

  static final List<CatalogueGroup> _groups = <CatalogueGroup>[
    for (final CatalogueGroup g in CatalogueGroup.values)
      if (EngineEvents.all.any((CatalogueEntry e) => e.group == g)) g,
  ];

  @override
  Widget build(BuildContext context) {
    final CatalogueEntry? e = EngineEvents.byKey(widget.eventKey);
    final List<CatalogueEntry> events = <CatalogueEntry>[
      for (final CatalogueEntry x in EngineEvents.all)
        if (x.group == _group) x,
    ];
    final String kind = widget.eventKey == 'diagnosis_recorded' ? 'diagnosis' : 'service';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppSelect<CatalogueGroup>(
          key: const ValueKey<String>('rule_event_group'),
          label: AutomationStrings.ruleEventGroup.tr(),
          help: AutomationStrings.ruleEventGroupHelp.tr(),
          items: _groups,
          labelOf: RuleEventField.groupWord,
          value: _group,
          placeholder: AutomationStrings.flowChoose.tr(),
          onChanged: (CatalogueGroup g) {
            if (widget.enabled) {
              setState(() => _group = g);
            }
          },
        ),
        AppSelect<String>(
          key: const ValueKey<String>('rule_event'),
          label: AutomationStrings.ruleEvent.tr(),
          help: AutomationStrings.ruleEventHelp.tr(),
          items: <String>[for (final CatalogueEntry x in events) x.key],
          labelOf: (String k) => EngineEvents.byKey(k)?.name.tr() ?? k,
          value: e != null && e.group == _group ? e.key : null,
          placeholder: AutomationStrings.flowChoose.tr(),
          onChanged: (String k) {
            if (widget.enabled) {
              widget.onEvent(k);
            }
          },
        ),
        if (widget.errorText != null)
          Text(
            widget.errorText!,
            style: context.type.caption.copyWith(color: context.colors.danger),
          ),
        if (e != null) ...<Widget>[
          AppDescription(e.description.tr()),
          AppDescription('${AutomationStrings.coachExample.tr()} ${e.example.tr()}'),
          if (e.when != null) AppDescription('${AutomationStrings.coachWhen.tr()} ${e.when!.tr()}'),
        ],
        if (RuleRules.isTreatment(widget.eventKey))
          OptionSelect(
            key: ValueKey<String>('rule_item_$kind'),
            label: AutomationStrings.ruleItem.tr(),
            help: AutomationStrings.ruleItemHelp.tr(),
            options: <EditorOption>[
              for (final EditorOption i in widget.items)
                if (i.detail == kind) i,
            ],
            value: widget.itemId,
            noneLabel: AutomationStrings.ruleItemAny.tr(),
            enabled: widget.enabled,
            onChanged: widget.onItem,
          ),
      ],
    );
  }
}
