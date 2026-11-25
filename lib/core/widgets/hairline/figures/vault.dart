// Hairline © Lucas Marques, MIT. Ported from @lucasmarkes/hairline 0.5.1 (src/figures/vault.ts).

import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:synapse/core/widgets/hairline/hairline_geometry.dart';
import 'package:synapse/core/widgets/hairline/hairline_motion.dart';
import 'package:synapse/core/widgets/hairline/hairline_scene.dart';
import 'package:synapse/core/widgets/hairline/hairline_stage.dart';

/// A vault door: circling the pointer turns its dial, which coasts and catches every ten; on
/// forty its three bolts draw back.
class VaultFigure extends HairlineFigureSpec {
  const VaultFigure();

  static const double r8 = 40;
  static const double dp = 14;
  static const double zc = 64;
  static const double rd = 17;
  static const double dt = 4;
  static const double kn = 6;
  static const double kh = 6;
  static const double gap = 10;
  static const double kl = 11;
  static const double kw = 12;
  static const double kd = 10;
  static const double br = 3.6;
  static const double hx = -r8 - 8;
  static const double hr = 4.6;
  static const double wx0 = -70;
  static const double wx1 = 70;
  static const double wz1 = 130;
  static const double wt = 14;
  static const double combo = 40;
  static const double rest16 = 30;
  static const double step = 50;
  static const double wmax = 150;
  static const List<double> theta = <double>[72, 26, -20];

  @override
  String get id => 'vault';

  @override
  double get defaultIntensity => 0.7;

  /// Coast, in milliseconds.
  @override
  List<double> get table => const <double>[250, 600, 1500];

  @override
  HairlineEngine mount(HairlineEnv env, double value) => _VaultEngine(env, value);
}

final List<double> _v2 = <double>[
  math.sqrt1_2 * math.sqrt(0.75),
  math.sqrt1_2 * math.sqrt(0.75),
  0.5,
];

List<double> _dir(double deg) => <double>[
  math.cos(deg * math.pi / 180),
  0,
  math.sin(deg * math.pi / 180),
];

double _wrap(double d) => ((d + 50) % 100 + 100) % 100 - 50;

/// A bar: the ring swept along [e] from [s0] to [s1], placed in the plane spanned by [a] and [b].
HlShape _bar(
  Projector p,
  List<double> o,
  List<double> e,
  List<double> a,
  List<double> b,
  List<HlRing> ring,
  List<HlRing> inner,
  double s0,
  double s1,
) {
  Offset at(HlRing q, double s) => p(
    o[0] + e[0] * s + a[0] * q.u + b[0] * q.v,
    o[1] + e[1] * s + a[1] * q.u + b[1] * q.v,
    o[2] + e[2] * s + a[2] * q.u + b[2] * q.v,
  );
  bool seen(HlRing q) {
    double t = 0;
    for (int i = 0; i < 3; i++) {
      t += (a[i] * q.nu + b[i] * q.nv) * _v2[i];
    }
    return t > 0;
  }

  return HlShape(
    poly(
      hull(<Offset>[...ring.map((HlRing q) => at(q, s0)), ...ring.map((HlRing q) => at(q, s1))]),
    ),
    open(run(inner, seen).map((HlRing q) => at(q, s1)).toList()),
  );
}

class _Bolt {
  _Bolt(this.th, this.e, this.t, this.el) : tw = HairlineTween(0);

  final double th;
  final List<double> e;
  final List<double> t;
  final HlSolid el;
  final HairlineTween tw;
  double drawn = double.nan;
}

class _Spin {
  double a = VaultFigure.rest16;
  double w = 0;
  String mode = 'rest';
  double tgt = VaultFigure.rest16;
}

