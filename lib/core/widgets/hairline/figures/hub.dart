// Hairline © Lucas Marques, MIT. Ported from @lucasmarkes/hairline 0.5.1 (src/figures/hub.ts).

import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:synapse/core/widgets/hairline/hairline_geometry.dart';
import 'package:synapse/core/widgets/hairline/hairline_motion.dart';
import 'package:synapse/core/widgets/hairline/hairline_scene.dart';
import 'package:synapse/core/widgets/hairline/hairline_stage.dart';

/// A hub and eight tiles on a grid: the tile under the pointer rises and its link turns solid;
/// its neighbours rise less.
class HubFigure extends HairlineFigureSpec {
  const HubFigure();

  static const double d4 = 52;
  static const double hs = 10;
  static const double t5 = 3;
  static const double hub = 18;
  static const double ht = 8;
  static const List<double> fall = <double>[1, 0.5, 0.2, 0.06, 0];
  static const double step = 70;
  static const double hit = 40;
  static const List<List<double>> jit = <List<double>>[
    <double>[2, -2],
    <double>[-2, 1.5],
    <double>[1.5, 2.5],
    <double>[-2.5, -1],
    <double>[2, 1.5],
    <double>[-1.5, 2],
    <double>[2.5, -1.5],
    <double>[-2, -2.5],
  ];
  static const List<List<int>> cells = <List<int>>[
    <int>[-1, -1],
    <int>[0, -1],
    <int>[1, -1],
    <int>[1, 0],
    <int>[1, 1],
    <int>[0, 1],
    <int>[-1, 1],
    <int>[-1, 0],
  ];

  @override
  String get id => 'hub';

  /// Rise, in view-box units.
  @override
  List<double> get table => const <double>[10, 16, 24];

  @override
  List<Offset?> get tour => const <Offset?>[
    Offset(205, 112),
    Offset(260, 144),
    Offset(328, 179),
    Offset(263, 207),
    Offset(201, 243),
    Offset(131, 209),
    Offset(76, 177),
    Offset(136, 141),
    null,
  ];

  @override
  HairlineEngine mount(HairlineEnv env, double value) => _HubEngine(env, value);
}

class _Tile {
  _Tile(this.k, this.x, this.y)
    : sp = HairlineSpring(0, k: 70, c: 14),
      lk = HairlineSpring(0, k: 120, c: 21, eps: 2e-3),
      hw = HairlineTween(0, 220);

  final int k;
  final double x;
  final double y;
  final HairlineSpring sp;
  final HairlineSpring lk;
  final HairlineTween hw;
  double drawn = double.nan;
  double due = 0;
  double tgt = 0;
  bool pend = false;
  bool on = false;
  int n = 0;
  double a = 0;
  double b = 0;
  late List<HlRing> ring;
  late List<HlRing> inner;
  late HlSolid el;
  late HairlineMark slot;
  late HairlineMark line;
}

