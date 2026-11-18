import 'package:flutter/material.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// A password field on [AppTextField]: hidden by default, with a show/hide button.
/// What is typed is never logged, kept in state beyond the controller, or shown after
/// the screen closes. Text for the button comes from the caller (translated).
class AppPasswordField extends StatefulWidget {
  const AppPasswordField({
    required this.label,
    required this.showLabel,
    required this.hideLabel,
    this.controller,
    this.focusNode,
    this.hint,
    this.help,
    this.description,
    this.errorText,
    this.autofocus = false,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    super.key,
  });

  final String label;

  /// Tooltip of the button while the password is hidden ("Show password").
  final String showLabel;

  /// Tooltip of the button while the password is shown ("Hide password").
  final String hideLabel;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hint;

  /// The explanation behind the info icon beside the label.
  final String? help;

  /// The always-visible line under the label: what the setting is used for.
  final String? description;
  final String? errorText;
  final bool autofocus;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<AppPasswordField> createState() => _AppPasswordFieldState();
}

class _AppPasswordFieldState extends State<AppPasswordField> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      label: widget.label,
      hint: widget.hint,
      help: widget.help,
      description: widget.description,
      errorText: widget.errorText,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      obscureText: !_shown,
      ltr: true,
      textInputAction: TextInputAction.done,
      suffix: AppIconButton(
        icon: _shown ? AppIcons.eyeOff : AppIcons.eye,
        tooltip: _shown ? widget.hideLabel : widget.showLabel,
        onPressed: widget.enabled ? () => setState(() => _shown = !_shown) : null,
      ),
    );
  }
}
