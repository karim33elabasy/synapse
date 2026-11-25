/// One drawn frame: how long the UI thread built it, how long the raster thread painted it and
/// how long it took from start to finish. [at] is when it finished, on the engine's clock.
class FrameSample {
  const FrameSample({
    required this.build,
    required this.raster,
    required this.total,
    required this.at,
  });

  final Duration build;
  final Duration raster;
  final Duration total;
  final Duration at;
}

/// A rolling window over the last [capacity] frames that belong to activity (specs/020 R5).
/// The app draws nothing while idle, so every frame here is a frame somebody was waiting for.
class FrameStats {
  FrameStats({this.capacity = 120});

  /// At 60 Hz, 120 frames are two seconds of continuous activity.
  final int capacity;

  /// A frame that takes longer than this missed a 60 Hz refresh.
  static const Duration frameBudget = Duration(microseconds: 16667);

  final List<FrameSample> _frames = <FrameSample>[];

  int get count => _frames.length;

  bool get isEmpty => _frames.isEmpty;

  void add(FrameSample frame) {
    _frames.add(frame);
    if (_frames.length > capacity) {
      _frames.removeAt(0);
    }
  }

  void clear() => _frames.clear();

  /// Time the window stands for: each frame counts for at least one refresh, so a window of
  /// 120 smooth frames is two seconds, and slower frames stand for their real length.
  Duration get activeSpan {
    int micros = 0;
    for (final FrameSample f in _frames) {
      micros += f.total > frameBudget ? f.total.inMicroseconds : frameBudget.inMicroseconds;
    }
    return Duration(microseconds: micros);
  }

  Duration buildPercentile(double p) => _percentile((FrameSample f) => f.build, p);

  Duration rasterPercentile(double p) => _percentile((FrameSample f) => f.raster, p);

  Duration totalPercentile(double p) => _percentile((FrameSample f) => f.total, p);

  Duration get p50Raster => rasterPercentile(0.5);
  Duration get p90Raster => rasterPercentile(0.9);
  Duration get p99Raster => rasterPercentile(0.99);
  Duration get p50Build => buildPercentile(0.5);
  Duration get p90Build => buildPercentile(0.9);
  Duration get p99Build => buildPercentile(0.99);

  /// The share (0 to 1) of frames longer than [frameBudget].
  double get shareOverBudget {
    if (_frames.isEmpty) {
      return 0;
    }
    final int over = _frames.where((FrameSample f) => f.total > frameBudget).length;
    return over / _frames.length;
  }

  /// Nearest-rank percentile; zero for an empty window.
  Duration _percentile(Duration Function(FrameSample) pick, double p) {
    if (_frames.isEmpty) {
      return Duration.zero;
    }
    final List<Duration> sorted = _frames.map(pick).toList()..sort();
    final int rank = (p * sorted.length).ceil().clamp(1, sorted.length);
    return sorted[rank - 1];
  }
}
