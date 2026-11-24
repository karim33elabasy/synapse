import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/presentation/widgets/condition_tree_editor.dart';

/// If/else (ui-contract "Step editors · If/else"): rows of field · comparison · value joined by "all of" or "any
/// of"; the buttons of the flow's messages are offered by name. Fields this editor cannot show yet (set by a preset)
/// are kept as they are.
class BranchStepForm extends StatelessWidget {
  const BranchStepForm({
    required this.step,
    required this.data,
    required this.onChanged,
    required this.enabled,
    super.key,
  });

  final StepDraft step;
  final FlowEditorData data;
  final ValueChanged<StepDraft> onChanged;
  final bool enabled;

  /// The fields offered here.
  static const List<String> fields = <String>[
    'replied',
    'button',
    'read',
    'booked',
    'in_flow',
    'tags',
    'temperature',
    'wa_state',
    'visits',
    'days_since_visit',
    'ai_score',
    'first_ad',
  ];

  Map<String, Object?> get _tree {
    final Object? c = step[FlowStepsCols.condition];
    return c is Map
        ? <String, Object?>{
            for (final MapEntry<dynamic, dynamic> e in c.entries) '${e.key}': e.value,
          }
        : <String, Object?>{'all': <Object?>[]};
  }

  /// Quick-reply buttons of the clinic's messages: key → words.
  Map<String, String> _choices(String lang) => <String, String>{
    for (final MessageTemplateEntity t in data.templates)
      for (final TemplateButton b in t.buttons)
        if (b.key != null) b.key!: '${b.text} (${t.nameIn(lang)})',
  };

  @override
  Widget build(BuildContext context) => ConditionTreeEditor(
    tree: _tree,
    fields: fields,
    idPrefix: step.id,
    enabled: enabled,
    tags: data.tags,
    buttons: _choices(context.locale.languageCode),
    onChanged: (Map<String, Object?> t) => onChanged(step.withField(FlowStepsCols.condition, t)),
  );
}
