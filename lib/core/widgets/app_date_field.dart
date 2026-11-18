import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pickers.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// A day/month/year date (e.g. 5/3/1992): typed, or chosen from the calendar button.
class AppDateField extends StatefulWidget {
  const AppDateField({
    this.controller,
    this.label,
    this.hint,
    this.help,
    this.description,
    this.placeholder,
    this.errorText,
    this.enabled = true,
    this.optionalTag,
    this.onChanged,
    this.onDateParsed,
    this.firstDate,
    this.lastDate,
    this.weekStart,
    super.key,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final String? help;

  /// The always-visible line under the label: what the setting is used for.
  final String? description;
  final String? placeholder;
  final String? errorText;
  final bool enabled;
  final String? optionalTag;
  final ValueChanged<String>? onChanged;
  final ValueChanged<DateTime?>? onDateParsed;

  /// The calendar offers only days in this range.
  final DateTime? firstDate;
  final DateTime? lastDate;

  /// The first day of the calendar's week (ISO); Saturday when not given.
  final int? weekStart;

  @override
  State<AppDateField> createState() => _AppDateFieldState();
}

class _AppDateFieldState extends State<AppDateField> {
  TextEditingController? _own;

  TextEditingController get _controller => widget.controller ?? (_own ??= TextEditingController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final DateTime? d = await showAppDatePicker(
      context,
      initial:
          DateInput.parse(_controller.text) ??
          ClinicTime.at(DateTime.now(), ClinicTime.clinicZone).date,
      firstDate: widget.firstDate,
      lastDate: widget.lastDate,
      weekStart: widget.weekStart ?? DateTime.saturday,
    );
    if (d == null || !mounted) {
      return;
    }
    final String text = DateInput.format(d);
    _controller.text = text;
    widget.onChanged?.call(text);
    widget.onDateParsed?.call(d);
  }

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: _controller,
      label: widget.label,
      hint: widget.hint,
      help: widget.help,
      description: widget.description,
      placeholder: widget.placeholder,
      errorText: widget.errorText,
      enabled: widget.enabled,
      optionalTag: widget.optionalTag,
      kind: AppTextFieldKind.number,
      suffix: widget.enabled
          ? AppIconButton(
              key: const ValueKey<String>('date_field_calendar'),
              icon: AppIcons.calendar,
              tooltip: TimeStrings.pickDate.tr(),
              onPressed: _pick,
            )
          : null,
      onChanged: (String text) {
        widget.onChanged?.call(text);
        widget.onDateParsed?.call(DateInput.parse(text));
      },
    );
  }
}
