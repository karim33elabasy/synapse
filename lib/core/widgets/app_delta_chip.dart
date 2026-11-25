import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// The change of a figure against the period of the same length just before (specs/019 ui-contract): an arrow,
/// the signed difference, the percent and a word ("up", "down", "same"), so colour is never the only signal. The
/// colour stays neutral unless [goodWhenUp] says which way is good. With nothing before (zero), it shows "—" and
/// says why on hover and to a screen reader.
class AppDeltaChip extends StatelessWidget {
  const AppDeltaChip({
    required this.current,
    required this.previous,
    this.goodWhenUp,
    this.format,
    this.help,
    super.key,
  });

  final int current;
  final int previous;

  /// true: up is good (green), down bad (red); false: the reverse; null: neutral either way.
  final bool? goodWhenUp;

  /// Formats the difference (money, a count); defaults to grouped digits.
  final String Function(int value)? format;

  /// What is compared with what ("Compared with the 31 days before"), already translated.
  final String? help;

  static final NumberFormat _n = NumberFormat.decimalPattern('en');

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final int diff = current - previous;
    final bool none = previous == 0;
    final AppTone tone = none || diff == 0 || goodWhenUp == null
        ? AppTone.neutral
        : (diff > 0) == goodWhenUp
        ? AppTone.success
        : AppTone.danger;
    final ({Color fg, Color bg}) tc = toneColors(c, tone);
    final String word = diff > 0
        ? GrowthStrings.deltaUp.tr()
        : diff < 0
        ? GrowthStrings.deltaDown.tr()
        : GrowthStrings.deltaSame.tr();
    final String amount = (format ?? _n.format)(diff.abs());
    final String figure = none
        ? '—'
        : '${diff > 0
              ? '+'
              : diff < 0
              ? '−'
              : ''}$amount · ${(100 * diff / previous.abs()).round().abs()}%';
    final String spoken = none ? GrowthStrings.dashNoPrevious.tr() : '$word $figure';
    final Widget chip = Semantics(
      label: help == null ? spoken : '$spoken. $help',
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
            if (!none)
              Icon(
                diff > 0
                    ? AppIcons.deltaUp
                    : diff < 0
                    ? AppIcons.deltaDown
                    : AppIcons.deltaSame,
                size: AppSizes.s12,
                color: tc.fg,
              ),
            // Figures read left to right in Arabic too.
            Text(
              figure,
              textDirection: TextDirection.ltr,
              style: context.type
                  .numeric(context.type.caption)
                  .copyWith(color: tc.fg, fontWeight: FontWeight.w500),
            ),
            if (!none)
              Text(
                word,
                style: context.type.caption.copyWith(color: tc.fg, fontWeight: FontWeight.w500),
              ),
          ],
        ),
      ),
    );
    final String tip = none ? GrowthStrings.dashNoPrevious.tr() : (help ?? '');
    if (tip.isEmpty) {
      return chip;
    }
    return Tooltip(message: tip, waitDuration: const Duration(milliseconds: 400), child: chip);
  }
}
