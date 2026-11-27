import 'dart:async';

import 'package:synapse/core/licence/data/licence_write_guard.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';

/// Watches the PC's date and time (review D item 23). While they are wrong it tells the write guard to
/// refuse money, cash day, approval and queue saves, shows the banner through [stream], and asks the server
/// for its time every minute so the banner clears soon after the clock is fixed.
class ClockHealth {
  ClockHealth({
    required this.clock,
    required this.guard,
    this.recheck,
    this.every = const Duration(seconds: 30),
  });

  final TrustedClock clock;
  final LicenceWriteGuard guard;

  /// Asks the server for its time (the sync controller); null when the app does not sync.
  Future<void> Function()? recheck;
  final Duration every;

  final StreamController<ClockCheck> _changes = StreamController<ClockCheck>.broadcast();
  ClockCheck _current = ClockCheck.fine;
  Timer? _timer;
  int _ticks = 0;

  ClockCheck get current => _current;

  /// Each change of the PC clock's state.
  Stream<ClockCheck> get stream => _changes.stream;

  void start() {
    evaluate();
    _timer ??= Timer.periodic(every, (Timer _) => _tick());
  }

  void _tick() {
    evaluate();
    _ticks++;
    if (_current.isWrong && _ticks.isEven) {
      unawaited(checkAgain());
    }
  }

  /// Reads the clock's state now (also after every server contact).
  ClockCheck evaluate() {
    final ClockCheck c = clock.check;
    guard.clockWrong = c.isWrong;
    if (c != _current) {
      _current = c;
      _changes.add(c);
    }
    return c;
  }

  /// Asks the server for its time, then reads the state again.
  Future<void> checkAgain() async {
    final Future<void> Function()? r = recheck;
    if (r != null) {
      try {
        await r();
      } on Object {
        // Offline: the state stays as it is.
      }
    }
    evaluate();
  }

  Future<void> dispose() async {
    _timer?.cancel();
    _timer = null;
    await _changes.close();
  }
}