class _VaultEngine implements HairlineEngine {
  _VaultEngine(this.env, double value) : _coast = value {
    const double r8 = VaultFigure.r8;
    const double dp = VaultFigure.dp;
    const double zc = VaultFigure.zc;
    final HairlineScene scene = env.scene;
    final List<double> y = <double>[0, 1, 0];
    final List<double> x = <double>[1, 0, 0];
    final List<double> z = <double>[0, 0, 1];
    _o = <double>[0, 0, zc];
    cam.fit(
      <List<double>>[
        <double>[VaultFigure.wx0, -VaultFigure.wt, 0],
        <double>[VaultFigure.wx1, -VaultFigure.wt, 0],
        <double>[VaultFigure.wx0, -VaultFigure.wt, VaultFigure.wz1],
        <double>[VaultFigure.wx1, -VaultFigure.wt, VaultFigure.wz1],
        <double>[VaultFigure.wx0, VaultFigure.kd, 0],
        <double>[VaultFigure.wx1, 0, 0],
        <double>[VaultFigure.wx0, 0, VaultFigure.wz1],
        <double>[VaultFigure.wx1, 0, VaultFigure.wz1],
      ],
      200,
      166,
    );
    final HairlineGroup g = scene.g(scene.root);
    scene.put(
      scene.solid(g),
      _bar(
        p,
        <double>[0, 0, 0],
        y,
        x,
        z,
        rrect(VaultFigure.wx0, 0, VaultFigure.wx1, VaultFigure.wz1, 9, 6),
        rrect(VaultFigure.wx0 + 2, 2, VaultFigure.wx1 - 2, VaultFigure.wz1 - 2, 7, 6),
        -VaultFigure.wt,
        0,
      ),
    );
    scene.put(
      scene.solid(g),
      _bar(
        p,
        <double>[VaultFigure.hx, dp * 0.55, 0],
        z,
        x,
        y,
        circ(VaultFigure.hr, 28),
        circ(VaultFigure.hr - 1, 28),
        zc - 26,
        zc + 26,
      ),
    );
    for (final double dz in <double>[-15, 15]) {
      scene.put(
        scene.solid(g),
        _bar(
          p,
          <double>[0, 0, zc + dz],
          y,
          x,
          z,
          rrect(VaultFigure.hx, -4, -r8 + 6, 4, 3, 4),
          rrect(VaultFigure.hx + 1, -3, -r8 + 5, 3, 2, 4),
          1,
          dp * 0.8,
        ),
      );
    }
    scene.put(scene.solid(g), _bar(p, _o, y, x, z, circ(r8, 72), circ(r8 - 2.4, 72), 0, dp));
    scene.path(
      g,
      cls: 'nf lo',
      d: poly(circ(r8 - 8, 64).map((HlRing q) => p(q.u, dp, zc + q.v)).toList()),
    );
    scene.path(
      g,
      cls: 'nf',
      d: seg(p(0, dp, zc + VaultFigure.rd + 1.8), p(0, dp, zc + VaultFigure.rd + 6.5)),
    );
    _dial = scene.solid(g);
    scene.put(
      _dial,
      _bar(
        p,
        _o,
        y,
        x,
        z,
        circ(VaultFigure.rd, 56),
        circ(VaultFigure.rd - 1.4, 56),
        dp,
        dp + VaultFigure.dt,
      ),
    );
    _ticks = scene.path(g, cls: 'nf lo');
    _longs = scene.path(g, cls: 'nf');
    _combo = scene.path(g, cls: 'nf');
    scene.put(
      scene.solid(g),
      _bar(
        p,
        _o,
        y,
        x,
        z,
        circ(VaultFigure.kn, 32),
        circ(VaultFigure.kn - 1, 32),
        dp + VaultFigure.dt,
        dp + VaultFigure.dt + VaultFigure.kh,
      ),
    );
    for (final double th in VaultFigure.theta) {
      final List<double> e = _dir(th);
      final List<double> t = _dir(th + 90);
      final HlSolid el = scene.solid(g);
      final HlSolid keep = scene.solid(g);
      scene.put(
        keep,
        _bar(
          p,
          _o,
          y,
          e,
          t,
          rrect(
            r8 + VaultFigure.gap,
            -VaultFigure.kw / 2,
            r8 + VaultFigure.gap + VaultFigure.kl,
            VaultFigure.kw / 2,
            3,
            4,
          ),
          rrect(
            r8 + VaultFigure.gap + 1.4,
            -VaultFigure.kw / 2 + 1.4,
            r8 + VaultFigure.gap + VaultFigure.kl - 1.4,
            VaultFigure.kw / 2 - 1.4,
            1.8,
            4,
          ),
          0,
          VaultFigure.kd,
        ),
      );
      for (final double s in <double>[-3.4, 3.4]) {
        final double c = r8 + VaultFigure.gap + VaultFigure.kl / 2 + s;
        scene.place(
          scene.circle(keep.g, r: 0.9, cls: 'dot off'),
          p(e[0] * c, VaultFigure.kd, zc + e[2] * c),
        );
      }
      _bolts.add(_Bolt(th, e, t, el));
    }
    final Offset p0 = p(0, dp, 0);
    final Offset px = p(1, dp, 0);
    final Offset pz = p(0, dp, 1);
    _ax = (px.dx - p0.dx, px.dy - p0.dy);
    _az = (pz.dx - p0.dx, pz.dy - p0.dy);
    _det = _ax.$1 * _az.$2 - _ax.$2 * _az.$1;
    _p0 = p0;
    _light();
    _board = env.register(_tick);
  }

