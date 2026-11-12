import 'package:flutter/material.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// A specialized [AppTextField] for day/month/year dates (e.g. 5/3/1992).
class AppDateField extends StatelessWidget {
  const AppDateField({
    this.controller,
    this.label,
    this.hint,
    this.help,
    this.placeholder,
    this.errorText,
    this.enabled = true,
    this.optionalTag,
    this.onChanged,
    this.onDateParsed,
    super.key,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final String? help;
  final String? placeholder;
  final String? errorText;
  final bool enabled;
  final String? optionalTag;
  final ValueChanged<String>? onChanged;
  final ValueChanged<DateTime?>? onDateParsed;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: controller,
      label: label,
      hint: hint,
      help: help,
      placeholder: placeholder,
      errorText: errorText,
      enabled: enabled,
      optionalTag: optionalTag,
      kind: AppTextFieldKind.number,
      onChanged: (String text) {
        onChanged?.call(text);
        onDateParsed?.call(DateInput.parse(text));
      },
    );
  }
}
