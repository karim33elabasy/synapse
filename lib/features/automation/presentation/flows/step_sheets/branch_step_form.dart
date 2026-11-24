import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/widgets/app_condition_builder.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/automation/domain/catalogue/conditions.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';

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

  static const Set<String> _yesNo = <String>{'replied', 'read', 'booked', 'first_ad'};
  static const Set<String> _numbers = <String>{'visits', 'days_since_visit', 'ai_score'};
  static const Map<String, List<String>> _codes = <String, List<String>>{
    'in_flow': <String>['any', 'care', 'sales'],
    'temperature': <String>['hot', 'warm', 'cold', 'not_interested', 'unreachable', 'not_yet'],
    'wa_state': <String>['confirmed', 'unknown', 'none'],
  };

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

  bool get _any => _tree.containsKey('any');

  List<Map<String, Object?>> get _rows {
    final Object? l = _tree['all'] ?? _tree['any'];
    return <Map<String, Object?>>[
      if (l is List)
        for (final Object? r in l)
          if (r is Map)
            <String, Object?>{
              for (final MapEntry<dynamic, dynamic> e in r.entries) '${e.key}': e.value,
            },
    ];
  }

  void _write(List<Map<String, Object?>> rows, {bool? any}) {
    if (enabled) {
      onChanged(
        step.withField(FlowStepsCols.condition, <String, Object?>{
          (any ?? _any) ? 'any' : 'all': rows,
        }),
      );
    }
  }

  void _setRow(int i, Map<String, Object?> row) =>
      _write(<Map<String, Object?>>[..._rows]..[i] = row);

  static Map<String, Object?> _fresh(String field) {
    final ConditionField f = ConditionFields.byKey(field)!;
    final Object value = _yesNo.contains(field)
        ? true
        : _numbers.contains(field)
        ? 1
        : field == 'tags'
        ? <Object?>[]
        : (_codes[field]?.first ?? '');
    return <String, Object?>{'field': field, 'op': f.ops.first.code, 'value': value};
  }

  /// Quick-reply buttons of the clinic's messages: key → words.
  Map<String, String> _choices(String lang) => <String, String>{
    for (final MessageTemplateEntity t in data.templates)
      for (final TemplateButton b in t.buttons)
        if (b.key != null) b.key!: '${b.text} (${t.nameIn(lang)})',
  };

  String _codeWord(String code) => switch (code) {
    'any' => AutomationStrings.flowInAnyFlow,
    'care' => AutomationStrings.kindCare,
    'sales' => AutomationStrings.kindSales,
    'hot' => InboxStrings.temperatureHot,
    'warm' => InboxStrings.temperatureWarm,
    'cold' => InboxStrings.temperatureCold,
    'not_interested' => InboxStrings.temperatureNotInterested,
    'unreachable' => InboxStrings.temperatureUnreachable,
    'not_yet' => InboxStrings.temperatureNotYet,
    'confirmed' => AutomationStrings.coachWaConfirmed,
    'unknown' => AutomationStrings.coachWaUnknown,
    'none' => AutomationStrings.coachWaNone,
    _ => code,
  }.tr();

  Widget _value(BuildContext context, int i, Map<String, Object?> row) {
    final String field = '${row['field']}';
    final String lang = context.locale.languageCode;
    void set(Object? v) => _setRow(i, <String, Object?>{...row, 'value': v});
    if (_yesNo.contains(field)) {
      return AppSelect<bool>(
        items: const <bool>[true, false],
        labelOf: (bool b) => (b ? AutomationStrings.flowYes : AutomationStrings.flowNo).tr(),
        value: row['value'] != false,
        placeholder: AutomationStrings.conditionValue.tr(),
        onChanged: set,
      );
    }
    if (_numbers.contains(field)) {
      return _NumberCell(
        key: ValueKey<String>('cond_${step.id}_${i}_$field'),
        value: row['value'],
        enabled: enabled,
        onChanged: set,
      );
    }
    final Map<String, String> words = switch (field) {
      'button' => _choices(lang),
      'tags' => <String, String>{for (final EditorOption t in data.tags) t.id: t.nameIn(lang)},
      _ => <String, String>{
        for (final String c in _codes[field] ?? const <String>[]) c: _codeWord(c),
      },
    };
    final Object? v = row['value'];
    final String? current = v is List
        ? (v.isEmpty ? null : '${v.first}')
        : (v == null || v == '' ? null : '$v');
    return AppSelect<String>(
      items: words.keys.toList(),
      labelOf: (String k) => words[k] ?? k,
      value: current,
      placeholder: AutomationStrings.flowChoose.tr(),
      onChanged: (String k) => set(field == 'tags' || field == 'button' ? <Object?>[k] : k),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, Object?>> rows = _rows;
    return AppConditionBuilder(
      any: _any,
      onJoinChanged: (bool any) => _write(rows, any: any),
      onAdd: enabled && rows.length < 20
          ? () => _write(<Map<String, Object?>>[...rows, _fresh('replied')])
          : null,
      addDisabledReason: enabled
          ? AutomationStrings.flowConditionsFull.tr()
          : AutomationStrings.msgNoPermission.tr(),
      onRemove: (int i) => _write(<Map<String, Object?>>[...rows]..removeAt(i)),
      rows: <AppConditionRow>[
        for (final (int i, Map<String, Object?> row) in rows.indexed) _row(context, i, row),
      ],
    );
  }

  AppConditionRow _row(BuildContext context, int i, Map<String, Object?> row) {
    final String field = '${row['field']}';
    final ConditionField? f = ConditionFields.byKey(field);
    final bool known = fields.contains(field) && f != null;
    return AppConditionRow(
      field: AppSelect<String>(
        items: <String>[...fields, if (!known) field],
        labelOf: (String k) => ConditionFields.byKey(k)?.entry.name.tr() ?? k,
        value: field,
        placeholder: AutomationStrings.conditionField.tr(),
        onChanged: (String k) => _setRow(i, _fresh(k)),
      ),
      operator: AppSelect<String>(
        items: <String>[for (final ConditionOp o in f?.ops ?? const <ConditionOp>[]) o.code],
        labelOf: (String c) => ConditionOp.fromCode(c)?.label.tr() ?? c,
        value: '${row['op']}',
        placeholder: AutomationStrings.conditionOperator.tr(),
        onChanged: (String c) => _setRow(i, <String, Object?>{...row, 'op': c}),
      ),
      value: known ? _value(context, i, row) : Text(jsonEncode(row['value'])),
    );
  }
}

/// A number typed in a condition row (keeps its own text while typing).
class _NumberCell extends StatefulWidget {
  const _NumberCell({
    required this.value,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final Object? value;
  final bool enabled;
  final ValueChanged<int?> onChanged;

  @override
  State<_NumberCell> createState() => _NumberCellState();
}

class _NumberCellState extends State<_NumberCell> {
  late final TextEditingController _c = TextEditingController(text: '${widget.value ?? ''}');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppTextField(
    controller: _c,
    help: AutomationStrings.flowConditionNumberHelp.tr(),
    kind: AppTextFieldKind.number,
    enabled: widget.enabled,
    onChanged: (String v) => widget.onChanged(int.tryParse(v.trim())),
  );
}
