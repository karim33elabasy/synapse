// Hairline © Lucas Marques, MIT. Ported from @lucasmarkes/hairline 0.5.1 (src/core/motion.ts).

import 'dart:math' as math;

import 'package:synapse/core/widgets/hairline/hairline_geometry.dart';

/// A critically damped spring (stiffness [k], damping [c], mass [m]) that settles within [eps].
class HairlineSpring {
  HairlineSpring(this.x, {this.k = 100, this.c = 18, this.m = 1, this.eps = 0.01}) : t = x;

  double x;
  double v = 0;
  double t;
  double k;
  double c;
  double m;
  double eps;

  /// Takes the stiffness and damping (and optionally the tolerance) of another preset.
  void use({required double k, required double c, double? eps}) {
    this.k = k;
    this.c = c;
    if (eps != null) {
      this.eps = eps;
    }
  }

  /// Advances by [dt] seconds in 240 Hz sub-steps; true while it still moves. Under reduced
  /// motion it jumps to its target.
  bool step(double dt, {required bool reduced}) {
    if (reduced) {
      x = t;
      v = 0;
      return false;
    }
    final int n = math.max(1, (dt * 240).ceil());
    final double h = dt / n;
    for (int i = 0; i < n; i++) {
      final double a = (-k * (x - t) - c * v) / m;
      v += a * h;
      x += v * h;
    }
    if ((x - t).abs() < eps && v.abs() < eps * 10) {
      x = t;
      v = 0;
      return false;
    }
    return true;
  }
}

/// A CSS `cubic-bezier(x1, y1, x2, y2)` as a function from time (0..1) to progress.
double Function(double) bezier(double x1, double y1, double x2, double y2) {
  final double cx = 3 * x1;
  final double bx = 3 * (x2 - x1) - cx;
  final double ax2 = 1 - cx - bx;
  final double cy = 3 * y1;
  final double by = 3 * (y2 - y1) - cy;
  final double ay = 1 - cy - by;
  double bx_(double u) => ((ax2 * u + bx) * u + cx) * u;
  double by_(double u) => ((ay * u + by) * u + cy) * u;
  double dx(double u) => (3 * ax2 * u + 2 * bx) * u + cx;
  return (double t) {
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    double u = t;
    for (int i = 0; i < 8; i++) {
      final double e = bx_(u) - t;
      if (e.abs() < 1e-5) break;
      final double d = dx(u);
      if (d.abs() < 1e-6) break;
      u -= e / d;
    }
    if (!(u >= 0 && u <= 1) || (bx_(u) - t).abs() > 1e-4) {
      double lo = 0;
      double hi = 1;
      u = t;
      for (int i = 0; i < 24; i++) {
        if (bx_(u) < t) {
          lo = u;
        } else {
          hi = u;
        }
        u = (lo + hi) / 2;
      }
    }
    return by_(u);
  };
}

/// The easing of every lift and draw: `cubic-bezier(0.32, 0.72, 0, 1)`.
final double Function(double) easeLift = bezier(0.32, 0.72, 0, 1);

/// The stroke-colour transition of a figure: `cubic-bezier(0.5, 0, 0.1, 1)`, 260 ms.
final double Function(double) easeStroke = bezier(0.5, 0, 0.1, 1);

const double strokeFadeMs = 260;

/// A timed move from one value to another (the original's `tween`).
class HairlineTween {
  HairlineTween(double v, [this.dur = 700]) : from = v, to = v;

  double from;
  double to;
  double t0 = -1e9;
  double dur;

  double value(double now, {required bool reduced}) {
    final double p = clampD((now - t0) / dur, 0, 1);
    return from + (to - from) * (reduced ? 1 : easeLift(p));
  }

  void set(double target, double now, double delay, {required bool reduced}) {
    if (to == target) return;
    from = value(now, reduced: reduced);
    to = target;
    t0 = now + delay;
  }

  bool done(double now, {required bool reduced}) => reduced || now >= t0 + dur;
}
