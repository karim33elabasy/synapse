// Hairline © Lucas Marques, MIT. Ported from @lucasmarkes/hairline 0.5.1 (src/figures/plot.ts).

import 'dart:ui' show Offset;

import 'package:synapse/core/widgets/hairline/hairline_geometry.dart';
import 'package:synapse/core/widgets/hairline/hairline_motion.dart';
import 'package:synapse/core/widgets/hairline/hairline_scene.dart';
import 'package:synapse/core/widgets/hairline/hairline_stage.dart';

/// A bar chart with no data: seven flat tabs on its base, before a plate of grid lines. The
/// pointer brushes them, and each lifts a little, the nearest most, and drops back to zero.
class PlotFigure extends HairlineFigureSpec {
  const PlotFigure();

  static const int n = 7;
  static const double x0 = 13;
  static const double dx = 10;
  static const double tw = 5;
  static const double ty0 = 6;
  static const double ty1 = 11;
  static const double th = 1;
  static const double l = 2 * x0 + (n - 1) * dx;
  static const double d8 = 16;
  static const double bz = 3.6;
  static const double py = 2;
  static const double pt = 2;
  static const double hp = 34;
  static const int grid = 4;
  static const double ax = 7;
  static const double tick = 4;
  static const double proud = 2.2;
  static const int mark = 4;
  static const double s4 = 3.2;
  static const double kick = 16.4;
  static const int arc = 5;

  @override
  String get id => 'plot';

  /// Lift, in view-box units.
  @override
  List<double> get table => const <double>[3, 6, 12];

  static double falloff(double d) => 1 / (1 + 0.5 * d * d);

  @override
  HairlineEngine mount(HairlineEnv env, double value) => _PlotEngine(env, value);
}

class _Tab {
  _Tab(this.ring, this.inner, this.el, this.sp);

  final List<HlRing> ring;
  final List<HlRing> inner;
  final HlSolid el;
  final HairlineSpring sp;
  double drawn = double.nan;
}

class _PlotEngine implements HairlineEngine {
  _PlotEngine(this.env, double value) : _lift = value {
    final HairlineScene scene = env.scene;
    final double top = const PlotFigure().table[2];
    cam.fit(
      <List<double>>[
        <double>[0, 0, -PlotFigure.bz],
        <double>[PlotFigure.l, 0, -PlotFigure.bz],
        <double>[0, PlotFigure.d8, -PlotFigure.bz],
        <double>[PlotFigure.l, PlotFigure.d8, -PlotFigure.bz],
        <double>[0, PlotFigure.py, PlotFigure.hp],
        <double>[PlotFigure.l, PlotFigure.py, PlotFigure.hp],
      ],
      200,
      166,
    );
    _top = top;
    final HairlineGroup g = scene.g(scene.root);
    final (List<HlRing> bo, List<HlRing> bi) = rings(0, 0, PlotFigure.l, PlotFigure.d8, 6, 1.6);
    scene.put(scene.solid(g), prism(p, front, bo, bi, -PlotFigure.bz, 0));
    final List<Offset> face0 = _face(PlotFigure.py);
    final List<Offset> face1 = _face(PlotFigure.py + PlotFigure.pt);
    scene.put(
      scene.solid(g),
      HlShape(poly(hull(<Offset>[...face0, ...face1])), open(face1.sublist(_edge0, _edge1))),
    );
    Offset at2(double x, double z) => p(x, PlotFigure.py + PlotFigure.pt, z);
    final List<double> zs = List<double>.generate(
      PlotFigure.grid,
      (int k) => PlotFigure.hp * (k + 1) / (PlotFigure.grid + 1),
    );
    HlPath gridD = HlPath.empty;
    for (final double z in zs) {
      gridD = gridD + seg(at2(PlotFigure.ax, z), at2(PlotFigure.l - 7, z));
    }
    scene.path(g, cls: 'nf lo', d: gridD);
    HlPath axD = seg(at2(PlotFigure.ax, 0), at2(PlotFigure.ax, PlotFigure.hp - 4));
    for (final double z in zs) {
      axD = axD + seg(at2(PlotFigure.ax - PlotFigure.tick, z), at2(PlotFigure.ax, z));
    }
    scene.path(g, cls: 'nf', d: axD);
    for (int i = 0; i < PlotFigure.n; i++) {
      final double x = PlotFigure.x0 + i * PlotFigure.dx;
      final (List<HlRing> r, List<HlRing> r2) = rings(
        x - PlotFigure.tw / 2,
        PlotFigure.ty0,
        x + PlotFigure.tw / 2,
        PlotFigure.ty1,
        1.2,
        0.4,
      );
      _tabs.add(
        _Tab(
          r,
          r2,
          scene.solid(g),
          HairlineSpring(i == PlotFigure.mark ? PlotFigure.proud : 0, k: 40, c: 11, eps: 0.02),
        ),
      );
    }
    _loop = env.register(_tick);
    _cx = List<double>.generate(
      PlotFigure.n,
      (int i) => p(PlotFigure.x0 + i * PlotFigure.dx, (PlotFigure.ty0 + PlotFigure.ty1) / 2, 0).dx,
    );
    _choose(-1);
    _drawTabs();
  }