  final HairlineEnv env;
  final HairlineCamera cam = HairlineCamera(45, 0.5, 1.5);
  late final Projector p = cam.project;
  late final List<double> _o;
  late final HlSolid _dial;
  late final HairlineMark _ticks;
  late final HairlineMark _longs;
  late final HairlineMark _combo;
  final List<_Bolt> _bolts = <_Bolt>[];
  late final HairlineBoard _board;
  late final (double, double) _ax;
  late final (double, double) _az;
  late final double _det;
  late final Offset _p0;
  double _coast;
  final _Spin _spin = _Spin();
  double _raw = VaultFigure.rest16;
  String _said = '';
  double? _last2;
  double _lastT = 0;
  double _lastMove = -1e9;
  bool _over = false;
  bool _opened = false;
  int _from = 1;
  String? _lit;
  double _drawnA = double.nan;

  void _drawBolt(_Bolt b, double k) {
    final double s1 = lerpD(VaultFigure.r8 + VaultFigure.gap + 4.5, VaultFigure.r8 + 1.2, k);
    if (s1 == b.drawn) return;
    b.drawn = s1;
    env.scene.put(
      b.el,
      _bar(
        p,
        <double>[0, VaultFigure.dp / 2, VaultFigure.zc],
        b.e,
        b.t,
        <double>[0, 1, 0],
        circ(VaultFigure.br, 24),
        circ(VaultFigure.br - 0.9, 24),
        VaultFigure.r8 - 0.2,
        s1,
      ),
    );
  }

  void _drawDial() {
    if (_spin.a == _drawnA) return;
    _drawnA = _spin.a;
    HlPath tk = HlPath.empty;
    HlPath lg = HlPath.empty;
    const double z = VaultFigure.dp + VaultFigure.dt;
    for (int m = 0; m < 100; m += 5) {
      final double th = 90 + (m - _spin.a) * 3.6;
      final List<double> e = _dir(th);
      final double r0 = m % 10 != 0 ? VaultFigure.rd - 4 : VaultFigure.rd - 6.5;
      const double r1 = VaultFigure.rd - 1.8;
      final HlPath d = seg(
        p(e[0] * r0, z, VaultFigure.zc + e[2] * r0),
        p(e[0] * r1, z, VaultFigure.zc + e[2] * r1),
      );
      if (m == VaultFigure.combo) {
        _combo.d = d;
      } else if (m % 10 != 0) {
        tk = tk + d;
      } else {
        lg = lg + d;
      }
    }
    _ticks.d = tk;
    _longs.d = lg;
  }

  void _light() {
    final String want = _opened
        ? 'bolts'
        : _over
        ? 'dial'
        : 'combo';
    if (want == _lit) return;
    _lit = want;
    for (final _Bolt b in _bolts) {
      b.el.sil.toggle('hi', want == 'bolts');
    }
    _dial.sil.toggle('hi', want == 'dial');
    _combo.toggle('hi', want == 'combo');
  }

  void _setOpen(bool on, double now) {
    _opened = on;
    for (int i = 0; i < _bolts.length; i++) {
      env.tset(_bolts[i].tw, on ? 1 : 0, now, (i - _from).abs() * VaultFigure.step);
    }
    _light();
  }

