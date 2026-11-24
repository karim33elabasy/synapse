import 'package:flutter/foundation.dart';

/// How big the whole interface is drawn on this PC (Settings › This PC › Display size), in
/// percent. Kept in `device_settings`, never synced: each PC has its own screen.
abstract class DisplaySize {
  /// The sizes offered, smallest first.
  static const List<int> steps = <int>[80, 90, 100, 110, 125];

  /// The size of every PC whose owner never chose one, except small Linux screens (see
  /// [platformDefault]).
  static const int normal = 100;

  /// Below this logical width (in Flutter pixels, after the system's display scaling) a Linux
  /// PC starts at 90%: GNOME at 150% or 200% leaves too little room for the screens at 100%.
  static const double linuxSmallWidth = 1280;

  /// A stored value, or null when it is missing or not one of [steps].
  static int? parse(String? value) {
    final int? p = int.tryParse(value ?? '');
    return steps.contains(p) ? p : null;
  }

  /// The size used while nothing was chosen on this PC. Windows and the others keep 100%; Linux
  /// starts at 90% when the screen (or the window, when the screen is unknown) is narrower than
  /// [linuxSmallWidth] logical pixels.
  static int platformDefault({required TargetPlatform platform, required double logicalWidth}) {
    if (platform == TargetPlatform.linux && logicalWidth > 0 && logicalWidth < linuxSmallWidth) {
      return 90;
    }
    return normal;
  }

  /// The next size up, or [percent] when it is the largest.
  static int larger(int percent) {
    for (final int s in steps) {
      if (s > percent) {
        return s;
      }
    }
    return steps.last;
  }

  /// The next size down, or [percent] when it is the smallest.
  static int smaller(int percent) {
    for (final int s in steps.reversed) {
      if (s < percent) {
        return s;
      }
    }
    return steps.first;
  }
}
