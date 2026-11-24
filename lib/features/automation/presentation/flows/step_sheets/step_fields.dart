import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';

/// The unit a duration is typed in.
enum DurationUnit {
  minutes(1),
  hours(60),
  days(1440);

  const DurationUnit(this.size);

  /// Minutes in one of this unit.
  final int size;

  String get word => switch (this) {
    minutes => AutomationStrings.flowUnitMinutes,
    hours => AutomationStrings.flowUnitHours,
    days => AutomationStrings.flowUnitDays,
  }.tr();

  /// The largest unit that divides [m] exactly.
  static DurationUnit of(int m) =>
      m != 0 && m % 1440 == 0 ? days : (m != 0 && m % 60 == 0 ? hours : minutes);
}

/// A duration as a number and a unit (minutes, hours, days); reports whole minutes, or null when empty.
class DurationField extends StatefulWidget {
  const DurationField({
    required this.label,
    required this.help,
    required this.minutes,
    required this.onChanged,
    this.enabled = true,
    this.description,
    super.key,
  });

  final String label;
  final String help;
  final String? description;
  final int? minutes;
  final ValueChanged<int?> onChanged;
  final bool enabled;

  @override
  State<DurationField> createState() => _DurationFieldState();
}

class _DurationFieldState extends State<DurationField> {
  late DurationUnit _unit = DurationUnit.of(widget.minutes?.abs() ?? 1440);
  late final TextEditingController _n = TextEditingController(
    text: widget.minutes == null ? '' : '${widget.minutes!.abs() ~/ _unit.size}',
  );

  @override
  void dispose() {
    _n.dispose();
    super.dispose();
  }

  void _report() {
    final int? n = int.tryParse(_n.text.trim());
    widget.onChanged(n == null ? null : n * _unit.size);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppTextField(
          controller: _n,
          label: widget.label,
          help: widget.help,
          description: widget.description,
          kind: AppTextFieldKind.number,
          enabled: widget.enabled,
          onChanged: (_) => _report(),
        ),
        AppSegmented<DurationUnit>(
          segments: <AppSegment<DurationUnit>>[
            for (final DurationUnit u in DurationUnit.values)
              AppSegment<DurationUnit>(value: u, label: u.word),
          ],
          value: _unit,
          onChanged: (DurationUnit u) {
            if (widget.enabled) {
              setState(() => _unit = u);
              _report();
            }
          },
        ),
      ],
    );
  }
}

/// A picker of [options] by id, with "none" first when [noneLabel] is given.
class OptionSelect extends StatelessWidget {
  const OptionSelect({
    required this.label,
    required this.help,
    required this.options,
    required this.value,
    required this.onChanged,
    this.noneLabel,
    this.description,
    this.enabled = true,
    super.key,
  });

  final String label;
  final String help;
  final String? description;
  final List<EditorOption> options;
  final String? value;
  final ValueChanged<String?> onChanged;
  final String? noneLabel;
  final bool enabled;

  static const String _none = '';

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final Map<String, EditorOption> byId = <String, EditorOption>{
      for (final EditorOption o in options) o.id: o,
    };
    return AppSelect<String>(
      label: label,
      help: help,
      description: description,
      items: <String>[if (noneLabel != null) _none, ...byId.keys],
      labelOf: (String id) => id == _none ? noneLabel! : (byId[id]?.nameIn(lang) ?? id),
      value: value ?? (noneLabel != null ? _none : null),
      placeholder: noneLabel ?? AutomationStrings.flowChoose.tr(),
      onChanged: (String id) {
        if (enabled) {
          onChanged(id == _none ? null : id);
        }
      },
    );
  }
}

/// A text (or number) parameter of a step that keeps its own text while typing.
class StepTextField extends StatefulWidget {
  const StepTextField({
    required this.label,
    required this.help,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.number = false,
    this.maxLength,
    this.ltr = false,
    this.multiline = false,
    super.key,
  });

  final String label;
  final String help;
  final String? value;
  final ValueChanged<String> onChanged;
  final bool enabled;
  final bool number;
  final int? maxLength;
  final bool ltr;
  final bool multiline;

  @override
  State<StepTextField> createState() => _StepTextFieldState();
}

class _StepTextFieldState extends State<StepTextField> {
  late final TextEditingController _c = TextEditingController(text: widget.value ?? '');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppTextField(
    controller: _c,
    label: widget.label,
    help: widget.help,
    kind: widget.number
        ? AppTextFieldKind.number
        : (widget.multiline ? AppTextFieldKind.multiline : AppTextFieldKind.text),
    maxLength: widget.maxLength,
    enabled: widget.enabled,
    ltr: widget.ltr,
    onChanged: widget.onChanged,
  );
}
