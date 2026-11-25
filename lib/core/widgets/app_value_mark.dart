import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';

/// A small word + icon next to a value, saying something about it ("may still change", "still counting",
/// "sample data", "removed", "last month's rate"). Never colour alone (ui-contract.md, specs/018); the optional
/// [help] explains it on hover or long press and is read aloud with the word.
class AppValueMark extends StatelessWidget {
  const AppValueMark({
    required this.label,
    required this.icon,
    this.tone = AppTone.neutral,
    this.help,
    super.key,
  });

  final String label;
  final IconData icon;
  final AppTone tone;

  /// Why the mark is there, already translated.
  final String? help;

  @override
  Widget build(BuildContext context) {
    final ({Color fg, Color bg}) tc = toneColors(context.colors, tone);
    final String? why = help;
    final Widget mark = Semantics(
      label: why == null || why.isEmpty ? label : '$label. $why',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSizes.s4 + AppSizes.s2,
          vertical: AppSizes.s2,
        ),
        decoration: BoxDecoration(color: tc.bg, borderRadius: BorderRadius.circular(AppSizes.rLg)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSizes.s4,
          children: <Widget>[
            Icon(icon, size: AppSizes.s12, color: tc.fg),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption.copyWith(color: tc.fg, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
    if (why == null || why.isEmpty) {
      return mark;
    }
    return Tooltip(message: why, waitDuration: const Duration(milliseconds: 400), child: mark);
  }
}
