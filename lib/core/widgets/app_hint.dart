import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// "What is this?" beside a label: a short plain-language explanation on hover, tap or focus.
class AppHint extends StatelessWidget {
  const AppHint(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: message,
      triggerMode: TooltipTriggerMode.tap,
      waitDuration: Duration.zero,
      child: Icon(AppIcons.hint, size: 16, color: context.colors.textMuted),
    );
  }
}
