import 'package:flutter/material.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';
import 'package:synapse/core/widgets/app_glass.dart';

/// How the navigation rail looks in Obsidian Glass (specs/020 contracts section 2.3), kept in core
/// so the shell stays free of gradients and glows: the dark `rail` with a faint top sheen and a
/// 1-px end border, and an active item as a violet pill with a luminous inner edge, a glow (not at
/// the Off effects level) and a cyan icon with a soft shadow. The glow is part of the neon budget.
abstract class AppRailStyle {
  static const Color _sheen = Color(0x0AFFFFFF);
  static const Color _endEdge = Color(0x0FFFFFFF);
  static const Color _activeEdge = Color(0x739A8CFF);
  static const Color _activeGlow = Color(0xB39A8CFF);

  /// The rail panel: `rail` fill, a white 4% to 0 sheen from the top, a 1-px border on the end side.
  static BoxDecoration panel(BuildContext context) {
    final AppColors c = context.colors;
    final bool off = AppEffects.of(context).level == EffectsLevel.off;
    return BoxDecoration(
      color: c.rail,
      gradient: off
          ? null
          : LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              // A gradient replaces `color`, so both ends are the rail colour itself.
              colors: <Color>[Color.alphaBlend(_sheen, c.rail), c.rail],
            ),
      border: const BorderDirectional(end: BorderSide(color: _endEdge)),
    );
  }

  /// The soft cyan glow behind the active item's icon (null for any other item).
  static List<Shadow>? iconShadows(BuildContext context, {required bool active}) {
    if (!active || AppEffects.of(context).level == EffectsLevel.off) {
      return null;
    }
    final AppColors c = context.colors;
    return <Shadow>[Shadow(color: c.accent.withValues(alpha: 0.8), blurRadius: 6)];
  }
}

/// One rail item's frame: transparent, a soft white wash while [hovered], or the active pill with
/// its luminous 1-px inner edge and an outer glow (painted outside the pill only; not at Off).
class AppRailPill extends StatelessWidget {
  const AppRailPill({
    required this.active,
    required this.hovered,
    required this.height,
    required this.padding,
    required this.child,
    super.key,
  });

  final bool active;
  final bool hovered;
  final double height;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final BorderRadius radius = BorderRadius.circular(AppSizes.rMd);
    final bool glow = active && AppEffects.of(context).level != EffectsLevel.off;
    final BoxDecoration face = !active
        ? BoxDecoration(
            color: hovered ? c.onRailStrong.withValues(alpha: 0.08) : AppColors.transparent,
            borderRadius: radius,
          )
        : BoxDecoration(
            color: c.railActive,
            borderRadius: radius,
            border: Border.all(color: AppRailStyle._activeEdge),
          );
    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          if (glow)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: OutsideShadowPainter(
                    shadows: const <BoxShadow>[
                      BoxShadow(color: AppRailStyle._activeGlow, blurRadius: 24, spreadRadius: -6),
                    ],
                    radius: radius,
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: face,
              child: Padding(padding: padding, child: child),
            ),
          ),
        ],
      ),
    );
  }
}
