import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';

/// The page behind the glass: the flat `canvas` plus two soft light pools (a violet one at the top
/// start, a cyan one at the bottom end), as the direction page's `--app-canvas`. The pools sit on
/// the start and end sides, so they mirror in Arabic. Painted once inside a [RepaintBoundary]
/// (static, no animation); flat `canvas` at the Off effects level. A change of level never mounts
/// [child] again.
class AppAmbientCanvas extends StatelessWidget {
  const AppAmbientCanvas({this.child, super.key});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool pools = AppEffects.of(context).ambientAllowed;
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    if (!pools && child == null) {
      return ColoredBox(color: c.canvas);
    }
    // One shape at every level: only the pools layer changes. Switching between a Stack and the
    // bare child would mount [child] again (losing its state) whenever the level changes, e.g.
    // when the Automatic governor steps down on a slow frame.
    return ColoredBox(
      color: c.canvas,
      child: Stack(
        fit: StackFit.passthrough,
        children: <Widget>[
          Positioned.fill(
            child: pools
                ? RepaintBoundary(
                    child: CustomPaint(
                      painter: _PoolsPainter(a: c.ambientA, b: c.ambientB, rtl: rtl),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          ?child,
        ],
      ),
    );
  }
}

class _PoolsPainter extends CustomPainter {
  const _PoolsPainter({required this.a, required this.b, required this.rtl});

  final Color a;
  final Color b;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    // `ellipse 900px 520px at 8% -12%` and `800px 520px at 105% 105%`, fading out at 62%.
    _pool(canvas, size, a, 0.08, -0.12, 900, 520);
    _pool(canvas, size, b, 1.05, 1.05, 800, 520);
  }

  void _pool(Canvas canvas, Size size, Color colour, double fx, double fy, double rx, double ry) {
    final double x = (rtl ? 1 - fx : fx) * size.width;
    final double y = fy * size.height;
    canvas
      ..save()
      ..translate(x, y)
      ..scale(rx / ry, 1);
    final Rect circle = Rect.fromCircle(center: Offset.zero, radius: ry);
    canvas.drawRect(
      circle.inflate(ry),
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[colour, colour.withValues(alpha: 0)],
          stops: const <double>[0, 0.62],
        ).createShader(circle),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PoolsPainter old) => old.a != a || old.b != b || old.rtl != rtl;
}