  bool _stepSpin(double dt, double now) {
    if (_spin.mode == 'rest') return false;
    final int n = math.max(1, (dt * 240).ceil());
    final double h = dt / n;
    for (int i = 0; i < n; i++) {
      if (_spin.mode == 'coast') {
        _spin.w =
            _spin.w * math.exp(-h * 1e3 / _coast) - 40 * math.sin(_spin.a / 10 * 2 * math.pi) * h;
        _spin.a += _spin.w * h;
        if (_spin.w.abs() < 12 && now - _lastMove > 90) {
          _spin.mode = 'settle';
          _spin.tgt = ((_spin.a + _spin.w * 0.15) / 10).roundJs() * 10;
        }
      } else {
        _spin.w += (-90 * (_spin.a - _spin.tgt) - 16 * _spin.w) * h;
        _spin.a += _spin.w * h;
      }
    }
    if (_spin.mode == 'settle' && (_spin.a - _spin.tgt).abs() < 0.01 && _spin.w.abs() < 0.2) {
      _spin.tgt = (_spin.tgt % 100 + 100) % 100;
      _spin.a = _spin.tgt;
      _spin.w = 0;
      _spin.mode = 'rest';
    }
    return _spin.mode != 'rest';
  }

  bool _tick(double dt, double now) {
    bool m = _stepSpin(dt, now);
    final double near = _wrap(_spin.a - VaultFigure.combo).abs();
    if (!_opened && near < 0.8 && _spin.w.abs() < 6) {
      _setOpen(true, now);
    } else if (_opened && near > 2.5) {
      _setOpen(false, now);
    }
    _drawDial();
    for (final _Bolt b in _bolts) {
      _drawBolt(b, env.tval(b.tw, now));
      if (!env.tdone(b.tw, now)) m = true;
    }
    final double rounded = _spin.a.roundJs();
    final String n = (((rounded % 100) + 100) % 100).toInt().toString().padLeft(2, '0');
    final String say = _over || _spin.mode != 'rest'
        ? 'dial $n${_opened ? ' · open' : ''}'
        : 'rest';
    if (say != _said) {
      _said = say;
      env.read(say);
    }
    return m;
  }

  (double, double) _onFace(double sx, double sy) {
    final double qx = sx - _p0.dx;
    final double qy = sy - _p0.dy;
    return (
      (qx * _az.$2 - qy * _az.$1) / _det,
      (_ax.$1 * qy - _ax.$2 * qx) / _det - VaultFigure.zc,
    );
  }

  @override
  void pointerLeave() {
    _over = false;
    _last2 = null;
    if (env.reduced) {
      _raw = _spin.a = (((_spin.a / 10).roundJs() * 10 % 100) + 100) % 100;
      _spin.w = 0;
      _spin.mode = 'rest';
    }
    _light();
    _board.wake();
  }

  @override
  void pointerMove(double sx, double sy) {
    final (double u, double v) = _onFace(sx, sy);
    final double r = math.sqrt(u * u + v * v);
    if (r > VaultFigure.r8 + VaultFigure.gap + VaultFigure.kl + 10) {
      pointerLeave();
      return;
    }
    final double now = env.now;
    final double ang = math.atan2(v, u) * 180 / math.pi;
    _over = true;
    int from = 0;
    for (int i = 0; i < VaultFigure.theta.length; i++) {
      if (_wrap((ang - VaultFigure.theta[i]) / 3.6).abs() <
          _wrap((ang - VaultFigure.theta[from]) / 3.6).abs()) {
        from = i;
      }
    }
    _from = from;
    final double? last = _last2;
    if (last != null) {
      final double da = -((ang - last + 540) % 360 - 180) / 3.6 * clampD(r / 22, 0, 1);
      if (env.reduced) {
        _raw += da;
        _spin.a = (_raw / 10).roundJs() * 10;
        _spin.mode = 'rest';
      } else {
        _spin.w = clampD(
          lerpD(_spin.w, da / math.max(8e-3, (now - _lastT) / 1e3), 0.35),
          -VaultFigure.wmax,
          VaultFigure.wmax,
        );
        _spin.mode = 'coast';
        _raw = _spin.a;
      }
      if (da.abs() > 0.05) _lastMove = now;
    }
    _last2 = ang;
    _lastT = now;
    _light();
    _board.wake();
  }

  @override
  void setValue(double v) {
    _coast = v;
    _board.wake();
  }

  @override
  void dispose() => _board.unregister();
}

extension on double {
  /// JavaScript's `Math.round`: halves go up.
  double roundJs() => (this + 0.5).floorToDouble();
}
