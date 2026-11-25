// Hairline © Lucas Marques, MIT. Ported from @lucasmarkes/hairline 0.5.1 (src/figures/terrain.ts).

import 'dart:math' as math;

import 'package:synapse/core/widgets/hairline/hairline_geometry.dart';
import 'package:synapse/core/widgets/hairline/hairline_motion.dart';
import 'package:synapse/core/widgets/hairline/hairline_scene.dart';
import 'package:synapse/core/widgets/hairline/hairline_stage.dart';

/// Eighty-one pillars on a plinth that rise around the pointer and rest as a dune with two rises.
class TerrainFigure extends HairlineFigureSpec {
  const TerrainFigure();

  static const int _n = 9;
  static const double _cell = 14;
  static const double _foot = 11;
  static const double _hmax = 58;
  static const double _ext = _n * _cell;
  static const double _pb = 5;

  @override
  String get id => 'terrain';

  /// Radius in cells.
  @override
  List<double> get table => const <double>[1.5, 3, 5];

  static double _falloff(double u) => u <= 0
      ? 1
      : u <= 0.417
      ? 1 - u / 0.417 * 0.6875
      : u <= 1
      ? 0.3125 - (u - 0.417) / 0.583 * 0.2185
      : 0.094;

  @override
  HairlineEngine mount(HairlineEnv env, double value) => _TerrainEngine(env, value);
}

class _Column {
  _Column(this.i, this.j, this.h0, this.ring, this.inner, this.el)
    : sp = HairlineSpring(h0, eps: 0.04);

  final int i;
  final int j;
  final double h0;
  final List<HlRing> ring;
  final List<HlRing> inner;
  final HairlineSpring sp;
  final HlSolid el;
  double drawn = double.nan;
}

class _TerrainEngine implements HairlineEngine {
  _TerrainEngine(this.env, double value) : _radius = value * TerrainFigure._cell {
    const double ext = TerrainFigure._ext;
    const double pb = TerrainFigure._pb;
    cam.fit(
      <List<double>>[
        <double>[-6, -6, -pb],
        <double>[ext + 6, ext + 6, -pb],
        <double>[ext + 6, -6, -pb],
        <double>[-6, ext + 6, -pb],
        <double>[0, 0, TerrainFigure._hmax * 0.75],
      ],
      200,
      166,
    );
    final HairlineScene scene = env.scene;
    _g = scene.g(scene.root);
    final (List<HlRing> pr, List<HlRing> pi) = rings(-6, -6, ext + 6, ext + 6, 9, 2.2);
    scene.put(scene.solid(_g), prism(p, front, pr, pi, -pb, 0));
    for (int s = 0; s <= 2 * (TerrainFigure._n - 1); s++) {
      for (int i = 0; i < TerrainFigure._n; i++) {
        final int j = s - i;
        if (j < 0 || j >= TerrainFigure._n) continue;
        final double u = i / (TerrainFigure._n - 1);
        final double v = j / (TerrainFigure._n - 1);
        final double h0 =
            4 +
            25 * math.exp(-(math.pow(u - 0.22, 2) + math.pow(v - 0.74, 2)) / 0.07) +
            12 * math.exp(-(math.pow(u - 0.8, 2) + math.pow(v - 0.26, 2)) / 0.035);
        final double x0 = i * TerrainFigure._cell + (TerrainFigure._cell - TerrainFigure._foot) / 2;
        final double y0 = j * TerrainFigure._cell + (TerrainFigure._cell - TerrainFigure._foot) / 2;
        final (List<HlRing> ring, List<HlRing> inner) = rings(
          x0,
          y0,
          x0 + TerrainFigure._foot,
          y0 + TerrainFigure._foot,
          2.6,
          0.9,
        );
        _cols.add(_Column(i, j, h0, ring, inner, scene.solid(_g)));
      }
    }
    _mark = scene.g(_g);
    for (int k = 0; k < 9; k++) {
      _md.add(scene.flatDot(_mark, cam, 0.55, k == 4 ? 'dot' : 'dot m'));
    }
    _peak = _cols.reduce((_Column a, _Column b) => b.h0 > a.h0 ? b : a);
    for (final _Column c in _cols) {
      _byCell['${c.i},${c.j}'] = c;
    }
    _want = _peak;
    _board = env.register(_tick);
  }

  final HairlineEnv env;
  final HairlineCamera cam = HairlineCamera(45, 0.5, 1.58);
  late final Projector p = cam.project;
  late final RingTest front = facing(cam);
  late final HairlineGroup _g;
  late final HairlineGroup _mark;
  final List<_Column> _cols = <_Column>[];
  final List<HairlineMark> _md = <HairlineMark>[];
  final Map<String, _Column> _byCell = <String, _Column>{};
  late final _Column _peak;
  late final HairlineBoard _board;
  double _radius;
  (double, double)? _over;
  _Column? _mc;
  late _Column _want;

  void _drawMark() {
    if (!identical(_want, _mc)) {
      _mc = _want;
      _mc!.el.g.after(_mark);
    }
    final _Column mc = _mc!;
    final double cx = (mc.i + 0.5) * TerrainFigure._cell;
    final double cy = (mc.j + 0.5) * TerrainFigure._cell;
    final double h = math.max(0.6, mc.sp.x);
    for (int k = 0; k < _md.length; k++) {
      env.scene.place(_md[k], p(cx + (k % 3 - 1) * 2.5, cy + ((k ~/ 3) - 1) * 2.5, h));
    }
  }

  void _drawCol(_Column c) {
    final double h = math.max(0.6, c.sp.x);
    if (h == c.drawn) return;
    c.drawn = h;
    env.scene.put(c.el, prism(p, front, c.ring, c.inner, 0, h));
    c.el.sil.toggle('hi', h > TerrainFigure._hmax * 0.5);
  }

  bool _tick(double dt, double now) {
    bool m = false;
    for (final _Column c in _cols) {
      if (env.stepS(c.sp, dt)) m = true;
      _drawCol(c);
    }
    _drawMark();
    return m;
  }

  void _retarget() {
    final (double, double)? over = _over;
    for (final _Column c in _cols) {
      if (over == null) {
        c.sp.t = c.h0;
        continue;
      }
      final double dx = (c.i + 0.5) * TerrainFigure._cell - over.$1;
      final double dy = (c.j + 0.5) * TerrainFigure._cell - over.$2;
      c.sp.t = TerrainFigure._hmax * TerrainFigure._falloff(math.sqrt(dx * dx + dy * dy) / _radius);
    }
    if (over != null) {
      final int i = clampD((over.$1 / TerrainFigure._cell).floorToDouble(), 0, 8).toInt();
      final int j = clampD((over.$2 / TerrainFigure._cell).floorToDouble(), 0, 8).toInt();
      _want = _byCell['$i,$j']!;
      env.read('cell $i·$j');
    } else {
      _want = _peak;
      env.read('rest');
    }
    _board.wake();
  }

  @override
  void pointerMove(double x, double y) {
    _over = cam.unproject(x, y, 0);
    _retarget();
  }

  @override
  void pointerLeave() {
    _over = null;
    _retarget();
  }

  @override
  void setValue(double v) {
    _radius = v * TerrainFigure._cell;
    if (_over != null) _retarget();
  }

  @override
  void dispose() => _board.unregister();
}
