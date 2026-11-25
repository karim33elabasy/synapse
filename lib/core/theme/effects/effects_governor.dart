import 'dart:ui' show FramePhase, FrameTiming;

import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/theme/effects/frame_stats.dart';

/// A step down decided by the governor.
class GovernorStep {
  const GovernorStep({required this.level, required this.reason});

  final EffectsLevel level;
  final AutoEffectsReason reason;
}

/// Watches the frames of this PC and steps the effects level down when it cannot keep up
/// (specs/020 research R5). Pure: it only reads the frames it is given, so tests feed it
/// synthetic frames. It never steps up during a session.
class EffectsGovernor {
  EffectsGovernor({
    this.level = EffectsLevel.full,
    this.warmUp = const Duration(seconds: 5),
    this.minActivity = const Duration(seconds: 2),
    this.rasterLimit = const Duration(milliseconds: 12),
    this.overBudgetShare = 0.10,
    FrameStats? stats,
  }) : stats = stats ?? FrameStats();

  /// The level in force now.
  EffectsLevel level;

  /// Frames in the first seconds after start are ignored (first paint, loading, caches).
  final Duration warmUp;

  /// The window must stand for at least this much activity before a verdict.
  final Duration minActivity;

  /// A p90 raster time above this is a breach.
  final Duration rasterLimit;

  /// More than this share of frames over 16.7 ms is a breach.
  final double overBudgetShare;

  final FrameStats stats;

  Duration? _firstFrameAt;

  /// Takes the level the cubit knows (the stored one arrives after start); only ever lowers it.
  void syncLevel(EffectsLevel stored) {
    if (stored.index > level.index) {
      level = stored;
      stats.clear();
    }
  }

  /// Converts the engine's timings; see [addFrames].
  GovernorStep? onTimings(List<FrameTiming> timings, {required bool focused}) {
    return addFrames(timings.map(sampleOf), focused: focused);
  }

  static FrameSample sampleOf(FrameTiming t) {
    return FrameSample(
      build: t.buildDuration,
      raster: t.rasterDuration,
      total: t.totalSpan,
      at: Duration(microseconds: t.timestampInMicroseconds(FramePhase.rasterFinish)),
    );
  }

  /// Feeds [frames] (oldest first). Frames of an unfocused window and frames inside the
  /// warm-up are ignored. Returns the step down when this batch caused one.
  GovernorStep? addFrames(Iterable<FrameSample> frames, {required bool focused}) {
    GovernorStep? step;
    for (final FrameSample f in frames) {
      _firstFrameAt ??= f.at;
      if (!focused || f.at - _firstFrameAt! < warmUp || level == EffectsLevel.off) {
        continue;
      }
      stats.add(f);
      final GovernorStep? decided = _judge();
      if (decided != null) {
        step = decided;
      }
    }
    return step;
  }

  GovernorStep? _judge() {
    if (stats.activeSpan < minActivity) {
      return null;
    }
    final bool rasterBreach = stats.p90Raster > rasterLimit;
    final bool budgetBreach = stats.shareOverBudget > overBudgetShare;
    if (!rasterBreach && !budgetBreach) {
      return null;
    }
    level = level.lower;
    // The next verdict is about the new level, not about frames drawn at the old one.
    stats.clear();
    return GovernorStep(
      level: level,
      reason: rasterBreach ? AutoEffectsReason.p90Raster : AutoEffectsReason.overBudget,
    );
  }
}
