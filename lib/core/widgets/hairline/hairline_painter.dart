// Hairline © Lucas Marques, MIT. The paint model of @lucasmarkes/hairline 0.5.1 (src/core/styles.ts)
// as one Paint per class.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/widgets/hairline/hairline_geometry.dart';
import 'package:synapse/core/widgets/hairline/hairline_scene.dart';

/// The width of the view box every figure is drawn in.
const double hairlineBoxWidth = 400;

/// The height of the view box.
const double hairlineBoxHeight = 320;

/// Paints a [HairlineScene] back to front: plates are filled with [plate] (the colour of the
/// surface beneath) so what is behind a plate is hidden; strokes use the four hairline colours at
/// [strokeWidth] logical pixels at any size, round joins and caps; `.dash` is 1 on, 3 off;
/// `.dot` is a filled shape without a stroke; a stroke colour change fades over 260 ms.
class HairlinePainter extends CustomPainter {
  HairlinePainter({
    required this.scene,
    required this.colors,
    required this.plate,
    this.strokeWidth = 0.8,
  }) : super(repaint: scene);

  final HairlineScene scene;
  final HairlineColors colors;
  final Color plate;
  final double strokeWidth;

  Color _color(HairlineStroke r) => switch (r) {
    HairlineStroke.hi => colors.hi,
    HairlineStroke.edge => colors.edge,
    HairlineStroke.mid => colors.mid,
    HairlineStroke.lo => colors.lo,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final double s = math.min(size.width / hairlineBoxWidth, size.height / hairlineBoxHeight);
    final double ox = (size.width - hairlineBoxWidth * s) / 2;
    final double oy = (size.height - hairlineBoxHeight * s) / 2;
    final double now = scene.timeMs();
    final Paint fill = Paint()
      ..style = PaintingStyle.fill
      ..color = plate;
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final Paint dotPaint = Paint()..style = PaintingStyle.fill;
    Offset at(Offset p) => Offset(ox + p.dx * s, oy + p.dy * s);

    for (final HairlineMark m in scene.marks()) {
      final ({HairlineStroke from, HairlineStroke to, double t}) f = m.fadeAt(now);
      final Color c = f.from == f.to
          ? _color(f.to)
          : Color.lerp(_color(f.from), _color(f.to), f.t)!;
      if (m.isDot) {
        dotPaint.color = c;
        if (m.kind == HairlineMarkKind.circle) {
          canvas.drawCircle(at(Offset(m.cx, m.cy)), m.r * s, dotPaint);
        } else {
          canvas.drawOval(
            Rect.fromCenter(
              center: at(Offset(m.cx, m.cy)),
              width: m.rx * 2 * s,
              height: m.ry * 2 * s,
            ),
            dotPaint,
          );
        }
        continue;
      }
      if (m.kind != HairlineMarkKind.path) {
        // An ellipse or circle that is not a dot: drawn as a plate.
        final Rect r = m.kind == HairlineMarkKind.circle
            ? Rect.fromCircle(center: at(Offset(m.cx, m.cy)), radius: m.r * s)
            : Rect.fromCenter(
                center: at(Offset(m.cx, m.cy)),
                width: m.rx * 2 * s,
                height: m.ry * 2 * s,
              );
        if (!m.noFill) canvas.drawOval(r, fill);
        if (!m.noStroke) canvas.drawOval(r, stroke..color = c);
        continue;
      }
      if (m.d.isEmpty) continue;
      final Path path = Path();
      for (final HlSub sub in m.d.subs) {
        if (sub.pts.isEmpty) continue;
        final Offset first = at(sub.pts.first);
        path.moveTo(first.dx, first.dy);
        for (int i = 1; i < sub.pts.length; i++) {
          final Offset q = at(sub.pts[i]);
          path.lineTo(q.dx, q.dy);
        }
        if (sub.closed) path.close();
      }
      if (!m.noFill) canvas.drawPath(path, fill);
      if (!m.noStroke) {
        stroke.color = c;
        canvas.drawPath(m.dashed ? _dashed(path, 1, 3) : path, stroke);
      }
    }
  }

  /// [path] cut into [on] pixels of line and [off] pixels of gap (round caps make dots of it).
  static Path _dashed(Path path, double on, double off) {
    final Path out = Path();
    for (final ui.PathMetric metric in path.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        out.addPath(metric.extractPath(d, math.min(d + on, metric.length)), Offset.zero);
        d += on + off;
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(HairlinePainter old) =>
      old.scene != scene ||
      old.colors != colors ||
      old.plate != plate ||
      old.strokeWidth != strokeWidth;
}