  static final List<Offset> _faceXz = fillet(
    const <Offset>[
      Offset(PlotFigure.l - 2, 0),
      Offset(PlotFigure.l - 2, PlotFigure.hp),
      Offset(2, PlotFigure.hp),
      Offset(2, 0),
    ],
    const <double>[0.6, 4, 4, 0.6],
    PlotFigure.arc,
  );
  static const int _edge0 = PlotFigure.arc;
  static const int _edge1 = 3 * (PlotFigure.arc + 1);

  final HairlineEnv env;
  final HairlineCamera cam = HairlineCamera(45, 0.5, PlotFigure.s4);
  late final Projector p = cam.project;
  late final RingTest front = facing(cam);
  final List<_Tab> _tabs = <_Tab>[];
  late final HairlineBoard _loop;
  late final List<double> _cx;
  late final double _top;
  double _lift;
  int _picked = -2;

  List<Offset> _face(double y) => _faceXz.map((Offset q) => p(q.dx, y, q.dy)).toList();

  void _drawTabs() {
    for (final _Tab t in _tabs) {
      final double h = clampD(t.sp.x, 0, _top);
      if (h == t.drawn) continue;
      t.drawn = h;
      env.scene.put(t.el, prism(p, front, t.ring, t.inner, 0, PlotFigure.th + h));
    }
  }

  bool _tick(double dt, double now) {
    bool m = false;
    for (final _Tab t in _tabs) {
      m = env.stepS(t.sp, dt) || m;
    }
    _drawTabs();
    return m;
  }

  void _kick(int a) {
    for (int i = 0; i < _tabs.length; i++) {
      final HairlineSpring s = _tabs[i].sp;
      final double need = _lift * PlotFigure.falloff((i - a).abs().toDouble()) - s.x;
      if (need > 0) s.v = s.v > PlotFigure.kick * need ? s.v : PlotFigure.kick * need;
    }
    _loop.wake();
  }

  void _choose(int a) {
    if (a == _picked) return;
    _picked = a;
    for (int i = 0; i < _tabs.length; i++) {
      _tabs[i].sp.t = a < 0 && i == PlotFigure.mark ? PlotFigure.proud : 0;
    }
    if (a >= 0) _kick(a);
    for (int i = 0; i < _tabs.length; i++) {
      _tabs[i].el.sil.toggle('hi', i == (a < 0 ? PlotFigure.mark : a));
    }
    env.read(a < 0 ? 'rest' : 'bar ${a + 1} · 0');
    _loop.wake();
  }

  @override
  void pointerMove(double x, double y) {
    int best = 0;
    for (int i = 0; i < _cx.length; i++) {
      if ((x - _cx[i]).abs() < (x - _cx[best]).abs()) best = i;
    }
    _choose(best);
  }

  @override
  void pointerLeave() => _choose(-1);

  @override
  void setValue(double v) {
    _lift = v;
    if (_picked >= 0) _kick(_picked);
  }

  @override
  void dispose() => _loop.unregister();
}
