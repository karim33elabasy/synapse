// Hairline © Lucas Marques, MIT. Ported from @lucasmarkes/hairline 0.5.1 (src/figures/phone.ts).

import 'dart:ui' show Offset;

import 'package:synapse/core/widgets/hairline/hairline_geometry.dart';
import 'package:synapse/core/widgets/hairline/hairline_motion.dart';
import 'package:synapse/core/widgets/hairline/hairline_scene.dart';
import 'package:synapse/core/widgets/hairline/hairline_stage.dart';

/// A phone in layers: glass, board, battery, shell. Moving across opens the gap; moving down
/// picks a layer.
class PhoneFigure extends HairlineFigureSpec {
  const PhoneFigure();

  static const double w = 68;
  static const double l = 140;
  static const double r4 = 11;
  static const double gmax = 40;
  static const double tg = 2;
  static const double tb = 1.6;
  static const double tc = 1.8;
  static const double tbat = 7;
  static const double ts = 6;
  static const double tbump = 2.2;
  static const double tl = 0.9;
  static const double stack = tg + tb + tc + tbat + ts + tbump + tl;
  static const List<String> names = <String>['glass', 'board', 'battery', 'shell'];
  static const List<double> rest = <double>[0.36, 0.3, 1.2];
  static const double min = 0.08;
  static const int pivot = 1;

  @override
  String get id => 'phone';

  /// Gap between layers, in view-box units.
  @override
  List<double> get table => const <double>[16, 28, 40];

  @override
  HairlineEngine mount(HairlineEnv env, double value) => _PhoneEngine(env, value);
}

const double _w = PhoneFigure.w;
const double _l = PhoneFigure.l;

const List<List<double>> _boardPts = <List<double>>[
  <double>[4, _l - 44],
  <double>[_w - 4, _l - 44],
  <double>[_w - 4, _l - 5],
  <double>[36, _l - 5],
  <double>[36, _l - 30],
  <double>[4, _l - 30],
];
const double _bx0 = 9;
const double _by0 = 12;
const double _bx1 = _w - 9;
const double _by1 = _l - 48;
const List<double> _bat = <double>[_bx0, _by0, _bx1, _by1];
const List<List<double>> _chips = <List<double>>[
  <double>[10, _l - 41, 26, _l - 34, 1.4],
  <double>[45, _l - 40, 54, _l - 35, 1.2],
  <double>[57, _l - 42, 62, _l - 36, 1.2],
  <double>[42, _l - 27, 56, _l - 13, 1.8],
];
const List<List<double>> _rect = <List<double>>[
  <double>[0, 0],
  <double>[_w, 0],
  <double>[_w, _l],
  <double>[0, _l],
];
const List<List<List<double>>> _foot = <List<List<double>>>[
  _rect,
  _boardPts,
  <List<double>>[
    <double>[_bx0, _by0],
    <double>[_bx1, _by0],
    <double>[_bx1, _by1],
    <double>[_bx0, _by1],
  ],
  _rect,
];
const List<double> _thick = <double>[
  PhoneFigure.tg,
  PhoneFigure.tb,
  PhoneFigure.tbat,
  PhoneFigure.ts,
];

List<double> _bases(List<double> g) {
  final List<double> b = <double>[0];
  const List<double> t = <double>[
    PhoneFigure.tg,
    PhoneFigure.tb + PhoneFigure.tc,
    PhoneFigure.tbat,
  ];
  for (int j = 0; j < 3; j++) {
    b.add(b[j] + t[j] + g[j]);
  }
  final double mid = (b[3] + PhoneFigure.ts + PhoneFigure.tbump + PhoneFigure.tl) / 2;
  return b.map((double z) => z - mid).toList();
}

bool _inside(Offset pt, List<Offset> pg) {
  bool c = false;
  for (int i = 0, j = pg.length - 1; i < pg.length; j = i++) {
    final double xi = pg[i].dx;
    final double yi = pg[i].dy;
    final double xj = pg[j].dx;
    final double yj = pg[j].dy;
    if ((yi > pt.dy) != (yj > pt.dy) && pt.dx < (xj - xi) * (pt.dy - yi) / (yj - yi) + xi) {
      c = !c;
    }
  }
  return c;
}

