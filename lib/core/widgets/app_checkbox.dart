import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// A checkbox with its label. Space or a click toggles it; disabled when [onChanged] is null.
class AppCheckbox extends StatelessWidget {
  const AppCheckbox({
    required this.value,
    required this.label,
    this.onChanged,
    this.help,
    this.description,
    this.disabledReason,
    super.key,
  });

  final bool value;
  final String label;
  final ValueChanged<bool>? onChanged;

  /// The explanation behind the info icon after the label.
  final String? help;

  /// The always-visible line under the label: what the setting is used for.
  final String? description;

  /// Why the box cannot be changed now ("The Synapse team has turned this feature off"): a line under the
  /// disabled box, and its tooltip. Ignored while the box can be changed.
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool enabled = onChanged != null;
    final Widget box = AppPressable(
      onPressed: enabled ? () => onChanged!(!value) : null,
      semanticLabel: label,
      builder: (BuildContext context, PressState s) {
        final Color fill = value ? c.primary : glassInputFill(context);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: enabled ? fill : c.surfaceSunken,
                borderRadius: BorderRadius.circular(AppSizes.rXs),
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
    final String? help = this.help;
    // The icon sits outside the checkbox, so opening the explanation never ticks the box.
    final Widget line = help == null
        ? box
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(child: box),
              const SizedBox(width: AppSizes.s4),
              AppInfoTip(title: label, body: help),
            ],
          );
    final String? description = this.description;
    final String? reason = enabled ? null : disabledReason;
    if (description == null && reason == null) {
      return line;
    }
    // The description and the reason line up with the label text, after the box.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (reason == null) line else Tooltip(message: reason, child: line),
        if (description != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 18 + AppSizes.s8),
            child: AppDescription(description),
          ),
        if (reason != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 18 + AppSizes.s8, top: AppSizes.s4),
            child: Text(reason, style: context.type.caption.copyWith(color: c.textMuted)),
          ),
      ],
    );
  }
}
