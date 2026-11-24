import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_condition_builder.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/automation/domain/catalogue/conditions.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/tags/domain/entities/computed_tags.dart';

/// The condition tree of a rule or an if/else step (`{"all": [...]}` or `{"any": [...]}` of rows field · comparison ·
/// value) on [AppConditionBuilder]. Only [fields] are offered; a row of another field (set by a preset) is kept as it
/// is. Tags, services and diagnoses, and the buttons of the clinic's messages are offered by name.
class ConditionTreeEditor extends StatelessWidget {
  const ConditionTreeEditor({
    required this.tree,
    required this.fields,
    required this.onChanged,
    required this.enabled,
    required this.idPrefix,
    this.tags = const <EditorOption>[],
    this.items = const <EditorOption>[],
    this.buttons = const <String, String>{},
    this.maxRows = 20,
    super.key,
  });

  final Map<String, Object?> tree;
  final List<String> fields;
  final ValueChanged<Map<String, Object?>> onChanged;
  final bool enabled;

  /// Keeps the number cells' typing apart between editors.
  final String idPrefix;
  final List<EditorOption> tags;
  final List<EditorOption> items;

  /// Quick-reply buttons: key → words.
  final Map<String, String> buttons;
  final int maxRows;

  static const Set<String> _yesNo = <String>{'replied', 'read', 'booked', 'first_ad'};
  static const Set<String> _numbers = <String>{'visits', 'days_since_visit', 'ai_score'};

  /// Fields whose value is a list of ids (one picked here).
  static const Set<String> _lists = <String>{'tags', 'button', 'event_item', 'event_tag'};
  static const Map<String, List<String>> _codes = <String, List<String>>{
    'in_flow': <String>['any', 'care', 'sales'],
    'temperature': <String>['hot', 'warm', 'cold', 'not_interested', 'unreachable', 'not_yet'],
    'ai_grade': <String>['hot', 'warm', 'cold'],
    'wa_state': <String>['confirmed', 'unknown', 'none'],
    'lifecycle': <String>['lead', 'active', 'inactive'],
    'permission': <String>['given', 'unknown', 'withdrawn'],
  };

  bool get _any => tree.containsKey('any');

  List<Map<String, Object?>> get _rows {
    final Object? l = tree['all'] ?? tree['any'];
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
      onChanged(<String, Object?>{(any ?? _any) ? 'any' : 'all': rows});
    }
  }

  void _setRow(int i, Map<String, Object?> row) =>
      _write(<Map<String, Object?>>[..._rows]..[i] = row);

  static Map<String, Object?> fresh(String field) {
    final ConditionField f = ConditionFields.byKey(field)!;
    final Object value = _yesNo.contains(field)
        ? true
        : _numbers.contains(field)
        ? 1
        : _lists.contains(field)
        ? <Object?>[]
        : (_codes[field]?.first ?? '');
    return <String, Object?>{'field': field, 'op': f.ops.first.code, 'value': value};
  }

  static String codeWord(String code) => switch (code) {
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
    'lead' => AutomationStrings.ruleLifecycleLead,
    'active' => AutomationStrings.ruleLifecycleActive,
    'inactive' => AutomationStrings.ruleLifecycleInactive,
    'given' => AutomationStrings.rulePermissionGiven,
    'withdrawn' => AutomationStrings.rulePermissionWithdrawn,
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
        key: ValueKey<String>('cond_${idPrefix}_${i}_$field'),
        value: row['value'],
        enabled: enabled,
        onChanged: set,
      );
    }
    final Map<String, String> words = switch (field) {
      'button' => buttons,
      // The clinic's tags, then the computed ones (`rule:<key>`), which the server works out too (specs/017 T050).
      'tags' => <String, String>{
        for (final EditorOption t in tags) t.id: t.nameIn(lang),
        for (final String k in ComputedTags.keys)
          if (ComputedTags.nameKey(k) != null) ComputedTags.idOf(k): ComputedTags.nameKey(k)!.tr(),
      },
      'event_tag' => <String, String>{for (final EditorOption t in tags) t.id: t.nameIn(lang)},
      'event_item' => <String, String>{for (final EditorOption t in items) t.id: t.nameIn(lang)},
      _ => <String, String>{
        for (final String c in _codes[field] ?? const <String>[]) c: codeWord(c),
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
      onChanged: (String k) => set(_lists.contains(field) ? <Object?>[k] : k),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, Object?>> rows = _rows;
    // Each field in use shows its explanation from the catalogue (FR-039), once.
    final List<ConditionField> used = <ConditionField>[
      for (final String k in <String>{for (final Map<String, Object?> r in rows) '${r['field']}'})
        ?ConditionFields.byKey(k),
    ];
    final Widget builder = AppConditionBuilder(
      any: _any,
      onJoinChanged: (bool any) => _write(rows, any: any),
      onAdd: enabled && rows.length < maxRows
          ? () => _write(<Map<String, Object?>>[...rows, fresh(fields.first)])
          : null,
      addDisabledReason: enabled
          ? AutomationStrings.flowConditionsFull.tr()
          : AutomationStrings.msgNoPermission.tr(),
      onRemove: (int i) => _write(<Map<String, Object?>>[...rows]..removeAt(i)),
      rows: <AppConditionRow>[
        for (final (int i, Map<String, Object?> row) in rows.indexed) _row(context, i, row),
      ],
    );
    if (used.isEmpty) {
      return builder;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s4,
      children: <Widget>[
        builder,
        for (final ConditionField f in used)
          AppDescription(
            key: ValueKey<String>('condition_help_${f.entry.key}'),
            '${f.entry.name.tr()}: ${f.entry.description.tr()}',
          ),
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
        onChanged: (String k) => _setRow(i, fresh(k)),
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
