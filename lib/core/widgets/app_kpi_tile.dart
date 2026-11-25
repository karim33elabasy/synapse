import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';

/// One key figure of a report (specs/018 ui-contract "Key figures"): its name with an info tip that explains it,
/// the value in aligned digits, an optional mark under it (an `AppValueMark`) and an optional [footer] (a small
/// bar with its words, as the tracking tile). While [loading], a quiet placeholder keeps the tile's size.
class AppKpiTile extends StatelessWidget {
  const AppKpiTile({
    required this.label,
    required this.value,
    this.help,
    this.mark,
    this.footer,
    this.loading = false,
    super.key,
  });

  final String label;

  /// Already formatted ("13,486 EGP", "×1.8", "—").
  final String value;

  /// What the figure counts, from which date, and why it can be a dash; already translated.
  final String? help;
  final Widget? mark;
  final Widget? footer;
  final bool loading;

  /// The figure inside a tile: 28 / 32 (the page's `.kpi` value).
  static const double _valueSize = 28;
  static const double _valueLine = 32;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String? why = help;
    return AppGlass(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSizes.s16,
        vertical: AppSizes.s12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s4,
        children: <Widget>[
          Row(
            spacing: AppSizes.s4,
            children: <Widget>[
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(color: c.textSecondary),
                ),
              ),
              if (why != null && why.isNotEmpty) AppInfoTip(title: label, body: why),
            ],
          ),
          if (loading)
            Semantics(
              label: label,
              child: Container(
                height: AppSizes.s24,
                width: AppSizes.s64 + AppSizes.s32,
                margin: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s2 + AppSizes.s2),
                decoration: BoxDecoration(
                  color: c.surfaceSunken,
                  borderRadius: BorderRadius.circular(AppSizes.rSm),
                ),
              ),
            )
          else
            Semantics(
              label: '$label: $value',
              excludeSemantics: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                // Figures read left to right in Arabic too ("×1.8", "35 / 39").
                // The figure in Space Grotesk at tile size, lit from the start: the text colour
                // sliding to 65% text + 35% primary.
                child: ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (Rect bounds) => LinearGradient(
                    colors: <Color>[
                      c.textPrimary,
                      Color.lerp(c.textPrimary, c.primary, 0.35) ?? c.textPrimary,
                    ],
                  ).createShader(bounds),
                  child: Text(
                    value,
                    maxLines: 1,
                    textDirection: TextDirection.ltr,
                    style: t.figure.copyWith(
                      fontSize: _valueSize,
                      height: _valueLine / _valueSize,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          if (!loading && mark != null) mark!,
          if (!loading && footer != null) footer!,
        ],
      ),
    );
  }
}
