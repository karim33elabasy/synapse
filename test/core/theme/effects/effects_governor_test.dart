import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/theme/effects/effects_governor.dart';
import 'package:synapse/core/theme/effects/frame_stats.dart';

/// [n] frames, one every 16.7 ms starting at [from] seconds, each [raster] ms of raster time.
List<FrameSample> frames(int n, {required double from, int raster = 4, int total = 10}) {
  return List<FrameSample>.generate(n, (int i) {
    return FrameSample(
      build: const Duration(milliseconds: 2),
      raster: Duration(milliseconds: raster),
      total: Duration(milliseconds: total),
      at: Duration(microseconds: ((from + i * 0.0167) * 1e6).round()),
    );
  });
}

void main() {
  group('FrameStats', () {
    test('nearest-rank percentiles and the share over budget', () {
      final FrameStats s = FrameStats();
      for (int i = 1; i <= 100; i++) {
        s.add(
          FrameSample(
            build: Duration(milliseconds: i),
            raster: Duration(milliseconds: i),
            total: Duration(milliseconds: i),
            at: Duration(milliseconds: i),
          ),
        );
      }
      expect(s.p50Raster, const Duration(milliseconds: 50));
      expect(s.p90Raster, const Duration(milliseconds: 90));
      expect(s.p99Raster, const Duration(milliseconds: 99));
      expect(s.shareOverBudget, closeTo(0.84, 0.001));
    });

    test('keeps only the last 120 frames', () {
      final FrameStats s = FrameStats();
      for (final FrameSample f in frames(300, from: 0)) {
        s.add(f);
      }
      expect(s.count, 120);
    });

    test('an empty window is all zeros', () {
      final FrameStats s = FrameStats();
      expect(s.p90Raster, Duration.zero);
      expect(s.shareOverBudget, 0);
      expect(s.activeSpan, Duration.zero);
    });
  });

  group('EffectsGovernor', () {
    test('smooth frames never step down', () {
      final EffectsGovernor g = EffectsGovernor();
      expect(g.addFrames(frames(600, from: 0), focused: true), isNull);
      expect(g.level, EffectsLevel.full);
    });

    test('steps down once per breach, Full to Light to Off, with the reason', () {
      final EffectsGovernor g = EffectsGovernor();
      // The first frame is at 0 s; the warm-up ends at 5 s.
      g.addFrames(frames(1, from: 0), focused: true);
      GovernorStep? first;
      double at = 5.1;
      while (first == null && at < 30) {
        first = g.addFrames(frames(10, from: at, raster: 20, total: 24), focused: true);
        at += 0.2;
      }
      expect(first, isNotNull);
      expect(first!.level, EffectsLevel.light);
      expect(first.reason, AutoEffectsReason.p90Raster);
      expect(g.level, EffectsLevel.light);

      // The window was cleared: smooth frames after the step down stay at Light.
      expect(g.addFrames(frames(200, from: at, raster: 3), focused: true), isNull);
      expect(g.level, EffectsLevel.light);

      GovernorStep? second;
      while (second == null && at < 60) {
        at += 0.2;
        second = g.addFrames(frames(10, from: at, raster: 20, total: 24), focused: true);
      }
      expect(second!.level, EffectsLevel.off);

      // Off is the floor: nothing more to decide.
      expect(g.addFrames(frames(300, from: at + 1, raster: 30, total: 40), focused: true), isNull);
      expect(g.level, EffectsLevel.off);
    });

    test('many frames over 16.7 ms step down even when raster is fine', () {
      final EffectsGovernor g = EffectsGovernor();
      g.addFrames(frames(1, from: 0), focused: true);
      final GovernorStep? step = g.addFrames(
        frames(200, from: 6, raster: 5, total: 25),
        focused: true,
      );
      expect(step, isNotNull);
      expect(step!.reason, AutoEffectsReason.overBudget);
    });

    test('ignores frames inside the first 5 seconds', () {
      final EffectsGovernor g = EffectsGovernor();
      expect(g.addFrames(frames(250, from: 0, raster: 30, total: 40), focused: true), isNull);
      expect(g.level, EffectsLevel.full);
    });

    test('ignores frames while the window is not focused', () {
      final EffectsGovernor g = EffectsGovernor();
      g.addFrames(frames(1, from: 0), focused: true);
      expect(g.addFrames(frames(300, from: 6, raster: 30, total: 40), focused: false), isNull);
      expect(g.level, EffectsLevel.full);
    });

    test('needs at least two seconds of activity before a verdict', () {
      final EffectsGovernor g = EffectsGovernor();
      g.addFrames(frames(1, from: 0), focused: true);
      expect(g.addFrames(frames(60, from: 6, raster: 30, total: 40), focused: true), isNotNull);
      final EffectsGovernor short = EffectsGovernor();
      short.addFrames(frames(1, from: 0), focused: true);
      expect(short.addFrames(frames(20, from: 6, raster: 30, total: 17), focused: true), isNull);
    });

    test('never steps up, even when the stored level is higher', () {
      final EffectsGovernor g = EffectsGovernor(level: EffectsLevel.light);
      g.syncLevel(EffectsLevel.full);
      expect(g.level, EffectsLevel.light);
      g.syncLevel(EffectsLevel.off);
      expect(g.level, EffectsLevel.off);
    });
  });
}