List<HlRing> _at(List<HlRing> ring, double cx, double cy) =>
    ring.map((HlRing q) => q.shifted(cx, cy)).toList();

class _Chip {
  _Chip(this.ring, this.inner, this.h, this.el);

  final List<HlRing> ring;
  final List<HlRing> inner;
  final double h;
  final HlSolid el;
}

class _Lens {
  _Lens(this.ring, this.inner, this.eye, this.el, this.glass);

  final List<HlRing> ring;
  final List<HlRing> inner;
  final List<HlRing> eye;
  final HlSolid el;
  final HairlineMark glass;
}

class _PhoneEngine implements HairlineEngine {
  _PhoneEngine(this.env, double value) : _gap = value {
    final HairlineScene scene = env.scene;
    final double h10 = (PhoneFigure.stack + 3 * PhoneFigure.gmax) / 2;
    cam.fit(
      <List<double>>[
        <double>[0, 0, -h10],
        <double>[_w + 2.2, _l, -h10],
        <double>[_w + 2.2, 0, -h10],
        <double>[0, _l, -h10],
        <double>[0, 0, h10],
        <double>[_w + 2.2, 0, h10],
        <double>[0, _l, h10],
      ],
      200,
      166,
    );
    final HairlineGroup g = scene.g(scene.root);
    outer = rrect(0, 0, _w, _l, PhoneFigure.r4, 8);
    _ext = extremes(p, outer).sublist(0, 2);
    _guide = scene.path(g, cls: 'nf dash');
    final HairlineGroup gg = scene.g(g);
    final HlSolid glass = scene.solid(gg);
    final List<HlRing> gIn = rrect(1.2, 1.2, _w - 1.2, _l - 1.2, PhoneFigure.r4 - 1.2, 8);
    final List<Offset> disp = fillet(
      const <Offset>[
        Offset(4, 4),
        Offset(_w - 4, 4),
        Offset(_w - 4, _l - 4),
        Offset(_w / 2 + 12, _l - 4),
        Offset(_w / 2 + 12, _l - 10),
        Offset(_w / 2 - 12, _l - 10),
        Offset(_w / 2 - 12, _l - 4),
        Offset(4, _l - 4),
      ],
      const <double>[7.5, 7.5, 7.5, 2, 3.5, 3.5, 2, 7.5],
    );
    final HairlineMark dispM = scene.path(gg, cls: 'nf');
    final HairlineMark lensF = scene.path(gg, cls: 'nf');
    final HairlineMark slit = scene.path(gg, cls: 'nf lo');
    final List<HlRing> camF = _at(circ(1.5, 16), _w / 2 + 6, _l - 7);
    final HairlineGroup bg = scene.g(g);
    final List<Offset> bf = fillet(
      _boardPts.map((List<double> q) => Offset(q[0], q[1])).toList(),
      const <double>[4, 4, 4, 4, 3, 4],
    );
    final HairlineMark bBack = scene.path(bg, cls: 'lo');
    final HairlineMark bFace = scene.path(bg, cls: 'sil');
    final List<_Chip> chips = _chips.map((List<double> c) {
      final (List<HlRing> ring, List<HlRing> inner) = rings(c[0], c[1], c[2], c[3], 1.5, 0.7);
      return _Chip(ring, inner, c[4], scene.solid(bg));
    }).toList();
    final HairlineGroup tg = scene.g(g);
    final HlSolid battery = scene.solid(tg);
    final (List<HlRing> batR, List<HlRing> batI) = rings(
      _bat[0],
      _bat[1],
      _bat[2],
      _bat[3],
      6,
      1.6,
    );
    final List<Offset> tab = fillet(
      const <Offset>[
        Offset(41, _l - 48),
        Offset(52, _l - 48),
        Offset(52, _l - 31),
        Offset(41, _l - 31),
      ],
      const <double>[0.5, 0.5, 2, 2],
    );
    final HairlineMark tBack = scene.path(tg, cls: 'lo');
    final HairlineMark tFace = scene.path(tg);
    final HlSolid conn = scene.solid(tg);
    final (List<HlRing> conR, List<HlRing> conI) = rings(42, _l - 38, 51, _l - 32, 1.5, 0.7);
    final HairlineGroup sg = scene.g(g);
    final HlSolid shell = scene.solid(sg);
    final List<HlRing> sIn = rrect(1.8, 1.8, _w - 1.8, _l - 1.8, PhoneFigure.r4 - 1.8, 8);
    final List<({List<HlRing> ring, List<HlRing> inner, HlSolid el})> buttons =
        <List<double>>[
          <double>[_l - 68, _l - 58],
          <double>[_l - 54, _l - 44],
        ].map((List<double> y) {
          final (List<HlRing> ring, List<HlRing> inner) = rings(
            _w - 0.5,
            y[0],
            _w + 2.2,
            y[1],
            1.2,
            0.5,
          );
          return (ring: ring, inner: inner, el: scene.solid(sg));
        }).toList();
    final HlSolid bump = scene.solid(sg);
    final List<HlRing> bumpR = rrect(7, _l - 33, 33, _l - 7, 7, 6);
    final List<HlRing> bumpI = rrect(8, _l - 32, 32, _l - 8, 6, 6);
    final List<_Lens> lenses =
        <List<double>>[
          <double>[14.5, _l - 25.5],
          <double>[25.5, _l - 14.5],
        ].map((List<double> c) {
          final HlSolid el = scene.solid(sg);
          return _Lens(
            _at(circ(4.6, 24), c[0], c[1]),
            _at(circ(3.6, 24), c[0], c[1]),
            _at(circ(1.9, 16), c[0], c[1]),
            el,
            scene.path(el.g, cls: 'nf lo'),
          );
        }).toList();
    final HairlineMark flash = scene.path(sg, cls: 'nf');
    final List<HlRing> fl = _at(circ(1.7, 16), 25.5, _l - 25.5);

    HlPath flat(List<Offset> pts, double z) =>
        poly(pts.map((Offset q) => p(q.dx, q.dy, z)).toList());

    _draw = <void Function(double)>[
      (double z) {
        scene.put(glass, prism(p, front, outer, gIn, z, z + PhoneFigure.tg));
        final double t = z + PhoneFigure.tg;
        dispM.d = flat(disp, t);
        lensF.d = poly(ringAt(p, camF, t));
        slit.d = seg(p(_w / 2 - 6, _l - 7, t), p(_w / 2 + 1.5, _l - 7, t));
      },
      (double z) {
        bBack.d = flat(bf, z);
        bFace.d = flat(bf, z + PhoneFigure.tb);
        for (final _Chip c in chips) {
          scene.put(
            c.el,
            prism(p, front, c.ring, c.inner, z + PhoneFigure.tb, z + PhoneFigure.tb + c.h),
          );
        }
      },
      (double z) {
        scene.put(battery, prism(p, front, batR, batI, z, z + PhoneFigure.tbat));
        tBack.d = flat(tab, z + 0.8);
        tFace.d = flat(tab, z + 1.4);
        scene.put(conn, prism(p, front, conR, conI, z + 1.4, z + 2.6));
      },
      (double z) {
        scene.put(shell, prism(p, front, outer, sIn, z, z + PhoneFigure.ts));
        for (final b in buttons) {
          scene.put(b.el, prism(p, front, b.ring, b.inner, z + 1.6, z + 4.4));
        }
        final double t = z + PhoneFigure.ts;
        final double u = t + PhoneFigure.tbump;
        scene.put(bump, prism(p, front, bumpR, bumpI, t, u));
        for (final _Lens l in lenses) {
          scene.put(l.el, prism(p, front, l.ring, l.inner, u, u + PhoneFigure.tl));
          l.glass.d = poly(ringAt(p, l.eye, u + PhoneFigure.tl));
        }
        flash.d = poly(ringAt(p, fl, u));
      },
    ];
    _sils = <HairlineMark>[glass.sil, bFace, battery.sil, shell.sil];
    _gs = _targets().map((double t) => HairlineSpring(t, eps: 0.01)).toList();
    _board = env.register(_tick);
    _setAct(-1);
  }

