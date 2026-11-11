import 'package:flutter/material.dart';

/// Durations and curves (docs/DESIGN_SYSTEM.md section 4). Motion explains a change.
abstract class AppMotion {
  static const Duration instant = Duration(milliseconds: 100);
  static const Duration quick = Duration(milliseconds: 200);
  static const Duration gentle = Duration(milliseconds: 320);

  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutQuart;

  /// All durations become zero when the system asks to reduce motion.
  static Duration of(BuildContext context, Duration d) {
    return MediaQuery.of(context).disableAnimations ? Duration.zero : d;
  }
}
