import 'package:flutter/painting.dart';
import 'package:synapse/core/theme/app_colors.dart';

/// The two gradients of the design system as `LinearGradient`s (docs/DESIGN_SYSTEM.md section 2).
/// Gradients are for the primary button, the one hero card's thread, the "now" ticket and funnel
/// bars only (specs/020, the neon budget). Directions follow the reading direction, so the light
/// comes from the start side in Arabic too.
abstract class AppGradients {
  /// The primary button, 135 degrees; [hover] for the pointer-over state.
  static LinearGradient primary(AppColors c, {bool hover = false}) {
    return LinearGradient(
      begin: AlignmentDirectional.topStart,
      end: AlignmentDirectional.bottomEnd,
      colors: hover ? c.primaryGradientHover : c.primaryGradient,
    );
  }

  /// The brand gradient, 120 degrees, at [AppColors.brandGradientStops]. Text on it is
  /// [AppColors.onBrand].
  static LinearGradient brand(AppColors c) {
    return LinearGradient(
      begin: const AlignmentDirectional(-1, -0.58),
      end: const AlignmentDirectional(1, 0.58),
      colors: c.brandGradient,
      stops: AppColors.brandGradientStops,
    );
  }
}
