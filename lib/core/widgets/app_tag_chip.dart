import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// A tag on a person (specs/016): the tag's name on one of the eight tag hues
/// (`AppColors.tagPalette`), or neutral for system and automatic tags.
///
/// With [onRemove] it shows an x that removes it ("Remove tag" for screen readers). A temporary
/// tag shows an hourglass, and [ends] ("Ends 30 Nov") as its tooltip.
class AppTagChip extends StatelessWidget {
  const AppTagChip({
    required this.label,
    this.colorIndex,
    this.onRemove,
    this.temporary = false,
    this.ends,
    super.key,
  });

  final String label;

  /// Index into the eight tag hues; null is the neutral look of system tags.
  final int? colorIndex;
  final VoidCallback? onRemove;
  final bool temporary;

  /// When the temporary tag ends, already worded.
  final String? ends;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final int? index = colorIndex;
    final TagColors tc = index == null ? (fg: c.textSecondary, bg: c.surfaceSunken) : c.tag(index);
    final TextStyle style = context.type.caption.copyWith(
      color: tc.fg,
      fontWeight: FontWeight.w500,
    );
    final VoidCallback? remove = onRemove;
    Widget chip = Container(
      padding: EdgeInsetsDirectional.only(
        start: AppSizes.s8,
        end: remove == null ? AppSizes.s8 : AppSizes.s2,
        top: AppSizes.s4,
        bottom: AppSizes.s4,
      ),
      decoration: BoxDecoration(color: tc.bg, borderRadius: BorderRadius.circular(AppSizes.rSm)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (temporary) ...<Widget>[
            Icon(AppIcons.temporary, size: AppSizes.chipIcon - 2, color: tc.fg),
            const SizedBox(width: AppSizes.s4),
          ],
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
          ),
          if (remove != null) ...<Widget>[
            const SizedBox(width: AppSizes.s2),
            AppPressable(
              onPressed: remove,
              radius: AppSizes.rSm,
              semanticLabel: '${TagStrings.pickerRemove.tr()}: $label',
              builder: (BuildContext context, PressState s) => Container(
                width: AppSizes.s16,
                height: AppSizes.s16,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: s.hovered ? c.surface.withValues(alpha: 0.6) : AppColors.transparent,
                  borderRadius: BorderRadius.circular(AppSizes.rSm),
                ),
                child: Icon(AppIcons.close, size: AppSizes.chipIcon - 2, color: tc.fg),
              ),
            ),
          ],
        ],
      ),
    );
    final String? endsText = ends;
    if (endsText != null) {
      chip = Tooltip(message: endsText, child: chip);
    }
    return Semantics(label: endsText == null ? label : '$label, $endsText', child: chip);
  }
}

/// The "+ Tag" chip that opens the tag picker; [shortcut] shows the key hint ("Ctrl T").
class AppTagAddChip extends StatelessWidget {
  const AppTagAddChip({required this.label, required this.onPressed, this.shortcut, super.key});

  final String label;
  final VoidCallback? onPressed;
  final String? shortcut;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String? key = shortcut;
    return AppPressable(
      onPressed: onPressed,
      radius: AppSizes.rSm,
      semanticLabel: label,
      builder: (BuildContext context, PressState s) => Container(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSizes.s8,
          vertical: AppSizes.s4 - 1,
        ),
        decoration: BoxDecoration(
          color: s.hovered ? c.surface : c.surfaceSunken,
          borderRadius: BorderRadius.circular(AppSizes.rSm),
          border: Border.all(color: c.borderControl),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSizes.s4,
          children: <Widget>[
            Icon(AppIcons.add, size: AppSizes.chipIcon - 2, color: c.textSecondary),
            Text(
              label,
              style: t.caption.copyWith(color: c.textSecondary, fontWeight: FontWeight.w500),
            ),
            if (key != null)
              Container(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s4),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(AppSizes.rSm - 1),
                  border: Border.all(color: c.border),
                ),
                child: Text(
                  key,
                  textDirection: ui.TextDirection.ltr,
                  style: t.numeric(t.caption.copyWith(color: c.textMuted)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
