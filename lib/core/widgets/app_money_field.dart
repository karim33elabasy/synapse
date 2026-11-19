import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/utils/money_input.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// A price typed by a person. Submitting reads it with [MoneyInput]: a valid amount goes to
/// [onSubmitted]; an empty field means "no price" (null); anything else shows its message under the
/// field and keeps the focus there.
class AppMoneyField extends StatefulWidget {
  const AppMoneyField({
    required this.currency,
    this.initial,
    this.onSubmitted,
    this.onChanged,
    this.label,
    this.help,
    this.description,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.suffix,
    super.key,
  });

  /// Shown at the end of the field (the currency code).
  final Widget? suffix;

  final CurrencyCode currency;
  final Money? initial;
  final ValueChanged<Money?>? onSubmitted;

  /// While typing: the amount when the text is a valid price, else null (no message is shown until
  /// the field is submitted). Lets a Save button follow the field without waiting for Enter.
  final ValueChanged<Money?>? onChanged;
  final String? label;

  /// The explanation behind the info icon beside the label.
  final String? help;

  /// The always-visible line under the label: what the setting is used for.
  final String? description;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;

  @override
  State<AppMoneyField> createState() => _AppMoneyFieldState();
}

class _AppMoneyFieldState extends State<AppMoneyField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial == null ? '' : MoneyFormat.plain(widget.initial!),
  );
  FocusNode? _ownNode;
  String? _errorKey;

  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());

  @override
  void dispose() {
    _controller.dispose();
    _ownNode?.dispose();
    super.dispose();
  }

  void _submit(String text) {
    if (text.trim().isEmpty) {
      setState(() => _errorKey = null);
      widget.onSubmitted?.call(null);
      return;
    }
    final result = MoneyInput.parse(text, widget.currency);
    result.fold(
      (String key) {
        setState(() => _errorKey = key);
        _node.requestFocus();
      },
      (Money money) {
        setState(() => _errorKey = null);
        widget.onSubmitted?.call(money);
      },
    );
  }

  void _changed(String text) {
    final ValueChanged<Money?>? report = widget.onChanged;
    if (report == null) {
      return;
    }
    if (text.trim().isEmpty) {
      report(null);
      return;
    }
    MoneyInput.parse(text, widget.currency).fold((String _) => report(null), report);
  }

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: _controller,
      focusNode: _node,
      label: widget.label,
      help: widget.help,
      description: widget.description,
      kind: AppTextFieldKind.text,
      ltr: true,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      errorText: _errorKey?.tr(),
      suffix: widget.suffix,
      onChanged: _changed,
      onSubmitted: _submit,
    );
  }
}
