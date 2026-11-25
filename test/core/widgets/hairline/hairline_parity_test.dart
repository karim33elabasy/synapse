// Hairline © Lucas Marques, MIT. The port is tested against the original package: the fixtures in
// test/fixtures/hairline were written by tool/hairline/reference.mjs from @lucasmarkes/hairline
// 0.5.1 under a fake DOM, after the pointer script stored in each file. This test replays that
// script on the Dart figures with the same virtual clock and compares every mark (order, tag,
// classes, caption) and every point within 0.05 view-box units (specs/020 FR-033, research R2).

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/hairline/figures/hub.dart';
import 'package:synapse/core/widgets/hairline/figures/phone.dart';
import 'package:synapse/core/widgets/hairline/figures/plot.dart';
import 'package:synapse/core/widgets/hairline/figures/terrain.dart';
import 'package:synapse/core/widgets/hairline/figures/vault.dart';
import 'package:synapse/core/widgets/hairline/hairline_scene.dart';
import 'package:synapse/core/widgets/hairline/hairline_stage.dart';

const double _tolerance = 0.05;

const Map<String, HairlineFigureSpec> _specs = <String, HairlineFigureSpec>{
  'terrain': TerrainFigure(),
  'vault': VaultFigure(),
  'phone': PhoneFigure(),
  'hub': HubFigure(),
  'plot': PlotFigure(),
};

String _tag(HairlineMark m) => switch (m.kind) {
  HairlineMarkKind.path => 'path',
  HairlineMarkKind.ellipse => 'ellipse',
  HairlineMarkKind.circle => 'circle',
};

/// Compares one frame; returns the largest deviation seen.
double _compare(String where, List<dynamic> want, List<HairlineMark> got) {
  expect(got.length, want.length, reason: '$where: number of marks');
  double worst = 0;
  void near(String what, num a, double b) {
    final double dev = (a.toDouble() - b).abs();
    worst = math.max(worst, dev);
    if (dev > _tolerance) {
      fail('$where: $what is $b, the original has $a (off by $dev)');
    }
  }

  for (int i = 0; i < want.length; i++) {
    final Map<String, dynamic> w = want[i] as Map<String, dynamic>;
    final HairlineMark g = got[i];
    final String at = '$where mark $i';
    expect(_tag(g), w['tag'], reason: '$at: tag');
    expect(
      (g.classes.toList()..sort()),
      (w['cls'] as List<dynamic>).cast<String>(),
      reason: '$at: classes',
    );
    if (w['tag'] == 'path') {
      final List<dynamic> subs = w['d'] as List<dynamic>;
      expect(g.d.subs.length, subs.length, reason: '$at: pieces');
      for (int s = 0; s < subs.length; s++) {
        final Map<String, dynamic> ws = subs[s] as Map<String, dynamic>;
        final List<dynamic> pts = ws['p'] as List<dynamic>;
        expect(g.d.subs[s].closed, ws['c'], reason: '$at piece $s: closed');
        expect(g.d.subs[s].pts.length, pts.length, reason: '$at piece $s: points');
        for (int k = 0; k < pts.length; k++) {
          final List<dynamic> pt = pts[k] as List<dynamic>;
          near('$at piece $s point $k x', pt[0] as num, g.d.subs[s].pts[k].dx);
          near('$at piece $s point $k y', pt[1] as num, g.d.subs[s].pts[k].dy);
        }
      }
    } else {
      if (w.containsKey('cx')) near('$at cx', w['cx'] as num, g.cx);
      if (w.containsKey('cy')) near('$at cy', w['cy'] as num, g.cy);
      if (w.containsKey('rx')) near('$at rx', w['rx'] as num, g.rx);
      if (w.containsKey('ry')) near('$at ry', w['ry'] as num, g.ry);
      if (w.containsKey('r')) near('$at r', w['r'] as num, g.r);
    }
  }
  return worst;
}

void main() {
  for (final MapEntry<String, HairlineFigureSpec> entry in _specs.entries) {
    test('${entry.key} matches the original, point by point', () {
      final Map<String, dynamic> fx =
          jsonDecode(File('test/fixtures/hairline/${entry.key}.json').readAsStringSync())
              as Map<String, dynamic>;
      final HairlineFigureSpec spec = entry.value;
      final double intensity = (fx['intensity'] as num).toDouble();

      double now = 1000;
      double timeMs() => now;
      final HairlineLoop loop = HairlineLoop(timeMs: timeMs);
      final HairlineScene scene = HairlineScene(timeMs: timeMs);
      final HairlineEnv env = HairlineEnv(scene: scene, loop: loop, isReduced: () => false);
      final HairlineEngine engine = spec.mount(env, spec.parameter(intensity));

      final List<dynamic> frames = fx['frames'] as List<dynamic>;
      int next = 0;
      double worst = 0;
      for (final dynamic raw in fx['steps'] as List<dynamic>) {
        final Map<String, dynamic> step = raw as Map<String, dynamic>;
        switch (step['op']) {
          case 'move':
            engine.pointerMove((step['x'] as num).toDouble(), (step['y'] as num).toDouble());
          case 'leave':
            engine.pointerLeave();
          case 'intensity':
            engine.setValue(spec.parameter((step['v'] as num).toDouble()));
          case 'advance':
            for (int i = 0; i < (step['n'] as int); i++) {
              now += 1000 / 60;
              if (loop.frameWanted) {
                loop.frame();
              }
            }
          case 'record':
            final Map<String, dynamic> frame = frames[next] as Map<String, dynamic>;
            expect(scene.caption, frame['caption'], reason: '${entry.key} frame $next: caption');
            worst = math.max(
              worst,
              _compare('${entry.key} frame $next', frame['el'] as List<dynamic>, scene.marks()),
            );
            next++;
          default:
            fail('unknown step ${step['op']}');
        }
      }
      expect(next, frames.length);
      stdout.writeln(
        'hairline parity ${entry.key}: $next frames, largest deviation ${worst.toStringAsFixed(4)}',
      );
      engine.dispose();
    });
  }
}
