import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_glass.dart';

/// A PIN entry of 4 to 6 boxes. It never shows the digits (only dots), always runs
/// left-to-right, and takes keyboard input directly: digits, Backspace and Enter. The
/// parent owns [value]; clear it after a wrong PIN.
///
/// States: empty, typing, error (with [errorText], for example the tries left), blocked
/// (no input), disabled.
class AppPinField extends StatefulWidget {
  const AppPinField({
    required this.value,
    required this.onChanged,
    this.onSubmitted,
    this.errorText,
    this.blocked = false,
    this.enabled = true,
    this.autofocus = true,
    this.focusNode,
    this.minLength = 4,
    this.maxLength = 6,
    this.semanticLabel,
    super.key,
  });

  final String value;
  final ValueChanged<String> onChanged;

  /// Called on Enter once at least [minLength] digits are typed.
  final ValueChanged<String>? onSubmitted;
  final String? errorText;
  final bool blocked;
  final bool enabled;
  final bool autofocus;
  final FocusNode? focusNode;
  final int minLength;
  final int maxLength;
  final String? semanticLabel;

  @override
  State<AppPinField> createState() => _AppPinFieldState();
}

class _AppPinFieldState extends State<AppPinField> {
  FocusNode? _ownNode;
  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());

  bool get _active => widget.enabled && !widget.blocked;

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

  static String? _digit(KeyEvent event) {
    final String? ch = event.character;
    if (ch != null && ch.length == 1 && ch.codeUnitAt(0) >= 0x30 && ch.codeUnitAt(0) <= 0x39) {
      return ch;
    }
    final LogicalKeyboardKey k = event.logicalKey;
    final Map<LogicalKeyboardKey, String> numpad = <LogicalKeyboardKey, String>{
      LogicalKeyboardKey.numpad0: '0',
      LogicalKeyboardKey.numpad1: '1',
      LogicalKeyboardKey.numpad2: '2',
      LogicalKeyboardKey.numpad3: '3',
      LogicalKeyboardKey.numpad4: '4',
      LogicalKeyboardKey.numpad5: '5',
      LogicalKeyboardKey.numpad6: '6',
      LogicalKeyboardKey.numpad7: '7',
      LogicalKeyboardKey.numpad8: '8',
      LogicalKeyboardKey.numpad9: '9',
    };
    return numpad[k];
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!_active || event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final LogicalKeyboardKey k = event.logicalKey;
    if (k == LogicalKeyboardKey.backspace) {
      if (widget.value.isNotEmpty) {
        widget.onChanged(widget.value.substring(0, widget.value.length - 1));
      }
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      if (widget.value.length >= widget.minLength) {
        widget.onSubmitted?.call(widget.value);
      }
      return KeyEventResult.handled;
    }
    final String? d = _digit(event);
    if (d != null) {
      if (widget.value.length < widget.maxLength) {
        widget.onChanged(widget.value + d);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final int filled = widget.value.length;
    final int slots = filled < widget.minLength
        ? widget.minLength
        : (filled < widget.maxLength ? filled + 1 : widget.maxLength);
    final bool hasError = widget.errorText != null;
    final Color border = hasError
        ? c.danger
        : (widget.blocked || !widget.enabled
              ? c.border
              : (_node.hasFocus ? c.accent : c.borderControl));
    return Semantics(
      label: widget.semanticLabel,
      textField: true,
      obscured: true,
      child: Focus(
        focusNode: _node,
        autofocus: widget.autofocus && _active,
        canRequestFocus: _active,
        onKeyEvent: _onKey,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _active ? _node.requestFocus : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // Digits and boxes are always left-to-right, in Arabic too.
              Directionality(
                textDirection: ui.TextDirection.ltr,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (int i = 0; i < slots; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: AppSizes.s8),
                      Container(
                        key: ValueKey<String>('pin_box_$i'),
                        width: AppSizes.controlTouch,
                        height: AppSizes.controlTouch,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _active ? glassInputFill(context) : c.surfaceSunken,
                          borderRadius: BorderRadius.circular(AppSizes.rMd),
                          border: Border.all(
                            color: border,
                            width: (_node.hasFocus && i == filled) || hasError ? 2 : 1,
                          ),
                        ),
                        child: i < filled
                            ? Container(
                                key: ValueKey<String>('pin_dot_$i'),
                                width: AppSizes.s12,
                                height: AppSizes.s12,
                                decoration: BoxDecoration(
                                  color: widget.blocked ? c.textMuted : c.textPrimary,
                                  shape: BoxShape.circle,
                                ),
                              )
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
              if (hasError)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
                  child: Text(
                    widget.errorText!,
                    textAlign: TextAlign.center,
                    style: t.caption.copyWith(color: c.danger),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