  final HairlineEnv env;
  final HairlineCamera cam = HairlineCamera(45, 0.5, 1.5);
  late final Projector p = cam.project;
  late final RingTest front = facing(cam);
  late final List<HlRing> outer;
  late final List<HlRing> _ext;
  late final HairlineMark _guide;
  late final List<void Function(double)> _draw;
  late final List<HairlineMark> _sils;
  late final List<HairlineSpring> _gs;
  late final HairlineBoard _board;
  double _gap;
  double? _share;
  double _origin = PhoneFigure.pivot.toDouble();
  Offset? _lastP;
  final List<double> _drawn = <double>[double.nan, double.nan, double.nan, double.nan];

  List<double> _targets() => <int>[
    0,
    1,
    2,
  ].map((int j) => _gap * (_share == null ? PhoneFigure.rest[j] : _share!)).toList();

  bool _tick(double dt, double now) {
    final List<double> t18 = _targets();
    final List<int> order = <int>[0, 1, 2]
      ..sort((int a, int b) {
        final double da = ((a + 0.5 - _origin).abs() - (b + 0.5 - _origin).abs());
        return da.sign.toInt();
      });
    bool m = false;
    for (final int j in order) {
      final double d = j + 0.5 - _origin;
      final int k = d > 0 ? j - 1 : j + 1;
      _gs[j].t = d.abs() < 1 ? t18[j] : t18[j] + _gs[k].x - t18[k];
      if (env.stepS(_gs[j], dt)) m = true;
    }
    final List<double> b = _bases(_gs.map((HairlineSpring s) => s.x).toList());
    bool changed = false;
    for (int i = 0; i < b.length; i++) {
      if (b[i] != _drawn[i]) {
        _drawn[i] = b[i];
        _draw[i](b[i]);
        changed = true;
      }
    }
    if (changed) {
      HlPath d = HlPath.empty;
      for (final HlRing q in _ext) {
        d = d + seg(p(q.u, q.v, b[3]), p(q.u, q.v, b[0] + PhoneFigure.tg));
      }
      _guide.d = d;
    }
    return m;
  }

