// Hairline © Lucas Marques, MIT. Tests of the ported geometry and motion helpers.

import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/hairline/hairline_geometry.dart';
import 'package:synapse/core/widgets/hairline/hairline_motion.dart';
import 'package:synapse/core/widgets/hairline/hairline_scene.dart';
import 'package:synapse/core/widgets/hairline/hairline_stage.dart';

void main() {
  group('camera', () {
    test('unproject undoes project on the ground plane and at height', () {
      final HairlineCamera cam = HairlineCamera(45, 0.5, 1.58)..ox = 12.5;
      for (final (double, double, double) p in <(double, double, double)>[
        (0, 0, 0),
        (30, 80, 0),
        (-45.5, 12.25, 17),
        (126, 126, 58),
      ]) {
        final Offset s = cam.project(p.$1, p.$2, p.$3);
        final (double x, double y) = cam.unproject(s.dx, s.dy, p.$3);
        expect(x, closeTo(p.$1, 1e-9));
        expect(y, closeTo(p.$2, 1e-9));
      }
    });

    test('fit centres the projected box on the requested point', () {
      final HairlineCamera cam = HairlineCamera(45, 0.5, 1.58);
      final List<List<double>> pts = <List<double>>[
        <double>[-6, -6, -5],
        <double>[132, 132, -5],
        <double>[132, -6, -5],
        <double>[-6, 132, -5],
        <double>[0, 0, 43.5],
      ];
      cam.fit(pts, 200, 166);
      final List<Offset> q = pts.map((List<double> p) => cam.project(p[0], p[1], p[2])).toList();
      final double minX = q.map((Offset o) => o.dx).reduce((double a, double b) => a < b ? a : b);
      final double maxX = q.map((Offset o) => o.dx).reduce((double a, double b) => a > b ? a : b);
      final double minY = q.map((Offset o) => o.dy).reduce((double a, double b) => a < b ? a : b);
      final double maxY = q.map((Offset o) => o.dy).reduce((double a, double b) => a > b ? a : b);
      expect((minX + maxX) / 2, closeTo(200, 1e-9));
      expect((minY + maxY) / 2, closeTo(166, 1e-9));
    });
  });

  group('shapes', () {
    test('hull keeps the corners of a square and drops the points inside', () {
      final List<Offset> h = hull(const <Offset>[
        Offset(0, 0),
        Offset(10, 0),
        Offset(10, 10),
        Offset(0, 10),
        Offset(5, 5),
        Offset(3, 7),
        Offset(5, 0),
      ]);
      expect(h.toSet(), <Offset>{
        const Offset(0, 0),
        const Offset(10, 0),
        const Offset(10, 10),
        const Offset(0, 10),
      });
    });

    test('rrect has four corners of n + 1 points on unit normals', () {
      final List<HlRing> r = rrect(0, 0, 20, 10, 3);
      expect(r.length, 20);
      for (final HlRing q in r) {
        expect(q.nu * q.nu + q.nv * q.nv, closeTo(1, 1e-9));
      }
    });

    test('paths round to two decimals and an open path needs two points', () {
      expect(
        poly(const <Offset>[
          Offset(1.234, 2.005),
          Offset(3, 4),
          Offset(5, 6),
        ]).subs.single.pts.first,
        const Offset(1.23, 2.01),
      );
      expect(open(const <Offset>[Offset(1, 1)]).isEmpty, isTrue);
      expect(seg(const Offset(0, 0), const Offset(1, 1)).subs.single.closed, isFalse);
    });
  });

  group('motion', () {
    test('a spring settles on its target within its tolerance', () {
      final HairlineSpring s = HairlineSpring(0)..t = 10;
      int steps = 0;
      while (s.step(1 / 60, reduced: false)) {
        steps++;
        expect(steps, lessThan(600), reason: 'it must settle');
      }
      expect(s.x, 10);
      expect(s.v, 0);
    });

    test('a spring snaps under reduced motion', () {
      final HairlineSpring s = HairlineSpring(0)..t = 10;
      expect(s.step(1 / 60, reduced: true), isFalse);
      expect(s.x, 10);
    });

    test('the bezier solver maps the ends and rises monotonically', () {
      final double Function(double) e = bezier(0.32, 0.72, 0, 1);
      expect(e(0), 0);
      expect(e(1), 1);
      double last = 0;
      for (int i = 1; i <= 20; i++) {
        final double v = e(i / 20);
        expect(v, greaterThanOrEqualTo(last));
        last = v;
      }
    });
  });

  group('loop and scene', () {
    test('a board sleeps when at rest and wakes on request', () {
      double now = 0;
      final HairlineLoop loop = HairlineLoop(timeMs: () => now);
      int ticks = 0;
      bool moving = true;
      final HairlineBoard b = loop.register((double dt, double t) {
        ticks++;
        return moving;
      });
      expect(loop.frameWanted, isTrue);
      now += 16;
      loop.frame();
      moving = false;
      now += 16;
      expect(loop.frame(), isFalse);
      final int atRest = ticks;
      expect(loop.frameWanted, isFalse);
      b.wake();
      expect(loop.frameWanted, isTrue);
      now += 16;
      loop.frame();
      expect(ticks, atRest + 1);
    });

    test('after puts a node behind another and a class change starts a colour fade', () {
      double now = 0;
      final HairlineScene scene = HairlineScene(timeMs: () => now);
      final HairlineGroup g = scene.g(scene.root);
      final HairlineMark a = scene.path(g, cls: 'nf lo');
      final HairlineMark b = scene.path(g, cls: 'sil');
      a.after(b);
      expect(scene.marks(), <HairlineMark>[a, b]);
      b.parent!.children.remove(b);
      b.parent = g;
      g.children.insert(0, b);
      a.after(b);
      expect(scene.marks().last, b);
      expect(a.role, HairlineStroke.lo);
      a.toggle('hi', true);
      expect(a.role, HairlineStroke.lo, reason: 'lo wins over hi in the original sheet');
      b.toggle('hi', true);
      expect(b.role, HairlineStroke.hi);
      expect(scene.fading(now), isTrue);
      now += 300;
      expect(scene.fading(now), isFalse);
    });
  });

  test('every figure intensity table maps 0, 0.5 and 1 to low, mid and high', () {
    for (final double i in <double>[0, 0.5, 1]) {
      final HairlineFigureSpec spec = _Probe();
      expect(spec.parameter(i), spec.table[(i * 2).round()]);
    }
    expect(_Probe().parameter(double.nan), _Probe().table[1]);
    expect(_Probe().parameter(7), _Probe().table[2]);
  });
}

class _Probe extends HairlineFigureSpec {
  @override
  String get id => 'probe';

  @override
  List<double> get table => const <double>[2, 4, 8];

  @override
  HairlineEngine mount(HairlineEnv env, double value) => throw UnimplementedError();
}
