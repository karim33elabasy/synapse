import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/help/help_mode.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';

enum AppTextFieldKind { text, phone, number, multiline, search }

/// The text field: label above, hint below, error replaces the hint.
/// Phone and number kinds are always left-to-right with aligned digits.
class AppTextField extends StatefulWidget {
  const AppTextField({
    this.controller,
    this.focusNode,
    this.label,
    this.hint,
    this.help,
    this.description,
    this.placeholder,
    this.errorText,
    this.kind = AppTextFieldKind.text,
    this.autofocus = false,
    this.enabled = true,
    this.optionalTag,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.textInputAction,
    this.prefixIcon,
    this.suffix,
    this.maxLength,
    this.obscureText = false,
    this.ltr = false,
    this.minLines,
    this.maxLines,
    super.key,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;

  /// Called after a tap on the field has placed the caret (for a field that selects its text on the tap that
  /// focuses it).
  final VoidCallback? onTap;

  /// Multiline only: the field starts at [minLines] (3) and grows to [maxLines] (4) before it
  /// scrolls (the Inbox reply box grows from 1 to 6).
  final int? minLines;
  final int? maxLines;
  final String? label;

  /// Short line under the field.
  final String? hint;

  /// The explanation behind the info icon beside the label: what the field does, with an example.
  final String? help;

  /// The always-visible line under the label: what the setting is used for (see [AppDescription]).
  final String? description;
  final String? placeholder;
  final String? errorText;
  final AppTextFieldKind kind;
  final bool autofocus;
  final bool enabled;

  /// The word "optional" for optional fields; required fields are unmarked.
  final String? optionalTag;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final IconData? prefixIcon;
  final Widget? suffix;
  final int? maxLength;

  /// Hides what is typed (passwords). Never logged.
  final bool obscureText;

  /// Forces left-to-right input for text that is always Latin (sign-in names), even in Arabic.
  final bool ltr;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  FocusNode? _ownNode;
  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocus);
  }

  void _onFocus() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _node.removeListener(_onFocus);
    _ownNode?.dispose();
    super.dispose();
  }

  /// The label row, with the description under it when there is one.
  Widget _labelBlock(Widget row) {
    final String? description = widget.description;
    if (description == null) {
      return row;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[row, AppDescription(description)],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Help mode (specs/013 R7) shows the help text under the field; nothing listens without one.
    return widget.help == null ? _build(context, false) : HelpModeBuilder(builder: _build);
  }

  Widget _build(BuildContext context, bool helpOn) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final bool numeric =
        widget.kind == AppTextFieldKind.phone ||
        widget.kind == AppTextFieldKind.number ||
        widget.ltr;
    final bool multiline = widget.kind == AppTextFieldKind.multiline;
    final bool rtl = Directionality.of(context) == ui.TextDirection.rtl;
    final bool hasError = widget.errorText != null;
    final Color borderColor = hasError
        ? c.danger
        : (_node.hasFocus ? c.accent : (widget.enabled ? c.borderControl : c.border));
    final TextStyle textStyle = (numeric ? t.numeric(t.body) : t.body).copyWith(
      color: c.textPrimary,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (widget.label != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4 + 2),
            child: _labelBlock(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: Text(widget.label!, style: t.label.copyWith(color: c.textSecondary)),
                  ),
                  if (widget.optionalTag != null) ...<Widget>[
                    const SizedBox(width: AppSizes.s8),
                    Text(widget.optionalTag!, style: t.caption.copyWith(color: c.textMuted)),
                  ],
                  if (widget.help != null) ...<Widget>[
                    const SizedBox(width: AppSizes.s4),
                    AppInfoTip(title: widget.label, body: widget.help!),
                  ],
                ],
              ),
            ),
          ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          constraints: BoxConstraints(minHeight: AppDensity.controlHeight(context)),
          padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s12),
          decoration: BoxDecoration(
            color: glassInputFill(context, enabled: widget.enabled),
            borderRadius: BorderRadius.circular(AppSizes.rMd),
            border: Border.all(color: borderColor, width: _node.hasFocus || hasError ? 2 : 1),
            boxShadow: _node.hasFocus && !hasError
                ? <BoxShadow>[BoxShadow(color: c.focusHalo, blurRadius: AppSizes.focusHalo)]
                : null,
          ),
          child: Row(
            children: <Widget>[
              if (widget.prefixIcon != null || widget.kind == AppTextFieldKind.search) ...<Widget>[
                Icon(widget.prefixIcon ?? AppIcons.search, size: 18, color: c.textMuted),
                const SizedBox(width: AppSizes.s8),
              ],
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _node,
                  autofocus: widget.autofocus,
                  onTap: widget.onTap,
                  enabled: widget.enabled,
                  maxLines: multiline ? (widget.maxLines ?? 4) : 1,
                  minLines: multiline ? (widget.minLines ?? 3) : 1,
                  maxLength: widget.maxLength,
                  obscureText: widget.obscureText,
                  autocorrect: !widget.obscureText && !widget.ltr,
                  enableSuggestions: !widget.obscureText && !widget.ltr,
                  keyboardType: widget.kind == AppTextFieldKind.phone
                      ? TextInputType.phone
                      : (widget.kind == AppTextFieldKind.number ? TextInputType.number : null),
                  // Numbers are always shown in Western digits (0-9): digits typed on an Arabic
                  // keyboard are turned into them as they are typed.
                  inputFormatters: widget.kind == AppTextFieldKind.number
                      ? <TextInputFormatter>[
                          const WesternDigitsFormatter(),
                          FilteringTextInputFormatter.allow(RegExp('[0-9]')),
                        ]
                      : (widget.kind == AppTextFieldKind.phone
                            ? const <TextInputFormatter>[WesternDigitsFormatter()]
                            : null),
                  textDirection: numeric ? ui.TextDirection.ltr : null,
                  textAlign: numeric && rtl ? TextAlign.right : TextAlign.start,
                  textInputAction:
                      widget.textInputAction ??
                      (multiline ? TextInputAction.newline : TextInputAction.next),
                  style: textStyle,
                  cursorColor: c.primary,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(vertical: AppSizes.s8),
                    hintText: widget.placeholder,
                    hintStyle: t.body.copyWith(color: c.textMuted),
                  ),
                ),
              ),
              if (widget.suffix != null) ...<Widget>[
                const SizedBox(width: AppSizes.s8),
                widget.suffix!,
              ],
            ],
          ),
        ),
        if (hasError || widget.hint != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSizes.s4),
            child: Text(
              widget.errorText ?? widget.hint!,
              style: t.caption.copyWith(color: hasError ? c.danger : c.textMuted),
            ),
          ),
        if (helpOn) AppDescription(widget.help!),
      ],
    );
  }
}

/// Turns Arabic-Indic (٠-٩) and Persian (۰-۹) digits into Western digits (0-9) while typing, so every number
/// in the app reads the same in every language.
class WesternDigitsFormatter extends TextInputFormatter {
  const WesternDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final String text = SearchNormalizer.westernDigits(newValue.text);
    return text == newValue.text ? newValue : newValue.copyWith(text: text);
  }
}
