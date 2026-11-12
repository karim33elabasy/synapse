import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// A checkbox with its label. Space or a click toggles it; disabled when [onChanged] is null.
class AppCheckbox extends StatelessWidget {
  const AppCheckbox({required this.value, required this.label, this.onChanged, super.key});

  final bool value;
  final String label;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool enabled = onChanged != null;
    return AppPressable(
      onPressed: enabled ? () => onChanged!(!value) : null,
      semanticLabel: label,
      builder: (BuildContext context, PressState s) {
        final Color fill = value ? c.primary : c.surface;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: enabled ? fill : c.surfaceSunken,
                borderRadius: BorderRadius.circular(AppSizes.r6),
                border: Border.all(color: value ? c.primary : c.borderControl, width: 1.5),
              ),
              child: value ? Icon(AppIcons.check, size: 14, color: c.onPrimary) : null,
            ),
            const SizedBox(width: AppSizes.s8),
            Flexible(
              child: Text(
                label,
                style: context.type.body.copyWith(color: enabled ? c.textPrimary : c.textMuted),
              ),
            ),
          ],
        );
      },
    );
  }
}
