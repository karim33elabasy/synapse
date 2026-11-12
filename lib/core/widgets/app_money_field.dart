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
    this.label,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    super.key,
  });

  final CurrencyCode currency;
  final Money? initial;
  final ValueChanged<Money?>? onSubmitted;
  final String? label;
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

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: _controller,
      focusNode: _node,
      label: widget.label,
      kind: AppTextFieldKind.number,
      ltr: true,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      errorText: _errorKey?.tr(),
      onSubmitted: _submit,
    );
  }
}