class _HubEngine implements HairlineEngine {
  _HubEngine(this.env, double value) : _lift = value {
    const double d4 = HubFigure.d4;
    const double hs = HubFigure.hs;
    const double hubS = HubFigure.hub;
    const double ht = HubFigure.ht;
    final HairlineScene scene = env.scene;
    const double e2 = 3 * d4 / 2 - 4;
    final List<List<double>> pts = <List<double>>[
      <double>[-e2, -e2, 0],
      <double>[e2, -e2, 0],
      <double>[e2, e2, 0],
      <double>[-e2, e2, 0],
    ];
    for (int k = 0; k < HubFigure.cells.length; k++) {
      final int i = HubFigure.cells[k][0];
      final int j = HubFigure.cells[k][1];
      final List<double> jt = HubFigure.jit[k];
      pts
        ..add(<double>[i * d4 + jt[0] - hs, j * d4 + jt[1] - hs, 24 * 1.15 + HubFigure.t5])
        ..add(<double>[i * d4 + jt[0] + hs, j * d4 + jt[1] + hs, 24 * 1.15 + HubFigure.t5]);
    }
    cam.fit(pts, 200, 166);
    final HairlineGroup g = scene.g(scene.root);
    HlPath d = HlPath.empty;
    for (double v = -e2; v <= e2 + 1; v += d4 / 2) {
      d = d + seg(p(v, -e2, 0), p(v, e2, 0)) + seg(p(-e2, v, 0), p(e2, v, 0));
    }
    scene.path(g, cls: 'nf lo', d: d);
    for (int k = 0; k < HubFigure.cells.length; k++) {
      final int i = HubFigure.cells[k][0];
      final int j = HubFigure.cells[k][1];
      _tiles.add(_Tile(k, i * d4 + HubFigure.jit[k][0], j * d4 + HubFigure.jit[k][1]));
    }
    final List<_Tile> ringSorted = List<_Tile>.of(_tiles)
      ..sort((_Tile a, _Tile b) => (math.atan2(a.y, a.x) - math.atan2(b.y, b.x)).sign.toInt());
    for (int n = 0; n < ringSorted.length; n++) {
      ringSorted[n].n = n;
    }
    for (final _Tile t in _tiles) {
      final double m = math.max(t.x.abs(), t.y.abs());
      t.a = hubS / m;
      t.b = 1 - hs / m;
      final List<Offset> h10 = hull(<Offset>[
        for (final List<double> c in const <List<double>>[
          <double>[-hubS, -hubS],
          <double>[hubS, -hubS],
          <double>[hubS, hubS],
          <double>[-hubS, hubS],
        ]) ...<Offset>[p(c[0], c[1], 0), p(c[0], c[1], ht)],
      ]);
      bool inside(Offset q) {
        double s0 = 0;
        for (int i = 0; i < h10.length; i++) {
          final Offset a = h10[i];
          final Offset b = h10[(i + 1) % h10.length];
          final double c = (b.dx - a.dx) * (q.dy - a.dy) - (b.dy - a.dy) * (q.dx - a.dx);
          if (c * s0 < 0) return false;
          if (c != 0) s0 = c;
        }
        return true;
      }

      double u = t.a;
      while (u < t.b - 0.05 && inside(p(t.x * u, t.y * u, 0))) {
        u += 5e-3;
      }
      t.a = math.min(u + 0.01, t.b - 0.1);
      final double len = math.sqrt(t.x * t.x + t.y * t.y) * (t.b - t.a);
      final int n = math.max(2, (len / 6 + 0.5).floor());
      HlPath dd = HlPath.empty;
      for (int i = 0; i < n; i++) {
        final double u0 = t.a + (t.b - t.a) * (i + 0.15) / n;
        final double u1 = t.a + (t.b - t.a) * (i + 0.65) / n;
        dd = dd + seg(p(t.x * u0, t.y * u0, 0), p(t.x * u1, t.y * u1, 0));
      }
      scene.path(g, cls: 'nf', d: dd);
    }
    for (final _Tile t in _tiles) {
      t.slot = scene.path(g, cls: 'nf lo');
      t.line = scene.path(g, cls: 'nf hi');
    }
    final List<_Tile?> order = <_Tile?>[..._tiles, null]
      ..sort((_Tile? a, _Tile? b) {
        final double da = a != null ? a.x + a.y : 0;
        final double db = b != null ? b.x + b.y : 0;
        return (da - db).sign.toInt();
      });
    for (final _Tile? t in order) {
      if (t == null) {
        final List<HlRing> r = rrect(-hubS, -hubS, hubS, hubS, 7, 8);
        final List<HlRing> ri = inset(cam, r, 1.3);
        final List<HlRing> fr = inset(cam, r, 2.8);
        final List<HlRing> mr = rrect(-7, -7, 7, 7, 2, 8);
        scene.put(scene.solid(g), slab3(p, front, r, ri, 0, ht));
        scene.path(g, cls: 'nf lo', d: open(ringAt(p, <HlRing>[...fr, fr.first], ht)));
        _mark = scene.path(g, cls: 'nf hi', d: open(ringAt(p, <HlRing>[...mr, mr.first], ht)));
        continue;
      }
      t.ring = rrect(t.x - hs, t.y - hs, t.x + hs, t.y + hs, 4, 8);
      t.inner = inset(cam, t.ring, 1.1);
      t.el = scene.solid(g);
    }
    _top = _tiles.map((_Tile t) => p(t.x, t.y, HubFigure.t5)).toList();
    _hubAt = p(0, 0, ht);
    _board = env.register(_tick);
  }

  final HairlineEnv env;
  final HairlineCamera cam = HairlineCamera(45, 0.5, 1.76);
  late final Projector p = cam.project;
  late final RingTest front = facing(cam);
  final List<_Tile> _tiles = <_Tile>[];
  late final HairlineMark _mark;
  late final HairlineBoard _board;
  late final List<Offset> _top;
  late final Offset _hubAt;
  final HairlineTween _hubW = HairlineTween(1, 240);
  bool _hubOn = true;
  double _lift;
  int _act = -1;

