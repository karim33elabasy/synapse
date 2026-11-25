import 'dart:math' as math;
import 'dart:ui' show Color;

/// WCAG 2.x contrast, the same formula as the direction page (docs/design/design-directions.html).
/// Used by the token contrast test and the gallery's token section.
abstract class Contrast {
  /// [fg] drawn over [bg] (alpha is respected: a translucent colour is blended first).
  static Color over(Color fg, Color bg) {
    final double a = fg.a;
    return Color.from(
      alpha: 1,
      red: fg.r * a + bg.r * (1 - a),
      green: fg.g * a + bg.g * (1 - a),
      blue: fg.b * a + bg.b * (1 - a),
    );
  }

  static double _channel(double v) {
    return v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }

  /// Relative luminance of an opaque colour.
  static double luminance(Color c) {
    return 0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);
  }

  /// The ratio (1 to 21) of [fg] on [bg]; both are made opaque over a black page if translucent.
  static double ratio(Color fg, Color bg) {
    final Color back = over(bg, const Color(0xFF000000));
    final Color front = over(fg, back);
    final double l1 = luminance(front);
    final double l2 = luminance(back);
    final double hi = math.max(l1, l2);
    final double lo = math.min(l1, l2);
    return (hi + 0.05) / (lo + 0.05);
  }
}
