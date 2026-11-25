import 'package:flutter/material.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';

/// Durations and curves (docs/DESIGN_SYSTEM.md section 4). Motion explains a change.
abstract class AppMotion {
  /// Hover, press, checkbox, glow growth.
  static const Duration instant = Duration(milliseconds: 140);

  /// Menus, chips, row flash, toast, page entry.
  static const Duration quick = Duration(milliseconds: 240);

  /// Side sheet, dialog, panel resize.
  static const Duration gentle = Duration(milliseconds: 420);

  /// The standard curve.
  static const Curve easeOut = Cubic(0.22, 1, 0.36, 1);

  /// Same curve as [easeOut]; the name is kept (no overshoot).
  static const Curve emphasized = Cubic(0.22, 1, 0.36, 1);

  /// A light overshoot: only a side sheet or a dialog entering uses it. Menus and data never bounce.
  static const Curve sheet = Cubic(0.34, 1.3, 0.64, 1);

  /// A pressed button shrinks to this scale.
  static const double pressScale = 0.97;

  /// A page rises this many logical pixels while it fades in.
  static const double pageRise = 8;

  /// A page enters from this blur (sigma) to none, at the Full effects level only.
  static const double blurInSigma = 8;

  /// All durations become zero when the system or this PC asks to reduce motion.
  static Duration of(BuildContext context, Duration d) {
    return AppEffects.reduceMotionOf(context) ? Duration.zero : d;
  }

  /// Like [of], but opacity fades keep their time: a fade is not movement.
  static Duration fade(BuildContext context, Duration d) => d;

  /// [c] normally; a straight line when motion is reduced (no overshoot, no easing flourish).
  static Curve curveOf(BuildContext context, Curve c) {
    return AppEffects.reduceMotionOf(context) ? Curves.linear : c;
  }
}
