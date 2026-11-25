import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// An on-screen number pad for tablets and the mouse: digits, backspace and submit. Keys are
/// at least 48 dp. The layout is always left-to-right, like a phone keypad, in Arabic too.
class AppPinPad extends StatelessWidget {
  const AppPinPad({
    required this.onDigit,
    required this.onBackspace,
    required this.onSubmit,
    required this.backspaceLabel,
    required this.submitLabel,
    this.enabled = true,
    this.canSubmit = true,
    super.key,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onSubmit;
  final String backspaceLabel;
  final String submitLabel;
  final bool enabled;

  /// False until enough digits are typed.
  final bool canSubmit;

  @override
  Widget build(BuildContext context) {
    Widget digit(String d) => _Key(
      key: ValueKey<String>('pin_key_$d'),
      semanticLabel: d,
      onPressed: enabled ? () => onDigit(d) : null,
      child: Text(d),
    );
    Widget row(List<Widget> keys) => Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < keys.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: AppSizes.s8),
          keys[i],
        ],
      ],
    );
    return Directionality(
      textDirection: ui.TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          row(<Widget>[digit('1'), digit('2'), digit('3')]),
          const SizedBox(height: AppSizes.s8),
          row(<Widget>[digit('4'), digit('5'), digit('6')]),
          const SizedBox(height: AppSizes.s8),
          row(<Widget>[digit('7'), digit('8'), digit('9')]),
          const SizedBox(height: AppSizes.s8),
          row(<Widget>[
            _Key(
              key: const ValueKey<String>('pin_key_backspace'),
              semanticLabel: backspaceLabel,
              onPressed: enabled ? onBackspace : null,
              child: const Icon(AppIcons.backspace, size: AppSizes.iconTouch),
            ),
            digit('0'),
            _Key(
              key: const ValueKey<String>('pin_key_submit'),
              semanticLabel: submitLabel,
              emphasized: true,
              onPressed: enabled && canSubmit ? onSubmit : null,
              child: const Icon(AppIcons.check, size: AppSizes.iconTouch),
            ),
          ]),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.child,
    required this.onPressed,
    required this.semanticLabel,
    this.emphasized = false,
    super.key,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppPressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      showFocusRing: false,
      builder: (BuildContext context, PressState s) {
        final Color bg = !s.enabled
            ? c.surfaceSunken
            : (emphasized
                  ? (s.pressed ? c.primaryPressed : c.primary)
                  : (s.pressed || s.hovered ? c.surfaceSunken : c.surface));
        final Color fg = !s.enabled ? c.textMuted : (emphasized ? c.onPrimary : c.textPrimary);
        return Container(
          width: AppSizes.s64,
          height: AppSizes.controlTouch,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppSizes.rMd),
            border: Border.all(color: emphasized ? bg : c.borderControl),
          ),
          child: DefaultTextStyle(
            style: context.type.numeric(context.type.title).copyWith(color: fg),
            child: IconTheme(
              data: IconThemeData(color: fg),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
