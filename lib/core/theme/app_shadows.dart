import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';

/// Depth levels 0 to 3 (docs/DESIGN_SYSTEM.md section 4, specs/020 data-model section 2.2).
/// Level 0 is a border, no shadow. The glass set is long, soft and tinted; `solid: true` is the
/// set for the Off effects level (small, grey, none in dark: raised surfaces do the work).
abstract class AppShadows {
  static const Color _solidTint = Color(0xFF101828);

  static List<BoxShadow> level1(AppColors c, {bool solid = false}) {
    if (solid) {
      return c.isDark
          ? const <BoxShadow>[]
          : <BoxShadow>[
              BoxShadow(
                color: _solidTint.withValues(alpha: 0.06),
                blurRadius: 2,
                offset: const Offset(0, 1),
              ),
            ];
    }
    return <BoxShadow>[
      c.isDark
          ? BoxShadow(
              color: c.shadow.withValues(alpha: 0.90),
              blurRadius: 40,
              spreadRadius: -24,
              offset: const Offset(0, 20),
            )
          : BoxShadow(
              color: c.shadow.withValues(alpha: 0.35),
              blurRadius: 30,
              spreadRadius: -18,
              offset: const Offset(0, 10),
            ),
    ];
  }

  static List<BoxShadow> level2(AppColors c, {bool solid = false}) {
    if (solid) {
      return c.isDark
          ? const <BoxShadow>[]
          : <BoxShadow>[
              BoxShadow(
                color: _solidTint.withValues(alpha: 0.12),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ];
    }
    return <BoxShadow>[
      c.isDark
          ? BoxShadow(
              color: c.shadow.withValues(alpha: 0.90),
              blurRadius: 60,
              spreadRadius: -24,
              offset: const Offset(0, 30),
            )
          : BoxShadow(
              color: c.shadow.withValues(alpha: 0.45),
              blurRadius: 50,
              spreadRadius: -24,
              offset: const Offset(0, 24),
            ),
    ];
  }

  static List<BoxShadow> level3(AppColors c, {bool solid = false}) {
    if (solid) {
      return c.isDark
          ? const <BoxShadow>[]
          : <BoxShadow>[
              BoxShadow(
                color: _solidTint.withValues(alpha: 0.18),
                blurRadius: 48,
                offset: const Offset(0, 24),
              ),
            ];
    }
    return c.isDark
        ? <BoxShadow>[
            BoxShadow(
              color: c.shadow.withValues(alpha: 0.95),
              blurRadius: 100,
              spreadRadius: -20,
              offset: const Offset(0, 40),
            ),
            // The 1-px ring that lifts a dark sheet off a dark page.
            const BoxShadow(color: Color(0x0FFFFFFF), spreadRadius: 1),
          ]
        : <BoxShadow>[
            BoxShadow(
              color: c.shadow.withValues(alpha: 0.55),
              blurRadius: 90,
              spreadRadius: -30,
              offset: const Offset(0, 40),
            ),
          ];
  }

  /// The primary button's coloured glow. Not painted at the Off effects level. The inner top
  /// line of the button is [topHighlight], drawn by the button itself (Flutter has no inset shadow).
  static List<BoxShadow> glow(AppColors c) {
    return c.isDark
        ? <BoxShadow>[
            const BoxShadow(color: Color(0x809A8CFF), spreadRadius: 1),
            BoxShadow(color: c.glow, blurRadius: 30, spreadRadius: -8, offset: const Offset(0, 10)),
          ]
        : <BoxShadow>[
            BoxShadow(color: c.glow, blurRadius: 22, spreadRadius: -8, offset: const Offset(0, 8)),
          ];
  }

  /// The keyboard focus ring: a gap of the surface colour, the accent ring, a soft halo.
  /// Listed bottom to top, so the surface gap sits above the accent ring. Stays at every
  /// effects level (focus must always be visible).
  static List<BoxShadow> focusRing(AppColors c) {
    return <BoxShadow>[
      BoxShadow(color: c.focusHalo, blurRadius: 18, spreadRadius: 2),
      BoxShadow(color: c.accent, spreadRadius: 4),
      BoxShadow(color: c.surface, spreadRadius: 2),
    ];
  }

  /// The 1-px top light line of every glass level.
  static BorderSide topHighlight(AppColors c) => BorderSide(color: c.glassHighlight);
}