  void _draw(_Tile t, double now) {
    final double z = math.max(0, t.sp.x);
    final double l = clampD(t.lk.x, 0, 1);
    final double w = env.tval(t.hw, now);
    if (z != t.drawn) {
      t.drawn = z;
      env.scene.put(t.el, slab3(p, front, t.ring, t.inner, z, z + HubFigure.t5));
      t.slot.d = z > 0.4 ? poly(ringAt(p, t.ring, 0)) : HlPath.empty;
    }
    if ((w > 0.5) != t.on) {
      t.on = w > 0.5;
      t.el.sil.toggle('hi', t.on);
    }
    final double e = t.a + (t.b - t.a) * l;
    t.line.d = l > 2e-3 ? seg(p(t.x * t.a, t.y * t.a, 0), p(t.x * e, t.y * e, 0)) : HlPath.empty;
  }

  bool _tick(double dt, double now) {
    bool moving = false;
    for (final _Tile t in _tiles) {
      if (t.pend) {
        if (now >= t.due) {
          t.pend = false;
          if (t.tgt > t.sp.t) {
            t.sp.use(k: 70, c: 14);
          } else {
            t.sp.use(k: 40, c: 12.4);
          }
          t.sp.t = t.tgt;
        } else {
          moving = true;
        }
      }
      if (env.stepS(t.sp, dt)) moving = true;
      if (env.stepS(t.lk, dt)) moving = true;
      if (!env.tdone(t.hw, now)) moving = true;
      _draw(t, now);
    }
    final bool hw = env.tval(_hubW, now) > 0.5;
    if (hw != _hubOn) {
      _hubOn = hw;
      _mark.setClasses(hw ? 'nf hi' : 'nf lo');
    }
    if (!env.tdone(_hubW, now)) moving = true;
    return moving;
  }

  int _hit(double sx, double sy) {
    if ((Offset(sx, sy) - _hubAt).distance < 30) return -1;
    int a = -1;
    double best = HubFigure.hit;
    for (int k = 0; k < _top.length; k++) {
      final double m = (Offset(sx, sy) - _top[k]).distance;
      if (m < best) {
        best = m;
        a = k;
      }
    }
    if (a != _act && _act >= 0) {
      final double held = (Offset(sx, sy) - _top[_act]).distance;
      if (held < HubFigure.hit && best > 0.8 * held) return _act;
    }
    return a;
  }

  int _hops(_Tile t, int from) => math.min((t.n - from + 8) % 8, (from - t.n + 8) % 8);

  void _setActive(int a) {
    if (a == _act) return;
    final double now = env.now;
    final int from = a >= 0 ? _tiles[a].n : _tiles[_act].n;
    _act = a;
    for (final _Tile t in _tiles) {
      final int hop = _hops(t, from);
      final double tgt = a < 0 ? 0 : _lift * HubFigure.fall[hop];
      final bool rising = tgt > t.tgt;
      final double delay = env.reduced
          ? 0
          : rising
          ? hop * HubFigure.step
          : a < 0
          ? (4 - hop) * 25.0
          : hop == 0
          ? 60
          : 0;
      t.tgt = tgt;
      t.due = now + delay;
      t.pend = true;
      final bool on = t.k == a;
      if (on) {
        t.lk.use(k: 120, c: 21, eps: 2e-3);
      } else {
        t.lk.use(k: 36, c: 11.6, eps: 2e-3);
      }
      t.lk.t = on ? 1 : 0;
      t.hw.dur = on ? 220 : 260;
      env.tset(t.hw, on ? 1 : 0, now, on ? 60 : 0);
    }
    _hubW.dur = a < 0 ? 280 : 200;
    env.tset(_hubW, a < 0 ? 1 : 0, now, a < 0 ? 180 : 0);
    env.read(a < 0 ? 'rest' : 'tile ${a + 1}');
    _board.wake();
  }

  @override
  void pointerMove(double x, double y) => _setActive(_hit(x, y));

  @override
  void pointerLeave() => _setActive(-1);

  @override
  void setValue(double v) {
    _lift = v;
    if (_act >= 0) {
      final int from = _tiles[_act].n;
      for (final _Tile t in _tiles) {
        t.tgt = t.sp.t = _lift * HubFigure.fall[_hops(t, from)];
        t.pend = false;
      }
      _board.wake();
    }
  }

  @override
  void dispose() => _board.unregister();
}