  int _pick(Offset pt) {
    final List<double> b = _bases(_targets());
    for (int i = 3; i >= 0; i--) {
      final List<List<double>> f = _foot[i];
      final List<Offset> top = f.map((List<double> q) => p(q[0], q[1], b[i] + _thick[i])).toList();
      final List<Offset> shape = i == 1
          ? top
          : hull(<Offset>[...top, ...f.map((List<double> q) => p(q[0], q[1], b[i]))]);
      if (_inside(pt, shape)) return i;
    }
    int best = 0;
    double bd = double.infinity;
    for (int i = 0; i < b.length; i++) {
      final double dy = (p(_w / 2, _l / 2, b[i] + _thick[i]).dy - pt.dy).abs();
      if (dy < bd) {
        bd = dy;
        best = i;
      }
    }
    return best;
  }

  void _setAct(int a) {
    if (a >= 0) _origin = a.toDouble();
    final int lit = a >= 0 ? a : PhoneFigure.pivot;
    for (int i = 0; i < _sils.length; i++) {
      _sils[i].toggle('hi', i == lit);
    }
    env.read(a >= 0 ? PhoneFigure.names[a] : 'rest');
    _board.wake();
  }

  @override
  void pointerMove(double x, double y) {
    _lastP = Offset(x, y);
    _share = lerpD(PhoneFigure.min, 1, clampD((x - 60) / 280, 0, 1));
    _setAct(_pick(_lastP!));
  }

  @override
  void pointerLeave() {
    _lastP = null;
    _share = null;
    _setAct(-1);
  }

  @override
  void setValue(double v) {
    _gap = v;
    if (_lastP != null) _setAct(_pick(_lastP!));
    _board.wake();
  }

  @override
  void dispose() => _board.unregister();
}
